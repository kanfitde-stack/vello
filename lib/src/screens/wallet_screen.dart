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

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final app = AppScope.of(context);
    final date = DateFormat.yMMMd(s.lang).add_Hm();
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(s.t('wallet')),
          bottom: TabBar(
            tabs: [Tab(text: s.t('history')), Tab(text: s.t('withdrawals'))],
          ),
        ),
        body: Column(children: [
          ListTile(
            title: Text(s.t('balance')),
            subtitle: Text('≈ \$${Economy.coinsToUsd(app.balance).toStringAsFixed(2)}'),
            leading: CoinAmount(app.balance, size: 22),
            trailing: FilledButton(
                onPressed: () => context.push('/withdraw'),
                child: Text(s.t('withdraw'))),
          ),
          Expanded(
            child: TabBarView(children: [
              _list(s, app.history.map((e) => ListTile(
                    title: Text(s.t('src_${e.source.name}')),
                    subtitle: Text(date.format(e.createdAt)),
                    trailing: Text(
                      '${e.amount > 0 ? '+' : ''}${e.amount}',
                      style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: e.amount >= 0 ? Colors.green.shade700 : Colors.red.shade700),
                    ),
                  ))),
              _list(s, app.withdrawals.map((w) => ListTile(
                    title: Text(
                        '${_brandLabel(w, s)} · \$${Economy.coinsToUsd(w.coins).toStringAsFixed(2)}'),
                    subtitle: Text(w.rejectReason == null
                        ? date.format(w.createdAt)
                        : '${date.format(w.createdAt)}\n${w.rejectReason}'),
                    trailing: WithdrawalStatusChip(w.status),
                  ))),
            ]),
          ),
        ]),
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
    if (list.isEmpty) return Center(child: Text(s.t('empty')));
    return ListView(children: list);
  }
}

class WithdrawalStatusChip extends StatelessWidget {
  const WithdrawalStatusChip(this.status, {super.key});
  final WithdrawalStatus status;

  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      WithdrawalStatus.pending || WithdrawalStatus.reviewing => Colors.orange,
      WithdrawalStatus.approved || WithdrawalStatus.paid => Colors.green,
      WithdrawalStatus.rejected => Colors.red,
    };
    return Chip(
      label: Text(S.of(context).t(status.name)),
      backgroundColor: color.withValues(alpha: 0.15),
      side: BorderSide.none,
    );
  }
}
