import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

/// Test ads are the default. Use --dart-define=LIVE_ADS=true only for a
/// release build after verifying the app/ad units are eligible in AdMob.
class AdMobService {
  AdMobService._();
  static const bool live = bool.fromEnvironment('LIVE_ADS', defaultValue: false);
  static const String appId = 'ca-app-pub-7020708438639987~8843698575';
  static const String _bannerLive = 'ca-app-pub-7020708438639987/2847623099';
  static const String _interstitialLive = 'ca-app-pub-7020708438639987/4928428311';
  static const String _rewardedLive = 'ca-app-pub-7020708438639987/9965208558';
  static const String _bannerTest = 'ca-app-pub-3940256099942544/6300978111';
  static const String _interstitialTest = 'ca-app-pub-3940256099942544/1033173712';
  static const String _rewardedTest = 'ca-app-pub-3940256099942544/5224354917';
  static String get bannerId => live ? _bannerLive : _bannerTest;
  static String get interstitialId => live ? _interstitialLive : _interstitialTest;
  static String get rewardedId => live ? _rewardedLive : _rewardedTest;
  static bool _ready = false;
  static bool _loading = false;
  static InterstitialAd? _interstitial;
  static int _operationCount = 0;
  static DateTime? _lastShown;
  static bool _skipNextInterstitial = false;
  static void grantAdFreeOperation() => _skipNextInterstitial = true;

  static Future<void> initialize() async {
    if (_ready) return;
    await MobileAds.instance.initialize();
    _ready = true;
    loadInterstitial();
  }

  static void loadInterstitial() {
    if (!_ready || _loading || _interstitial != null) return;
    _loading = true;
    InterstitialAd.load(
      adUnitId: interstitialId,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) { _interstitial = ad; _loading = false; },
        onAdFailedToLoad: (error) { _loading = false; debugPrint('Interstitial: $error'); },
      ),
    );
  }

  static void onPdfOperationCompleted() {
    if (_skipNextInterstitial) { _skipNextInterstitial = false; return; }
    _operationCount++;
    if (_operationCount % 3 != 0) return;
    final now = DateTime.now();
    if (_lastShown != null && now.difference(_lastShown!) < const Duration(minutes: 2)) return;
    final ad = _interstitial;
    if (ad == null) { loadInterstitial(); return; }
    _interstitial = null;
    ad.fullScreenContentCallback = FullScreenContentCallback<InterstitialAd>(
      onAdShowedFullScreenContent: (_) => _lastShown = DateTime.now(),
      onAdDismissedFullScreenContent: (a) { a.dispose(); loadInterstitial(); },
      onAdFailedToShowFullScreenContent: (a, e) { debugPrint('Interstitial show: $e'); a.dispose(); loadInterstitial(); },
    );
    ad.show();
  }

  static Future<void> showRewarded({required VoidCallback onReward, required VoidCallback onUnavailable}) async {
    await RewardedAd.load(
      adUnitId: rewardedId,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) {
          ad.fullScreenContentCallback = FullScreenContentCallback<RewardedAd>(
            onAdDismissedFullScreenContent: (a) => a.dispose(),
            onAdFailedToShowFullScreenContent: (a, e) { a.dispose(); onUnavailable(); },
          );
          ad.show(onUserEarnedReward: (_, __) => onReward());
        },
        onAdFailedToLoad: (e) { debugPrint('Rewarded: $e'); onUnavailable(); },
      ),
    );
  }
}
