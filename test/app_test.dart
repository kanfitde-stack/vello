import 'package:flutter/services.dart';

import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vello/src/app.dart';
import 'package:vello/src/data/auth_gateway.dart';
import 'package:vello/src/data/rewards_repository.dart';
import 'package:vello/src/games/coin_catch_screen.dart';
import 'package:vello/src/games/color_match_screen.dart';
import 'package:vello/src/games/memory_screen.dart';
import 'package:vello/src/games/stack_screen.dart';
import 'package:vello/src/games/quick_math_screen.dart';
import 'package:vello/src/games/reaction_screen.dart';
import 'package:vello/src/games/pattern_screen.dart';
import 'package:vello/src/games/number_rush_screen.dart';
import 'package:vello/src/games/odd_one_screen.dart';
import 'package:vello/src/screens/notifications_screen.dart';
import 'package:vello/src/screens/wallet_screen.dart';
import 'package:vello/src/data/economy.dart';
import 'package:vello/src/data/games_catalog.dart';
import 'package:vello/src/data/models.dart';
import 'package:vello/src/screens/home_screen.dart' show greetingKey;
import 'package:vello/src/screens/admin_screen.dart' show AdminPlayerScreen;
import 'package:vello/src/screens/offers_screen.dart' show GameOffersList;
import 'package:vello/src/screens/spin_screen.dart';
import 'package:vello/src/screens/onboarding_screen.dart';
import 'package:vello/src/state/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vello/src/version.dart';
import 'package:vello/src/theme.dart';

Future<AppState> pumpApp(
  WidgetTester tester, {
  bool onboarded = true,
  AuthGateway? auth,
  bool celebrateLevels = false,
  bool prompts = false,
  RewardsRepository? repo,
}) async {
  // Phone-sized screen (390 x 1000 logical pixels).
  tester.view.physicalSize = const Size(1170, 3000);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final state =
      AppState(
          repo ?? (DemoRewardsRepository()..gameOfDayOn = false),
          seenOnboarding: onboarded,
          auth: auth,
        )
        ..celebrateLevels = celebrateLevels
        ..prompts = prompts;
  await state.refresh();
  state.locale = const Locale('en');
  await tester.pumpWidget(VelloApp(state: state));
  await tester.pumpAndSettle();
  return state;
}

