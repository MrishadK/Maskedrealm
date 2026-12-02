import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:otakurealm/supabase_client.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AdManager {
  static final AdManager instance = AdManager._internal();
  factory AdManager() => instance;
  AdManager._internal();

  static const String _prodAppOpenAdId =
      'ca-app-pub-8355736208842576/5376859843';
  static const String _testAppOpenId =
      'ca-app-pub-3940256099942544/9257395921';

  static bool get isMobileAdsSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  String get appOpenAdUnitId => kReleaseMode ? _prodAppOpenAdId : _testAppOpenId;

  AppOpenAd? _appOpenAd;
  bool _isShowingAd = false;
  bool _isPremiumUser = false;
  DateTime? _appOpenLoadTime;

  bool get isPremiumUser => _isPremiumUser;

  Future<void> initialize() async {
    await _loadPremiumStatusLocal();
    if (!isMobileAdsSupported) return;
    try {
      await MobileAds.instance.initialize();
      loadAppOpenAd();
    } catch (e) {
      debugPrint('AdManager: MobileAds init skipped: $e');
    }
  }

  Future<void> _loadPremiumStatusLocal() async {
    final prefs = await SharedPreferences.getInstance();
    _isPremiumUser = prefs.getBool('is_premium') ?? false;
  }

  Future<void> syncPremiumStatus() async {
    final userId = SupabaseService.client.auth.currentUser?.id;
    if (userId == null) return;

    try {
      final response = await SupabaseService.client
          .from('profiles')
          .select('is_premium')
          .eq('id', userId)
          .maybeSingle();

      final bool status = response?['is_premium'] ?? false;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('is_premium', status);

      _isPremiumUser = status;
      if (_isPremiumUser) {
        _appOpenAd?.dispose();
        _appOpenAd = null;
      }
    } catch (e) {
      debugPrint('AdManager: Error syncing premium status: $e');
    }
  }

  void loadAppOpenAd() {
    if (!isMobileAdsSupported || _isPremiumUser || isAdAvailable) return;

    AppOpenAd.load(
      adUnitId: appOpenAdUnitId,
      request: const AdRequest(),
      adLoadCallback: AppOpenAdLoadCallback(
        onAdLoaded: (ad) {
          _appOpenAd = ad;
          _appOpenLoadTime = DateTime.now();
        },
        onAdFailedToLoad: (error) {
          debugPrint('AdManager: App Open Ad failed to load: $error');
        },
      ),
    );
  }

  bool get isAdAvailable => _appOpenAd != null && _isAdNotExpired;

  bool get _isAdNotExpired {
    if (_appOpenLoadTime == null) return false;
    return DateTime.now().difference(_appOpenLoadTime!) <
        const Duration(hours: 4);
  }

  void showAppOpenAdIfAvailable() {
    if (!isMobileAdsSupported ||
        !isAdAvailable ||
        _isShowingAd ||
        _isPremiumUser) {
      if (isMobileAdsSupported && !isAdAvailable) loadAppOpenAd();
      return;
    }

    _appOpenAd!.fullScreenContentCallback = FullScreenContentCallback(
      onAdShowedFullScreenContent: (ad) => _isShowingAd = true,
      onAdDismissedFullScreenContent: (ad) {
        _isShowingAd = false;
        ad.dispose();
        _appOpenAd = null;
        loadAppOpenAd();
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        _isShowingAd = false;
        ad.dispose();
        _appOpenAd = null;
        loadAppOpenAd();
      },
    );

    _appOpenAd!.show();
  }
}
