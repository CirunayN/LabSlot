import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Local key-value data-access service persisting per-user UI read markers
/// (last-viewed support ticket timestamps and last-viewed booking pass status)
/// across application restarts.
class LocalPreferencesRepository {
  const LocalPreferencesRepository();

  static const String _viewedChatsStorageKey =
      'labslot_viewed_chat_threads_v1';
  static const String _viewedBookingStorageKey =
      'labslot_viewed_booking_pass_v1';

  Future<Map<String, DateTime>> loadViewedChatThreads() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_viewedChatsStorageKey);
      if (raw == null || raw.isEmpty) return const {};
      final decodedMap = jsonDecode(raw) as Map;
      final parsed = <String, DateTime>{};
      decodedMap.forEach((k, v) {
        final dt = DateTime.tryParse(v?.toString() ?? '')?.toLocal();
        if (dt != null) {
          parsed[k.toString()] = dt;
        }
      });
      return parsed;
    } catch (_) {
      return const {};
    }
  }

  Future<void> saveViewedChatThreads(Map<String, DateTime> map) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final serialized = map.map(
        (k, v) => MapEntry(k, v.toUtc().toIso8601String()),
      );
      await prefs.setString(_viewedChatsStorageKey, jsonEncode(serialized));
    } catch (_) {}
  }

  Future<Map<String, String>> loadViewedBookingPasses() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_viewedBookingStorageKey);
      if (raw == null || raw.isEmpty) return const {};
      final decoded = jsonDecode(raw) as Map;
      final parsed = <String, String>{};
      decoded.forEach((k, v) {
        final sig = v?.toString();
        if (sig != null && sig.isNotEmpty) {
          parsed[k.toString()] = sig;
        }
      });
      return parsed;
    } catch (_) {
      return const {};
    }
  }

  Future<void> saveViewedBookingPasses(Map<String, String> map) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_viewedBookingStorageKey, jsonEncode(map));
    } catch (_) {}
  }
}

final localPreferencesRepositoryProvider = Provider<LocalPreferencesRepository>(
  (_) => const LocalPreferencesRepository(),
);
