import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'core/theme/app_theme.dart';
import 'screens/auth_screen.dart';
import 'screens/home_shell.dart';
import 'services/api_service.dart';
import 'services/auth_session.dart';
import 'state/smart_home_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
  ]);
  runApp(const SmartHomeApp());
}

class SmartHomeApp extends StatelessWidget {
  const SmartHomeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => SmartHomeController()..init(),
      child: MaterialApp(
        title: 'Smart Home IoT',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.darkTheme,
        builder: (context, child) {
          final media = MediaQuery.of(context);
          final isWideWeb = media.size.width > 520;
          if (!isWideWeb) return child ?? const SizedBox.shrink();

          return ColoredBox(
            color: const Color(0xFF050811),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 430),
                child: child ?? const SizedBox.shrink(),
              ),
            ),
          );
        },
        home: const _AuthGate(),
      ),
    );
  }
}

class _AuthGate extends StatefulWidget {
  const _AuthGate();

  @override
  State<_AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<_AuthGate> {
  final ApiService _apiService = ApiService();
  AuthSession? _session;
  bool _bypassedForDev = false;

  @override
  Widget build(BuildContext context) {
    if (_session != null || _bypassedForDev) {
      return const HomeShell();
    }

    return AuthScreen(
      apiService: _apiService,
      onAuthenticated: (session) {
        setState(() => _session = session);
      },
      onSkipForDev: () {
        _apiService.setBearerToken(null);
        setState(() => _bypassedForDev = true);
      },
    );
  }
}
