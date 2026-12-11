import 'package:flutter/services.dart';
import 'package:intl/intl.dart' hide TextDirection;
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
    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppBar(
          title: Text(s.t('admTitle')),
          bottom: TabBar(
            tabs: [
              Tab(key: const Key('adm_tab_cash'), text: s.t('admTabCash')),
              Tab(
                key: const Key('adm_tab_players'),
                text: s.t('admTabPlayers'),
              ),
              Tab(
                key: const Key('adm_tab_support'),
                text: s.t('admTabSupport'),
              ),
              Tab(key: const Key('adm_tab_tools'), text: s.t('admTabTools')),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _cashouts(s),
            const _PlayersTab(),
            const _SupportTab(),
            const _ToolsTab(),
          ],
        ),
      ),
    );
  }

  Widget _cashouts(S s) {
    return FutureBuilder<(AdminStats, List<AdminWithdrawal>)>(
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
              const _DailyChart(),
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
              if (list.isNotEmpty)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: TextButton.icon(
                      key: const Key('adm_copy_tsv'),
                      onPressed: () async {
                        final messenger = ScaffoldMessenger.of(context);
                        await Clipboard.setData(
                          ClipboardData(text: withdrawalsTsv(list)),
                        );
                        messenger.showSnackBar(
                          SnackBar(content: Text(s.t('admCopied'))),
                        );
                      },
                      icon: const Icon(VIcons.copyFill, size: 16),
                      label: Text(s.t('admCopyTsv')),
                    ),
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

// ------------------------------------------------------------------ players

class _PlayersTab extends StatefulWidget {
  const _PlayersTab();

  @override
  State<_PlayersTab> createState() => _PlayersTabState();
}

class _PlayersTabState extends State<_PlayersTab>
    with AutomaticKeepAliveClientMixin {
  final _q = TextEditingController();
  Future<List<AdminPlayer>>? _results;

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  void _search() {
    final repo = AppScope.of(context).repo;
    setState(() {
      _results = repo.adminFindPlayers(_q.text);
    });
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final s = S.of(context);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        TextField(
          key: const Key('adm_search'),
          controller: _q,
          textInputAction: TextInputAction.search,
          onSubmitted: (_) => _search(),
          decoration: InputDecoration(
            hintText: s.t('admSearchHint'),
            prefixIcon: const Icon(VIcons.magnifyingGlass),
          ),
        ),
        const SizedBox(height: 12),
        if (_results == null) const _TopEarners(),
        if (_results != null)
          FutureBuilder<List<AdminPlayer>>(
            future: _results,
            builder: (context, snap) {
              if (snap.hasError) return Text(s.error(snap.error!));
              final list = snap.data;
              if (list == null) {
                return const Center(child: CircularProgressIndicator());
              }
              if (list.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    s.t('admNoPlayers'),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: VelloColors.muted),
                  ),
                );
              }
              return Column(
                children: [
                  for (final p in list)
                    ListTile(
                      key: const Key('adm_player'),
                      contentPadding: EdgeInsets.zero,
                      leading: const Avatar(null),
                      title: Text(
                        '@${p.handle}',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        '${p.email ?? ''}\n${s.t('admDays').replaceAll('{n}', '${p.accountDays}')}',
                        style: TextStyle(
                          color: VelloColors.muted,
                          fontSize: 12,
                        ),
                      ),
                      isThreeLine: true,
                      trailing: CoinAmount(p.balance, size: 14),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => AdminPlayerScreen(userId: p.userId),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
      ],
    );
  }
}

/// Today's top earners, shown before any search. Big days get a flag.
class _TopEarners extends StatelessWidget {
  const _TopEarners();

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final app = AppScope.of(context);
    return FutureBuilder<List<AdminPlayer>>(
      future: app.repo.adminTopEarners(),
      builder: (context, snap) {
        if (snap.hasError) return Text(s.error(snap.error!));
        final list = snap.data;
        if (list == null) {
          return const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        return Column(
          key: const Key('adm_top'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionHeader(
              s.t('admTopToday'),
              padding: const EdgeInsets.only(top: 4, bottom: 4),
            ),
            if (list.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Text(
                  s.t('admTopNone'),
                  style: TextStyle(color: VelloColors.muted),
                ),
              ),
            for (final (i, p) in list.indexed)
              ListTile(
                key: Key('adm_top_$i'),
                contentPadding: EdgeInsets.zero,
                leading: SizedBox(
                  width: 28,
                  child: Text(
                    '${i + 1}',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: VelloColors.muted,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                title: Row(
                  children: [
                    Flexible(
                      child: Text(
                        '‎@${p.handle}',
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    if (p.flagged) ...[
                      const SizedBox(width: 6),
                      Icon(
                        VIcons.flagFill,
                        key: Key('adm_flag_$i'),
                        size: 14,
                        color: VelloColors.pink,
                        semanticLabel: s.t('admFlagged'),
                      ),
                    ],
                    if (p.isBanned) ...[
                      const SizedBox(width: 6),
                      Text(
                        s.t('admFlag_banned'),
                        style: const TextStyle(
                          color: VelloColors.pink,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ],
                ),
                subtitle: Text(
                  s
                      .t('admTopSub')
                      .replaceAll('{g}', '${p.games}')
                      .replaceAll('{d}', '${p.accountDays}'),
                  style: TextStyle(color: VelloColors.muted, fontSize: 12),
                ),
                trailing: CoinAmount(p.todayCoins, size: 14),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => AdminPlayerScreen(userId: p.userId),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// One player: balance, recent coins, and owner actions.
class AdminPlayerScreen extends StatefulWidget {
  const AdminPlayerScreen({super.key, required this.userId});
  final String userId;

  @override
  State<AdminPlayerScreen> createState() => _AdminPlayerScreenState();
}

class _AdminPlayerScreenState extends State<AdminPlayerScreen> {
  late Future<AdminPlayer> _p;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _p = AppScope.of(context).repo.adminPlayer(widget.userId);
  }

  void _reload() {
    final repo = AppScope.of(context).repo;
    setState(() {
      _p = repo.adminPlayer(widget.userId);
    });
  }

  Future<void> _adjust() async {
    final s = S.of(context);
    final app = AppScope.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final amount = TextEditingController();
    final reason = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(s.t('admAdjust')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              key: const Key('adm_adj_amount'),
              controller: amount,
              keyboardType: const TextInputType.numberWithOptions(signed: true),
              decoration: InputDecoration(hintText: s.t('admAdjustHint')),
            ),
            const SizedBox(height: 8),
            TextField(
              key: const Key('adm_adj_reason'),
              controller: reason,
              decoration: InputDecoration(hintText: s.t('admReasonPrivate')),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(s.t('cancel')),
          ),
          FilledButton(
            key: const Key('adm_adj_save'),
            onPressed: () => Navigator.pop(c, true),
            child: Text(s.t('save')),
          ),
        ],
      ),
    );
    final n = int.tryParse(amount.text.trim());
    if (ok != true || n == null) return;
    try {
      await app.run((r) => r.adminAdjustCoins(widget.userId, n, reason.text));
      messenger.showSnackBar(SnackBar(content: Text(s.t('admDoneSaved'))));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(s.error(e))));
    }
    if (mounted) _reload();
  }

  Future<void> _editNote(AdminPlayer p) async {
    final s = S.of(context);
    final repo = AppScope.of(context).repo;
    final messenger = ScaffoldMessenger.of(context);
    final text = TextEditingController(text: p.note ?? '');
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(s.t('admNote')),
        content: TextField(
          key: const Key('adm_note_field'),
          controller: text,
          maxLines: 4,
          maxLength: 1000,
          decoration: InputDecoration(hintText: s.t('admNoteHint')),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(s.t('cancel')),
          ),
          FilledButton(
            key: const Key('adm_note_save'),
            onPressed: () => Navigator.pop(c, true),
            child: Text(s.t('save')),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await repo.adminSetNote(p.userId, text.text);
      messenger.showSnackBar(SnackBar(content: Text(s.t('admDoneSaved'))));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(s.error(e))));
    }
    if (mounted) _reload();
  }

  Future<void> _ban(AdminPlayer p) async {
    final s = S.of(context);
    final repo = AppScope.of(context).repo;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await repo.adminSetBanned(p.userId, !p.isBanned);
      messenger.showSnackBar(SnackBar(content: Text(s.t('admDoneSaved'))));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(s.error(e))));
    }
    if (mounted) _reload();
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final date = DateFormat.MMMd(s.lang).add_Hm();
    return Scaffold(
      appBar: AppBar(title: Text(s.t('admPlayer'))),
      body: FutureBuilder<AdminPlayer>(
        future: _p,
        builder: (context, snap) {
          if (snap.hasError) return Center(child: Text(s.error(snap.error!)));
          final p = snap.data;
          if (p == null) {
            return const Center(child: CircularProgressIndicator());
          }
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                '@${p.handle}',
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                ),
              ),
              if (p.email != null)
                Text(p.email!, style: TextStyle(color: VelloColors.muted)),
              const SizedBox(height: 12),
              Row(
                children: [
                  CoinAmount(p.balance, size: 26, weight: FontWeight.w900),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      '${s.t('gamesPlayed')}: ${p.games}',
                      textAlign: TextAlign.end,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: VelloColors.muted),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: FilledButton(
                      key: const Key('adm_adjust'),
                      onPressed: _adjust,
                      child: Text(s.t('admAdjust')),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => _ban(p),
                      child: Text(s.t(p.isBanned ? 'admUnban' : 'admBan')),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Material(
                color: VelloColors.card,
                borderRadius: BorderRadius.circular(12),
                child: InkWell(
                  key: const Key('adm_note'),
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => _editNote(p),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          VIcons.notePencil,
                          size: 18,
                          color: VelloColors.muted,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            p.note ?? s.t('admNoteEmpty'),
                            style: TextStyle(
                              color: p.note == null
                                  ? VelloColors.muted
                                  : VelloColors.text,
                              height: 1.35,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              for (final e in p.ledger)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: Text(s.t(e.labelKey)),
                  subtitle: Text(
                    date.format(e.createdAt.toLocal()),
                    style: TextStyle(color: VelloColors.muted, fontSize: 11),
                  ),
                  trailing: Text(
                    '${e.amount > 0 ? '+' : ''}${formatCoins(e.amount)}',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: e.amount > 0
                          ? VelloColors.green
                          : VelloColors.text,
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

// ------------------------------------------------------------------ tools

class _ToolsTab extends StatefulWidget {
  const _ToolsTab();

  @override
  State<_ToolsTab> createState() => _ToolsTabState();
}

class _ToolsTabState extends State<_ToolsTab>
    with AutomaticKeepAliveClientMixin {
  final _title = TextEditingController();
  final _body = TextEditingController();
  final _code = TextEditingController();
  final _coins = TextEditingController(text: '100');
  final _uses = TextEditingController(text: '100');
  final _days = TextEditingController(text: '7');
  final _minV = TextEditingController();
  final _latestV = TextEditingController();
  final _notice = TextEditingController();
  Future<List<PromoCode>>? _promos;

  @override
  bool get wantKeepAlive => true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final app = AppScope.of(context);
    _promos ??= app.repo.adminPromos();
    if (_minV.text.isEmpty) {
      _minV.text = app.config['min_version'] ?? '0.0.0';
      _latestV.text = app.config['latest_version'] ?? '0.0.0';
    }
  }

  @override
  void dispose() {
    for (final c in [
      _title,
      _body,
      _code,
      _coins,
      _uses,
      _days,
      _minV,
      _latestV,
      _notice,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _do(Future<void> Function() f, String doneKey) async {
    final s = S.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await f();
      messenger.showSnackBar(SnackBar(content: Text(s.t(doneKey))));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(s.error(e))));
    }
  }

  Widget _section(String title, List<Widget> children) => Padding(
    padding: const EdgeInsets.only(bottom: 22),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          title,
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 10),
        ...children,
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final s = S.of(context);
    final app = AppScope.of(context);
    final repo = app.repo;
    final boostOn = boostActive(app.config, DateTime.now());
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _section(s.t('admBoost'), [
          Text(
            s.t('admBoostSub'),
            style: TextStyle(color: VelloColors.muted, fontSize: 13),
          ),
          const SizedBox(height: 10),
          if (boostOn)
            OutlinedButton(
              key: const Key('adm_boost_stop'),
              onPressed: () => _do(() async {
                await repo.adminStopBoost();
                await app.loadConfig();
              }, 'admBoostStopped'),
              child: Text(s.t('admBoostStop')),
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final h in [1, 3, 6, 24])
                  FilledButton.tonal(
                    key: Key('adm_boost_$h'),
                    onPressed: () => _do(() async {
                      await repo.adminStartBoost(h);
                      await app.loadConfig();
                    }, 'admBoostStarted'),
                    child: Text(s.t('admBoostHours').replaceAll('{n}', '$h')),
                  ),
              ],
            ),
        ]),
        _section(s.t('admActivity'), [
          OutlinedButton.icon(
            key: const Key('adm_activity'),
            onPressed: () => showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              backgroundColor: VelloColors.bg,
              builder: (_) => const _ActivitySheet(),
            ),
            icon: const Icon(VIcons.fileText, size: 18),
            label: Text(s.t('admActivityOpen')),
          ),
        ]),
        _section(s.t('admNotice'), [
          Text(
            (app.config['notice'] ?? '').isEmpty
                ? s.t('admNoticeNone')
                : '${s.t('admNoticeNow')} ${app.config['notice']}',
            style: TextStyle(color: VelloColors.muted, fontSize: 13),
          ),
          TextField(
            key: const Key('adm_notice'),
            controller: _notice,
            maxLength: 200,
            maxLines: 2,
            decoration: InputDecoration(hintText: s.t('admNoticeHint')),
          ),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  key: const Key('adm_notice_save'),
                  onPressed: () => _do(() async {
                    await repo.adminSetNotice(_notice.text);
                    _notice.clear();
                    await app.loadConfig();
                  }, 'admDoneSaved'),
                  child: Text(s.t('admNoticeShow')),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton(
                key: const Key('adm_notice_clear'),
                onPressed: () => _do(() async {
                  await repo.adminSetNotice('');
                  await app.loadConfig();
                }, 'admDoneSaved'),
                child: Text(s.t('admNoticeHide')),
              ),
            ],
          ),
        ]),
        _section(s.t('admBroadcast'), [
          TextField(
            key: const Key('adm_bc_title'),
            controller: _title,
            maxLength: 80,
            decoration: InputDecoration(hintText: s.t('admBcTitle')),
          ),
          TextField(
            key: const Key('adm_bc_body'),
            controller: _body,
            maxLines: 3,
            maxLength: 500,
            decoration: InputDecoration(hintText: s.t('admBcBody')),
          ),
          FilledButton(
            key: const Key('adm_bc_send'),
            onPressed: () => _do(() async {
              await repo.adminBroadcast(_title.text, _body.text);
              _title.clear();
              _body.clear();
              await app.refresh();
            }, 'admBcSent'),
            child: Text(s.t('admBcSend')),
          ),
        ]),
        _section(s.t('admPromos'), [
          TextField(
            key: const Key('adm_promo_code'),
            controller: _code,
            textCapitalization: TextCapitalization.characters,
            decoration: InputDecoration(hintText: s.t('admPromoCode')),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              for (final (c, label) in [
                (_coins, s.t('coins')),
                (_uses, s.t('admPromoUses')),
                (_days, s.t('admPromoDays')),
              ]) ...[
                Expanded(
                  child: TextField(
                    controller: c,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(labelText: label),
                  ),
                ),
                const SizedBox(width: 8),
              ],
            ],
          ),
          const SizedBox(height: 8),
          FilledButton(
            key: const Key('adm_promo_create'),
            onPressed: () => _do(() async {
              await repo.adminCreatePromo(
                _code.text,
                int.tryParse(_coins.text) ?? 0,
                maxUses: int.tryParse(_uses.text) ?? 0,
                days: int.tryParse(_days.text),
              );
              _code.clear();
              setState(() {
                _promos = repo.adminPromos();
              });
            }, 'admDoneSaved'),
            child: Text(s.t('admPromoCreate')),
          ),
          FutureBuilder<List<PromoCode>>(
            future: _promos,
            builder: (context, snap) => Column(
              children: [
                for (final p in snap.data ?? const <PromoCode>[])
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    title: Text(
                      p.code,
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    subtitle: Text(
                      '${p.uses}/${p.maxUses}',
                      style: TextStyle(color: VelloColors.muted),
                    ),
                    trailing: CoinAmount(p.coins, size: 13),
                    onTap: () => Clipboard.setData(ClipboardData(text: p.code)),
                  ),
              ],
            ),
          ),
        ]),
        _section(s.t('admVersions'), [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _minV,
                  decoration: InputDecoration(labelText: s.t('admMinVersion')),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _latestV,
                  decoration: InputDecoration(
                    labelText: s.t('admLatestVersion'),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            s.t('admVersionHint'),
            style: TextStyle(color: VelloColors.muted, fontSize: 12),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: () => _do(() async {
              await repo.adminSetConfig('min_version', _minV.text.trim());
              await repo.adminSetConfig('latest_version', _latestV.text.trim());
              await app.loadConfig();
            }, 'admDoneSaved'),
            child: Text(s.t('save')),
          ),
        ]),
      ],
    );
  }
}

// ------------------------------------------------------------------ support

class _SupportTab extends StatefulWidget {
  const _SupportTab();

  @override
  State<_SupportTab> createState() => _SupportTabState();
}

class _SupportTabState extends State<_SupportTab>
    with AutomaticKeepAliveClientMixin {
  Future<List<SupportTicket>>? _tickets;

  @override
  bool get wantKeepAlive => true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _tickets ??= AppScope.of(context).repo.adminTickets();
  }

  void _reload() {
    setState(() {
      _tickets = AppScope.of(context).repo.adminTickets();
    });
  }

  Future<void> _close(SupportTicket t) async {
    final s = S.of(context);
    final repo = AppScope.of(context).repo;
    final text = await showDialog<String>(
      context: context,
      builder: (_) => const _ReplyDialog(),
    );
    if (text == null || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await repo.adminCloseTicket(t.id, reply: text);
      messenger.showSnackBar(SnackBar(content: Text(s.t('admClosed'))));
      _reload();
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(s.error(e))));
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final s = S.of(context);
    final fmt = DateFormat.MMMd(s.lang).add_Hm();
    return FutureBuilder<List<SupportTicket>>(
      future: _tickets,
      builder: (context, snap) {
        if (snap.hasError) {
          return Center(child: Text(s.error(snap.error!)));
        }
        final list = snap.data;
        if (list == null) return const Skeleton(blocks: [120, 120]);
        if (list.isEmpty) {
          return EmptyState(
            icon: VIcons.chatCircleTextFill,
            text: s.t('admNoTickets'),
          );
        }
        return RefreshIndicator(
          onRefresh: () async => _reload(),
          child: ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: list.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, i) {
              final t = list[i];
              return Container(
                key: Key('adm_ticket_${t.id}'),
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
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: VelloColors.cardHigh,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            s.t('topic_${t.topic}'),
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '\u200E@${t.handle}',
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      [
                        fmt.format(t.createdAt.toLocal()),
                        if (t.email != null) t.email!,
                      ].join('  '),
                      style: TextStyle(color: VelloColors.muted, fontSize: 12),
                    ),
                    const SizedBox(height: 8),
                    Text(t.message, style: const TextStyle(height: 1.4)),
                    const SizedBox(height: 10),
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: FilledButton.tonal(
                        key: Key('adm_reply_${t.id}'),
                        onPressed: () => _close(t),
                        child: Text(s.t('admReply')),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }
}

class _ReplyDialog extends StatefulWidget {
  const _ReplyDialog();

  @override
  State<_ReplyDialog> createState() => _ReplyDialogState();
}

class _ReplyDialogState extends State<_ReplyDialog> {
  final _reply = TextEditingController();

  @override
  void dispose() {
    _reply.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return AlertDialog(
      backgroundColor: VelloColors.card,
      title: Text(s.t('admReply')),
      content: TextField(
        key: const Key('adm_ticket_reply'),
        controller: _reply,
        minLines: 3,
        maxLines: 6,
        decoration: InputDecoration(hintText: s.t('admReplyHint')),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(s.t('cancel')),
        ),
        FilledButton(
          key: const Key('adm_ticket_close'),
          onPressed: () => Navigator.pop(context, _reply.text),
          child: Text(s.t('send')),
        ),
      ],
    );
  }
}

/// Owner chart: coins players earned per day (bars) for the last 7 days,
/// with cash out requests in dollars under each bar.
class _DailyChart extends StatelessWidget {
  const _DailyChart();

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final app = AppScope.of(context);
    return FutureBuilder<List<DailyPoint>>(
      future: app.repo.adminDaily(),
      builder: (context, snap) {
        final days = snap.data;
        if (days == null || days.isEmpty) return const SizedBox.shrink();
        final top = days.fold(1, (a, d) => d.coinsIn > a ? d.coinsIn : a);
        final wd = DateFormat.E(s.lang);
        return Container(
          key: const Key('adm_chart'),
          margin: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: VelloColors.card,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                s.t('admLast7'),
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 4),
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Container(width: 10, height: 10, color: VelloColors.pink),
                  const SizedBox(width: 6),
                  Text(
                    s.t('admCoinsIn'),
                    style: TextStyle(color: VelloColors.muted, fontSize: 12),
                  ),
                  const SizedBox(width: 14),
                  Text(
                    '\u0024  ${s.t('admRequested')}',
                    style: TextStyle(color: VelloColors.muted, fontSize: 12),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 132,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (final d in days)
                      Expanded(
                        child: Tooltip(
                          message:
                              '${_num(d.coinsIn)} · ${_usd(d.requestedCents)}',
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              Text(
                                _num(d.coinsIn),
                                style: TextStyle(
                                  color: VelloColors.muted,
                                  fontSize: 9,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Container(
                                height: 4 + 56 * d.coinsIn / top,
                                margin: const EdgeInsets.symmetric(
                                  horizontal: 5,
                                ),
                                decoration: const BoxDecoration(
                                  color: VelloColors.pink,
                                  borderRadius: BorderRadius.vertical(
                                    top: Radius.circular(4),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                wd.format(d.day),
                                style: const TextStyle(fontSize: 10),
                              ),
                              Text(
                                d.requestedCents == 0
                                    ? '–'
                                    : _usd(d.requestedCents),
                                style: TextStyle(
                                  color: VelloColors.muted,
                                  fontSize: 9,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Everything the owner did, newest first.
class _ActivitySheet extends StatelessWidget {
  const _ActivitySheet();

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final fmt = DateFormat.MMMd(s.lang).add_Hm();
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.7,
      maxChildSize: 0.95,
      builder: (context, scroll) => FutureBuilder<List<AdminAction>>(
        future: AppScope.of(context).repo.adminActivity(),
        builder: (context, snap) {
          final list = snap.data;
          if (list == null) return const Skeleton(blocks: [56, 56, 56]);
          return ListView(
            key: const Key('adm_activity_list'),
            controller: scroll,
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            children: [
              Text(
                s.t('admActivity'),
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 8),
              if (list.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    s.t('admActivityNone'),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: VelloColors.muted),
                  ),
                ),
              for (final a in list)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    '${a.action} · ${a.target}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    [
                      fmt.format(a.createdAt.toLocal()),
                      if (a.summary.isNotEmpty) a.summary,
                    ].join('\n'),
                    style: TextStyle(color: VelloColors.muted, fontSize: 12),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
