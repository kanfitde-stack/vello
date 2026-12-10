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

    test('daily bonus once per day', () async {
      expect(await repo.claimDailyBonus(), Economy.dailyBonus);
      expect(await repo.claimDailyBonus(), 0);
      now = now.add(const Duration(days: 1));
      expect(await repo.claimDailyBonus(), Economy.dailyBonus);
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
