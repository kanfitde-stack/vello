import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/models.dart';
import '../icons.dart';
import '../l10n/strings.dart';
import '../state/app_state.dart';
import '../theme.dart';
import 'wallet_screen.dart' show WithdrawalStatusChip;

/// Owner panel: what cash outs are waiting, who asked, where their coins came
/// from, and buttons to mark them paid or reject them. Only accounts in the
/// server's `admins` table can open it; the server checks every call.
class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key});

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  String _filter = 'open';
  late Future<(AdminStats, List<AdminWithdrawal>)> _data;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _data = _load();
  }

  Future<(AdminStats, List<AdminWithdrawal>)> _load() async {
    final repo = AppScope.of(context).repo;
    final r = await Future.wait([
      repo.adminStats(),
      repo.adminWithdrawals(status: _filter),
    ]);
    return (r[0] as AdminStats, r[1] as List<AdminWithdrawal>);
  }

  void _reload() => setState(() {
    _data = _load();
  });

  Future<void> _act(Future<void> Function() action, String doneKey) async {
    final s = S.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await action();
      messenger.showSnackBar(SnackBar(content: Text(s.t(doneKey))));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(s.error(e))));
    }
    if (mounted) _reload();
  }

  Future<void> _markPaid(AdminWithdrawal w) async {
    final s = S.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(s.t('admPaidQ')),
        content: Text(
          s
              .t('admPaidBody')
              .replaceAll('{usd}', _usd(w.usdCents))
              .replaceAll('{to}', w.destination),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(s.t('cancel')),
          ),
          FilledButton(
            key: const Key('adm_paid_confirm'),
            onPressed: () => Navigator.pop(c, true),
            child: Text(s.t('admMarkPaid')),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final app = AppScope.of(context);
    await _act(
      () =>
          app.run((r) => r.adminUpdateWithdrawal(w.id, WithdrawalStatus.paid)),
      'admDonePaid',
    );
  }

  Future<void> _reject(AdminWithdrawal w) async {
    final s = S.of(context);
    final ctrl = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(s.t('admRejectQ')),
        content: TextField(
          key: const Key('adm_reason'),
          controller: ctrl,
          autofocus: true,
          decoration: InputDecoration(hintText: s.t('admReasonHint')),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: Text(s.t('cancel')),
          ),
          FilledButton(
            key: const Key('adm_reject_confirm'),
            onPressed: () => Navigator.pop(c, ctrl.text.trim()),
            child: Text(s.t('admReject')),
          ),
        ],
      ),
    );
    if (reason == null || reason.isEmpty || !mounted) return;
    final app = AppScope.of(context);
    await _act(
      () => app.run(
        (r) => r.adminUpdateWithdrawal(
          w.id,
          WithdrawalStatus.rejected,
          reason: reason,
        ),
      ),
      'admDoneRejected',
    );
  }

  Future<void> _more(AdminWithdrawal w, String choice) async {
    final repo = AppScope.of(context).repo;
    switch (choice) {
      case 'reviewing':
        await _act(
          () => repo.adminUpdateWithdrawal(w.id, WithdrawalStatus.reviewing),
          'admDoneSaved',
        );
      case 'approved':
        await _act(
          () => repo.adminUpdateWithdrawal(w.id, WithdrawalStatus.approved),
          'admDoneSaved',
        );
      case 'ban':
        await _act(
          () => repo.adminSetBanned(w.userId, !w.isBanned),
          'admDoneSaved',
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(s.t('admTitle'))),
      body: FutureBuilder<(AdminStats, List<AdminWithdrawal>)>(
        future: _data,
        builder: (context, snap) {
          if (snap.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(s.error(snap.error!), textAlign: TextAlign.center),
              ),
            );
          }
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final (stats, list) = snap.data!;
          return RefreshIndicator(
            color: VelloColors.pink,
            onRefresh: () async => _reload(),
            child: ListView(
              padding: const EdgeInsets.only(bottom: 32),
              children: [
                _StatsBlock(stats),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                  child: SegmentedButton<String>(
                    key: const Key('adm_filter'),
                    showSelectedIcon: false,
                    style: SegmentedButton.styleFrom(
                      selectedBackgroundColor: VelloColors.pink,
                      selectedForegroundColor: Colors.white,
                    ),
                    segments: [
                      for (final f in const ['open', 'paid', 'rejected'])
                        ButtonSegment(value: f, label: Text(s.t('admF_$f'))),
                    ],
                    selected: {_filter},
                    onSelectionChanged: (v) {
                      _filter = v.first;
                      _reload();
                    },
                  ),
                ),
                if (list.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(40),
                    child: Text(
                      s.t(_filter == 'open' ? 'admEmptyOpen' : 'admEmpty'),
                      textAlign: TextAlign.center,
                      style: TextStyle(color: VelloColors.muted),
                    ),
                  ),
                for (final w in list)
                  _RequestCard(
                    w,
                    onPaid: () => _markPaid(w),
                    onReject: () => _reject(w),
                    onMore: (c) => _more(w, c),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

String _usd(int cents) => '\$${(cents / 100).toStringAsFixed(2)}';

String _num(int n) {
  final str = n.abs().toString();
  final b = StringBuffer(n < 0 ? '-' : '');
  for (var i = 0; i < str.length; i++) {
    if (i > 0 && (str.length - i) % 3 == 0) b.write(',');
    b.write(str[i]);
  }
  return b.toString();
}

class _StatsBlock extends StatelessWidget {
  const _StatsBlock(this.st);
  final AdminStats st;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    Widget cell(String label, String value) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
          ),
          Text(label, style: TextStyle(color: VelloColors.muted, fontSize: 12)),
        ],
      ),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            s.t('admToPay'),
            style: TextStyle(color: VelloColors.muted, fontSize: 13),
          ),
          Text(
            _usd(st.pendingCents),
            key: const Key('adm_pending_usd'),
            style: const TextStyle(
              fontSize: 44,
              height: 1.1,
              fontWeight: FontWeight.w900,
            ),
          ),
          Text(
            s.t('admRequests').replaceAll('{n}', '${st.pendingCount}'),
            style: TextStyle(color: VelloColors.muted, fontSize: 13),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              cell(s.t('admUsers'), _num(st.users)),
              cell(s.t('admNewToday'), _num(st.newToday)),
              cell(s.t('admActive'), _num(st.activeToday)),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              cell(s.t('admCoinsToday'), _num(st.coinsToday)),
              cell(s.t('admOwed'), _usd(st.coinsOutstanding ~/ 10)),
              cell(s.t('admPaidTotal'), _usd(st.paidCents)),
            ],
          ),
        ],
      ),
    );
  }
}

