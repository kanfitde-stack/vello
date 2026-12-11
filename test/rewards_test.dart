import 'package:flutter_test/flutter_test.dart';
import 'package:vello/src/data/economy.dart';
import 'package:vello/src/data/games_catalog.dart';
import 'package:vello/src/data/models.dart';
import 'package:vello/src/data/rewards_repository.dart';
import 'package:vello/src/games/stack_logic.dart';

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
      final earn = (await repo.missions()).firstWhere(
        (m) => m.id == 'earn_100',
      );
      expect(earn.progress, 60);
    });

    test('finishing all missions pays the bonus once', () async {
      for (var i = 0; i < 3; i++) {
        final id = await repo.startGame('tap_rush');
        await repo.finishGame(id, 100);
      }
      await repo.afterAdWatched();
      await repo.afterAdWatched();
      repo.debugCredit(100);
      expect(await repo.claimMission('play_3'), 15);
      expect(await repo.claimMission('ads_2'), 10);
      expect(
        await repo.claimMission('earn_100'),
        20 + Economy.allMissionsBonus,
      );
      expect(await repo.claimMission('earn_100'), 0);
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
  group('Lucky spin', () {
    test('slots and weights match the server table', () {
      expect(Economy.spinCoins, [5, 10, 15, 20, 30, 50, 100, 500]);
      expect(Economy.spinWeights.length, Economy.spinCoins.length);
      expect(Economy.spinWeights.reduce((a, b) => a + b), 100);
    });

    test('pickSpinSlot follows the weights', () {
      expect(Economy.pickSpinSlot(0), 0);
      expect(Economy.pickSpinSlot(29.99), 0);
      expect(Economy.pickSpinSlot(30), 1);
      expect(Economy.pickSpinSlot(98.5), 6);
      expect(Economy.pickSpinSlot(99.5), 7);
    });

    test('one spin per day, coins match the slot', () async {
      var now = DateTime(2026, 12, 9, 12);
      final repo = DemoRewardsRepository(clock: () => now);
      expect(await repo.spinAvailable(), isTrue);
      final r = await repo.spinWheel();
      expect(r.coins, Economy.spinCoins[r.slot]);
      expect(await repo.balance(), r.coins);
      expect(await repo.spinAvailable(), isFalse);
      expect(repo.spinWheel, throwsA(isA<RewardsException>()));
      now = now.add(const Duration(days: 1));
      expect(await repo.spinAvailable(), isTrue);
    });
  });

  test('gameCoinsToday counts only today\'s game coins (UTC)', () {
    final now = DateTime.utc(2026, 12, 10, 12);
    final h = [
      LedgerEntry(amount: 20, source: CoinSource.game, createdAt: now),
      LedgerEntry(
        amount: 15,
        source: CoinSource.game,
        createdAt: DateTime.utc(2026, 12, 10, 0, 1),
      ),
      LedgerEntry(
        amount: 20,
        source: CoinSource.game,
        createdAt: DateTime.utc(2026, 12, 9, 23, 59),
      ),
      LedgerEntry(amount: 50, source: CoinSource.ad, createdAt: now),
    ];
    expect(gameCoinsToday(h, now), 35);
  });

  test('paidOutCents counts only paid cash outs', () async {
    final repo = DemoRewardsRepository()..debugCredit(30000);
    final a = await repo.requestWithdrawal(
      coins: 10000,
      method: PayoutMethod.paypal,
      destination: 'a@b.co',
    );
    await repo.requestWithdrawal(
      coins: 25000 - 10000,
      method: PayoutMethod.paypal,
      destination: 'a@b.co',
    );
    await repo.adminUpdateWithdrawal(a.id, WithdrawalStatus.paid);
    expect(paidOutCents(await repo.withdrawals()), 1000);
    final recent = await repo.recentPayouts();
    expect(recent.first.name, 'p***');
    expect(recent.first.usdCents, 1000);
  });

  test('RecentPayout.fromJson reads the server row', () {
    final r = RecentPayout.fromJson({
      'name': 'Z***',
      'avatar': null,
      'usd_cents': 1000,
      'method': 'gift_card',
      'reward_brand': 'amazon',
      'paid_at': '2026-12-10T10:00:00Z',
    });
    expect(r.method, PayoutMethod.giftCard);
    expect(r.brand, 'amazon');
    expect(r.usdCents, 1000);
  });

  test('streakHoursLeft: only with a streak, unclaimed, near day end', () {
    const st = DailyStatus(streak: 3, claimedToday: false);
    final late = DateTime.utc(2026, 12, 10, 21, 30);
    expect(streakHoursLeft(st, late), 3);
    expect(streakHoursLeft(st, DateTime.utc(2026, 12, 10, 12)), isNull);
    expect(
      streakHoursLeft(const DailyStatus(streak: 3, claimedToday: true), late),
      isNull,
    );
    expect(
      streakHoursLeft(const DailyStatus(streak: 0, claimedToday: false), late),
      isNull,
    );
  });

  test('earnings breakdown skips cash outs and adjustments', () async {
    final repo = DemoRewardsRepository()..debugCredit(10000);
    final id = await repo.startGame('quick_math');
    await repo.finishGame(id, 40);
    final rows = await repo.earningsBreakdown();
    expect(rows.map((r) => r.$1), isNot(contains(CoinSource.adjustment)));
    expect(rows.map((r) => r.$1), contains(CoinSource.game));
    expect(
      parseBreakdown([
        {'source': 'offer', 'coins': 100},
        {'source': 'game', 'coins': 35},
        {'source': 'nope', 'coins': 5},
      ]),
      [(CoinSource.offer, 100), (CoinSource.game, 35)],
    );
  });

  test('all_games achievement needs a score in 9 different games', () async {
    final repo = DemoRewardsRepository();
    for (final g in gamesCatalog.skip(2)) {
      final id = await repo.startGame(g.id);
      await repo.finishGame(id, 5);
    }
    expect(await repo.claimAchievement('all_games'), 0);
    final id = await repo.startGame(gamesCatalog.first.id);
    await repo.finishGame(id, 5);
    expect(await repo.claimAchievement('all_games'), 75);
    expect(gamesCatalog.length, 10);
  });

  test('weekChangePercent and demo weekCompare', () async {
    expect(weekChangePercent(150, 100), 50);
    expect(weekChangePercent(50, 100), -50);
    expect(weekChangePercent(10, 0), isNull);
    final repo = DemoRewardsRepository()..debugCredit(300);
    expect(await repo.weekCompare(), (300, 0));
  });

  group('Cancel cash out (demo)', () {
    test('cancel pending refunds once; 4th open request is refused', () async {
      final repo = DemoRewardsRepository()..debugCredit(40000);
      final start = await repo.balance();
      final ws = <Withdrawal>[];
      for (var i = 0; i < 3; i++) {
        ws.add(
          await repo.requestWithdrawal(
            coins: 10000,
            method: PayoutMethod.paypal,
            destination: 'a@b.co',
          ),
        );
      }
      await expectLater(
        repo.requestWithdrawal(
          coins: 10000,
          method: PayoutMethod.paypal,
          destination: 'a@b.co',
        ),
        throwsA(
          isA<RewardsException>().having(
            (e) => e.code,
            'code',
            'too_many_requests',
          ),
        ),
      );
      expect(await repo.cancelWithdrawal(ws.first.id), 10000);
      expect(await repo.balance(), start - 20000);
      await expectLater(
        repo.cancelWithdrawal(ws.first.id),
        throwsA(isA<RewardsException>()),
      );
      final mine = await repo.withdrawals();
      final c = mine.firstWhere((w) => w.id == ws.first.id);
      expect(c.status, WithdrawalStatus.rejected);
      expect(c.rejectReason, cancelledByPlayer);
    });
  });

  group('Admin (demo)', () {
    test(
      'lists open withdrawals, paying keeps coins, rejecting refunds',
      () async {
        final repo = DemoRewardsRepository();
        expect(await repo.isAdmin(), isTrue);
        repo.debugCredit(25000);
        await repo.requestWithdrawal(
          coins: 10000,
          method: PayoutMethod.paypal,
          destination: 'a@b.co',
        );
        await repo.requestWithdrawal(
          coins: 10000,
          method: PayoutMethod.giftCard,
          destination: 'a@b.co',
          brand: 'amazon',
        );
        var open = await repo.adminWithdrawals();
        expect(open, hasLength(2));
        expect(open.first.usdCents, 1000);

        await repo.adminUpdateWithdrawal(open.first.id, WithdrawalStatus.paid);
        await repo.adminUpdateWithdrawal(
          open.last.id,
          WithdrawalStatus.rejected,
          reason: 'duplicate',
        );
        expect(await repo.balance(), 15000);
        expect(await repo.adminWithdrawals(), isEmpty);
        expect(
          () => repo.adminUpdateWithdrawal(
            open.first.id,
            WithdrawalStatus.rejected,
            reason: 'x',
          ),
          throwsA(isA<RewardsException>()),
        );
        final mine = await repo.withdrawals();
        expect(
          mine.map((w) => w.status),
          containsAll([WithdrawalStatus.paid, WithdrawalStatus.rejected]),
        );

        final stats = await repo.adminStats();
        expect(stats.paidCents, 1000);
        expect(stats.pendingCount, 0);
      },
    );

    test('rejecting needs a reason', () async {
      final repo = DemoRewardsRepository()..debugCredit(10000);
      final w = await repo.requestWithdrawal(
        coins: 10000,
        method: PayoutMethod.paypal,
        destination: 'a@b.co',
      );
      expect(
        () => repo.adminUpdateWithdrawal(w.id, WithdrawalStatus.rejected),
        throwsA(isA<RewardsException>()),
      );
    });

    test('parses the server row', () {
      final w = AdminWithdrawal.fromJson({
        'id': 'w1',
        'user_id': 'u1',
        'handle': 'noura',
        'coins': 10000,
        'usd_cents': 1000,
        'method': 'gift_card',
        'reward_brand': 'amazon',
        'destination': 'n@x.co',
        'status': 'pending',
        'created_at': '2026-12-10T10:00:00Z',
        'is_banned': false,
        'account_days': 3,
        'earned_by_source': {'game': 300, 'offer': 9800},
        'paid_before': 0,
        'same_destination_users': 2,
      });
      expect(w.brand, 'amazon');
      expect(w.earnedBySource['offer'], 9800);
      expect(w.flags, contains('shared_destination'));
      expect(w.flags, contains('new_account'));
    });
  });

  group('Stack', () {
    test('a perfect drop keeps the width and scores 2', () {
      final d = StackLogic.drop(prevLeft: 0.2, width: 0.5, left: 0.21);
      expect(d.perfect, isTrue);
      expect(d.points, 2);
      expect(d.width, 0.5);
      expect(d.left, 0.2);
    });
    test('an offset drop trims the overhang and scores 1', () {
      final d = StackLogic.drop(prevLeft: 0.2, width: 0.5, left: 0.3);
      expect(d.perfect, isFalse);
      expect(d.points, 1);
      expect(d.width, closeTo(0.4, 1e-9));
      expect(d.left, closeTo(0.3, 1e-9));
    });
    test('a full miss scores 0', () {
      final d = StackLogic.drop(prevLeft: 0.0, width: 0.3, left: 0.5);
      expect(d.missed, isTrue);
      expect(d.points, 0);
    });
  });
  group('Achievements and bests', () {
    test('table matches the server', () {
      expect(Economy.achievements.length, 16);
      expect(Economy.achievements.first, ('first_game', 1, 10));
    });

    test('unlock after the goal, claim once, bests per game', () async {
      final now = DateTime(2026, 12, 9, 12);
      final repo = DemoRewardsRepository(clock: () => now);
      expect(await repo.claimAchievement('first_game'), 0);
      final id = await repo.startGame('quick_math');
      await repo.finishGame(id, 40);
      final id2 = await repo.startGame('quick_math');
      await repo.finishGame(id2, 25);
      final list = await repo.achievements();
      final first = list.firstWhere((a) => a.id == 'first_game');
      expect(first.ready, isTrue);
      expect(await repo.claimAchievement('first_game'), 10);
      expect(await repo.claimAchievement('first_game'), 0);
      expect(
        (await repo.achievements())
            .firstWhere((a) => a.id == 'first_game')
            .claimed,
        isTrue,
      );
      expect(await repo.bestScores(), {'quick_math': 40});
    });

    test('ledger notes name the reward', () {
      LedgerEntry e(String? ref) => LedgerEntry(
        amount: 5,
        source: CoinSource.daily,
        createdAt: DateTime(2026),
        note: ref,
      );
      expect(e('spin:2026-12-10').labelKey, 'luckySpin');
      expect(e('spin').labelKey, 'luckySpin');
      expect(e('ach:first_game').labelKey, 'achievements');
      expect(e('mission:play_3:2026-12-10').labelKey, 'missions');
      expect(e('streak:2026-12-10:2').labelKey, 'src_daily');
    });

    test('earnings per day for the last 7 days', () {
      final today = DateTime(2026, 12, 10, 15);
      final entries = [
        LedgerEntry(amount: 10, source: CoinSource.game, createdAt: today),
        LedgerEntry(amount: 5, source: CoinSource.ad, createdAt: today),
        LedgerEntry(
          amount: -10000,
          source: CoinSource.withdrawal,
          createdAt: today,
        ),
        LedgerEntry(
          amount: 20,
          source: CoinSource.daily,
          createdAt: today.subtract(const Duration(days: 2)),
        ),
        LedgerEntry(
          amount: 99,
          source: CoinSource.game,
          createdAt: today.subtract(const Duration(days: 9)),
        ),
      ];
      final days = earningsByDay(entries, today);
      expect(days.length, 7);
      expect(days.last, 15);
      expect(days[4], 20);
      expect(days.reduce((a, b) => a + b), 35);
    });
  });
  group('Batch 2 (demo)', () {
    test('promo code: once per player, unknown codes fail', () async {
      final repo = DemoRewardsRepository();
      expect(await repo.redeemPromo('welcome50'), 50);
      expect(
        () => repo.redeemPromo('WELCOME50'),
        throwsA(isA<RewardsException>()),
      );
      expect(() => repo.redeemPromo('NOPE'), throwsA(isA<RewardsException>()));
      await repo.adminCreatePromo('EID2026', 300, maxUses: 10, days: 3);
      expect(await repo.redeemPromo('eid2026'), 300);
      expect((await repo.adminPromos()).first.uses, 1);
      expect((await repo.history()).first.labelKey, 'promoCode');
    });

    test('paying a cash out and a broadcast notify the player', () async {
      final repo = DemoRewardsRepository()..debugCredit(10000);
      final w = await repo.requestWithdrawal(
        coins: 10000,
        method: PayoutMethod.paypal,
        destination: 'a@b.co',
      );
      await repo.adminUpdateWithdrawal(w.id, WithdrawalStatus.paid);
      await repo.adminBroadcast('Eid bonus', 'Double coins today');
      final feed = await repo.notifications();
      expect(feed.unread, 2);
      expect(feed.items.map((n) => n.kind), ['broadcast', 'cashout_paid']);
      await repo.markNotificationsRead();
      expect((await repo.notifications()).unread, 0);
    });

    test('extra spin needs the free spin and an ad after it', () async {
      final repo = DemoRewardsRepository();
      expect(await repo.extraSpinAvailable(), isFalse);
      await repo.spinWheel();
      expect(await repo.extraSpinAvailable(), isFalse);
      await repo.afterAdWatched();
      expect(await repo.extraSpinAvailable(), isTrue);
      await repo.spinWheelExtra();
      expect(await repo.extraSpinAvailable(), isFalse);
      expect(repo.spinWheelExtra, throwsA(isA<RewardsException>()));
    });

    test('profile name rules and avatar', () async {
      final repo = DemoRewardsRepository();
      await repo.updateProfile(name: 'noura_7', avatar: 'cat');
      final p = await repo.profile();
      expect(p.displayName, 'noura_7');
      expect(p.avatar, 'cat');
      expect(
        () => repo.updateProfile(name: 'a b'),
        throwsA(isA<RewardsException>()),
      );
    });

    test('owner tools: find, adjust (never below zero)', () async {
      final repo = DemoRewardsRepository()..debugCredit(100);
      final found = await repo.adminFindPlayers('play');
      expect(found, hasLength(1));
      await repo.adminAdjustCoins(found.first.userId, 50, 'bonus');
      expect(await repo.balance(), 150);
      expect(
        () => repo.adminAdjustCoins(found.first.userId, -500, 'x'),
        throwsA(isA<RewardsException>()),
      );
      final detail = await repo.adminPlayer(found.first.userId);
      expect(detail.balance, 150);
      expect(detail.ledger, isNotEmpty);
    });

    test('version compare', () {
      expect(isOlderVersion('0.3.0', '0.4.0'), isTrue);
      expect(isOlderVersion('0.10.0', '0.9.9'), isFalse);
      expect(isOlderVersion('1.0.0', '1.0.0'), isFalse);
    });
  });

  test('sharp_eye unlocks at 20 in one Odd One Out round', () async {
    final repo = DemoRewardsRepository();
    var id = await repo.startGame('odd_one');
    await repo.finishGame(id, 19);
    expect(await repo.claimAchievement('sharp_eye'), 0);
    id = await repo.startGame('odd_one');
    await repo.finishGame(id, 20);
    expect(await repo.claimAchievement('sharp_eye'), 40);
    expect(await repo.claimAchievement('sharp_eye'), 0);
  });
}
