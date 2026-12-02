import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app_open_ad_manager.dart';
import 'login_page.dart';
import 'main_nav.dart';
import 'providers/home_provider.dart';
import 'providers/vault_provider.dart';
import 'services/theme_provider.dart';
import 'theme/app_theme.dart';

const String supabaseUrl = 'https://bhnvknbfimtalosfczcf.supabase.co';
const String supabaseAnonKey =
    'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImJobnZrbmJmaW10YWxvc2ZjemNmIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NDU2NDY5MTEsImV4cCI6MjA2MTIyMjkxMX0.VnqpdKHjYBzXR1qMJ_H7ACOtxVhCdZBQATYTcp9u-OA';

final supabase = Supabase.instance.client;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await dotenv.load(fileName: '.env');

  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

  await AdManager.instance.initialize();

  await Supabase.initialize(
    url: supabaseUrl,
    anonKey: supabaseAnonKey,
    authOptions: const FlutterAuthClientOptions(
      authFlowType: AuthFlowType.pkce,
    ),
  );

  final themeProvider = ThemeProvider();
  await themeProvider.loadTheme();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: themeProvider),
        ChangeNotifierProvider(create: (_) => VaultProvider()),
        ChangeNotifierProvider(create: (_) => HomeProvider()),
      ],
      child: const OtakuRealmApp(),
    ),
  );
}

class OtakuRealmApp extends StatefulWidget {
  const OtakuRealmApp({super.key});

  @override
  State<OtakuRealmApp> createState() => _OtakuRealmAppState();
}

class _OtakuRealmAppState extends State<OtakuRealmApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    AdManager.instance.syncPremiumStatus();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      AdManager.instance.showAppOpenAdIfAvailable();
    }
  }

  @override
  Widget build(BuildContext context) {
    final themeProvider = context.watch<ThemeProvider>();
    final isDark = themeProvider.isDarkMode;

    final overlayStyle = SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
      statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarIconBrightness:
          isDark ? Brightness.light : Brightness.dark,
      systemNavigationBarContrastEnforced: false,
    );
    SystemChrome.setSystemUIOverlayStyle(overlayStyle);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayStyle,
      child: MaterialApp(
        title: 'OtakuRealm',
        debugShowCheckedModeBanner: false,
        themeMode: themeProvider.themeMode,
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        home: const SplashScreen(),
      ),
    );
  }
}

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _boot();
  }

  Future<void> _boot() async {
    AdManager.instance.loadAppOpenAd();
    await Future.delayed(const Duration(milliseconds: 1050));
    if (!mounted) return;
    AdManager.instance.showAppOpenAdIfAvailable();
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 450),
        pageBuilder: (_, __, ___) => const AuthGate(),
        transitionsBuilder: (_, animation, __, child) => FadeTransition(
          opacity: animation,
          child: child,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.otaku;

    return Scaffold(
      backgroundColor: p.bg,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 78,
              height: 78,
              decoration: BoxDecoration(
                color: p.accent,
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: p.accent.withValues(alpha: 0.28),
                    blurRadius: 24,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: const Icon(
                Icons.auto_awesome_rounded,
                color: Colors.white,
                size: 36,
              ),
            )
                .animate()
                .scale(
                  begin: const Offset(0.7, 0.7),
                  duration: 450.ms,
                  curve: Curves.easeOutBack,
                )
                .fadeIn(duration: 350.ms),
            const SizedBox(height: 24),
            Text(
              'OTAKUREALM',
              style: AppTheme.editorialFont(
                fontSize: 28,
                fontWeight: FontWeight.w900,
                color: p.textPrimary,
                letterSpacing: 7,
              ),
            )
                .animate()
                .fadeIn(delay: 150.ms, duration: 400.ms)
                .slideY(begin: 0.2, end: 0),
            const SizedBox(height: 8),
            Text(
              'CURATE · TRACK · PLAY',
              style: AppTheme.bodyFont(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: p.textMuted,
                letterSpacing: 3.5,
              ),
            ).animate().fadeIn(delay: 280.ms, duration: 400.ms),
          ],
        ),
      ),
    );
  }
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.otaku;
    final currentSession = supabase.auth.currentSession;

    return StreamBuilder<AuthState>(
      stream: supabase.auth.onAuthStateChange,
      initialData: currentSession != null
          ? AuthState(AuthChangeEvent.initialSession, currentSession)
          : null,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting &&
            snapshot.data == null) {
          return Scaffold(
            backgroundColor: p.bg,
            body: Center(
              child: CircularProgressIndicator(
                color: p.accent,
                strokeWidth: 2.5,
              ),
            ),
          );
        }

        final session = snapshot.data?.session;
        if (session != null) {
          return const MainNav();
        }
        return const LoginPage();
      },
    );
  }
}
