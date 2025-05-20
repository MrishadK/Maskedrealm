import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'services/theme_provider.dart';
import 'dashboard.dart';
import 'auth_page.dart';
import 'register_page.dart';

class AdManager {
  // Ad unit IDs
  static const String appOpenAdUnitId =
      'ca-app-pub-8355736208842576/5376859843';
  static const String bannerAdUnitId = 'ca-app-pub-8355736208842576/1964374232';

  // App Open Ad
  AppOpenAd? _appOpenAd;
  bool _isShowingAd = false;
  bool _isPremiumUser = false;

  // Banner Ad
  BannerAd? _bannerAd;
  bool _isBannerAdLoaded = false;

  // Check premium status from Supabase
  Future<void> _checkPremiumStatus() async {
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (userId != null) {
      try {
        final response = await Supabase.instance.client
            .from('profiles')
            .select('is_premium')
            .eq('id', userId)
            .single();
        _isPremiumUser = response['is_premium'] ?? false;
      } catch (e) {
        _isPremiumUser = false;
      }
    }
  }

  // Load the app open ad
  Future<void> loadAppOpenAd() async {
    await _checkPremiumStatus();

    if (!_isPremiumUser) {
      await AppOpenAd.load(
        adUnitId: appOpenAdUnitId,
        request: const AdRequest(),
        adLoadCallback: AppOpenAdLoadCallback(
          onAdLoaded: (ad) {
            _appOpenAd = ad;
          },
          onAdFailedToLoad: (error) {
            print('Failed to load app open ad: ${error.message}');
            _appOpenAd = null;
            Future.delayed(const Duration(seconds: 30), loadAppOpenAd);
          },
        ),
      );
    }
  }

  // Show the app open ad if available
  void showAppOpenAdIfAvailable() {
    if (_isShowingAd || _isPremiumUser || _appOpenAd == null) return;

    _appOpenAd!.fullScreenContentCallback = FullScreenContentCallback(
      onAdShowedFullScreenContent: (ad) => _isShowingAd = true,
      onAdFailedToShowFullScreenContent: (ad, error) {
        print('Failed to show app open ad: ${error.message}');
        _isShowingAd = false;
        ad.dispose();
        _appOpenAd = null;
        loadAppOpenAd();
      },
      onAdDismissedFullScreenContent: (ad) {
        _isShowingAd = false;
        ad.dispose();
        _appOpenAd = null;
        loadAppOpenAd();
      },
    );

    _appOpenAd!.show();
  }

  // Load banner ad
  Future<void> loadBannerAd(AdSize size) async {
    await _checkPremiumStatus();

    if (_isPremiumUser) {
      _bannerAd?.dispose();
      _bannerAd = null;
      return;
    }

    _bannerAd = BannerAd(
      adUnitId: bannerAdUnitId,
      request: const AdRequest(),
      size: size,
      listener: BannerAdListener(
        onAdLoaded: (ad) {
          print('Banner ad loaded.');
          _isBannerAdLoaded = true;
        },
        onAdFailedToLoad: (ad, error) {
          print('Banner ad failed to load: $error');
          _isBannerAdLoaded = false;
          ad.dispose();
          _bannerAd = null;
          Future.delayed(const Duration(seconds: 30), () => loadBannerAd(size));
        },
      ),
    );

    await _bannerAd!.load();
  }

  // Get banner ad widget
  Widget getBannerAdWidget() {
    if (_isPremiumUser || _bannerAd == null || !_isBannerAdLoaded) {
      return Container();
    }
    return SizedBox(
      width: _bannerAd!.size.width.toDouble(),
      height: _bannerAd!.size.height.toDouble(),
      child: AdWidget(ad: _bannerAd!),
    );
  }

  // Update premium status
  Future<void> updatePremiumStatus(bool isPremium) async {
    _isPremiumUser = isPremium;
    if (isPremium) {
      _appOpenAd?.dispose();
      _appOpenAd = null;
      _bannerAd?.dispose();
      _bannerAd = null;
    } else {
      await loadAppOpenAd();
    }
  }

  void dispose() {
    _appOpenAd?.dispose();
    _bannerAd?.dispose();
  }
}

final AdManager adManager = AdManager();

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Mobile Ads
  await MobileAds.instance.initialize();

  // Initialize Supabase
  await Supabase.initialize(
    url: 'https://bhnvknbfimtalosfczcf.supabase.co',
    anonKey:
        'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImJobnZrbmJmaW10YWxvc2ZjemNmIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NDU2NDY5MTEsImV4cCI6MjA2MTIyMjkxMX0.VnqpdKHjYBzXR1qMJ_H7ACOtxVhCdZBQATYTcp9u-OA',
    authOptions: const FlutterAuthClientOptions(
      authFlowType: AuthFlowType.pkce,
    ),
  );

  final prefs = await SharedPreferences.getInstance();
  final rememberMe = prefs.getBool('remember_me') ?? false;
  final hasSession = Supabase.instance.client.auth.currentSession != null;

  // Load ads
  adManager.loadAppOpenAd();
  adManager.loadBannerAd(AdSize.banner);

  runApp(MyApp(
    rememberMe: rememberMe,
    hasSession: hasSession,
  ));
}

class MyApp extends StatefulWidget {
  final bool rememberMe;
  final bool hasSession;

  const MyApp({
    super.key,
    required this.rememberMe,
    required this.hasSession,
  });

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    adManager.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      adManager.showAppOpenAdIfAvailable();
    }
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => ThemeProvider(),
      child: Consumer<ThemeProvider>(
        builder: (context, themeProvider, _) {
          return MaterialApp(
            title: 'Masked Realm',
            debugShowCheckedModeBanner: false,
            themeMode: themeProvider.themeMode,
            theme: ThemeData.light(),
            darkTheme: ThemeData.dark(),
            initialRoute: (widget.rememberMe && widget.hasSession)
                ? '/dashboard'
                : '/login',
            routes: {
              '/login': (context) => const AuthPage(),
              '/dashboard': (context) => const Dashboard(),
              '/register': (context) => const RegisterPage(),
            },
          );
        },
      ),
    );
  }
}
