import 'package:flutter_test/flutter_test.dart';
import 'package:vello/src/data/economy.dart';
import 'package:vello/src/data/models.dart';
import 'package:vello/src/data/rewards_repository.dart';

void main() {
  group('Economy', () {
    test('1,000 coins is 1 dollar', () {
      expect(Economy.coinsToUsd(1000), 1.0);
    });
    test('coins per round are capped', () {
      expect(Economy.coinsForScore(0), 0);
      expect(Economy.coinsForScore(12), 2);
      expect(Economy.coinsForScore(10000), Economy.maxCoinsPerRound);
    });
  });

  group('DemoRewardsRepository', () {
    late DateTime now;
    late DemoRewardsRepository repo;
    setUp(() {
      now = DateTime(2026, 12, 9, 12);
      repo = DemoRewardsRepository(clock: () => now);
    });

    test('game coins need a valid session and stop at the daily cap', () async {
      expect(
        () => repo.finishGame('nope', 50),
        throwsA(isA<RewardsException>()),
      );
      var total = 0;
      for (var i = 0; i < 30; i++) {
        final id = await repo.startGame('tap_rush');
        total += await repo.finishGame(id, 500);
      }
      expect(total, Economy.dailyGameCap);
      expect(await repo.balance(), Economy.dailyGameCap);

      now = now.add(const Duration(days: 1));
      final id = await repo.startGame('tap_rush');
      expect(await repo.finishGame(id, 500), Economy.maxCoinsPerRound);
    });

    test('daily bonus once per day, growing with the streak', () async {
      expect(await repo.claimDailyBonus(), Economy.dailyBonus);
      expect(await repo.claimDailyBonus(), 0);
      expect((await repo.dailyStatus()).claimedToday, isTrue);
      for (var day = 2; day <= 7; day++) {
        now = now.add(const Duration(days: 1));
        expect((await repo.dailyStatus()).today, day);
        expect(await repo.claimDailyBonus(), Economy.dailyCoinsForDay(day));
      }
      // After day 7 the cycle starts again.
      now = now.add(const Duration(days: 1));
      expect(await repo.claimDailyBonus(), Economy.dailyCoinsForDay(1));
      // Missing a day resets the streak.
      now = now.add(const Duration(days: 1));
      await repo.claimDailyBonus();
      now = now.add(const Duration(days: 2));
      expect((await repo.dailyStatus()).streak, 0);
      expect(await repo.claimDailyBonus(), Economy.dailyCoinsForDay(1));
    });

    test('daily missions: progress, claim once', () async {
      for (var i = 0; i < 3; i++) {
        final id = await repo.startGame('tap_rush');
        await repo.finishGame(id, 100); // 20 coins each
      }
      var play = (await repo.missions()).firstWhere((m) => m.id == 'play_3');
      expect(play.ready, isTrue);
      expect(await repo.claimMission('ads_2'), 0); // not done
      expect(await repo.claimMission('play_3'), 15);
      expect(await repo.claimMission('play_3'), 0);
      play = (await repo.missions()).firstWhere((m) => m.id == 'play_3');
      expect(play.claimed, isTrue);
      // Mission coins do not count toward "earn 100".
      final earn = (await repo.missions()).firstWhere((m) => m.id == 'earn_100');
      expect(earn.progress, 60);
    });

    test('withdrawal rules', () async {
      repo.debugCredit(12000);

      expect(
        () => repo.requestWithdrawal(
          coins: 9999,
          method: PayoutMethod.paypal,
          destination: 'a@b.co',
        ),
        throwsA(
          isA<RewardsException>().having(
            (e) => e.code,
            'code',
            'below_minimum',
          ),
        ),
      );
      expect(
        () => repo.requestWithdrawal(
          coins: 50000,
          method: PayoutMethod.paypal,
          destination: 'a@b.co',
        ),
        throwsA(
          isA<RewardsException>().having(
            (e) => e.code,
            'code',
            'insufficient_balance',
          ),
        ),
      );

      final w = await repo.requestWithdrawal(
        coins: 10000,
        method: PayoutMethod.giftCard,
        destination: 'a@b.co',
      );
      expect(w.status, WithdrawalStatus.pending);
      expect(await repo.balance(), 2000);
      expect((await repo.history()).first.source, CoinSource.withdrawal);
    });
  });

  test('demo ads stop at the daily limit', () async {
    final repo = DemoRewardsRepository();
    for (var i = 0; i < Economy.adsPerDay; i++) {
      await repo.afterAdWatched();
    }
    expect(await repo.balance(), Economy.adsPerDay * Economy.coinsPerAd);
    expect(await repo.adsLeftToday(), 0);
    expect(repo.afterAdWatched, throwsA(isA<RewardsException>()));
  });

  test('player levels follow lifetime coins', () {
    expect(tierFor(0).key, 'tier_bronze');
    expect(tierFor(4999).key, 'tier_bronze');
    expect(tierFor(5000).key, 'tier_silver');
    expect(nextTier(5000)!.key, 'tier_gold');
    expect(tierFor(200000).key, 'tier_diamond');
    expect(nextTier(200000), isNull);
  });
}
