import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'core/network/api_client.dart';
import 'core/theme/app_theme.dart';
import 'providers/auth_provider.dart';
import 'providers/task_provider.dart';
import 'screens/auth/auth_screen.dart';
import 'screens/home_shell.dart';
import 'screens/splash/splash_screen.dart';
import 'services/task_service.dart';
import 'services/token_storage.dart';
import 'widgets/empty_state.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // The bundled Inter and Manrope fonts are SIL OFL: their licenses ship with the app.
  LicenseRegistry.addLicense(() async* {
    for (final font in ['Inter', 'Manrope']) {
      yield LicenseEntryWithLineBreaks(
          [font], await rootBundle.loadString('assets/fonts/$font-OFL.txt'));
    }
  });
  runApp(PaceifyApp(api: ApiClient(), storage: TokenStorage()));
}

class PaceifyApp extends StatelessWidget {
  const PaceifyApp({super.key, required this.api, required this.storage});

  final ApiClient api;
  final TokenStorage storage;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<ApiClient>.value(value: api),
        Provider<TaskService>(create: (_) => TaskService(api)),
        ChangeNotifierProvider<AuthProvider>(
          create: (_) =>
              AuthProvider(api: api, storage: storage)..restoreSession(),
        ),
        ChangeNotifierProxyProvider<AuthProvider, TaskProvider>(
          create: (context) => TaskProvider(context.read<TaskService>()),
          update: (_, auth, tasks) => tasks!..syncUser(auth.user?.id),
        ),
      ],
      child: MaterialApp(
        title: 'Paceify',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        home: const AuthGate(),
      ),
    );
  }
}

/// Chooses between splash, sign-in and the app based on session state. The splash is
/// simply what shows while the saved session is checked; there is no extra delay.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final Widget screen = switch (auth.status) {
      AuthStatus.unknown when auth.restoreError != null => Scaffold(
          body: EmptyState(
            icon: Icons.cloud_off_outlined,
            title: "Can't reach Paceify",
            message: auth.restoreError!,
            action: Column(
              children: [
                FilledButton(
                  onPressed: auth.restoreSession,
                  style:
                      FilledButton.styleFrom(minimumSize: const Size(160, 48)),
                  child: const Text('Try again'),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: auth.logout,
                  child: const Text('Sign in with another account'),
                ),
              ],
            ),
          ),
        ),
      AuthStatus.unknown => const SplashScreen(),
      AuthStatus.authenticated => const HomeShell(),
      AuthStatus.unauthenticated => const AuthScreen(),
    };
    return AnimatedSwitcher(
        duration: const Duration(milliseconds: 220), child: screen);
  }
}
