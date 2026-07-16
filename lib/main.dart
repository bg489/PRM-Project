import 'package:flutter/material.dart';
import 'screens/auth/login_screen.dart';
import 'screens/admin/admin_dashboard_screen.dart';
import 'screens/dashboard/workspace_dashboard_screen.dart';
import 'services/app_data_service.dart';
import 'data/mock_users.dart';
import 'utils/app_notification_service.dart';
import 'utils/app_navigation.dart';
import 'utils/app_theme_controller.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'utils/app_language_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await AppNotificationService.init();

  await appThemeController.loadTheme();

  await appLanguageController.loadLanguage();

  runApp(const ProductivityManagerApp());
}

class ProductivityManagerApp extends StatefulWidget {
  const ProductivityManagerApp({super.key});

  @override
  State<ProductivityManagerApp> createState() => _ProductivityManagerAppState();
}

class _ProductivityManagerAppState extends State<ProductivityManagerApp> {
  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: appThemeController,
      builder: (context, _) {
        return MaterialApp(
          navigatorKey: appNavigatorKey,
          locale: appLanguageController.locale,
          supportedLocales: const [Locale('vi'), Locale('en')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          title: 'Productivity Manager',
          debugShowCheckedModeBanner: false,
          themeMode: appThemeController.themeMode,
          theme: ThemeData(
            useMaterial3: true,
            fontFamily: 'Roboto',
            brightness: Brightness.light,
            scaffoldBackgroundColor: const Color(0xFFF5F7FB),
            colorScheme: ColorScheme.fromSeed(
              seedColor: const Color(0xFF4F46E5),
              brightness: Brightness.light,
            ),
          ),
          darkTheme: ThemeData(
            useMaterial3: true,
            fontFamily: 'Roboto',
            brightness: Brightness.dark,
            scaffoldBackgroundColor: const Color(0xFF0F172A),
            colorScheme: ColorScheme.fromSeed(
              seedColor: const Color(0xFF4F46E5),
              brightness: Brightness.dark,
            ),
          ),
          home: const _SessionGate(),
        );
      },
    );
  }
}

class _SessionGate extends StatefulWidget {
  const _SessionGate();

  @override
  State<_SessionGate> createState() => _SessionGateState();
}

class _SessionGateState extends State<_SessionGate> {
  late final Future<MockUser?> restoredUser = AppDataService.restoreSession();
  bool handledPendingNotification = false;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<MockUser?>(
      future: restoredUser,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(
            backgroundColor: Color(0xFFF5F7FB),
            body: Center(child: CircularProgressIndicator()),
          );
        }

        final user = snapshot.data;
        if (user == null) return const LoginScreen();
        if (!handledPendingNotification) {
          handledPendingNotification = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            AppNotificationService.handlePendingLaunchPayload();
          });
        }
        if (user.role == 'Admin') return AdminDashboardScreen(admin: user);
        return WorkspaceDashboardScreen(user: user);
      },
    );
  }
}
