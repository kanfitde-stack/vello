import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:material_ui/material_ui.dart';

import '../icons.dart';

import '../data/models.dart';
import '../l10n/strings.dart';
import '../state/app_state.dart';
import '../theme.dart';

/// Where a message leads when tapped; null for plain messages.
String? notificationTarget(String kind) => switch (kind) {
  'cashout_paid' || 'cashout_rejected' => '/wallet',
  'referral' => '/profile',
  'week_prize' => '/leaderboard',
  'support_reply' => '/help',
  _ => null,
};

/// Messages from Vello (owner broadcasts, cash out paid or rejected, friend
/// bonus) on top, then the activity feed from the ledger and withdrawals.
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  NotificationFeed? _feed;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final app = AppScope.of(context);
      try {
        final feed = await app.repo.notifications();
        if (!mounted) return;
        setState(() => _feed = feed);
        if (feed.unread > 0) {
          await app.repo.markNotificationsRead();
          app.unreadNotifs = 0;
          app.bump();
        }
      } catch (_) {
        // Activity below still works offline.
      }
    });
  }

  String _text(S s, AppNotification n) {
    final cents = (n.data['usd_cents'] as num?) ?? 0;
    final usd = '\u0024${(cents / 100).toStringAsFixed(2)}';
    return switch (n.kind) {
      'cashout_paid' => s.t('nCashoutPaid').replaceAll('{usd}', usd),
      'cashout_rejected' =>
        s
            .t('nCashoutRejected')
            .replaceAll('{usd}', usd)
            .replaceAll('{reason}', '${n.data['reason'] ?? ''}'),
      'referral' =>
        s.t('nReferral').replaceAll('{n}', '${n.data['coins'] ?? 200}'),
      'week_prize' =>
        s
            .t('nWeekPrize')
            .replaceAll('{rank}', '${n.data['rank'] ?? ''}')
            .replaceAll(
              '{n}',
              formatCoins(((n.data['coins'] as num?) ?? 0).toInt()),
            ),
      _ => n.body ?? '',
    };
  }

  void _open(String route) {
    // Tabs are switched with go, full screens are pushed on top.
    if (route == '/wallet' || route == '/profile') {
      context.go(route);
    } else {
      context.push(route);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final app = AppScope.of(context);
    final fmt = DateFormat.MMMd(s.lang).add_Hm();
    final messages = _feed?.items ?? const <AppNotification>[];
    final items = <(DateTime, Widget)>[
      for (final e in app.history.where((e) => e.amount > 0))
        (
          e.createdAt,
          ListTile(
            leading: CircleAvatar(
              backgroundColor: VelloColors.cardHigh,
              child: CoinIcon(size: 22),
            ),
            title: Text(
              s.t('notifCredit').replaceAll('{n}', formatCoins(e.amount)),
              style: const TextStyle(fontSize: 14),
            ),
            subtitle: Text(
              '${s.t(e.labelKey)}, ${fmt.format(e.createdAt)}',
              style: TextStyle(color: VelloColors.muted, fontSize: 12),
            ),
          ),
        ),
      for (final w in app.withdrawals)
        (
          w.createdAt,
          ListTile(
            leading: const CircleAvatar(
              backgroundColor: VelloColors.pink,
              child: Icon(VIcons.giftFill, color: Colors.white, size: 20),
            ),
            title: Text(
              s.t('notifWithdraw').replaceAll('{s}', s.t(w.status.name)),
              style: const TextStyle(fontSize: 14),
            ),
            subtitle: Text(
              fmt.format(w.createdAt),
              style: TextStyle(color: VelloColors.muted, fontSize: 12),
            ),
          ),
        ),
    ]..sort((a, b) => b.$1.compareTo(a.$1));

    return Scaffold(
      appBar: AppBar(title: Text(s.t('notifications'))),
      body: items.isEmpty && messages.isEmpty
          ? EmptyState(
              icon: VIcons.bell,
              text: s.t('noNotifications'),
              action: s.t('playNow'),
              onAction: () => context.go('/games'),
            )
          : ListView(
              children: [
                for (final n in messages)
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: switch (notificationTarget(n.kind)) {
                      final r? => () => _open(r),
                      null => null,
                    },
                    child: Container(
                      key: Key('msg_${n.kind}'),
                      margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: VelloColors.card,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: n.unread
                              ? VelloColors.pink
                              : Colors.transparent,
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          CircleAvatar(
                            radius: 18,
                            backgroundColor: n.kind == 'cashout_rejected'
                                ? VelloColors.cardHigh
                                : VelloColors.pink,
                            child: Icon(
                              switch (n.kind) {
                                'cashout_paid' => VIcons.checkCircleFill,
                                'cashout_rejected' => VIcons.xCircleFill,
                                'referral' => VIcons.usersThreeFill,
                                'week_prize' => VIcons.trophyFill,
                                'support_reply' => VIcons.chatCircleTextFill,
                                _ => VIcons.bell,
                              },
                              color: Colors.white,
                              size: 18,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (n.title != null ||
                                    n.kind == 'support_reply')
                                  Text(
                                    n.title ?? s.t('nSupportReply'),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                Text(_text(s, n)),
                                const SizedBox(height: 4),
                                Text(
                                  fmt.format(n.createdAt.toLocal()),
                                  style: TextStyle(
                                    color: VelloColors.muted,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (notificationTarget(n.kind) != null)
                            Padding(
                              padding: const EdgeInsetsDirectional.only(
                                start: 8,
                                top: 8,
                              ),
                              child: Icon(
                                Directionality.of(context) == TextDirection.rtl
                                    ? VIcons.caretLeftBold
                                    : VIcons.caretRightBold,
                                key: Key('msg_go_${n.kind}'),
                                color: VelloColors.muted,
                                size: 16,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                if (messages.isNotEmpty) const SizedBox(height: 8),
                for (final i in items) i.$2,
              ],
            ),
    );
  }
}
