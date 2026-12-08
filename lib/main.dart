import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/config/supabase_config.dart';
import 'core/providers/labslot_controller.dart';
import 'core/theme/app_theme.dart';
import 'core/widgets/labslot_shell.dart';
import 'features/auth/presentation/login_screen.dart';
import 'features/auth/presentation/reset_password_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SupabaseConfig.initializeIfConfigured();
  runApp(const ProviderScope(child: LabSlotApp()));
}

class LabSlotApp extends ConsumerWidget {
  const LabSlotApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentUser = ref.watch(
      labSlotProvider.select((state) => state.currentUser),
    );
    final isPasswordRecoveryMode = ref.watch(
      labSlotProvider.select((state) => state.isPasswordRecoveryMode),
    );

    final Widget homeScreen;
    if (isPasswordRecoveryMode) {
      homeScreen = const ResetPasswordScreen();
    } else if (currentUser == null) {
      homeScreen = const LoginScreen();
    } else {
      homeScreen = const LabSlotShell();
    }

    return MaterialApp(
      title: 'LabSlot - Campus Computer Laboratory Booking System',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: homeScreen,
    );
  }
}
