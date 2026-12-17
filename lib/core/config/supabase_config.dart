import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class SupabaseConfig {
  /// Supplied at compile/run time via `--dart-define-from-file=.env`
  /// (or individual `--dart-define=SUPABASE_URL=...` flags) so credentials
  /// are never hardcoded in version-controlled source files.
  static const String supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
  );

  /// Custom URL scheme deep link registered in AndroidManifest.xml and Info.plist.
  static const String mobilePasswordResetRedirectUrl =
      'labslot://reset-callback';

  /// Platform-appropriate redirect URL for `resetPasswordForEmail`.
  /// - Web uses the active origin with `?recovery=1` so cold-start recovery is
  ///   detected reliably even before `LabSlotController` mounts.
  /// - Mobile uses the registered `labslot://reset-callback` custom scheme.
  static String get passwordResetRedirectUrl =>
      kIsWeb ? '${Uri.base.origin}/?recovery=1' : mobilePasswordResetRedirectUrl;

  static bool _isInitialized = false;
  static bool _pendingPasswordRecovery = false;
  static String? _pendingAuthLinkError;
  static StreamSubscription<AuthState>? _earlyAuthSubscription;

  static bool get isConfigured =>
      supabaseUrl.isNotEmpty &&
      supabaseAnonKey.isNotEmpty &&
      !supabaseUrl.contains('your-project');

  static bool get isLiveConnected => _isInitialized && isConfigured;

  static bool consumePendingPasswordRecovery() {
    final pending = _pendingPasswordRecovery;
    _pendingPasswordRecovery = false;
    return pending;
  }

  static String? consumePendingAuthLinkError() {
    final err = _pendingAuthLinkError;
    _pendingAuthLinkError = null;
    return err;
  }

  static void detachEarlyAuthListener() {
    final sub = _earlyAuthSubscription;
    _earlyAuthSubscription = null;
    if (sub != null) {
      unawaited(sub.cancel());
    }
  }

  static String formatAuthLinkError(Object error) {
    final raw = error is AuthException ? error.message : error.toString();
    final lower = raw.toLowerCase();
    if (lower.contains('code verifier') || lower.contains('pkce')) {
      return 'Please open the password reset link on the same device and browser where you requested it, or request a new reset link.';
    }
    if (lower.contains('expired') ||
        lower.contains('otp_expired') ||
        lower.contains('invalid') ||
        lower.contains('access_denied')) {
      return 'Invalid or expired verification code. Please check the code in your email or request a new one.';
    }
    return raw.isEmpty
        ? 'Could not verify the password reset code. Please request a new one.'
        : raw;
  }

  static Future<void> initializeIfConfigured() async {
    if (!isConfigured || _isInitialized) return;

    // Inspect initial Web URL *before* Supabase.initialize() exchanges and clears
    // query/fragment parameters during _handleInitialUri().
    var initialWebRecoveryCallback = false;
    if (kIsWeb) {
      final uri = Uri.base;
      Map<String, String> fragmentParams = const {};
      if (uri.fragment.isNotEmpty && uri.fragment.contains('=')) {
        try {
          fragmentParams = Uri.splitQueryString(uri.fragment);
        } catch (_) {}
      }

      final errorDesc =
          uri.queryParameters['error_description'] ??
          fragmentParams['error_description'] ??
          uri.queryParameters['error_code'] ??
          fragmentParams['error_code'];
      if (errorDesc != null && errorDesc.trim().isNotEmpty) {
        _pendingAuthLinkError = formatAuthLinkError(errorDesc);
      }

      final isRecoveryFlag =
          uri.queryParameters['recovery'] == '1' ||
          uri.queryParameters['type'] == 'recovery' ||
          fragmentParams['type'] == 'recovery';
      final hasAuthArtifact =
          uri.queryParameters.containsKey('code') ||
          uri.queryParameters.containsKey('token_hash') ||
          fragmentParams.containsKey('access_token');
      if (isRecoveryFlag && hasAuthArtifact) {
        initialWebRecoveryCallback = true;
      }
    }

    try {
      await Supabase.initialize(
        url: supabaseUrl,
        // ignore: deprecated_member_use
        anonKey: supabaseAnonKey,
      );
      _isInitialized = true;

      final client = Supabase.instance.client;
      if (initialWebRecoveryCallback && client.auth.currentSession != null) {
        _pendingPasswordRecovery = true;
      }

      // Buffer any recovery event or link error emitted between Supabase.initialize()
      // and LabSlotController attaching its own auth subscription.
      _earlyAuthSubscription ??= client.auth.onAuthStateChange.listen(
        (authState) {
          if (authState.event == AuthChangeEvent.passwordRecovery) {
            _pendingPasswordRecovery = true;
          }
        },
        onError: (Object error, StackTrace _) {
          _pendingAuthLinkError = formatAuthLinkError(error);
        },
      );
    } catch (_) {
      _isInitialized = false;
    }
  }

  static SupabaseClient? get clientOrNull =>
      _isInitialized ? Supabase.instance.client : null;
}
