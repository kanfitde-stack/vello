import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vello/src/app.dart';
import 'package:vello/src/data/rewards_repository.dart';
import 'package:vello/src/games/memory_screen.dart';
import 'package:vello/src/state/app_state.dart';

Future<AppState> pumpApp(WidgetTester tester, {bool onboarded = true}) async {
  // Phone-sized screen (390 x 1000 logical pixels).
  tester.view.physicalSize = const Size(1170, 3000);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final state = AppState(DemoRewardsRepository(), seenOnboarding: onboarded);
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

  testWidgets('earn tab credits a demo survey and wallet lists it', (tester) async {
    final state = await pumpApp(tester);
    await tester.tap(find.byKey(const Key('nav_earn')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('+150'));
    await tester.pumpAndSettle();
    expect(state.balance, 150);

    await tester.tap(find.text('Wallet'));
    await tester.pumpAndSettle();
    expect(find.text('Survey'), findsOneWidget);
  });

  testWidgets('rewards store validates email and balance, then submits', (tester) async {
    final state = await pumpApp(tester);
    (state.repo as DemoRewardsRepository).simulatePostback(
        (await state.repo.earnTasks()).firstWhere((t) => t.id == 'o1'));
    await state.refresh();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Withdraw'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('submit')));
    await tester.pumpAndSettle();
    expect(find.text('Enter a valid email'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('email')), 'me@example.com');
    await tester.tap(find.byKey(const Key('amount_5')));
    await tester.pumpAndSettle();
    expect(find.text('You need 3,800 more coins'), findsOneWidget);

    await tester.tap(find.byKey(const Key('reward_amazon')));
    await tester.tap(find.byKey(const Key('amount_1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('submit')));
    await tester.pumpAndSettle();
    expect(state.balance, 200);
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

  testWidgets('profile shows invite code and applies a friend code', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(find.text('VELLO7K2'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('ref_input')), 'VELLO7K2');
    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();
    expect(find.text('Invalid code'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('ref_input')), 'friend01');
    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();
    expect(find.text('Code applied'), findsOneWidget);
  });
}
