import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/strings.dart';
import '../state/app_state.dart';
import '../theme.dart';

/// Activity feed built from the ledger and withdrawals (Instagram-style).
class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final app = AppScope.of(context);
    final fmt = DateFormat.MMMd(s.lang).add_Hm();
    final items = <(DateTime, Widget)>[
      for (final e in app.history.where((e) => e.amount > 0))
        (
          e.createdAt,
          ListTile(
            leading: const CircleAvatar(
              backgroundColor: VelloColors.cardHigh,
              child: CoinIcon(size: 22),
            ),
            title: Text(
              s.t('notifCredit').replaceAll('{n}', formatCoins(e.amount)),
              style: const TextStyle(fontSize: 14),
            ),
            subtitle: Text(
              '${s.t('src_${e.source.name}')} · ${fmt.format(e.createdAt)}',
              style: const TextStyle(color: VelloColors.muted, fontSize: 12),
            ),
          ),
        ),
      for (final w in app.withdrawals)
        (
          w.createdAt,
          ListTile(
            leading: const CircleAvatar(
              backgroundColor: VelloColors.pink,
              child: Icon(Icons.redeem_rounded, color: Colors.white, size: 20),
            ),
            title: Text(
              s.t('notifWithdraw').replaceAll('{s}', s.t(w.status.name)),
              style: const TextStyle(fontSize: 14),
            ),
            subtitle: Text(
              fmt.format(w.createdAt),
              style: const TextStyle(color: VelloColors.muted, fontSize: 12),
            ),
          ),
        ),
    ]..sort((a, b) => b.$1.compareTo(a.$1));

    return Scaffold(
      appBar: AppBar(title: Text(s.t('notifications'))),
      body: items.isEmpty
          ? Center(
              child: Text(
                s.t('noNotifications'),
                style: const TextStyle(color: VelloColors.muted),
              ),
            )
          : ListView(children: [for (final i in items) i.$2]),
    );
  }
}
