import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../data/economy.dart';
import '../data/models.dart';
import '../l10n/strings.dart';
import '../state/app_state.dart';
import '../theme.dart';

class WalletScreen extends StatelessWidget {
  const WalletScreen({super.key});

  static const _sourceIcons = {
    CoinSource.game: (Icons.sports_esports_rounded, Color(0xFFFF5A36)),
    CoinSource.survey: (Icons.ballot_rounded, Color(0xFF0FB5C9)),
    CoinSource.offer: (Icons.rocket_launch_rounded, Color(0xFF6C3BFF)),
    CoinSource.ad: (Icons.play_circle_fill_rounded, Color(0xFFFF9500)),
    CoinSource.daily: (Icons.card_giftcard_rounded, VelloColors.pink),
    CoinSource.referral: (Icons.group_add_rounded, Color(0xFF00B37E)),
    CoinSource.withdrawal: (Icons.redeem_rounded, Color(0xFF3A3A3C)),
    CoinSource.adjustment: (Icons.tune_rounded, Color(0xFF3A3A3C)),
  };

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final app = AppScope.of(context);
    final date = DateFormat.yMMMd(s.lang).add_Hm();
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(title: Text(s.t('wallet'))),
        body: NestedScrollView(
          headerSliverBuilder: (context, _) => [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
                child: Column(
                  children: [
                    Text(
                      s.t('balance'),
                      style: const TextStyle(color: VelloColors.muted),
                    ),
                    const SizedBox(height: 4),
                    CoinAmount(app.balance, size: 36, weight: FontWeight.w900),
                    Text(
                      '≈ \$${Economy.coinsToUsd(app.balance).toStringAsFixed(2)}',
                      style: const TextStyle(
                        color: VelloColors.muted,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: () => context.push('/withdraw'),
                        child: Text(s.t('withdraw')),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: TabBar(
                tabs: [
                  Tab(text: s.t('history')),
                  Tab(text: s.t('withdrawals')),
                ],
              ),
            ),
          ],
          body: TabBarView(
            children: [
              _list(
                s,
                app.history.map((e) {
                  final (icon, color) = _sourceIcons[e.source]!;
                  return ListTile(
                    leading: AppIcon(icon, color: color, size: 40),
                    title: Text(
                      s.t('src_${e.source.name}'),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      date.format(e.createdAt),
                      style: const TextStyle(
                        color: VelloColors.muted,
                        fontSize: 12,
                      ),
                    ),
                    trailing: Text(
                      '${e.amount > 0 ? '+' : ''}${formatCoins(e.amount)}',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                        color: e.amount >= 0
                            ? VelloColors.green
                            : VelloColors.text,
                      ),
                    ),
                  );
                }),
              ),
              _list(
                s,
                app.withdrawals.map(
                  (w) => ListTile(
                    leading: const AppIcon(
                      Icons.redeem_rounded,
                      color: VelloColors.pink,
                      size: 40,
                    ),
                    title: Text(
                      '${_brandLabel(w, s)} · \$${Economy.coinsToUsd(w.coins).toStringAsFixed(2)}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      w.rejectReason == null
                          ? date.format(w.createdAt)
                          : '${date.format(w.createdAt)}\n${w.rejectReason}',
                      style: const TextStyle(
                        color: VelloColors.muted,
                        fontSize: 12,
                      ),
                    ),
                    trailing: WithdrawalStatusChip(w.status),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _brandLabel(Withdrawal w, S s) {
    for (final r in rewardOptions) {
      if (r.brand == w.brand) return r.label;
    }
    return w.method == PayoutMethod.paypal ? s.t('paypal') : s.t('giftCard');
  }

  Widget _list(S s, Iterable<Widget> items) {
    final list = items.toList();
    if (list.isEmpty) {
      return Center(
        child: Text(
          s.t('empty'),
          style: const TextStyle(color: VelloColors.muted),
        ),
      );
    }
    return ListView(padding: EdgeInsets.zero, children: list);
  }
}

class WithdrawalStatusChip extends StatelessWidget {
  const WithdrawalStatusChip(this.status, {super.key});
  final WithdrawalStatus status;

  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      WithdrawalStatus.pending ||
      WithdrawalStatus.reviewing => VelloColors.gold,
      WithdrawalStatus.approved || WithdrawalStatus.paid => VelloColors.green,
      WithdrawalStatus.rejected => VelloColors.pink,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        S.of(context).t(status.name),
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w700,
          fontSize: 12,
        ),
      ),
    );
  }
}
