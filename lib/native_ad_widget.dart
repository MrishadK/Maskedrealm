import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'app_open_ad_manager.dart';
import 'theme/app_theme.dart';

class NativeAdWidget extends StatefulWidget {
  final TemplateType templateType;

  const NativeAdWidget({
    super.key,
    this.templateType = TemplateType.medium,
  });

  @override
  State<NativeAdWidget> createState() => _NativeAdWidgetState();
}

class _NativeAdWidgetState extends State<NativeAdWidget>
    with AutomaticKeepAliveClientMixin {
  NativeAd? _nativeAd;
  bool _isAdLoaded = false;
  bool _isAdFailed = false;
  bool _isPremiumUser = false;
  Brightness? _loadedBrightness;

  static const String _prodAdUnitId =
      'ca-app-pub-8355736208842576/5733824356';
  static const String _testAdUnitId =
      'ca-app-pub-3940256099942544/2247696110';

  String get _adUnitId => kReleaseMode ? _prodAdUnitId : _testAdUnitId;

  @override
  bool get wantKeepAlive => true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final brightness = Theme.of(context).brightness;
    if (_loadedBrightness != brightness) {
      _loadedBrightness = brightness;
      _checkPremiumAndLoadAd(context.otaku);
    }
  }

  Future<void> _checkPremiumAndLoadAd(OtakuPalette palette) async {
    if (!AdManager.isMobileAdsSupported) {
      if (mounted) setState(() => _isAdFailed = true);
      return;
    }

    final prefs = await SharedPreferences.getInstance();
    final isPrem = prefs.getBool('is_premium') ?? false;

    if (!mounted) return;
    setState(() => _isPremiumUser = isPrem);

    if (!_isPremiumUser && _nativeAd == null) {
      _loadAd(palette);
    }
  }

  void _loadAd(OtakuPalette p) {
    try {
      _nativeAd?.dispose();
      _nativeAd = NativeAd(
        adUnitId: _adUnitId,
        listener: NativeAdListener(
          onAdLoaded: (ad) {
            if (mounted) {
              setState(() {
                _isAdLoaded = true;
                _isAdFailed = false;
              });
            }
          },
          onAdFailedToLoad: (ad, error) {
            debugPrint('NativeAd failed to load: $error');
            if (mounted) {
              setState(() {
                _isAdFailed = true;
                _isAdLoaded = false;
              });
            }
            ad.dispose();
          },
        ),
        request: const AdRequest(),
        nativeTemplateStyle: NativeTemplateStyle(
          templateType: widget.templateType,
          mainBackgroundColor: p.card,
          cornerRadius: 18.0,
          callToActionTextStyle: NativeTemplateTextStyle(
            textColor: Colors.white,
            backgroundColor: p.accent,
            style: NativeTemplateFontStyle.bold,
            size: 14.0,
          ),
          primaryTextStyle: NativeTemplateTextStyle(
            textColor: p.textPrimary,
            backgroundColor: p.card,
            style: NativeTemplateFontStyle.bold,
            size: 15.0,
          ),
          secondaryTextStyle: NativeTemplateTextStyle(
            textColor: p.textSecondary,
            backgroundColor: p.card,
            style: NativeTemplateFontStyle.normal,
            size: 13.0,
          ),
          tertiaryTextStyle: NativeTemplateTextStyle(
            textColor: p.textMuted,
            backgroundColor: p.card,
            style: NativeTemplateFontStyle.normal,
            size: 12.0,
          ),
        ),
      )..load();
    } catch (_) {
      _nativeAd = null;
      _isAdFailed = true;
    }
  }

  @override
  void dispose() {
    _nativeAd?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);

    // Collapse gracefully if premium, unsupported platform, or ad failed
    if (_isPremiumUser || _isAdFailed || !AdManager.isMobileAdsSupported) {
      return const SizedBox.shrink();
    }

    if (!_isAdLoaded || _nativeAd == null) {
      return const SizedBox.shrink();
    }

    final p = context.otaku;
    final double expectedHeight =
        widget.templateType == TemplateType.medium ? 320 : 112;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      height: expectedHeight,
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: p.border),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: AdWidget(ad: _nativeAd!),
      ),
    );
  }
}
