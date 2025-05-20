// ignore: unused_import
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:maskedrealm/supabase_client.dart';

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

  // Check premium status from Supabase
  Future<void> _checkPremiumStatus() async {
    final userId = SupabaseService.client.auth.currentUser?.id;
    if (userId != null) {
      try {
        final response = await SupabaseService.client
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

    // Only load ad if user is not premium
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
            // Retry after 30 seconds
            Future.delayed(const Duration(seconds: 30), loadAppOpenAd);
          },
        ),
      );
    }
  }

  // Show the app open ad if available
  void showAppOpenAdIfAvailable() {
    if (_isShowingAd || _isPremiumUser || _appOpenAd == null) {
      return;
    }

    _appOpenAd!.fullScreenContentCallback = FullScreenContentCallback(
      onAdShowedFullScreenContent: (ad) {
        _isShowingAd = true;
      },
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

  // Update premium status
  Future<void> updatePremiumStatus(bool isPremium) async {
    _isPremiumUser = isPremium;
    if (isPremium) {
      if (_appOpenAd != null) {
        _appOpenAd!.dispose();
        _appOpenAd = null;
      }
    } else {
      await loadAppOpenAd();
    }
  }

  // Dispose all ads
  void dispose() {
    _appOpenAd?.dispose();
  }
}
