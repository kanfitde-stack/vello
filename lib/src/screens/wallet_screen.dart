import 'package:flutter/services.dart';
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

class WalletScreen extends StatefulWidget {
  const WalletScreen({super.key});

  @override
  State<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends State<WalletScreen> {
  /// History filter: null = all sources.
  CoinSource? _filter;

  static const sourceIcons = {
    CoinSource.game: (VIcons.gameControllerFill, Color(0xFFFF5A36)),
    CoinSource.survey: (VIcons.clipboardTextFill, Color(0xFF0FB5C9)),
    CoinSource.offer: (VIcons.rocketLaunchFill, Color(0xFF6C3BFF)),
    CoinSource.ad: (VIcons.playCircleFill, Color(0xFFFF9500)),
    CoinSource.daily: (VIcons.giftFill, VelloColors.pink),
    CoinSource.referral: (VIcons.usersThreeFill, Color(0xFF00B37E)),
    CoinSource.withdrawal: (VIcons.giftFill, Color(0xFF3A3A3C)),
    CoinSource.adjustment: (VIcons.slidersHorizontal, Color(0xFF3A3A3C)),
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
        body: RefreshIndicator(
          key: const Key('wallet_refresh'),
          color: VelloColors.pink,
          onRefresh: app.refresh,
          notificationPredicate: (n) => n.depth <= 1,
          child: NestedScrollView(
            headerSliverBuilder: (context, _) => [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
                  child: Column(
                    children: [
                      Text(
                        s.t('balance'),
                        style: TextStyle(color: VelloColors.muted),
                      ),
                      const SizedBox(height: 4),
                      CoinAmount(
                        app.balance,
                        size: 36,
                        weight: FontWeight.w900,
                      ),
                      Text(
                        '≈ \$${Economy.coinsToUsd(app.balance).toStringAsFixed(2)}',
                        style: TextStyle(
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
                      _Eta(app),
                      const _WeekCompare(),
                      const _MonthLine(),
                      const SizedBox(height: 20),
                      EarningsChart(
                        days: earningsByDay(app.history, DateTime.now()),
                      ),
                      const _Breakdown(),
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
                Column(
                  children: [
                    _filters(s, app.history),
                    Expanded(
                      child: _list(
                        s,
                        empty: EmptyState(
                          icon: VIcons.gameControllerFill,
                          text: s.t('emptyHistory'),
                          action: s.t('playNow'),
                          onAction: () => context.go('/games'),
                        ),
                        withDayHeaders(
                          s,
                          app.history
                              .where(
                                (e) => _filter == null || e.source == _filter,
                              )
                              .toList(),
                          (e) {
                            final (icon, color) = sourceIcons[e.source]!;
                            return ListTile(
                              key: const Key('ledger_row'),
                              onTap: () => showLedgerDetail(context, e),
                              leading: AppIcon(icon, color: color, size: 40),
                              title: Text(
                                s.t(e.labelKey),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              subtitle: Text(
                                date.format(e.createdAt),
                                style: TextStyle(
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
                          },
                        ),
                      ),
                    ),
                  ],
                ),
                _list(
                  s,
                  empty: EmptyState(
                    icon: VIcons.giftFill,
                    text: s.t('emptyWithdrawals'),
                    action: s.t('openStore'),
                    onAction: () => context.push('/withdraw'),
                  ),
                  app.withdrawals.map(
                    (w) => ListTile(
                      key: Key('wd_${w.id}'),
                      onTap: () => showWithdrawalDetail(context, w),
                      leading: const AppIcon(
                        VIcons.giftFill,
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
                            : '${date.format(w.createdAt)}\n${w.rejectReason == cancelledByPlayer ? s.t('cancelledByYou') : w.rejectReason}',
                        style: TextStyle(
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
      ),
    );
  }

  /// One chip per source that appears in the history, plus "All".
  Widget _filters(S s, List<LedgerEntry> history) {
    final present = {for (final e in history) e.source};
    if (present.length < 2) return const SizedBox.shrink();
    Widget chip(CoinSource? src, String label) => Padding(
      padding: const EdgeInsets.only(right: 6),
      child: ChoiceChip(
        key: Key('filter_${src?.name ?? 'all'}'),
        label: Text(label),
        selected: _filter == src,
        showCheckmark: false,
        selectedColor: VelloColors.text,
        labelStyle: TextStyle(
          color: _filter == src ? VelloColors.bg : VelloColors.text,
          fontWeight: FontWeight.w700,
        ),
        onSelected: (_) => setState(() => _filter = src),
      ),
    );
    return SizedBox(
      height: 52,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        children: [
          chip(null, s.t('all')),
          for (final src in CoinSource.values)
            if (present.contains(src)) chip(src, s.t('src_${src.name}')),
        ],
      ),
    );
  }

  String _brandLabel(Withdrawal w, S s) {
    for (final r in rewardOptions) {
      if (r.brand == w.brand) return r.label;
    }
    return w.method == PayoutMethod.paypal ? s.t('paypal') : s.t('giftCard');
  }

  Widget _list(S s, Iterable<Widget> items, {required Widget empty}) {
    final list = items.toList();
    if (list.isEmpty) return empty;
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

/// Coins earned per day for the last week: one pink bar per day, today on
/// the end. Tap a bar to read its value; today's is shown by default.
class EarningsChart extends StatefulWidget {
  const EarningsChart({super.key, required this.days});

  /// 7 values, oldest first.
  final List<int> days;

  @override
  State<EarningsChart> createState() => _EarningsChartState();
}

class _EarningsChartState extends State<EarningsChart> {
  int _selected = 6;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final days = widget.days;
    final top = days.fold(0, (a, b) => a > b ? a : b);
    final total = days.fold(0, (a, b) => a + b);
    final today = DateTime.now();
    final dayName = DateFormat.E(s.lang);
    const chartH = 72.0;
    return Column(
      key: const Key('earnings_chart'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              s.t('last7'),
              style: TextStyle(color: VelloColors.muted, fontSize: 13),
            ),
            const Spacer(),
            CoinAmount(total, size: 14, weight: FontWeight.w800),
          ],
        ),
        const SizedBox(height: 10),
        Directionality(
          // Time runs left to right in both languages.
          textDirection: TextDirection.ltr,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var i = 0; i < 7; i++)
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => setState(() => _selected = i),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: Column(
                        children: [
                          SizedBox(
                            height: 16,
                            child: i == _selected && days[i] > 0
                                ? FittedBox(
                                    child: Text(
                                      formatCoins(days[i]),
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                        color: VelloColors.text,
                                      ),
                                    ),
                                  )
                                : null,
                          ),
                          Container(
                            height: chartH,
                            alignment: Alignment.bottomCenter,
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 400),
                              curve: Curves.easeOutCubic,
                              height: top == 0
                                  ? 2
                                  : (days[i] / top * chartH).clamp(2, chartH),
                              decoration: BoxDecoration(
                                color: days[i] == 0
                                    ? VelloColors.line
                                    : (i == _selected
                                          ? VelloColors.pink
                                          : VelloColors.pink.withValues(
                                              alpha: 0.45,
                                            )),
                                borderRadius: const BorderRadius.vertical(
                                  top: Radius.circular(4),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            dayName.format(
                              today.subtract(Duration(days: 6 - i)),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.clip,
                            style: TextStyle(
                              fontSize: 10,
                              color: i == 6
                                  ? VelloColors.text
                                  : VelloColors.muted,
                              fontWeight: i == 6
                                  ? FontWeight.w800
                                  : FontWeight.w400,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Bottom sheet with where a cash out is: requested, in review, approved,
/// sent (or rejected with the reason).
Future<void> showWithdrawalDetail(BuildContext context, Withdrawal w) {
  final s = S.of(context);
  final date = DateFormat.yMMMd(s.lang).add_Hm();
  final rejected = w.status == WithdrawalStatus.rejected;
  final order = [
    WithdrawalStatus.pending,
    WithdrawalStatus.reviewing,
    WithdrawalStatus.approved,
    WithdrawalStatus.paid,
  ];
  final reached = rejected ? 0 : order.indexOf(w.status);
  final steps = [
    for (var i = 0; i < order.length; i++)
      (s.t('step_${order[i].name}'), i <= reached),
    if (rejected) (s.t('step_rejected'), true),
  ];
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: VelloColors.card,
    builder: (c) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
        child: Column(
          key: const Key('wd_detail'),
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '\u0024${Economy.coinsToUsd(w.coins).toStringAsFixed(2)}',
                    style: const TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                WithdrawalStatusChip(w.status),
              ],
            ),
            Text(
              '${w.destination}, ${date.format(w.createdAt)}',
              style: TextStyle(color: VelloColors.muted, fontSize: 13),
            ),
            const SizedBox(height: 18),
            for (var i = 0; i < steps.length; i++)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Column(
                    children: [
                      Container(
                        width: 14,
                        height: 14,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: steps[i].$2
                              ? (rejected && i == steps.length - 1
                                    ? VelloColors.pink
                                    : VelloColors.green)
                              : VelloColors.cardHigh,
                        ),
                      ),
                      if (i < steps.length - 1)
                        Container(
                          width: 2,
                          height: 26,
                          color: steps[i + 1].$2
                              ? VelloColors.green
                              : VelloColors.cardHigh,
                        ),
                    ],
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      steps[i].$1,
                      style: TextStyle(
                        fontWeight: steps[i].$2
                            ? FontWeight.w700
                            : FontWeight.w400,
                        color: steps[i].$2
                            ? VelloColors.text
                            : VelloColors.muted,
                      ),
                    ),
                  ),
                ],
              ),
            if (w.rejectReason != null) ...[
              const SizedBox(height: 8),
              Text(
                w.rejectReason == cancelledByPlayer
                    ? s.t('cancelledByYou')
                    : w.rejectReason!,
                style: TextStyle(color: VelloColors.muted),
              ),
            ],
            const SizedBox(height: 8),
            TextButton.icon(
              key: const Key('wd_copy'),
              onPressed: () async {
                final messenger = ScaffoldMessenger.of(context);
                await Clipboard.setData(
                  ClipboardData(text: withdrawalReceipt(w, s.t)),
                );
                messenger.showSnackBar(
                  SnackBar(content: Text(s.t('receiptCopied'))),
                );
              },
              icon: const Icon(VIcons.copyFill, size: 16),
              label: Text(s.t('copyReceipt')),
            ),
            if (w.status == WithdrawalStatus.pending) ...[
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  key: const Key('wd_cancel'),
                  onPressed: () async {
                    final app = AppScope.of(context);
                    final messenger = ScaffoldMessenger.of(context);
                    final sure = await showDialog<bool>(
                      context: context,
                      builder: (c) => AlertDialog(
                        backgroundColor: VelloColors.card,
                        title: Text(s.t('cancelRequestQ')),
                        content: Text(s.t('cancelRequestBody')),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(c, false),
                            child: Text(s.t('keepRequest')),
                          ),
                          FilledButton(
                            key: const Key('wd_cancel_yes'),
                            onPressed: () => Navigator.pop(c, true),
                            child: Text(s.t('cancelRequest')),
                          ),
                        ],
                      ),
                    );
                    if (sure != true || !context.mounted) return;
                    Navigator.pop(context);
                    try {
                      final back = await app.run(
                        (r) => r.cancelWithdrawal(w.id),
                      );
                      messenger.showSnackBar(
                        SnackBar(
                          content: Text(
                            s
                                .t('requestCancelled')
                                .replaceAll('{n}', formatCoins(back)),
                          ),
                        ),
                      );
                    } catch (e) {
                      messenger.showSnackBar(
                        SnackBar(content: Text(s.error(e))),
                      );
                    }
                  },
                  child: Text(s.t('cancelRequest')),
                ),
              ),
            ],
            const SizedBox(height: 12),
            Text(
              s.t(rejected ? 'wdRefunded' : 'wdEta'),
              style: TextStyle(color: VelloColors.muted, fontSize: 12),
            ),
          ],
        ),
      ),
    ),
  );
}

/// "About N days to your first cash out" from the last 7 days' pace.
class _Eta extends StatelessWidget {
  const _Eta(this.app);
  final AppState app;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final days = daysToCashout(
      balance: app.balance,
      lastWeek: earningsByDay(app.history, DateTime.now()),
      target: Economy.minWithdrawCoins,
    );
    if (days == null || days == 0) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Text(
        s.t('etaCashout').replaceAll('{n}', '$days'),
        key: const Key('eta'),
        textAlign: TextAlign.center,
        style: TextStyle(color: VelloColors.muted, fontSize: 13),
      ),
    );
  }
}

/// One history row in full: amount, exact time, reference, and a shortcut
/// to support with the details filled in.
Future<void> showLedgerDetail(BuildContext context, LedgerEntry e) {
  final s = S.of(context);
  final when = DateFormat.yMMMMd(s.lang)
      .add_Hms()
      .format(e.createdAt.toLocal());
  final (icon, color) = _WalletScreenState.sourceIcons[e.source]!;
  final ref = e.reference;
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: VelloColors.card,
    builder: (c) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
        child: Column(
          key: const Key('ledger_detail'),
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                AppIcon(icon, color: color, size: 44),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    s.t(e.labelKey),
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Text(
                  '${e.amount > 0 ? '+' : ''}${formatCoins(e.amount)}',
                  textDirection: TextDirection.ltr,
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    color: e.amount >= 0 ? VelloColors.green : VelloColors.text,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(when, style: TextStyle(color: VelloColors.muted)),
            if (ref != null) ...[
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${s.t('rcptRef')}: $ref',
                      key: const Key('ledger_ref'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: VelloColors.muted, fontSize: 12),
                    ),
                  ),
                  IconButton(
                    key: const Key('ledger_copy'),
                    tooltip: s.t('copy'),
                    icon: const Icon(VIcons.copyFill, size: 16),
                    onPressed: () =>
                        Clipboard.setData(ClipboardData(text: ref)),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                key: const Key('ledger_report'),
                onPressed: () {
                  Navigator.pop(c);
                  showSupportForm(
                    context,
                    topic: 'coins',
                    text: s
                        .t('ledgerReportText')
                        .replaceAll('{what}', s.t(e.labelKey))
                        .replaceAll('{n}', formatCoins(e.amount))
                        .replaceAll('{when}', when)
                        .replaceAll('{ref}', ref ?? '-'),
                  );
                },
                child: Text(s.t('ledgerReport')),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Rows grouped under "Today", "Yesterday" or the date.
Iterable<Widget> withDayHeaders(
  S s,
  List<LedgerEntry> entries,
  Widget Function(LedgerEntry e) row,
) sync* {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  String? last;
  for (final e in entries) {
    final t = e.createdAt.toLocal();
    final day = DateTime(t.year, t.month, t.day);
    final diff = today.difference(day).inDays;
    final label = diff == 0
        ? s.t('today')
        : diff == 1
        ? s.t('yesterday')
        : DateFormat.MMMMd(s.lang).format(day);
    if (label != last) {
      last = label;
      yield Padding(
        key: Key('day_$diff'),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
        child: Text(
          label,
          style: TextStyle(
            color: VelloColors.muted,
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
      );
    }
    yield row(e);
  }
}

/// "Where your coins come from": one thin stacked bar for the last 30 days,
/// with a legend that names every source and its coins.
class _Breakdown extends StatelessWidget {
  const _Breakdown();

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final app = AppScope.of(context);
    return FutureBuilder<List<(CoinSource, int)>>(
      key: ValueKey(app.balance),
      future: app.repo.earningsBreakdown().catchError(
        (_) => <(CoinSource, int)>[],
      ),
      builder: (context, snap) {
        final rows = snap.data ?? const <(CoinSource, int)>[];
        final total = rows.fold(0, (a, r) => a + r.$2);
        if (total == 0) return const SizedBox.shrink();
        return Padding(
          key: const Key('breakdown'),
          padding: const EdgeInsets.only(top: 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                s.t('coinsFrom'),
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: SizedBox(
                  height: 10,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final (i, (src, coins)) in rows.indexed) ...[
                        if (i > 0) const SizedBox(width: 2),
                        Expanded(
                          flex: (coins * 1000 ~/ total).clamp(8, 1000),
                          child: ColoredBox(
                            color: _WalletScreenState.sourceIcons[src]!.$2,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 14,
                runSpacing: 6,
                children: [
                  for (final (src, coins) in rows)
                    Row(
                      key: Key('bd_${src.name}'),
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: _WalletScreenState.sourceIcons[src]!.$2,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          s.t('src_${src.name}'),
                          style: TextStyle(
                            color: VelloColors.muted,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '${(coins * 100 / total).round()}%',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

/// "This week 1,200 · up 25% on last week".
/// This month's coins in dollars, with last month for reference.
class _MonthLine extends StatelessWidget {
  const _MonthLine();

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final app = AppScope.of(context);
    return FutureBuilder<(int, int)>(
      key: ValueKey(app.balance),
      future: app.repo.monthCompare().catchError((_) => (0, 0)),
      builder: (context, snap) {
        final (now, before) = snap.data ?? (0, 0);
        if (now == 0 && before == 0) return const SizedBox.shrink();
        // LTR isolate keeps "$0.15" from flipping to "0.15$" in Arabic.
        String usd(int c) =>
            '\u2066\u0024${Economy.coinsToUsd(c).toStringAsFixed(2)}\u2069';
        return Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            s
                .t(before > 0 ? 'monthLine' : 'monthLineFirst')
                .replaceAll('{now}', usd(now))
                .replaceAll('{before}', usd(before)),
            key: const Key('month_line'),
            textAlign: TextAlign.center,
            style: TextStyle(color: VelloColors.muted, fontSize: 12),
          ),
        );
      },
    );
  }
}

class _WeekCompare extends StatelessWidget {
  const _WeekCompare();

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final app = AppScope.of(context);
    return FutureBuilder<(int, int)>(
      key: ValueKey(app.balance),
      future: app.repo.weekCompare().catchError((_) => (0, 0)),
      builder: (context, snap) {
        final (now, before) = snap.data ?? (0, 0);
        if (now == 0 && before == 0) return const SizedBox.shrink();
        final pct = weekChangePercent(now, before);
        final up = pct != null && pct >= 0;
        return Padding(
          key: const Key('week_compare'),
          padding: const EdgeInsets.only(top: 14),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                s.t('thisWeekCoins').replaceAll('{n}', formatCoins(now)),
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (pct != null) ...[
                const SizedBox(width: 8),
                Container(
                  key: const Key('week_pct'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: (up ? VelloColors.green : VelloColors.pink)
                        .withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    s
                        .t(up ? 'weekUp' : 'weekDown')
                        .replaceAll('{p}', '${pct.abs()}'),
                    style: TextStyle(
                      color: up ? VelloColors.green : VelloColors.pink,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
