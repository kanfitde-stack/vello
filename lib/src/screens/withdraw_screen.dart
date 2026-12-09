import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../data/economy.dart';
import '../data/models.dart';
import '../l10n/strings.dart';
import '../state/app_state.dart';
import '../theme.dart';

/// Rewards store: pick a brand and an amount, enter the email, request.
class WithdrawScreen extends StatefulWidget {
  const WithdrawScreen({super.key});
  @override
  State<WithdrawScreen> createState() => _WithdrawScreenState();
}

class _WithdrawScreenState extends State<WithdrawScreen> {
  RewardOption _reward = rewardOptions.first;
  int _usd = rewardAmountsUsd.first;
  final _email = TextEditingController();
  String? _error;
  bool _busy = false;

  int get _coins => _usd * Economy.coinsPerUsd;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final s = S.of(context);
    final email = _email.text.trim();
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      setState(() => _error = s.t('err_bad_destination'));
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await AppScope.of(context).run((r) => r.requestWithdrawal(
          coins: _coins,
          method: _reward.method,
          destination: email,
          brand: _reward.brand));
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(s.t('requestSent'))));
      context.pop();
    } catch (e) {
      setState(() => _error = s.error(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final balance = AppScope.of(context).balance;
    final enough = balance >= _coins;
    return Scaffold(
      appBar: AppBar(title: Text(s.t('rewardsStore'))),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(children: [
              Text(s.t('balance'), style: const TextStyle(color: VelloColors.muted)),
              const Spacer(),
              CoinAmount(balance, size: 20),
            ]),
          ),
        ),
        SectionHeader(s.t('chooseReward')),
        GridView.count(
          crossAxisCount: 3,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 0.95,
          children: [
            for (final r in rewardOptions)
              _RewardTile(
                key: Key('reward_${r.brand}'),
                option: r,
                selected: r == _reward,
                onTap: () => setState(() => _reward = r),
              ),
          ],
        ),
        SectionHeader(s.t('chooseAmount')),
        Wrap(spacing: 10, runSpacing: 10, children: [
          for (final usd in rewardAmountsUsd)
            ChoiceChip(
              key: Key('amount_$usd'),
              label: Column(mainAxisSize: MainAxisSize.min, children: [
                Text('\$$usd', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                CoinAmount(usd * Economy.coinsPerUsd, size: 11),
              ]),
              selected: usd == _usd,
              onSelected: (_) => setState(() => _usd = usd),
              selectedColor: VelloColors.violet,
              backgroundColor: VelloColors.card,
              side: BorderSide.none,
              showCheckmark: false,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            ),
        ]),
        const SizedBox(height: 20),
        TextField(
          key: const Key('email'),
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          decoration: InputDecoration(
            labelText: _reward.method == PayoutMethod.paypal
                ? s.t('paypalEmail')
                : s.t('giftEmail'),
            prefixIcon: const Icon(Icons.alternate_email_rounded),
          ),
        ),
        if (_error != null) ...[
          const SizedBox(height: 12),
          Text(_error!, key: const Key('error'), style: const TextStyle(color: VelloColors.pink)),
        ],
        const SizedBox(height: 20),
        FilledButton(
          key: const Key('submit'),
          onPressed: _busy || !enough ? null : _submit,
          child: Text(enough
              ? '${s.t('redeem')} \$$_usd ${_reward.label}'
              : s.t('needMore').replaceAll('{n}', '${_coins - balance}')),
        ),
        const SizedBox(height: 10),
        Text(s.t('payoutNote'),
            textAlign: TextAlign.center,
            style: const TextStyle(color: VelloColors.muted, fontSize: 12)),
      ]),
    );
  }
}

class _RewardTile extends StatelessWidget {
  const _RewardTile({super.key, required this.option, required this.selected, required this.onTap});
  final RewardOption option;
  final bool selected;
  final VoidCallback onTap;

  static const _colors = {
    'paypal': [Color(0xFF1F8FFF), Color(0xFF003087)],
    'amazon': [Color(0xFFFFA41C), Color(0xFF232F3E)],
    'google_play': [Color(0xFF34A853), Color(0xFF1A73E8)],
    'apple': [Color(0xFFB8B8C8), Color(0xFF3A3A48)],
    'steam': [Color(0xFF66C0F4), Color(0xFF1B2838)],
    'visa': [Color(0xFFF7B600), Color(0xFF1A1F71)],
  };

  static const _icons = {
    'paypal': Icons.account_balance_wallet_rounded,
    'amazon': Icons.shopping_bag_rounded,
    'google_play': Icons.play_arrow_rounded,
    'apple': Icons.music_note_rounded,
    'steam': Icons.sports_esports_rounded,
    'visa': Icons.credit_card_rounded,
  };

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        decoration: BoxDecoration(
          color: VelloColors.card,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
              color: selected ? VelloColors.gold : Colors.transparent, width: 2),
        ),
        padding: const EdgeInsets.all(8),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          GradientIcon(_icons[option.brand]!, colors: _colors[option.brand]!, size: 44),
          const SizedBox(height: 8),
          Text(option.label,
              textAlign: TextAlign.center,
              maxLines: 2,
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
        ]),
      ),
    );
  }
}
