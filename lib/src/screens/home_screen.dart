import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../data/economy.dart';
import '../data/rewards_repository.dart';
import '../l10n/strings.dart';
import '../state/app_state.dart';
import '../theme.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final app = AppScope.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(s.t('appName')),
        actions: [
          TextButton(
            onPressed: app.toggleLocale,
            child: Text(s.t('language'), style: const TextStyle(color: Colors.white)),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: app.refresh,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          if (app.repo is DemoRewardsRepository)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(s.t('demoMode'),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.grey.shade700)),
            ),
          _BalanceCard(coins: app.balance),
          const SizedBox(height: 16),
          const _DailyBonusCard(),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(
                child: _Shortcut(
                    icon: Icons.sports_esports_rounded,
                    label: s.t('games'),
                    onTap: () => context.go('/games'))),
            const SizedBox(width: 12),
            Expanded(
                child: _Shortcut(
                    icon: Icons.quiz_rounded,
                    label: s.t('surveys'),
                    onTap: () => context.go('/earn'))),
            const SizedBox(width: 12),
            Expanded(
                child: _Shortcut(
                    icon: Icons.local_offer_rounded,
                    label: s.t('offers'),
                    onTap: () => context.go('/earn'))),
          ]),
        ]),
      ),
    );
  }
}

class _BalanceCard extends StatelessWidget {
  const _BalanceCard({required this.coins});
  final int coins;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
            colors: [VelloColors.violet, VelloColors.violetDark]),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(s.t('balance'), style: const TextStyle(color: Colors.white70)),
        const SizedBox(height: 8),
        CoinAmount(coins, size: 32, color: Colors.white),
        const SizedBox(height: 4),
        Text('≈ \$${Economy.coinsToUsd(coins).toStringAsFixed(2)}',
            style: const TextStyle(color: Colors.white70)),
        const SizedBox(height: 16),
        FilledButton(
            onPressed: () => context.push('/withdraw'),
            child: Text(s.t('withdraw'))),
      ]),
    );
  }
}

class _DailyBonusCard extends StatefulWidget {
  const _DailyBonusCard();
  @override
  State<_DailyBonusCard> createState() => _DailyBonusCardState();
}

class _DailyBonusCardState extends State<_DailyBonusCard> {
  bool _claimedNow = false;

  Future<void> _claim() async {
    final s = S.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final got = await AppScope.of(context).run((r) => r.claimDailyBonus());
    setState(() => _claimedNow = true);
    messenger.showSnackBar(SnackBar(
        content: Text(got > 0 ? '+$got ${s.t('coins')}' : s.t('claimed'))));
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Card(
      child: ListTile(
        leading: const Icon(Icons.card_giftcard_rounded, color: VelloColors.violet),
        title: Text(s.t('dailyBonus')),
        subtitle: CoinAmount(Economy.dailyBonus, size: 14),
        trailing: FilledButton(
          onPressed: _claimedNow ? null : _claim,
          child: Text(s.t('claim')),
        ),
      ),
    );
  }
}

class _Shortcut extends StatelessWidget {
  const _Shortcut({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 20),
          child: Column(children: [
            Icon(icon, size: 32, color: VelloColors.violet),
            const SizedBox(height: 8),
            Text(label),
          ]),
        ),
      ),
    );
  }
}
