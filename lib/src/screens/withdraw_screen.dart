import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:material_ui/material_ui.dart';

import '../icons.dart';

import '../data/economy.dart';
import '../data/models.dart';
import '../l10n/strings.dart';
import '../state/app_state.dart';
import '../theme.dart';
import 'support_sheet.dart';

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

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_email.text.isEmpty) {
      _email.text = AppScope.of(context).lastEmail ?? '';
    }
  }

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
    final sure = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        key: const Key('confirm_cashout'),
        backgroundColor: VelloColors.card,
        title: Text(s.t('confirmCashout')),
        content: Text(
          s
              .t('confirmCashoutBody')
              .replaceAll('{usd}', '\u0024$_usd ${_reward.label}')
              .replaceAll('{coins}', formatCoins(_coins))
              .replaceAll('{to}', email),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(s.t('cancel')),
          ),
          FilledButton(
            key: const Key('confirm_cashout_yes'),
            onPressed: () => Navigator.pop(c, true),
            child: Text(s.t('send')),
          ),
        ],
      ),
    );
    if (sure != true || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await AppScope.of(context).run(
        (r) => r.requestWithdrawal(
          coins: _coins,
          method: _reward.method,
          destination: email,
          brand: _reward.brand,
        ),
      );
      if (!mounted) return;
      AppScope.of(context).setLastEmail(email);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(s.t('requestSent'))));
      if (AppScope.of(context).shouldAskRating) await askRating(context);
      if (mounted) context.pop();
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
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Row(
            children: [
              Text(s.t('balance'), style: TextStyle(color: VelloColors.muted)),
              const Spacer(),
              CoinAmount(balance, size: 18, weight: FontWeight.w900),
            ],
          ),
          SectionHeader(
            s.t('chooseReward'),
            padding: const EdgeInsets.only(top: 22, bottom: 10),
          ),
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
          SectionHeader(
            s.t('chooseAmount'),
            padding: const EdgeInsets.only(top: 22, bottom: 10),
          ),
          Row(
            children: [
              for (final usd in rewardAmountsUsd)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: GestureDetector(
                      key: Key('amount_$usd'),
                      onTap: () => setState(() => _usd = usd),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        decoration: BoxDecoration(
                          color: usd == _usd
                              ? VelloColors.text
                              : VelloColors.card,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: VelloColors.line,
                            width: 0.5,
                          ),
                        ),
                        child: Column(
                          children: [
                            Text(
                              '\$$usd',
                              style: TextStyle(
                                fontWeight: FontWeight.w900,
                                fontSize: 18,
                                color: usd == _usd
                                    ? VelloColors.bg
                                    : VelloColors.text,
                              ),
                            ),
                            FittedBox(
                              child: Text(
                                formatCoins(usd * Economy.coinsPerUsd),
                                style: TextStyle(
                                  fontSize: 11,
                                  color: usd == _usd
                                      ? VelloColors.bg.withValues(alpha: 0.6)
                                      : VelloColors.muted,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          if (enough)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(
                s
                    .t('balanceAfter')
                    .replaceAll('{n}', formatCoins(balance - _coins)),
                key: const Key('balance_after'),
                style: TextStyle(color: VelloColors.muted, fontSize: 12),
              ),
            ),
          const SizedBox(height: 20),
          TextField(
            key: const Key('email'),
            controller: _email,
            onChanged: (_) => setState(() {}),
            keyboardType: TextInputType.emailAddress,
            decoration: InputDecoration(
              labelText: _reward.method == PayoutMethod.paypal
                  ? s.t('paypalEmail')
                  : s.t('giftEmail'),
              prefixIcon: const Icon(VIcons.at),
            ),
          ),
          if (suggestEmailFix(_email.text) case final fix?)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                key: const Key('email_fix'),
                onPressed: () => setState(() {
                  _email.text = fix;
                  _email.selection = TextSelection.collapsed(
                    offset: fix.length,
                  );
                }),
                icon: const Icon(VIcons.pencilSimple, size: 18),
                style: TextButton.styleFrom(
                  foregroundColor: VelloColors.cyan,
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                ),
                label: Text(
                  s.t('didYouMean').replaceAll('{email}', '\u2066$fix\u2069'),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(
              _error!,
              key: const Key('error'),
              style: const TextStyle(
                color: VelloColors.pink,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          const SizedBox(height: 20),
          SizedBox(
            height: 50,
            child: FilledButton(
              key: const Key('submit'),
              onPressed: _busy || !enough ? null : _submit,
              child: Text(
                enough
                    ? '${s.t('redeem')} \$$_usd ${_reward.label}'
                    : s
                          .t('needMore')
                          .replaceAll('{n}', formatCoins(_coins - balance)),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            s.t('payoutNote'),
            textAlign: TextAlign.center,
            style: TextStyle(color: VelloColors.muted, fontSize: 12),
          ),
          const RecentPayouts(),
        ],
      ),
    );
  }
}

class _RewardTile extends StatelessWidget {
  const _RewardTile({
    super.key,
    required this.option,
    required this.selected,
    required this.onTap,
  });
  final RewardOption option;
  final bool selected;
  final VoidCallback onTap;

  static const _colors = {
    'paypal': Color(0xFF0070E0),
    'amazon': Color(0xFFFF9900),
    'google_play': Color(0xFF01875F),
    'apple': Color(0xFF3A3A3C),
    'steam': Color(0xFF1B2838),
    'visa': Color(0xFF1A1F71),
  };

  static const _icons = {
    'paypal': VIcons.walletFill,
    'amazon': VIcons.handbagFill,
    'google_play': VIcons.playFill,
    'apple': VIcons.musicNoteFill,
    'steam': VIcons.gameControllerFill,
    'visa': VIcons.creditCardFill,
  };

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        decoration: BoxDecoration(
          color: VelloColors.card,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? VelloColors.text : VelloColors.line,
            width: selected ? 1.5 : 0.5,
          ),
        ),
        padding: const EdgeInsets.all(8),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AppIcon(
              _icons[option.brand]!,
              color: _colors[option.brand]!,
              size: 44,
            ),
            const SizedBox(height: 8),
            Text(
              option.label,
              textAlign: TextAlign.center,
              maxLines: 2,
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Recently paid": shows that cash outs really go out. Hidden when empty
/// or when the list can't load.
class RecentPayouts extends StatelessWidget {
  const RecentPayouts({super.key});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final app = AppScope.of(context);
    final when = DateFormat.MMMd(s.lang).add_Hm();
    return FutureBuilder<List<RecentPayout>>(
      future: app.repo.recentPayouts().catchError((_) => <RecentPayout>[]),
      builder: (context, snap) {
        final rows = snap.data ?? const <RecentPayout>[];
        if (rows.isEmpty) return const SizedBox.shrink();
        return Column(
          key: const Key('recent_payouts'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionHeader(
              s.t('recentlyPaid'),
              padding: const EdgeInsets.only(top: 28, bottom: 8),
            ),
            for (final r in rows)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    Avatar(r.avatar, size: 34),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '‎${r.name}',
                            textDirection: TextDirection.ltr,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                            ),
                          ),
                          Text(
                            '${_label(r, s)} · ${when.format(r.paidAt.toLocal())}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: VelloColors.muted,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      '\$${(r.usdCents / 100).toStringAsFixed(r.usdCents % 100 == 0 ? 0 : 2)}',
                      textDirection: TextDirection.ltr,
                      style: TextStyle(
                        color: VelloColors.green,
                        fontWeight: FontWeight.w900,
                        fontSize: 16,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }

  String _label(RecentPayout r, S s) {
    for (final o in rewardOptions) {
      if (o.brand == r.brand) return o.label;
    }
    return r.method == PayoutMethod.paypal ? s.t('paypal') : s.t('giftCard');
  }
}