class _RequestCard extends StatelessWidget {
  const _RequestCard(
    this.w, {
    required this.onPaid,
    required this.onReject,
    required this.onMore,
  });
  final AdminWithdrawal w;
  final VoidCallback onPaid;
  final VoidCallback onReject;
  final void Function(String) onMore;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final brand = rewardOptions
        .where((o) => o.brand == (w.brand ?? 'paypal'))
        .map((o) => o.label)
        .firstOrNull;
    final earned = w.earnedBySource.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return Container(
      key: const Key('adm_row'),
      margin: const EdgeInsets.fromLTRB(16, 6, 16, 6),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: VelloColors.card,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '@${w.handle}',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    Text(
                      '${brand ?? w.brand ?? ''}, ${s.t('admDays').replaceAll('{n}', '${w.accountDays}')}',
                      style: TextStyle(color: VelloColors.muted, fontSize: 12),
                    ),
                  ],
                ),
              ),
              Text(
                _usd(w.usdCents),
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          // Where to send it, one tap to copy.
          InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () {
              Clipboard.setData(ClipboardData(text: w.destination));
              ScaffoldMessenger.of(context)
                  .showSnackBar(SnackBar(content: Text(s.t('copied'))));
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: VelloColors.bg,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      w.destination,
                      textDirection: TextDirection.ltr,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Icon(VIcons.copyFill, size: 16, color: VelloColors.muted),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            earned.isEmpty
                ? s.t('admNoEarnings')
                : earned
                      .map((e) => '${s.t('src_${e.key}')} ${_num(e.value)}')
                      .join(', '),
            style: TextStyle(color: VelloColors.muted, fontSize: 12),
          ),
          if (w.paidBefore > 0)
            Text(
              s.t('admPaidBefore').replaceAll('{n}', '${w.paidBefore}'),
              style: TextStyle(color: VelloColors.muted, fontSize: 12),
            ),
          if (w.flags.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final f in w.flags)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: VelloColors.pink.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      s
                          .t('admFlag_$f')
                          .replaceAll('{n}', '${w.sameDestinationUsers}'),
                      style: const TextStyle(
                        color: VelloColors.pink,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          if (w.isFinal)
            Row(
              children: [
                WithdrawalStatusChip(w.status),
                if (w.rejectReason != null) ...[
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      w.rejectReason!,
                      style: TextStyle(color: VelloColors.muted, fontSize: 12),
                    ),
                  ),
                ],
              ],
            )
          else
            Row(
              children: [
                Expanded(
                  child: FilledButton(
                    key: const Key('adm_paid'),
                    onPressed: onPaid,
                    child: Text(s.t('admMarkPaid')),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(
                    key: const Key('adm_reject'),
                    onPressed: onReject,
                    child: Text(s.t('admReject')),
                  ),
                ),
                PopupMenuButton<String>(
                  key: const Key('adm_more'),
                  onSelected: onMore,
                  icon: Icon(VIcons.dotsThreeBold, color: VelloColors.muted),
                  itemBuilder: (_) => [
                    if (w.status == WithdrawalStatus.pending)
                      PopupMenuItem(
                        value: 'reviewing',
                        child: Text(s.t('admReviewing')),
                      ),
                    if (w.status != WithdrawalStatus.approved)
                      PopupMenuItem(
                        value: 'approved',
                        child: Text(s.t('admApprove')),
                      ),
                    PopupMenuItem(
                      value: 'ban',
                      child: Text(
                        s.t(w.isBanned ? 'admUnban' : 'admBan'),
                        style: const TextStyle(color: VelloColors.pink),
                      ),
                    ),
                  ],
                ),
              ],
            ),
        ],
      ),
    );
  }
}
