import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

/// Rewarded video ads. On real devices this uses Google AdMob; the reward is
/// credited by the server when AdMob calls our `admob-ssv` edge function
/// (server-side verification), never by the app itself.
abstract class AdService {
  /// Shows one rewarded ad. Returns true if the user watched it to the end.
  Future<bool> showRewarded({required String userId});
}

/// Demo / web / tests: pretends the ad was watched.
class FakeAdService implements AdService {
  @override
  Future<bool> showRewarded({required String userId}) async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
    return true;
  }
}

class AdMobService implements AdService {
  /// Google's public TEST ad units. Replace with Vello's own unit ids from the
  /// AdMob console before release (and the app ids in AndroidManifest.xml /
  /// Info.plist).
  static String get rewardedUnitId =>
      defaultTargetPlatform == TargetPlatform.iOS
      ? 'ca-app-pub-3940256099942544/1712485313'
      : 'ca-app-pub-3940256099942544/5224354917';

  static Future<void> init() => MobileAds.instance.initialize();

  @override
  Future<bool> showRewarded({required String userId}) async {
    final loaded = Completer<RewardedAd?>();
    await RewardedAd.load(
      adUnitId: rewardedUnitId,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: loaded.complete,
        onAdFailedToLoad: (_) => loaded.complete(null),
      ),
    );
    final ad = await loaded.future;
    if (ad == null) return false;

    // The user id travels to our SSV callback so the server knows whom to credit.
    await ad.setServerSideOptions(
      ServerSideVerificationOptions(userId: userId),
    );
    final done = Completer<bool>();
    var earned = false;
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        if (!done.isCompleted) done.complete(earned);
      },
      onAdFailedToShowFullScreenContent: (ad, _) {
        ad.dispose();
        if (!done.isCompleted) done.complete(false);
      },
    );
    await ad.show(onUserEarnedReward: (_, _) => earned = true);
    return done.future;
  }
}