void main() {
  testWidgets('first launch shows onboarding, then home', (tester) async {
    final state = await pumpApp(tester, onboarded: false);
    expect(find.text('Play and collect coins'), findsOneWidget);
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.byKey(const Key('onb_next')));
      await tester.pumpAndSettle();
    }
    expect(state.seenOnboarding, isTrue);
    expect(find.text('Your balance'), findsOneWidget);
  });

  testWidgets('home shows balance and daily bonus adds coins', (tester) async {
    final state = await pumpApp(tester);
    expect(find.text('Your balance'), findsOneWidget);
    await tester.tap(find.text('Claim'));
    await tester.pumpAndSettle();
    expect(state.balance, 10);
  });

  testWidgets('earn tab credits a demo survey and wallet lists it', (
    tester,
  ) async {
    final state = await pumpApp(tester);
    await tester.tap(find.byKey(const Key('nav_earn')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Surveys'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('+150'));
    await tester.pumpAndSettle();
    expect(state.balance, 150);

    await tester.tap(find.text('Wallet'));
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: find.byType(ListTile), matching: find.text('Survey')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('bd_survey')), findsOneWidget);
  });

  testWidgets('rewards store validates email and balance, then submits', (
    tester,
  ) async {
    final state = await pumpApp(tester);
    (state.repo as DemoRewardsRepository).debugCredit(12000);
    await state.refresh();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Withdraw'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('submit')));
    await tester.pumpAndSettle();
    expect(find.text('Enter a valid email'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('email')), 'me@example.com');
    await tester.tap(find.byKey(const Key('amount_25')));
    await tester.pumpAndSettle();
    expect(find.text('You need 13,000 more coins'), findsOneWidget);

    await tester.tap(find.byKey(const Key('reward_amazon')));
    await tester.tap(find.byKey(const Key('amount_10')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('submit')));
    await tester.pumpAndSettle();
    expect(find.textContaining('me@example.com'), findsWidgets);
    await tester.tap(find.byKey(const Key('confirm_cashout_yes')));
    await tester.pumpAndSettle();
    expect(state.balance, 2000);
    expect(state.withdrawals.single.destination, 'me@example.com');
    expect(state.withdrawals.single.brand, 'amazon');
  });

  testWidgets('tap rush round awards coins from score', (tester) async {
    final state = await pumpApp(tester);
    await tester.tap(find.text('Games'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tap Rush'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    for (var i = 0; i < 10; i++) {
      await tester.tap(find.byKey(const Key('target')));
      await tester.pump();
    }
    expect(find.text('Score: 10'), findsOneWidget);
    await tester.pump(const Duration(seconds: 31));
    await tester.pumpAndSettle();
    expect(find.text('Round over'), findsOneWidget);
    expect(state.balance, 2);
  });

  testWidgets('memory game counts moves', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Games'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Memory Cards'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('card_0')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('card_1')));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('Moves: 1'), findsOneWidget);
  });

  test('memory score rewards fewer moves', () {
    expect(MemoryScreen.scoreFor(pairs: 8, moves: 8), 72);
    expect(MemoryScreen.scoreFor(pairs: 8, moves: 60), 40);
    expect(MemoryScreen.scoreFor(pairs: 3, moves: 5), 15);
  });

  testWidgets('profile shows invite code and applies a friend code', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(find.text('VELLO7K2'), findsOneWidget);
    await tester.ensureVisible(find.text('Apply'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('ref_input')), 'VELLO7K2');
    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();
    expect(find.text('Invalid code'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('ref_input')), 'friend01');
    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();
    expect(find.text('Code applied'), findsOneWidget);
  });

  testWidgets('login with email code, then home', (tester) async {
    final auth = FakeAuthGateway();
    await pumpApp(tester, auth: auth);
    // Social sign-in stays hidden until its OAuth apps are configured.
    expect(find.text('Continue with Apple'), findsNothing);
    await tester.enterText(
      find.byKey(const Key('login_email')),
      'me@example.com',
    );
    await tester.tap(find.byKey(const Key('login_submit')));
    await tester.pumpAndSettle();
    expect(auth.sentTo, 'me@example.com');
    await tester.enterText(find.byKey(const Key('login_code')), '000000');
    await tester.tap(find.byKey(const Key('login_submit')));
    await tester.pumpAndSettle();
    expect(find.text('Wrong or expired code'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('login_code')), '123456');
    await tester.tap(find.byKey(const Key('login_submit')));
    await tester.pumpAndSettle();
    expect(find.text('Your balance'), findsOneWidget);
  });

  testWidgets('color match scores the ink color, not the word', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Games'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Color Match'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    final st = tester.state<ColorMatchScreenState>(
      find.byType(ColorMatchScreen),
    );
    for (var i = 0; i < 5; i++) {
      await tester.tap(find.byKey(Key('cm_btn_${st.ink}')));
      await tester.pump();
    }
    expect(st.score, 6); // 5 right + streak bonus
    await tester.tap(find.byKey(Key('cm_btn_${(st.ink + 1) % 4}')));
    await tester.pump();
    expect(st.score, 6);
    await tester.pump(const Duration(seconds: 31));
    await tester.pumpAndSettle();
    expect(find.text('Round over'), findsOneWidget);
  });

  testWidgets('watching an ad adds coins until the daily limit', (
    tester,
  ) async {
    final state = await pumpApp(tester);
    await tester.tap(find.byKey(const Key('nav_earn')));
    await tester.pumpAndSettle();
    expect(find.textContaining('10 left today'), findsOneWidget);
    await tester.tap(find.byKey(const Key('watch_ad')));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(state.balance, 5);
    expect(find.textContaining('9 left today'), findsOneWidget);
  });

  testWidgets('game offer pays each step once, then is done', (tester) async {
    final state = await pumpApp(tester);
    await tester.tap(find.byKey(const Key('nav_earn')));
    await tester.pumpAndSettle();
    expect(find.text('Call of Duty: Mobile'), findsOneWidget);
    await tester.tap(find.byKey(const Key('offer_cod_mobile')));
    await tester.pumpAndSettle();
    expect(find.text('Reach level 30'), findsOneWidget);
    expect(find.text('Install & play'), findsOneWidget);

    await tester.tap(find.byKey(const Key('offer_go')));
    await tester.pumpAndSettle();
    expect(state.balance, 50);
    expect(find.text('Keep playing'), findsOneWidget);

    for (var i = 0; i < 3; i++) {
      await tester.tap(find.byKey(const Key('offer_go')));
      await tester.pumpAndSettle();
    }
    expect(state.balance, 3750);
    expect(find.text('All steps done'), findsOneWidget);
    await tester.tap(find.byKey(const Key('offer_go')));
    await tester.pumpAndSettle();
    expect(state.balance, 3750);
  });

  testWidgets('settings: toggles, language, legal pages, delete account', (
    tester,
  ) async {
    final state = await pumpApp(tester);
    (state.repo as DemoRewardsRepository).debugCredit(500);
    await state.refresh();
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('open_settings')));
    await tester.pumpAndSettle();

    expect(state.pref('sounds'), isTrue);
    await tester.tap(find.byKey(const Key('pref_sounds')));
    await tester.pumpAndSettle();
    expect(state.pref('sounds'), isFalse);

    await tester.scrollUntilVisible(find.text('Terms of use'), 200);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Terms of use'));
    await tester.pumpAndSettle();
    expect(find.text('2. Who can use it'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.byKey(const Key('open_security')),
      -200,
    );
    await tester.ensureVisible(find.byKey(const Key('open_security')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('open_security')));
    await tester.pumpAndSettle();
    await tester.dragUntilVisible(
      find.byKey(const Key('delete_account')),
      find.byType(ListView).last,
      const Offset(0, -300),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('delete_account')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('delete_input')), 'nope');
    await tester.tap(find.byKey(const Key('delete_confirm')));
    await tester.pumpAndSettle();
    expect(state.balance, 500);

    await tester.tap(find.byKey(const Key('delete_account')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('delete_input')), 'delete');
    await tester.tap(find.byKey(const Key('delete_confirm')));
    await tester.pumpAndSettle();
    expect(state.balance, 0);
    expect(find.text('Your balance'), findsOneWidget);
  });

  testWidgets('language switch in settings changes the app to Arabic', (
    tester,
  ) async {
    final state = await pumpApp(tester);
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('open_settings')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('عربي'));
    await tester.pumpAndSettle();
    expect(state.locale.languageCode, 'ar');
    expect(find.text('الإعدادات'), findsOneWidget);
  });

  testWidgets('coin catch: catching coins scores, round pays score/5', (
    tester,
  ) async {
    final state = await pumpApp(tester);
    await tester.tap(find.text('Games'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Coin Catch'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final game = tester.state<CoinCatchScreenState>(
      find.byType(CoinCatchScreen),
    );
    // Follow the lowest coin, dodge bombs, for the whole round.
    for (var t = 0; t < 30 * 20 + 5; t++) {
      final coins = game.items.where((i) => !i.bomb).toList()
        ..sort((a, b) => b.y.compareTo(a.y));
      final bombs = game.items.where((i) => i.bomb && i.y > 0.9);
      var lane = coins.isEmpty ? game.basket : coins.first.lane;
      if (bombs.any((b) => b.lane == lane)) lane = (lane + 1) % 3;
      if (lane != game.basket) game.moveTo(lane);
      await tester.pump(CoinCatchScreen.tick);
    }
    await tester.pumpAndSettle();
    expect(game.score, greaterThan(10));
    expect(find.text('Round over'), findsOneWidget);
    expect(state.balance, game.score ~/ 5);
  });

  testWidgets('leaderboard lists players and highlights me', (tester) async {
    final state = await pumpApp(tester);
    (state.repo as DemoRewardsRepository).debugCredit(7000);
    await state.refresh();
    await tester.tap(find.byKey(const Key('story_leaders')));
    await tester.pumpAndSettle();
    expect(find.text('Top players this week'), findsOneWidget);
    expect(find.byKey(const Key('leader_me')), findsOneWidget);
    expect(find.text('@noura.k'), findsOneWidget);
  });

  testWidgets('theme switch: light mode recolours the app', (tester) async {
    final state = await pumpApp(tester);
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('open_settings')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Light'));
    await tester.pumpAndSettle();
    expect(state.themeMode, 'light');
    expect(VelloColors.bg, VelloPalette.light.bg);
    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).last);
    expect(
      scaffold.backgroundColor ??
          Theme.of(tester.element(find.byType(Scaffold).last))
              .scaffoldBackgroundColor,
      VelloPalette.light.bg,
    );
    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();
    expect(VelloColors.bg, VelloPalette.dark.bg);
  });
  testWidgets('lucky spin pays the drawn slot once a day', (tester) async {
    final state = await pumpApp(tester);
    await tester.tap(find.byKey(const Key('story_spin')));
    await tester.pumpAndSettle();
    expect(find.text('Lucky spin'), findsWidgets);
    await tester.tap(find.byKey(const Key('spin_go')));
    await tester.pumpAndSettle();
    final screen = tester.state<SpinScreenState>(find.byType(SpinScreen));
    expect(screen.result, isNotNull);
    expect(state.balance, Economy.spinCoins[screen.result!.slot]);
    expect(find.text('Come back tomorrow'), findsOneWidget);
  });

  testWidgets('stack: well-timed drops score, round pays score/5', (
    tester,
  ) async {
    final state = await pumpApp(tester);
    await tester.tap(find.text('Games'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Stack'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Stack'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final game = tester.state<StackScreenState>(find.byType(StackScreen));
    final ticks =
        StackScreen.roundSeconds * 1000 ~/ StackScreen.tick.inMilliseconds;
    for (var t = 0; t < ticks + 5; t++) {
      if (game.running && (game.moverLeft - game.topLeft).abs() < 0.015) {
        game.drop();
      }
      await tester.pump(StackScreen.tick);
    }
    await tester.pumpAndSettle();
    expect(game.score, greaterThan(10));
    expect(find.text('Round over'), findsOneWidget);
    expect(state.balance, Economy.coinsForScore(game.score));
  });

  testWidgets('owner panel: mark paid, reject with reason refunds', (
    tester,
  ) async {
    final state = await pumpApp(tester);
    final repo = state.repo as DemoRewardsRepository;
    repo.debugCredit(25000);
    for (final brand in ['paypal', 'amazon']) {
      await repo.requestWithdrawal(
        coins: 10000,
        method: brand == 'paypal' ? PayoutMethod.paypal : PayoutMethod.giftCard,
        destination: 'p@x.co',
        brand: brand,
      );
    }
    await state.refresh();
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('open_settings')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.byKey(const Key('open_admin')), 200);
    await tester.tap(find.byKey(const Key('open_admin')));
    await tester.pumpAndSettle();
    expect(find.text('Owner panel'), findsOneWidget);
    expect(find.byKey(const Key('adm_row')), findsNWidgets(2));

    await tester.ensureVisible(find.byKey(const Key('adm_paid')).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('adm_paid')).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('adm_paid_confirm')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('adm_row')), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('adm_reject')).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('adm_reject')).first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('adm_reason')), 'same person');
    await tester.tap(find.byKey(const Key('adm_reject_confirm')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('adm_row')), findsNothing);
    expect(state.balance, 15000);
  });
  testWidgets('quick math: right answers score, wrong ones do not', (
    tester,
  ) async {
    final state = await pumpApp(tester);
    await tester.tap(find.text('Games'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Quick Math'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Quick Math'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final game = tester.state<QuickMathScreenState>(
      find.byType(QuickMathScreen),
    );
    for (var i = 0; i < 20; i++) {
      game.answer(game.problem.isTrue);
      await tester.pump();
    }
    expect(game.score, 20 + 4); // +1 bonus every 5 in a row
    game.answer(!game.problem.isTrue);
    await tester.pump();
    expect(game.score, 24);
    await tester.pump(const Duration(seconds: 31));
    await tester.pumpAndSettle();
    expect(find.text('Round over'), findsOneWidget);
    expect(find.byKey(const Key('new_best')), findsOneWidget);
    expect(state.balance, Economy.coinsForScore(24));
  });

  test('quick math problems: wrong ones are never right by accident', () {
    final rng = Random(3);
    for (var level = 0; level < 30; level++) {
      for (var i = 0; i < 50; i++) {
        final p = MathProblem.make(rng, level);
        expect(p.shown, greaterThanOrEqualTo(0));
        if (!p.isTrue) expect(p.shown, isNot(p.answer));
      }
    }
  });

  testWidgets('reaction: early taps score 0, fast taps score 5', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.tap(find.text('Games'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Reaction'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reaction'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final game = tester.state<ReactionScreenState>(find.byType(ReactionScreen));
    game.tap(); // before pink
    await tester.pump();
    expect(game.phase, ReactionPhase.early);
    expect(game.score, 0);
    while (game.phase != ReactionPhase.go) {
      await tester.pump(ReactionScreen.tick);
    }
    game.tap();
    await tester.pump();
    expect(game.phase, ReactionPhase.hit);
    expect(game.score, 5);
    expect(ReactionScreen.pointsFor(300), 4);
    expect(ReactionScreen.pointsFor(1200), 0);
    await tester.pump(const Duration(seconds: 31));
    await tester.pumpAndSettle();
  });

  testWidgets('achievements: claim after the first round', (tester) async {
    final state = await pumpApp(tester);
    final repo = state.repo as DemoRewardsRepository;
    final id = await repo.startGame('tap_rush');
    await repo.finishGame(id, 50);
    await state.refresh();
    await tester.tap(find.byKey(const Key('story_achievements')));
    await tester.pumpAndSettle();
    expect(find.text('First round'), findsOneWidget);
    await tester.tap(find.byKey(const Key('ach_claim_first_game')));
    await tester.pumpAndSettle();
    expect(state.balance, 10 + 10);
    expect(find.byKey(const Key('ach_claim_first_game')), findsNothing);
  });

  testWidgets('cash out goal changes the home progress text', (tester) async {
    final state = await pumpApp(tester);
    await tester.tap(find.byKey(const Key('goal_pick')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('goal_brand_amazon')));
    await tester.tap(find.byKey(const Key('goal_usd_25')));
    await tester.tap(find.byKey(const Key('goal_save')));
    await tester.pumpAndSettle();
    expect(state.goalBrand, 'amazon');
    expect(find.text('25,000 coins to Amazon \$25'), findsOneWidget);
  });

  testWidgets('wallet shows the 7-day chart and filters history', (
    tester,
  ) async {
    final state = await pumpApp(tester);
    final repo = state.repo as DemoRewardsRepository;
    await repo.claimDailyBonus();
    repo.debugCredit(300);
    await state.refresh();
    await tester.tap(find.text('Wallet'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('earnings_chart')), findsOneWidget);
    final dailyRow = find.widgetWithText(ListTile, 'Daily bonus');
    expect(dailyRow, findsOneWidget);
    await tester.tap(find.byKey(const Key('filter_offer')));
    await tester.pumpAndSettle();
    expect(dailyRow, findsNothing);
    expect(find.widgetWithText(ListTile, 'Offer'), findsOneWidget);
  });

  testWidgets('reaching a new level shows a celebration', (tester) async {
    final state = await pumpApp(tester, celebrateLevels: true);
    final repo = state.repo as DemoRewardsRepository;
    repo.debugCredit(6000);
    await state.refresh();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('level_up')), findsOneWidget);
    expect(find.text('You are now Silver'), findsOneWidget);
  });
  testWidgets('promo code in profile adds coins once', (tester) async {
    final state = await pumpApp(tester);
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    await tester.dragUntilVisible(
      find.byKey(const Key('promo_input')),
      find.byType(ListView).first,
      const Offset(0, -200),
    );
    await tester.ensureVisible(find.byKey(const Key('promo_redeem')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('promo_input')), 'welcome50');
    await tester.tap(find.byKey(const Key('promo_redeem')));
    await tester.pumpAndSettle();
    expect(state.balance, 50);
    await tester.enterText(find.byKey(const Key('promo_input')), 'welcome50');
    await tester.tap(find.byKey(const Key('promo_redeem')));
    await tester.pumpAndSettle();
    expect(find.text('You already used this code'), findsOneWidget);
    expect(state.balance, 50);
  });

  testWidgets('owner message shows a badge and appears in notifications', (
    tester,
  ) async {
    final state = await pumpApp(tester);
    await state.repo.adminBroadcast('Eid bonus', 'Double coins today');
    await state.refresh();
    await tester.pumpAndSettle();
    expect(state.unreadNotifs, 1);
    await tester.tap(find.byKey(const Key('open_notifications')));
    await tester.pumpAndSettle();
    expect(find.text('Eid bonus'), findsOneWidget);
    expect(find.text('Double coins today'), findsOneWidget);
    expect(state.unreadNotifs, 0);
  });

  testWidgets('spin again after watching an ad', (tester) async {
    final state = await pumpApp(tester);
    await tester.tap(find.byKey(const Key('story_spin')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('spin_go')));
    await tester.pumpAndSettle();
    final first = state.balance;
    await tester.tap(find.byKey(const Key('spin_extra')));
    await tester.pumpAndSettle();
    // Ad coins + a second prize.
    expect(state.balance, greaterThan(first + Economy.coinsPerAd));
    expect(find.byKey(const Key('spin_extra')), findsNothing);
  });

  testWidgets('cash out detail shows the status timeline', (tester) async {
    final state = await pumpApp(tester);
    final repo = state.repo as DemoRewardsRepository;
    repo.debugCredit(10000);
    final w = await repo.requestWithdrawal(
      coins: 10000,
      method: PayoutMethod.paypal,
      destination: 'me@x.co',
    );
    await state.refresh();
    await tester.tap(find.text('Wallet'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Withdrawals').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(Key('wd_${w.id}')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('wd_detail')), findsOneWidget);
    expect(find.text('Requested'), findsOneWidget);
    expect(find.text('Sent'), findsOneWidget);
  });

  testWidgets('a pending cash out can be cancelled from its detail', (
    tester,
  ) async {
    final state = await pumpApp(tester);
    final repo = state.repo as DemoRewardsRepository;
    repo.debugCredit(10000);
    final before = await repo.balance();
    final w = await repo.requestWithdrawal(
      coins: 10000,
      method: PayoutMethod.paypal,
      destination: 'me@x.co',
    );
    await state.refresh();
    await tester.tap(find.text('Wallet'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Withdrawals').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(Key('wd_${w.id}')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('wd_cancel')));
    await tester.tap(find.byKey(const Key('wd_cancel')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('wd_cancel_yes')));
    await tester.pumpAndSettle();
    expect(await repo.balance(), before);
    expect(find.textContaining('Cancelled by you'), findsWidgets);
  });

  test('number rush: in order scores, wrong taps do not, 16 clears', () {
    final l = NumberRushLogic(Random(5));
    expect(l.grid.toSet(), {for (var i = 1; i <= 16; i++) i});
    expect(l.tap(2), RushTap.wrong);
    expect(l.next, 1);
    var pts = 0;
    for (var n = 1; n <= 16; n++) {
      pts += l.points(l.tap(n));
    }
    expect(pts, 16 + NumberRushLogic.clearBonus);
    expect(l.cleared, 1);
    expect(l.next, 1);
  });

  testWidgets('number rush pays like other games; games tab shows the cap', (
    tester,
  ) async {
    final state = await pumpApp(tester);
    await tester.tap(find.text('Games'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('games_cap')), findsOneWidget);
    expect(find.text('0 / ${Economy.dailyGameCap}'), findsOneWidget);
    await tester.ensureVisible(find.text('Number Rush'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Number Rush'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final game = tester.state<NumberRushScreenState>(
      find.byType(NumberRushScreen),
    );
    for (var n = 1; n <= 16; n++) {
      game.tapNumber(n);
      await tester.pump();
    }
    game.tapNumber(5);
    await tester.pump();
    expect(game.score, 18);
    expect(find.byKey(const Key('rush_cleared')), findsOneWidget);
    await tester.pump(const Duration(seconds: 41));
    await tester.pumpAndSettle();
    expect(find.text('Round over'), findsOneWidget);
    expect(state.balance, Economy.coinsForScore(18));
    expect(
      find.text(
        'Game coins today: ${Economy.coinsForScore(18)} of ${Economy.dailyGameCap}',
      ),
      findsOneWidget,
    );
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.fling(
      find.byType(Scrollable).first,
      const Offset(0, 2000),
      3000,
    );
    await tester.pumpAndSettle();
    expect(
      find.text('${Economy.coinsForScore(18)} / ${Economy.dailyGameCap}'),
      findsOneWidget,
    );
  });

  testWidgets('rewards store lists recent payouts; offers sort by reward', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.tap(find.text('Withdraw'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const Key('recent_payouts')),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Recently paid'), findsOneWidget);
    expect(find.text('‎n***'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('recent_payouts')),
        matching: find.text('\$25'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('offers: top reward sorts the biggest offer first', (
    tester,
  ) async {
    final state = await pumpApp(tester);
    final offers = await state.repo.gameOffers();
    final top = offers.reduce((a, b) => a.totalCoins >= b.totalCoins ? a : b);
    await tester.tap(find.byKey(const Key('nav_earn')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('sort_top')));
    await tester.tap(find.byKey(const Key('sort_top')));
    await tester.pumpAndSettle();
    final titles = tester
        .widgetList<Text>(find.textContaining(RegExp('.+')))
        .map((t) => t.data)
        .toList();
    final firstOffer = titles.indexWhere(
      (t) => offers.any((o) => o.title == t),
    );
    expect(titles[firstOffer], top.title);
  });

  testWidgets('wallet shows where coins come from; games has surprise me', (
    tester,
  ) async {
    final state = await pumpApp(tester);
    final repo = state.repo as DemoRewardsRepository;
    final id = await repo.startGame('quick_math');
    await repo.finishGame(id, 40);
    await state.refresh();
    await tester.tap(find.text('Wallet'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('breakdown')));
    expect(find.byKey(const Key('bd_game')), findsOneWidget);
    final bar = tester.getSize(
      find
          .descendant(
            of: find.byKey(const Key('breakdown')),
            matching: find.byType(ColoredBox),
          )
          .first,
    );
    expect(bar.height, 10);
    expect(bar.width, greaterThan(100));
    await tester.tap(find.text('Games'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('surprise_me')));
    await tester.tap(find.byKey(const Key('surprise_me')));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byKey(const Key('surprise_me')), findsNothing);
  });

  testWidgets('profile shows member since; security copies my data', (
    tester,
  ) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String?;
        }
        return null;
      },
    );
    final state = await pumpApp(tester);
    (state.repo as DemoRewardsRepository).debugCredit(500);
    await state.refresh();
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('joined')), findsOneWidget);
    expect(find.textContaining('Member since'), findsOneWidget);
    await tester.tap(find.byKey(const Key('open_settings')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('open_security')));
    await tester.tap(find.byKey(const Key('open_security')));
    await tester.pumpAndSettle();
    await tester.dragUntilVisible(
      find.byKey(const Key('copy_my_data')),
      find.byType(ListView).last,
      const Offset(0, -300),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('copy_my_data')));
    await tester.pumpAndSettle();
    expect(find.text('Your data was copied'), findsOneWidget);
    expect(copied, contains('"invite_code": "VELLO7K2"'));
    expect(copied, contains('"amount": 500'));
  });

  testWidgets('leaderboard tells you how far the next player is', (
    tester,
  ) async {
    final state = await pumpApp(tester);
    (state.repo as DemoRewardsRepository).debugCredit(2000);
    await state.refresh();
    final rows = await state.repo.allTimeLeaderboard();
    final i = rows.indexWhere((r) => r.isMe);
    final gap = rows[i - 1].coins - rows[i].coins + 1;
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('open_leaders')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('lb_all')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('chase')), findsOneWidget);
    expect(
      find.textContaining('${formatCoins(gap)} coins to pass'),
      findsOneWidget,
    );
    expect(find.text('#${rows[i].rank}'), findsOneWidget);
  });

  testWidgets('owner sees today\'s top earners with a flag on big days', (
    tester,
  ) async {
    final state = await pumpApp(tester);
    (state.repo as DemoRewardsRepository).debugCredit(2000);
    await state.refresh();
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('open_settings')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('open_admin')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('adm_tab_players')));
    await tester.pumpAndSettle();
    expect(find.text('Top earners today'), findsOneWidget);
    expect(find.byKey(const Key('adm_top_0')), findsOneWidget);
    expect(find.byKey(const Key('adm_flag_0')), findsOneWidget);
    await tester.tap(find.byKey(const Key('adm_top_0')));
    await tester.pumpAndSettle();
    expect(find.byType(AdminPlayerScreen), findsOneWidget);
  });

  testWidgets('the round clock waits while the app is in the background', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.tap(find.text('Games'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Quick Math'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Quick Math'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final game = tester.state<QuickMathScreenState>(
      find.byType(QuickMathScreen),
    );
    await tester.pump(const Duration(seconds: 5));
    final left = game.secondsLeft;
    game.pauseRound();
    await tester.pump(const Duration(seconds: 20));
    expect(game.paused, isTrue);
    expect(game.secondsLeft, left);
    game.resumeRound();
    await tester.pump(const Duration(seconds: 3));
    expect(game.secondsLeft, left - 3);
    await tester.pump(const Duration(seconds: 30));
    await tester.pumpAndSettle();
    expect(find.text('Round over'), findsOneWidget);
  });

  testWidgets('home offers the last game again; wallet shows this week', (
    tester,
  ) async {
    final state = await pumpApp(tester);
    expect(find.byKey(const Key('play_again_home')), findsNothing);
    (state.repo as DemoRewardsRepository).debugCredit(300);
    await state.refresh();
    state.rememberGame('number_rush');
    await tester.pumpAndSettle();
    expect(find.text('Play Number Rush again'), findsOneWidget);
    await tester.tap(find.text('Wallet'));
    await tester.pumpAndSettle();
    expect(find.text('This week 300 coins'), findsOneWidget);
    expect(find.byKey(const Key('week_pct')), findsNothing);
  });

  testWidgets('offers can be saved and filtered; achievements story badge', (
    tester,
  ) async {
    final state = await pumpApp(tester);
    expect(
      find.descendant(
        of: find.byKey(const Key('story_achievements')),
        matching: find.text('1'),
      ),
      findsNothing,
    );
    await tester.tap(find.byKey(const Key('nav_earn')));
    await tester.pumpAndSettle();
    final offers = await state.repo.gameOffers();
    final first = offers.first;
    await tester.ensureVisible(find.byKey(Key('save_${first.id}')));
    await tester.tap(find.byKey(Key('save_${first.id}')));
    await tester.pumpAndSettle();
    expect(state.isSaved(first.id), isTrue);
    await tester.scrollUntilVisible(
      find.byKey(const Key('filter_saved')),
      -200,
      scrollable: find
          .descendant(
            of: find.byType(GameOffersList),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.ensureVisible(find.byKey(const Key('filter_saved')));
    await tester.tap(find.byKey(const Key('filter_saved')));
    await tester.pumpAndSettle();
    expect(find.text('Saved (1)'), findsOneWidget);
    expect(find.text(first.title), findsWidgets);
    expect(find.text(offers.last.title), findsNothing);
    // A first round makes "first_game" claimable: the story shows 1.
    final repo = state.repo as DemoRewardsRepository;
    final id = await repo.startGame('quick_math');
    await repo.finishGame(id, 10);
    await state.refresh();
    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(const Key('story_achievements')),
        matching: find.text('1'),
      ),
      findsOneWidget,
    );
  });

  testWidgets(
    'home explains the all-missions bonus; store shows balance after',
    (tester) async {
      final state = await pumpApp(tester);
      await tester.scrollUntilVisible(
        find.byKey(const Key('missions_all')),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Finish all 3 for +20 extra'), findsOneWidget);
      (state.repo as DemoRewardsRepository).debugCredit(12000);
      await state.refresh();
      await tester.tap(find.text('Wallet'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Withdraw'));
      await tester.pumpAndSettle();
      expect(find.text('Balance after: 2,000 coins'), findsOneWidget);
    },
  );

  testWidgets('leaderboard has a friends tab', (tester) async {
    final state = await pumpApp(tester);
    (state.repo as DemoRewardsRepository).debugCredit(500);
    await state.refresh();
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('open_leaders')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('lb_friends')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('lb_friends')));
    await tester.pumpAndSettle();
    expect(find.text('Friends this week'), findsOneWidget);
    expect(find.byKey(const Key('weekly_prizes')), findsNothing);
    final rows = await state.repo.friendsLeaderboard();
    expect(rows, hasLength(3));
    expect(rows.where((r) => r.isMe), hasLength(1));
  });

  testWidgets('a round after the daily cap says it is just for fun', (
    tester,
  ) async {
    final state = await pumpApp(tester);
    final repo = state.repo as DemoRewardsRepository;
    for (var i = 0; i < 15; i++) {
      final id = await repo.startGame('tap_rush');
      await repo.finishGame(id, 100);
    }
    await state.refresh();
    await tester.tap(find.text('Games'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Quick Math'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Quick Math'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final game = tester.state<QuickMathScreenState>(
      find.byType(QuickMathScreen),
    );
    for (var i = 0; i < 10; i++) {
      game.answer(game.problem.isTrue);
      await tester.pump();
    }
    await tester.pump(const Duration(seconds: 31));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('cap_reached')), findsOneWidget);
  });

  testWidgets('owner tools: broadcast, promo, adjust a player', (tester) async {
    final state = await pumpApp(tester);
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('open_settings')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('open_admin')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('adm_tab_tools')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('adm_bc_title')), 'Hello');
    await tester.tap(find.byKey(const Key('adm_bc_send')));
    await tester.pumpAndSettle();
    expect((await state.repo.notifications()).items.first.title, 'Hello');

    await tester.enterText(find.byKey(const Key('adm_promo_code')), 'EID2026');
    await tester.ensureVisible(find.byKey(const Key('adm_promo_create')));
    await tester.tap(find.byKey(const Key('adm_promo_create')));
    await tester.pumpAndSettle();
    expect(find.text('EID2026'), findsOneWidget);

    await tester.tap(find.byKey(const Key('adm_tab_players')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('adm_search')), 'play');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('adm_player')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('adm_adjust')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('adm_adj_amount')), '250');
    await tester.enterText(find.byKey(const Key('adm_adj_reason')), 'gift');
    await tester.tap(find.byKey(const Key('adm_adj_save')));
    await tester.pumpAndSettle();
    expect(state.balance, 250);
  });

  testWidgets('too old a version blocks the app with an update screen', (
    tester,
  ) async {
    final state = await pumpApp(tester);
    await state.repo.adminSetConfig('min_version', '99.0.0');
    await state.loadConfig();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('update_required')), findsOneWidget);
  });
  testWidgets('edit profile: new name and avatar show on the profile', (
    tester,
  ) async {
    final state = await pumpApp(tester);
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('edit_profile')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('name_input')), 'a b');
    await tester.tap(find.byKey(const Key('profile_save')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('profile_save')), findsOneWidget);
    await tester.enterText(find.byKey(const Key('name_input')), 'sky_runner');
    await tester.tap(find.byKey(const Key('avatar_ghost')));
    await tester.tap(find.byKey(const Key('profile_save')));
    await tester.pumpAndSettle();
    expect(find.text('‎@sky_runner'), findsOneWidget);
    expect(find.byKey(const Key('my_avatar')), findsOneWidget);
    expect((await state.repo.profile()).avatar, 'ghost');
  });

  testWidgets('profile shows friends section and copies the invite message', (
    tester,
  ) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      },
    );
    await pumpApp(tester);
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    await tester.dragUntilVisible(
      find.byKey(const Key('copy_invite')),
      find.byType(ListView).first,
      const Offset(0, -200),
    );
    await tester.ensureVisible(find.byKey(const Key('copy_invite')));
    await tester.pumpAndSettle();
    expect(find.text('Your friends (0)'), findsOneWidget);
    await tester.tap(find.byKey(const Key('copy_invite')));
    await tester.pumpAndSettle();
    expect(copied, contains('Vello'));
    expect(copied, isNot(contains('{code}')));
  });

  testWidgets('offers: search, genre filter and badges', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.byKey(const Key('nav_earn')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('badge_hot')), findsWidgets);
    await tester.enterText(find.byKey(const Key('offer_search')), 'mine');
    await tester.pumpAndSettle();
    expect(find.text('Minecraft'), findsOneWidget);
    expect(find.text('Call of Duty: Mobile'), findsNothing);
    await tester.enterText(find.byKey(const Key('offer_search')), 'zzzz');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('offers_none')), findsOneWidget);
    await tester.enterText(find.byKey(const Key('offer_search')), '');
    await tester.ensureVisible(find.byKey(const Key('genre_genre_shooter')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('genre_genre_shooter')));
    await tester.pumpAndSettle();
    expect(find.text('Call of Duty: Mobile'), findsOneWidget);
    expect(find.text('Minecraft'), findsNothing);
  });

  testWidgets('help: search questions and message support; owner replies', (
    tester,
  ) async {
    final state = await pumpApp(tester);
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    await tester.dragUntilVisible(
      find.text('Help & FAQ'),
      find.byType(ListView).first,
      const Offset(0, -200),
    );
    await tester.tap(find.text('Help & FAQ'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('help_search')), 'qqqqzz');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('help_none')), findsOneWidget);
    await tester.enterText(find.byKey(const Key('help_search')), '');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('faq_1')), findsOneWidget);

    await tester.tap(find.byKey(const Key('help_message')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('topic_bug')));
    await tester.enterText(find.byKey(const Key('support_text')), 'hi');
    await tester.tap(find.byKey(const Key('support_send')));
    await tester.pumpAndSettle();
    expect(find.text('Write at least 5 characters'), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('support_text')),
      'The memory game froze',
    );
    await tester.tap(find.byKey(const Key('support_send')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('support_form')), findsNothing);
    final tickets = await state.repo.adminTickets();
    expect(tickets.single.topic, 'bug');

    // Owner answers from the Support tab; the player gets a message.
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('open_settings')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const Key('open_admin')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(const Key('open_admin')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('adm_tab_support')));
    await tester.pumpAndSettle();
    expect(find.text('The memory game froze'), findsOneWidget);
    await tester.tap(find.byKey(Key('adm_reply_${tickets.single.id}')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('adm_ticket_reply')),
      'Fixed in the next update',
    );
    await tester.tap(find.byKey(const Key('adm_ticket_close')));
    await tester.pumpAndSettle();
    expect(find.text('No open messages'), findsOneWidget);
    final feed = await state.repo.notifications();
    expect(feed.items.first.kind, 'support_reply');
  });

  testWidgets('offline bar shows when refresh fails and retry clears it', (
    tester,
  ) async {
    final repo = _FlakyRepo();
    final state = await pumpApp(tester, repo: repo);
    expect(find.byKey(const Key('offline_bar')), findsNothing);
    repo.down = true;
    await state.refresh();
    await tester.pumpAndSettle();
    expect(state.offline, isTrue);
    expect(find.byKey(const Key('offline_bar')), findsOneWidget);
    repo.down = false;
    await tester.tap(find.byKey(const Key('offline_retry')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('offline_bar')), findsNothing);
  });

  testWidgets('break reminder shows once after an hour', (tester) async {
    final state = await pumpApp(tester, prompts: true);
    expect(find.byKey(const Key('break_dialog')), findsNothing);
    state.openedAt = DateTime.now().subtract(const Duration(minutes: 61));
    state.bump();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('break_dialog')), findsOneWidget);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    state.bump();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('break_dialog')), findsNothing);
  });

  testWidgets('first cash out asks for a rating once; no opens support', (
    tester,
  ) async {
    final state = await pumpApp(tester, prompts: true);
    (state.repo as DemoRewardsRepository).debugCredit(12000);
    await state.refresh();
    await tester.pumpAndSettle();
    expect(state.shouldAskRating, isTrue);
    await tester.tap(find.text('Withdraw'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('email')), 'me@example.com');
    await tester.tap(find.byKey(const Key('reward_amazon')));
    await tester.tap(find.byKey(const Key('amount_10')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('submit')));
    await tester.tap(find.byKey(const Key('submit')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('confirm_cashout')), findsOneWidget);
    await tester.tap(find.byKey(const Key('confirm_cashout_yes')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('rate_dialog')), findsOneWidget);
    await tester.tap(find.byKey(const Key('rate_no')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('support_form')), findsOneWidget);
    expect(state.shouldAskRating, isFalse);
  });

  testWidgets('leaderboard shows weekly prizes; empty wallet offers a game', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.tap(find.text('Wallet'));
    await tester.pumpAndSettle();
    expect(
      find.text('No coins yet. Play your first game to start.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('open_leaders')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('weekly_prizes')), findsOneWidget);
  });
  test('pattern logic: full repeat scores, wrong tile fails', () {
    final logic = PatternLogic(Random(1))..newSequence(3);
    expect(logic.seq.length, 3);
    expect(logic.tap(logic.seq[0]), PatternTap.right);
    expect(logic.tap(logic.seq[1]), PatternTap.right);
    expect(logic.tap(logic.seq[2]), PatternTap.done);
    expect(logic.pointsForSequence, 6);
    logic.newSequence(4);
    final bad = (logic.seq[0] + 1) % PatternLogic.tiles;
    expect(logic.tap(bad), PatternTap.wrong);
  });

  testWidgets('pattern: repeat sequences, the round pays score/5', (
    tester,
  ) async {
    final state = await pumpApp(tester);
    await tester.tap(find.text('Games'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Pattern'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pattern'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final game = tester.state<PatternScreenState>(find.byType(PatternScreen));
    Future<void> waitForTurn() async {
      while (game.showing) {
        await tester.pump(const Duration(milliseconds: 150));
      }
    }

    await waitForTurn();
    game.tapTile((game.logic.seq[0] + 1) % PatternLogic.tiles); // wrong
    await tester.pump();
    expect(game.score, 0);
    for (var round = 0; round < 3; round++) {
      await waitForTurn();
      for (final t in List.of(game.logic.seq)) {
        game.tapTile(t);
        await tester.pump();
      }
    }
    expect(game.score, 6 + 8 + 10);
    await tester.pump(const Duration(seconds: 46));
    await tester.pumpAndSettle();
    expect(find.text('Round over'), findsOneWidget);
    expect(state.balance, Economy.coinsForScore(24));
  });

  testWidgets('double coins: owner starts it, banner shows, games pay x2', (
    tester,
  ) async {
    final state = await pumpApp(tester);
    expect(find.byKey(const Key('boost_banner')), findsNothing);
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('open_settings')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const Key('open_admin')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(const Key('open_admin')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('adm_tab_tools')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('adm_boost_1')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('adm_boost_stop')), findsOneWidget);
    expect(boostActive(state.config, DateTime.now()), isTrue);

    final id = await state.repo.startGame('tap_rush');
    expect(await state.repo.finishGame(id, 50), 20);

    await tester.tap(find.byKey(const Key('adm_boost_stop')));
    await tester.pumpAndSettle();
    expect(boostActive(state.config, DateTime.now()), isFalse);
    final id2 = await state.repo.startGame('tap_rush');
    expect(await state.repo.finishGame(id2, 50), 10);

    await state.repo.adminStartBoost(2);
    await state.loadConfig();
    for (var i = 0; i < 4 && find.text('Home').evaluate().isEmpty; i++) {
      await tester.pageBack();
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('boost_banner')), findsOneWidget);
    expect(find.text('Double coins on games'), findsOneWidget);
  });

  testWidgets('home shows offers in progress; cash out email is remembered', (
    tester,
  ) async {
    final state = await pumpApp(tester);
    expect(find.byKey(const Key('continue_cod_mobile')), findsNothing);
    (state.repo as DemoRewardsRepository).completeNextOfferStep('cod_mobile');
    await state.refresh();
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const Key('continue_cod_mobile')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.byKey(const Key('continue_cod_mobile')), findsOneWidget);

    state.setLastEmail('me@example.com');
    await tester.tap(find.text('Wallet'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Withdraw'));
    await tester.pumpAndSettle();
    expect(find.text('me@example.com'), findsOneWidget);
  });
  test('game of the day rotates daily and matches the server order', () {
    expect(gameOfDay(DateTime.utc(2026, 1, 1)), 'tap_rush');
    expect(gameOfDay(DateTime.utc(2026, 1, 2)), 'memory');
    expect(gameOfDay(DateTime.utc(2026, 12, 10, 23)), 'pattern');
    expect(gameOfDay(DateTime.utc(2026, 1, 9)), 'tap_rush');
  });

  test('game of the day pays +10 once a day; stats count rounds', () async {
    final now = DateTime.utc(2026, 12, 10, 12);
    final repo = DemoRewardsRepository(clock: () => now);
    final id = await repo.startGame('pattern');
    expect(await repo.finishGame(id, 50), 10 + gameOfDayBonus);
    final id2 = await repo.startGame('pattern');
    expect(await repo.finishGame(id2, 50), 10);
    final id3 = await repo.startGame('memory');
    expect(await repo.finishGame(id3, 30), 6);
    final stats = await repo.gameStats();
    expect(stats.first.game, 'pattern');
    expect(stats.first.rounds, 2);
    expect(stats.first.best, 50);
    final h = await repo.history();
    expect(h.any((e) => e.labelKey == 'gameOfDay'), isTrue);
  });

  test('cash out requests copy as tab-separated rows', () {
    final w = AdminWithdrawal.fromJson({
      'id': '1',
      'user_id': 'u',
      'handle': 'sa\tra',
      'coins': 10000,
      'usd_cents': 1000,
      'method': 'gift_card',
      'destination': 'me@example.com',
      'status': 'pending',
      'created_at': '2026-12-10T10:00:00Z',
      'reward_brand': 'amazon',
    });
    final tsv = withdrawalsTsv([w]).trim().split('\n');
    expect(tsv.length, 2);
    expect(tsv[1].split('\t'), [
      '2026-12-10',
      'sa ra',
      '10.00',
      w.method.name,
      'amazon',
      'me@example.com',
      'pending',
    ]);
  });

  testWidgets('games tab shows the game of the day; profile shows stats', (
    tester,
  ) async {
    final state = await pumpApp(tester);
    final id = await state.repo.startGame('memory');
    await state.repo.finishGame(id, 40);
    await tester.tap(find.text('Games'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('gotd_card')), findsOneWidget);
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('stat_memory')), findsOneWidget);
    expect(find.text('1 rounds  ·  Best 40'), findsOneWidget);
  });

  testWidgets('owner panel shows the 7-day chart and copies requests', (
    tester,
  ) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      },
    );
    final state = await pumpApp(tester);
    (state.repo as DemoRewardsRepository).debugCredit(12000);
    await state.repo.requestWithdrawal(
      coins: 10000,
      method: PayoutMethod.giftCard,
      destination: 'me@example.com',
      brand: 'amazon',
    );
    await state.refresh();
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('open_settings')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.byKey(const Key('open_admin')), 200);
    await tester.tap(find.byKey(const Key('open_admin')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('adm_chart')), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('adm_copy_tsv')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('adm_copy_tsv')));
    await tester.pumpAndSettle();
    expect(copied, contains('me@example.com'));
  });
  test('weekly challenge: 30 real rounds, claim once', () async {
    final now = DateTime.utc(2026, 12, 10, 12);
    final repo = DemoRewardsRepository(clock: () => now)..gameOfDayOn = false;
    expect(weekStartUtc(now), DateTime.utc(2026, 12, 7));
    await expectLater(
      repo.claimWeeklyChallenge(),
      throwsA(isA<RewardsException>()),
    );
    for (var i = 0; i < 30; i++) {
      final id = await repo.startGame('memory');
      await repo.finishGame(id, i == 0 ? 0 : 20); // first one scores 0
    }
    expect((await repo.weeklyChallenge()).rounds, 29);
    final id = await repo.startGame('memory');
    await repo.finishGame(id, 20);
    final c = await repo.weeklyChallenge();
    expect(c.ready, isTrue);
    expect(await repo.claimWeeklyChallenge(), 100);
    expect((await repo.weeklyChallenge()).claimed, isTrue);
    await expectLater(
      repo.claimWeeklyChallenge(),
      throwsA(
        isA<RewardsException>().having(
          (e) => e.code,
          'code',
          'already_claimed',
        ),
      ),
    );
    final h = await repo.history();
    expect(h.first.labelKey, 'weeklyChallenge');
  });

  testWidgets('home weekly card fills up and pays 100', (tester) async {
    final state = await pumpApp(tester);
    await tester.scrollUntilVisible(
      find.byKey(const Key('weekly_card')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.byKey(const Key('weekly_card')), findsOneWidget);
    for (var i = 0; i < 30; i++) {
      final id = await state.repo.startGame('memory');
      await state.repo.finishGame(id, 20);
    }
    await state.refresh();
    await tester.pumpAndSettle();
    final before = state.balance;
    await tester.scrollUntilVisible(
      find.byKey(const Key('weekly_claim')),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('weekly_claim')));
    await tester.pumpAndSettle();
    expect(state.balance, before + 100);
    // Cards above can change height once the balance moves.
    await tester.scrollUntilVisible(
      find.text('Claimed, see you next week'),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Claimed, see you next week'), findsOneWidget);
  });

  testWidgets('missing coins on an offer opens a filled support message', (
    tester,
  ) async {
    final state = await pumpApp(tester);
    (state.repo as DemoRewardsRepository).completeNextOfferStep('cod_mobile');
    await state.refresh();
    await tester.tap(find.byKey(const Key('nav_earn')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('offer_cod_mobile')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('offer_missing')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('offer_missing')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('support_form')), findsOneWidget);
    expect(find.textContaining('Call of Duty: Mobile'), findsWidgets);
    await tester.tap(find.byKey(const Key('support_send')));
    await tester.pumpAndSettle();
    final t = (await state.repo.adminTickets()).single;
    expect(t.topic, 'coins');
    expect(t.message, contains('Call of Duty: Mobile'));
  });

  testWidgets('larger text setting scales the app text', (tester) async {
    final state = await pumpApp(tester);
    double scale() =>
        MediaQuery.of(tester.element(find.text('Your balance'))).textScaler
            .scale(10);
    expect(scale(), 10);
    await state.setPref('text_large', true);
    await tester.pumpAndSettle();
    expect(scale(), closeTo(11.5, 0.01));
  });
  test('days to cash out from the weekly pace', () {
    expect(
      daysToCashout(
        balance: 10000,
        lastWeek: [0, 0, 0, 0, 0, 0, 0],
        target: 10000,
      ),
      0,
    );
    expect(
      daysToCashout(balance: 0, lastWeek: [0, 0, 0, 0, 0, 0, 0], target: 10000),
      isNull,
    );
    expect(
      daysToCashout(
        balance: 3000,
        lastWeek: [700, 700, 700, 700, 700, 700, 700],
        target: 10000,
      ),
      10,
    );
  });

  testWidgets('leaderboard switches to all time; wallet shows the ETA', (
    tester,
  ) async {
    final state = await pumpApp(tester);
    (state.repo as DemoRewardsRepository).debugCredit(500);
    await state.refresh();
    await tester.tap(find.text('Wallet'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('eta')), findsOneWidget);
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('open_leaders')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('weekly_prizes')), findsOneWidget);
    await tester.tap(find.byKey(const Key('lb_all')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('weekly_prizes')), findsNothing);
    expect(find.text('Vello legends'), findsOneWidget);
    final rows = await state.repo.allTimeLeaderboard();
    expect(rows.where((r) => r.isMe).single.coins, 500);
  });

  testWidgets('onboarding lets you switch language first', (tester) async {
    final state = await pumpApp(tester, onboarded: false);
    expect(state.locale.languageCode, 'en');
    await tester.tap(find.byKey(const Key('onb_lang')));
    await tester.pumpAndSettle();
    expect(state.locale.languageCode, 'ar');
    expect(find.text('English'), findsOneWidget);
  });
  test('greeting follows the hour', () {
    expect(greetingKey(8), 'goodMorning');
    expect(greetingKey(14), 'goodAfternoon');
    expect(greetingKey(21), 'goodEvening');
    expect(greetingKey(2), 'goodEvening');
  });

  testWidgets('owner notice shows on home and can be hidden', (tester) async {
    final state = await pumpApp(tester);
    expect(find.byKey(const Key('notice')), findsNothing);
    expect(find.byKey(const Key('greeting')), findsOneWidget);
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('open_settings')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.byKey(const Key('open_admin')), 200);
    await tester.tap(find.byKey(const Key('open_admin')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('adm_tab_tools')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('adm_notice')),
      'Maintenance at 2 AM',
    );
    await tester.tap(find.byKey(const Key('adm_notice_save')));
    await tester.pumpAndSettle();
    expect(state.config['notice'], 'Maintenance at 2 AM');
    for (var i = 0; i < 4 && find.text('Home').evaluate().isEmpty; i++) {
      await tester.pageBack();
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    expect(find.text('Maintenance at 2 AM'), findsOneWidget);
    await tester.tap(find.byKey(const Key('notice_close')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('notice')), findsNothing);
  });

  testWidgets('wallet history is grouped by day; earn tips open', (
    tester,
  ) async {
    final state = await pumpApp(tester);
    (state.repo as DemoRewardsRepository).debugCredit(50);
    await state.refresh();
    await tester.tap(find.text('Wallet'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('day_0')), findsOneWidget);
    expect(find.text('Today'), findsOneWidget);
    await tester.tap(find.byKey(const Key('nav_earn')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('How to earn more'));
    await tester.pumpAndSettle();
    expect(find.textContaining('game of the day'), findsOneWidget);
  });
  testWidgets('hide balance on home; owner activity log lists actions', (
    tester,
  ) async {
    final state = await pumpApp(tester);
    expect(find.byKey(const Key('balance_hidden')), findsNothing);
    await tester.tap(find.byKey(const Key('hide_balance')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('balance_hidden')), findsOneWidget);
    expect(state.hideBalance, isTrue);
    await tester.tap(find.byKey(const Key('hide_balance')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('balance_hidden')), findsNothing);

    await state.repo.adminStartBoost(3);
    await state.repo.adminSetNotice('Eid');
    final log = await state.repo.adminActivity();
    expect(log.map((a) => a.action), ['notice', 'boost']);
    expect(log.last.summary, 'hours: 3');
  });

  test('new achievements: weekly challenge and 100 rounds count', () async {
    final now = DateTime.utc(2026, 12, 10, 12);
    final repo = DemoRewardsRepository(clock: () => now)..gameOfDayOn = false;
    for (var i = 0; i < 30; i++) {
      final id = await repo.startGame('memory');
      await repo.finishGame(id, 20);
    }
    await repo.claimWeeklyChallenge();
    final list = await repo.achievements();
    final weekly = list.firstWhere((a) => a.id == 'weekly_1');
    expect(weekly.ready, isTrue);
    expect(list.firstWhere((a) => a.id == 'games_100').progress, 30);
    expect(await repo.claimAchievement('weekly_1'), 50);
  });
  testWidgets('daily bonus story loses its ring once claimed', (tester) async {
    await pumpApp(tester);
    StoryCircle story() =>
        tester.widget<StoryCircle>(find.byKey(const Key('story_daily')));
    expect(story().active, isTrue);
    await tester.tap(find.text('Claim'));
    await tester.pumpAndSettle();
    expect(story().active, isFalse);
  });
  test('favourites come first, each group keeps catalogue order', () {
    final ids = favouritesFirst(gamesCatalog, {
      'number_rush',
      'memory',
    }).map((g) => g.id).toList();
    expect(ids.take(2), ['memory', 'number_rush']);
    expect(ids.length, gamesCatalog.length);
    expect(ids[2], 'tap_rush');
  });

  test('cash out receipt lists id, amount, method, status and date', () {
    final w = Withdrawal(
      id: 'abc-123',
      coins: 25000,
      method: PayoutMethod.giftCard,
      destination: 'me@x.co',
      status: WithdrawalStatus.reviewing,
      createdAt: DateTime(2026, 12, 5, 9, 7),
      brand: 'Amazon',
    );
    final r = withdrawalReceipt(w, (k) => k);
    expect(r, contains('rcptId: abc-123'));
    expect(r, contains('rcptAmount: \$25.00 (25000)'));
    expect(r, contains('rcptMethod: giftCard (Amazon)'));
    expect(r, contains('rcptStatus: step_reviewing'));
    expect(r, contains('rcptDate: 2026-12-05 09:07'));
  });

  testWidgets('pin a game to the top, then read how to play it', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.tap(find.text('Games'));
    await tester.pumpAndSettle();
    final fav = find.byKey(const Key('fav_number_rush'));
    await tester.ensureVisible(fav);
    await tester.pumpAndSettle();
    await tester.tap(fav);
    await tester.pumpAndSettle();
    final rush = tester.getTopLeft(
      find.byKey(const ValueKey('tile_number_rush')),
    );
    final tap = tester.getTopLeft(find.byKey(const ValueKey('tile_tap_rush')));
    expect(rush.dy, lessThanOrEqualTo(tap.dy));
    expect(find.byKey(const Key('fav_number_rush')), findsOneWidget);
    await tester.ensureVisible(find.byKey(const ValueKey('tile_number_rush')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('tile_number_rush')));
    await tester.pumpAndSettle();
    String timeText() =>
        tester.widget<Text>(find.textContaining('Time: ')).data!;
    final before = timeText();
    await tester.tap(find.byKey(const Key('howto')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('howto_sheet')), findsOneWidget);
    // The clock is paused while the rules are open.
    await tester.pump(const Duration(seconds: 5));
    expect(timeText(), before);
    expect(find.textContaining('1 to 16 in order'), findsOneWidget);
    expect(find.textContaining('up to 300 game coins'), findsOneWidget);
    await tester.tap(find.byKey(const Key('howto_ok')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('howto_sheet')), findsNothing);
  });

  testWidgets('every game screen has a how to play button', (tester) async {
    for (final g in gamesCatalog.where((g) => g.route != null)) {
      await pumpApp(tester);
      GoRouter.of(tester.element(find.byType(Scaffold).first)).push(g.route!);
      await tester.pumpAndSettle();
      if (find.byKey(const Key('howto')).evaluate().isEmpty) {
        // Games with their own clock show the rules between rounds.
        await tester.pump(const Duration(seconds: 50));
        await tester.pumpAndSettle();
      }
      expect(find.byKey(const Key('howto')), findsOneWidget, reason: g.id);
    }
  });

  testWidgets('cash out detail copies a receipt', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String?;
        }
        return null;
      },
    );
    final state = await pumpApp(tester);
    final repo = state.repo as DemoRewardsRepository;
    repo.debugCredit(10000);
    final w = await repo.requestWithdrawal(
      coins: 10000,
      method: PayoutMethod.paypal,
      destination: 'me@x.co',
    );
    await state.refresh();
    await tester.tap(find.text('Wallet'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Withdrawals').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(Key('wd_${w.id}')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('wd_copy')));
    await tester.tap(find.byKey(const Key('wd_copy')));
    await tester.pumpAndSettle();
    expect(find.text('Receipt copied'), findsOneWidget);
    expect(copied, contains(w.id));
    expect(copied, contains('Amount: \$10.00'));
    expect(copied, contains('Method: PayPal'));
  });
  test('yesterday counts earnings of the day before only', () {
    final now = DateTime(2026, 12, 11, 9);
    LedgerEntry e(int a, CoinSource src, DateTime t) =>
        LedgerEntry(amount: a, source: src, createdAt: t);
    final h = [
      e(30, CoinSource.game, DateTime(2026, 12, 10, 8)),
      e(20, CoinSource.offer, DateTime(2026, 12, 10, 23, 59)),
      e(-10000, CoinSource.withdrawal, DateTime(2026, 12, 10, 12)),
      e(500, CoinSource.adjustment, DateTime(2026, 12, 10, 12)),
      e(99, CoinSource.game, DateTime(2026, 12, 11, 1)),
      e(77, CoinSource.game, DateTime(2026, 12, 9, 23)),
    ];
    expect(coinsYesterday(h, now), 50);
  });

  test('challenge text fills game, score and code', () {
    expect(
      challengeText(
        template: '{score} in {game}, code {code}',
        game: 'Tap Rush',
        score: 12,
        code: 'VELLO7K2',
      ),
      '12 in Tap Rush, code VELLO7K2',
    );
  });

  testWidgets('home shows yesterday recap until closed', (tester) async {
    var t = DateTime.now().subtract(const Duration(days: 1));
    final repo = DemoRewardsRepository(clock: () => t)..gameOfDayOn = false;
    repo.debugCredit(140);
    t = DateTime.now();
    await pumpApp(tester, repo: repo);
    expect(find.byKey(const Key('recap')), findsOneWidget);
    expect(find.text('You earned yesterday'), findsOneWidget);
    await tester.tap(find.byKey(const Key('recap_close')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('recap')), findsNothing);
  });

  testWidgets('after a round, challenge a friend copies score and code', (
    tester,
  ) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String?;
        }
        return null;
      },
    );
    await pumpApp(tester);
    await tester.tap(find.text('Games'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tap Rush'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    for (var i = 0; i < 7; i++) {
      await tester.tap(find.byKey(const Key('target')));
      await tester.pump();
    }
    expect(find.byKey(const Key('challenge')), findsNothing);
    await tester.pump(const Duration(seconds: 31));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('challenge')));
    await tester.pumpAndSettle();
    expect(find.text('Challenge copied, send it to a friend'), findsOneWidget);
    expect(copied, contains('I scored 7 in Tap Rush'));
    expect(copied, contains('VELLO7K2'));
  });
  test('month compare splits this month and last month', () async {
    var t = DateTime.utc(2026, 11, 20);
    final repo = DemoRewardsRepository(clock: () => t);
    repo.debugCredit(120);
    t = DateTime.utc(2026, 12, 3);
    repo.debugCredit(300);
    expect(await repo.monthCompare(), (300, 120));
  });

  testWidgets('wallet shows this month in dollars', (tester) async {
    final state = await pumpApp(tester);
    (state.repo as DemoRewardsRepository).debugCredit(300);
    await state.refresh();
    await tester.tap(find.text('Wallet'));
    await tester.pumpAndSettle();
    expect(find.text('This month \u2066\$0.30\u2069'), findsOneWidget);
  });

  testWidgets('quick offers filter; finished offers move to the end', (
    tester,
  ) async {
    final state = await pumpApp(tester);
    final repo = state.repo as DemoRewardsRepository;
    final offers = await repo.gameOffers();
    final first = offers.first;
    while (repo.completeNextOfferStep(first.id) > 0) {}
    await tester.tap(find.byKey(const Key('nav_earn')));
    await tester.pumpAndSettle();
    final list = find
        .descendant(
          of: find.byType(GameOffersList),
          matching: find.byType(Scrollable),
        )
        .first;
    // The finished offer is no longer first.
    await tester.scrollUntilVisible(
      find.text(offers[1].title).first,
      200,
      scrollable: list,
    );
    expect(
      tester.getTopLeft(find.text(offers[1].title).first).dy,
      lessThan(
        find.text(first.title).evaluate().isEmpty
            ? double.infinity
            : tester.getTopLeft(find.text(first.title).first).dy,
      ),
    );
    await tester.scrollUntilVisible(
      find.byKey(const Key('filter_quick')),
      -200,
      scrollable: list,
    );
    await tester.ensureVisible(find.byKey(const Key('filter_quick')));
    await tester.tap(find.byKey(const Key('filter_quick')));
    await tester.pumpAndSettle();
    for (final o in offers) {
      expect(
        find.text(o.title),
        o.daysToComplete <= quickOfferDays ? findsWidgets : findsNothing,
        reason: o.id,
      );
    }
  });
  test('admin note: saved trimmed, empty clears (demo)', () async {
    final repo = DemoRewardsRepository();
    await repo.adminSetNote(repo.userId, '  checked, real person ');
    expect((await repo.adminPlayer(repo.userId)).note, 'checked, real person');
    await repo.adminSetNote(repo.userId, '   ');
    expect((await repo.adminPlayer(repo.userId)).note, isNull);
    expect(
      () => repo.adminSetNote('someone-else', 'x'),
      throwsA(isA<RewardsException>()),
    );
  });

  testWidgets('owner writes a private note on a player', (tester) async {
    final state = await pumpApp(tester);
    (state.repo as DemoRewardsRepository).debugCredit(2000);
    await state.refresh();
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('open_settings')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('open_admin')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('adm_tab_players')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('adm_top_0')));
    await tester.pumpAndSettle();
    expect(find.textContaining('the player never sees it'), findsOneWidget);
    await tester.tap(find.byKey(const Key('adm_note')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('adm_note_field')),
      'watch offers',
    );
    await tester.tap(find.byKey(const Key('adm_note_save')));
    await tester.pumpAndSettle();
    expect(find.text('watch offers'), findsOneWidget);
  });
  test('weekly board resets next Monday 00:00 UTC', () {
    // Thursday 2026-12-10 12:30 UTC -> Monday 2026-12-14 00:00 UTC.
    final d = weekResetIn(DateTime.utc(2026, 12, 10, 12, 30));
    expect(d, const Duration(days: 3, hours: 11, minutes: 30));
    expect(shortDuration(d, (k) => k.substring(4).toLowerCase()), '3d 11h');
    expect(
      shortDuration(const Duration(hours: 5, minutes: 7), (k) => k[4]),
      '5H 7M',
    );
    // Monday 00:00 exactly: a full week left.
    expect(weekResetIn(DateTime.utc(2026, 12, 14)), const Duration(days: 7));
  });

  testWidgets('weekly board shows when it starts over', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('open_leaders')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Starts over in'), findsOneWidget);
  });

  testWidgets('settings can show the welcome tour again', (tester) async {
    final state = await pumpApp(tester);
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('open_settings')));
    await tester.pumpAndSettle();
    await tester.dragUntilVisible(
      find.byKey(const Key('replay_tour')),
      find.byType(ListView).last,
      const Offset(0, -300),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('replay_tour')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('replay_tour')));
    await tester.pumpAndSettle();
    expect(state.seenOnboarding, isFalse);
    expect(find.byType(OnboardingScreen), findsOneWidget);
  });
  test('spin chances match the weights and add up to 100%', () {
    final c = Economy.spinChances();
    expect(c.length, Economy.spinCoins.length);
    expect(c.first, 30);
    expect(c.last, 1);
    expect(c.fold(0.0, (a, b) => a + b), closeTo(100, 1e-9));
  });

  testWidgets('lucky spin shows the prize chances', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.byKey(const Key('story_spin')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('spin_odds')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('odds_sheet')), findsOneWidget);
    expect(find.text('30%'), findsOneWidget);
    expect(find.text('1%'), findsOneWidget);
  });

  testWidgets('home shows this week\'s rank and opens the board', (
    tester,
  ) async {
    final state = await pumpApp(tester);
    (state.repo as DemoRewardsRepository).debugCredit(500);
    await state.refresh();
    await tester.pumpAndSettle();
    final rank = find.byKey(const Key('week_rank'));
    await tester.ensureVisible(rank);
    await tester.pumpAndSettle();
    expect(find.textContaining('this week'), findsWidgets);
    await tester.tap(rank);
    await tester.pumpAndSettle();
    expect(find.text('Top players this week'), findsWidgets);
  });
  test('ledger reference hides internal markers', () {
    LedgerEntry e(String? n) => LedgerEntry(
      amount: 5,
      source: CoinSource.offer,
      createdAt: DateTime(2026),
      note: n,
    );
    expect(e(null).reference, isNull);
    expect(e('debug').reference, isNull);
    expect(e('admin').reference, isNull);
    expect(e('Minecraft').reference, 'Minecraft');
  });

  testWidgets('history row opens its detail and can go to support', (
    tester,
  ) async {
    final state = await pumpApp(tester);
    final repo = state.repo as DemoRewardsRepository;
    final offer = (await repo.gameOffers()).first;
    repo.completeNextOfferStep(offer.id);
    await state.refresh();
    await tester.tap(find.text('Wallet'));
    await tester.pumpAndSettle();
    final row = find.byKey(const Key('ledger_row')).first;
    await tester.ensureVisible(row);
    await tester.pumpAndSettle();
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('ledger_detail')), findsOneWidget);
    expect(find.text('Reference: ${offer.title}'), findsOneWidget);
    await tester.tap(find.byKey(const Key('ledger_report')));
    await tester.pumpAndSettle();
    expect(
      find.byWidgetPredicate(
        (w) =>
            w is EditableText &&
            w.controller.text.contains('reference ${offer.title}'),
      ),
      findsOneWidget,
    );
  });
  test('player card parses the public fields only', () {
    final c = PlayerCard.fromJson({
      'handle': 'noura.k',
      'avatar': 'crown',
      'joined_at': '2026-10-03T10:00:00Z',
      'total_earned': 162000,
      'games': 1800,
      'achievements': 13,
      'is_me': false,
    });
    expect(c.handle, 'noura.k');
    expect(tierFor(c.totalEarned).key, 'tier_diamond');
    expect(c.joinedAt, DateTime.utc(2026, 10, 3, 10));
  });

  testWidgets('tapping a player on the board opens their card', (tester) async {
    final state = await pumpApp(tester);
    final rows = await state.repo.weeklyLeaderboard();
    final fourth = rows[3];
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('open_leaders')));
    await tester.pumpAndSettle();
    final row = find.byKey(Key('row_${fourth.handle}'));
    await tester.ensureVisible(row);
    await tester.pumpAndSettle();
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('player_card')), findsOneWidget);
    expect(find.text(formatCoins(fourth.totalEarned)), findsWidgets);
    expect(find.text('Earned all time'), findsOneWidget);
  });
  testWidgets('hide my name on leaderboards from Security', (tester) async {
    final state = await pumpApp(tester);
    final repo = state.repo as DemoRewardsRepository;
    repo.debugCredit(300);
    await state.refresh();
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('open_settings')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('open_security')));
    await tester.tap(find.byKey(const Key('open_security')));
    await tester.pumpAndSettle();
    final tile = find.byKey(const Key('hide_on_boards'));
    await tester.ensureVisible(tile);
    await tester.pumpAndSettle();
    expect(tester.widget<SwitchListTile>(tile).value, isFalse);
    await tester.tap(tile);
    await tester.pumpAndSettle();
    expect(tester.widget<SwitchListTile>(tile).value, isTrue);
    expect((await repo.profile()).hideOnBoards, isTrue);
    final me = (await repo.weeklyLeaderboard()).firstWhere((r) => r.isMe);
    expect(me.handle, startsWith('player_'));
  });
  testWidgets('offer detail shares the game with my invite code', (
    tester,
  ) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String?;
        }
        return null;
      },
    );
    await pumpApp(tester);
    final offer = demoGameOffers.first;
    GoRouter.of(tester.element(find.byType(Scaffold).first))
        .push('/offer/${offer.id}');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('offer_share')));
    await tester.pumpAndSettle();
    expect(copied, contains('Play ${offer.title} on Vello'));
    expect(copied, contains(formatCoins(offer.totalCoins)));
    expect(copied, contains('VELLO7K2'));
  });

  testWidgets('home nudges to invite a friend once there are coins', (
    tester,
  ) async {
    final state = await pumpApp(tester);
    expect(find.byKey(const Key('invite_nudge')), findsNothing);
    (state.repo as DemoRewardsRepository).debugCredit(50);
    await state.refresh();
    await tester.pumpAndSettle();
    final nudge = find.byKey(const Key('invite_nudge'));
    await tester.ensureVisible(nudge);
    await tester.pumpAndSettle();
    await tester.tap(nudge);
    await tester.pumpAndSettle();
    expect(find.text('Invite friends'), findsWidgets);
  });

  test('odd one: right tap scores and grows the grid, wrong tap does not', () {
    final l = OddOneLogic(Random(3));
    expect(l.side, 2);
    expect(l.gap, closeTo(0.20, 1e-9));
    final wrong = (l.odd + 1) % l.tiles;
    expect(l.tap(wrong), isFalse);
    expect(l.found, 0);
    for (var i = 0; i < 3; i++) {
      expect(l.tap(l.odd), isTrue);
    }
    expect(l.found, 3);
    expect(l.side, 3);
    expect(l.gap, lessThan(0.20));
    expect(l.odd, lessThan(l.tiles));
    l.found = 100;
    expect(l.side, OddOneLogic.maxSide);
    expect(l.gap, 0.05);
  });

  testWidgets('odd one out: tapping the odd tile scores a point', (
    tester,
  ) async {
    await pumpApp(tester);
    GoRouter.of(tester.element(find.byType(Scaffold).first))
        .push('/play/odd-one');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byKey(const Key('odd_grid_2')), findsOneWidget);
    await tester.tap(find.byKey(const Key('odd_tile')));
    await tester.pump();
    expect(find.text('Score: 1'), findsOneWidget);
    final other = find.byWidgetPredicate(
      (w) =>
          w.key is ValueKey<String> &&
          (w.key! as ValueKey<String>).value.startsWith('tile_'),
    );
    await tester.tap(other.first);
    await tester.pump();
    expect(find.text('Score: 1'), findsOneWidget);
    await tester.pump(const Duration(seconds: 31));
    await tester.pumpAndSettle();
    expect(find.text('Round over'), findsOneWidget);
  });

  test('notification kinds lead to the right screen', () {
    expect(notificationTarget('cashout_paid'), '/wallet');
    expect(notificationTarget('cashout_rejected'), '/wallet');
    expect(notificationTarget('referral'), '/profile');
    expect(notificationTarget('week_prize'), '/leaderboard');
    expect(notificationTarget('support_reply'), '/help');
    expect(notificationTarget('broadcast'), isNull);
  });

  testWidgets('tapping a paid cash out message opens the wallet', (
    tester,
  ) async {
    final state = await pumpApp(tester);
    final repo = state.repo as DemoRewardsRepository;
    repo.debugCredit(10000);
    final w = await repo.requestWithdrawal(
      coins: 10000,
      method: PayoutMethod.paypal,
      destination: 'me@x.co',
    );
    await repo.adminUpdateWithdrawal(w.id, WithdrawalStatus.paid);
    await state.refresh();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('open_notifications')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('msg_go_cashout_paid')), findsOneWidget);
    await tester.tap(find.byKey(const Key('msg_cashout_paid')));
    await tester.pumpAndSettle();
    expect(find.byType(WalletScreen), findsOneWidget);
    expect(find.byType(NotificationsScreen), findsNothing);
  });

  testWidgets('long press hides an offer; undo and show hidden bring it back', (
    tester,
  ) async {
    final state = await pumpApp(tester);
    await tester.tap(find.byKey(const Key('nav_earn')));
    await tester.pumpAndSettle();
    final offers = await state.repo.gameOffers();
    final first = offers.first;
    final card = find.byKey(Key('offer_${first.id}'));
    await tester.ensureVisible(card);
    await tester.longPress(card);
    await tester.pumpAndSettle();
    expect(state.isHidden(first.id), isTrue);
    expect(card, findsNothing);
    await tester.tap(find.byKey(const Key('hide_undo')));
    await tester.pumpAndSettle();
    expect(state.isHidden(first.id), isFalse);
    await tester.ensureVisible(card);
    await tester.longPress(card);
    await tester.pumpAndSettle();
    expect(state.isHidden(first.id), isTrue);
    // Let the snack bar go so it does not cover the button.
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    final show = find.byKey(const Key('show_hidden'));
    await tester.scrollUntilVisible(
      show,
      300,
      scrollable: find
          .descendant(
            of: find.byType(GameOffersList),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(find.text('Hidden offers (1)'), findsOneWidget);
    await tester.tap(show);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      card,
      -300,
      scrollable: find
          .descendant(
            of: find.byType(GameOffersList),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.ensureVisible(card);
    await tester.pumpAndSettle();
    await tester.longPress(card);
    await tester.pumpAndSettle();
    expect(state.isHidden(first.id), isFalse);
    expect(find.byKey(const Key('show_hidden')), findsNothing);
  });

  test('activity calendar: levels, day keys and demo daily coins', () async {
    expect(activityLevel(0), 0);
    expect(activityLevel(10), 1);
    expect(activityLevel(100), 2);
    expect(activityLevel(300), 3);
    expect(activityLevel(1000), 4);
    expect(utcDayKey(DateTime.utc(2026, 3, 4, 23)), '2026-03-04');
    final repo = DemoRewardsRepository()..debugCredit(120);
    final m = await repo.dailyCoins();
    expect(m[utcDayKey(DateTime.now())], 120);
    expect(m.length, 1);
  });

  testWidgets('profile shows the activity calendar with today filled', (
    tester,
  ) async {
    final state = await pumpApp(tester);
    (state.repo as DemoRewardsRepository).debugCredit(200);
    await state.refresh();
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    final cal = find.byKey(const Key('activity_cal'));
    await tester.scrollUntilVisible(
      cal,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('1 of $activityDays days'), findsOneWidget);
    expect(find.byKey(Key('day_${utcDayKey(DateTime.now())}')), findsOneWidget);
  });

  test('email typo fix suggests the common domain', () {
    expect(suggestEmailFix('sara@gmial.com'), 'sara@gmail.com');
    expect(suggestEmailFix('Sara@hotmial.com'), 'Sara@hotmail.com');
    expect(suggestEmailFix('a@yaho.com'), 'a@yahoo.com');
    expect(suggestEmailFix('a@gmail.con'), 'a@gmail.com');
    expect(suggestEmailFix('a@gmail.com'), isNull);
    expect(suggestEmailFix('a@company.de'), isNull);
    expect(suggestEmailFix('no-at-sign'), isNull);
    expect(suggestEmailFix('a@'), isNull);
  });

  testWidgets('cash out offers to fix a mistyped email', (tester) async {
    final state = await pumpApp(tester);
    (state.repo as DemoRewardsRepository).debugCredit(10000);
    await state.refresh();
    GoRouter.of(tester.element(find.byType(Scaffold).first)).push('/withdraw');
    await tester.pumpAndSettle();
    final field = find.byKey(const Key('email'));
    await tester.ensureVisible(field);
    await tester.enterText(field, 'me@gmial.com');
    await tester.pumpAndSettle();
    final fix = find.byKey(const Key('email_fix'));
    expect(fix, findsOneWidget);
    await tester.ensureVisible(fix);
    await tester.tap(fix);
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(field).controller!.text, 'me@gmail.com');
    expect(find.byKey(const Key('email_fix')), findsNothing);
  });

  testWidgets(
    'game sounds: a right tap clicks, a wrong tap does not; off is silent',
    (tester) async {
      final sounds = <Object?>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'SystemSound.play') sounds.add(call.arguments);
          return null;
        },
      );
      final state = await pumpApp(tester);
      GoRouter.of(tester.element(find.byType(Scaffold).first))
          .push('/play/odd-one');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.byKey(const Key('odd_tile')));
      await tester.pump();
      expect(sounds, ['SystemSoundType.click']);
      final wrong = find.byWidgetPredicate(
        (w) =>
            w.key is ValueKey<String> &&
            (w.key! as ValueKey<String>).value.startsWith('tile_'),
      );
      await tester.tap(wrong.first);
      await tester.pump();
      expect(sounds.length, 1);
      await state.setPref('sounds', false);
      await tester.pump();
      await tester.tap(find.byKey(const Key('odd_tile')));
      await tester.pump();
      expect(sounds.length, 1);
      await tester.pump(const Duration(seconds: 31));
      await tester.pumpAndSettle();
    },
  );

  testWidgets('tap rush clicks on every hit when sounds are on', (
    tester,
  ) async {
    final sounds = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'SystemSound.play') sounds.add(call.arguments);
        return null;
      },
    );
    await pumpApp(tester);
    GoRouter.of(tester.element(find.byType(Scaffold).first))
        .push('/play/tap-rush');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.byKey(const Key('target')));
      await tester.pump();
    }
    expect(sounds.length, 3);
    await tester.pump(const Duration(seconds: 40));
    await tester.pumpAndSettle();
  });

  test('days to goal uses the last 7 days as the pace', () {
    final now = DateTime.utc(2026, 12, 11, 10);
    String k(int daysAgo) => utcDayKey(now.subtract(Duration(days: daysAgo)));
    expect(daysToGoal(700, {k(0): 70, k(3): 70}, now), 35);
    expect(daysToGoal(100, {k(0): 700}, now), 1);
    expect(daysToGoal(100, {k(8): 700}, now), isNull);
    expect(daysToGoal(100, {}, now), isNull);
    expect(daysToGoal(0, {}, now), 0);
  });

  testWidgets('home shows the days to the cash out goal at your pace', (
    tester,
  ) async {
    final state = await pumpApp(tester);
    (state.repo as DemoRewardsRepository).debugCredit(700);
    await state.refresh();
    await tester.pumpAndSettle();
    final left = Economy.minWithdrawCoins - 700;
    expect(
      find.text('~${(left * 7 / 700).ceil()} days at your pace'),
      findsOneWidget,
    );
  });

  testWidgets('what\'s new shows once after an update and opens the game', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'seen_onboarding': true,
      'whats_new_seen': '0.1.0',
    });
    final prefs = await SharedPreferences.getInstance();
    final state = AppState(DemoRewardsRepository(), prefs: prefs);
    expect(state.showWhatsNew, isTrue);
    state.dismissWhatsNew();
    expect(state.showWhatsNew, isFalse);
    expect(prefs.getString('whats_new_seen'), appVersion);

    SharedPreferences.setMockInitialValues({});
    final fresh = AppState(
      DemoRewardsRepository(),
      prefs: await SharedPreferences.getInstance(),
    );
    expect(fresh.showWhatsNew, isFalse);

    final shown = await pumpApp(tester);
    shown
      ..prompts = true
      ..bump();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('whats_new')), findsOneWidget);
    expect(find.text('New in $appVersion'), findsOneWidget);
    await tester.tap(find.byKey(const Key('wn_odd_one')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(OddOneScreen), findsOneWidget);
    expect(shown.showWhatsNew, isFalse);
    await tester.pump(const Duration(seconds: 31));
    await tester.pumpAndSettle();
  });
}

class _FlakyRepo extends DemoRewardsRepository {
  bool down = false;

  @override
  Future<int> balance() async {
    if (down) throw RewardsException('network');
    return super.balance();
  }
}
