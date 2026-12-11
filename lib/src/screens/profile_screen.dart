import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:material_ui/material_ui.dart';

import '../icons.dart';

import '../data/games_catalog.dart';
import '../data/models.dart';
import '../l10n/strings.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../version.dart';
import 'leaderboard_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _code = TextEditingController();
  final _promo = TextEditingController();
  String? _codeMsg;
  String? _promoMsg;

  @override
  void dispose() {
    _code.dispose();
    _promo.dispose();
    super.dispose();
  }

  Future<void> _redeem() async {
    final s = S.of(context);
    final app = AppScope.of(context);
    if (_promo.text.trim().isEmpty) return;
    try {
      final got = await app.run((r) => r.redeemPromo(_promo.text));
      _promo.clear();
      setState(() => _promoMsg = '+$got ${s.t('coins')}');
    } catch (e) {
      setState(() => _promoMsg = s.error(e));
    }
  }

  Future<void> _apply() async {
    final s = S.of(context);
    final app = AppScope.of(context);
    try {
      await app.repo.applyReferralCode(_code.text);
      setState(() => _codeMsg = s.t('codeApplied'));
      app.bump();
    } catch (e) {
      setState(() => _codeMsg = s.error(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final app = AppScope.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(s.t('profile')),
        actions: [
          IconButton(
            key: const Key('open_settings'),
            icon: const Icon(VIcons.gearSix),
            onPressed: () => context.push('/settings'),
          ),
        ],
      ),
      body: FutureBuilder<Profile>(
        future: app.repo.profile(),
        builder: (context, snap) {
          final p = snap.data;
          if (p == null) {
            return const Skeleton(blocks: [88, 24, 60, 110, 160]);
          }
          return RefreshIndicator(
            color: VelloColors.pink,
            onRefresh: app.refresh,
            child: ListView(
              children: [
                const SizedBox(height: 20),
                Center(
                  child: Container(
                    width: 88,
                    height: 88,
                    padding: const EdgeInsets.all(3),
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: VelloColors.ring,
                    ),
                    child: p.avatar == null
                        ? Container(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: VelloColors.cardHigh,
                            ),
                            child: Icon(
                              VIcons.userFill,
                              size: 44,
                              color: VelloColors.muted,
                            ),
                          )
                        : Avatar(
                            p.avatar,
                            key: const Key('my_avatar'),
                            size: 82,
                          ),
                  ),
                ),
                const SizedBox(height: 10),
                Center(
                  child: Text(
                    '\u200E@${(p.displayName ?? 'player').toLowerCase()}',
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                if (p.joinedAt != null)
                  Center(
                    child: Text(
                      s
                          .t('memberSince')
                          .replaceAll(
                            '{d}',
                            DateFormat.yMMM(s.lang)
                                .format(p.joinedAt!.toLocal()),
                          ),
                      key: const Key('joined'),
                      style: TextStyle(color: VelloColors.muted, fontSize: 12),
                    ),
                  ),
                Center(
                  child: TextButton.icon(
                    key: const Key('edit_profile'),
                    onPressed: () => showEditProfile(context, p),
                    icon: const Icon(VIcons.pencilSimple, size: 16),
                    label: Text(s.t('editProfile')),
                  ),
                ),
                const SizedBox(height: 16),
                // Stats row like a social profile.
                Row(
                  children: [
                    _Stat(
                      value: formatCoins(p.totalEarned),
                      label: s.t('totalEarned'),
                    ),
                    _Stat(value: '${p.gamesPlayed}', label: s.t('gamesPlayed')),
                    _Stat(
                      value:
                          '‎\$${(paidOutCents(app.withdrawals) / 100).toStringAsFixed(0)}',
                      label: s.t('cashedOut'),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: TierCard(earned: p.totalEarned),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                  child: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          key: const Key('open_leaders'),
                          onPressed: () => context.push('/leaderboard'),
                          icon: const Icon(VIcons.trophy),
                          label: FittedBox(child: Text(s.t('leaderboard'))),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          key: const Key('open_achievements'),
                          onPressed: () => context.push('/achievements'),
                          icon: const Icon(VIcons.medalFill),
                          label: FittedBox(child: Text(s.t('achievements'))),
                        ),
                      ),
                    ],
                  ),
                ),
                const _GameStats(),
                const _ActivityCalendar(),
                const SizedBox(height: 16),
                const Divider(),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s.t('inviteFriends'),
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        s.t('inviteDesc'),
                        style: TextStyle(
                          color: VelloColors.muted,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
                        decoration: BoxDecoration(
                          border: Border.all(color: VelloColors.line),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: AlignmentDirectional.centerStart,
                                child: Row(
                                  children: [
                                    Text(
                                      '${s.t('yourCode')}  ',
                                      style: TextStyle(
                                        color: VelloColors.muted,
                                      ),
                                    ),
                                    Text(
                                      p.referralCode,
                                      key: const Key('ref_code'),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w900,
                                        letterSpacing: 2,
                                        fontSize: 16,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            FilledButton(
                              onPressed: () async {
                                await Clipboard.setData(
                                  ClipboardData(text: p.referralCode),
                                );
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text(s.t('copied'))),
                                  );
                                }
                              },
                              child: Text(s.t('copy')),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextButton.icon(
                        key: const Key('copy_invite'),
                        onPressed: () async {
                          await Clipboard.setData(
                            ClipboardData(
                              text: s
                                  .t('inviteMessage')
                                  .replaceAll('{code}', p.referralCode),
                            ),
                          );
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(s.t('copied'))),
                            );
                          }
                        },
                        icon: const Icon(VIcons.copyFill, size: 16),
                        label: Text(s.t('copyInvite')),
                      ),
                      const _Friends(),
                      if (p.referredBy == null) ...[
                        const SizedBox(height: 14),
                        Text(
                          s.t('haveCode'),
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                key: const Key('ref_input'),
                                controller: _code,
                                textCapitalization:
                                    TextCapitalization.characters,
                                decoration: InputDecoration(
                                  hintText: s.t('enterCode'),
                                  isDense: true,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            OutlinedButton(
                              onPressed: _apply,
                              child: Text(s.t('apply')),
                            ),
                          ],
                        ),
                      ],
                      if (_codeMsg != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          _codeMsg!,
                          style: TextStyle(
                            color: VelloColors.cyan,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const Divider(),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s.t('promoCode'),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              key: const Key('promo_input'),
                              controller: _promo,
                              textCapitalization: TextCapitalization.characters,
                              decoration: InputDecoration(
                                hintText: s.t('promoHint'),
                                isDense: true,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          OutlinedButton(
                            key: const Key('promo_redeem'),
                            onPressed: _redeem,
                            child: Text(s.t('redeem')),
                          ),
                        ],
                      ),
                      if (_promoMsg != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          _promoMsg!,
                          key: const Key('promo_msg'),
                          style: TextStyle(
                            color: VelloColors.cyan,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const Divider(),
                _Row(
                  icon: VIcons.gearSix,
                  title: s.t('settings'),
                  onTap: () => context.push('/settings'),
                ),
                _Row(
                  icon: VIcons.shieldCheck,
                  title: s.t('security'),
                  onTap: () => context.push('/security'),
                ),
                _Row(
                  icon: VIcons.question,
                  title: s.t('help'),
                  onTap: () => context.push('/help'),
                ),
                _Row(
                  icon: VIcons.fileText,
                  title: s.t('terms'),
                  onTap: () => context.push('/legal/terms'),
                ),
                _Row(
                  icon: VIcons.lockSimple,
                  title: s.t('privacy'),
                  onTap: () => context.push('/legal/privacy'),
                ),
                if (app.auth != null)
                  _Row(
                    icon: VIcons.signOut,
                    title: s.t('signOut'),
                    onTap: () => app.auth!.signOut(),
                  ),
                const SizedBox(height: 16),
                Center(
                  child: Text(
                    '${s.t('version')} $appVersion',
                    style: TextStyle(color: VelloColors.muted, fontSize: 12),
                  ),
                ),
                const SizedBox(height: 24),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label});
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
          ),
          Text(label, style: TextStyle(color: VelloColors.muted, fontSize: 12)),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.icon, required this.title, required this.onTap});
  final IconData icon;
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon, color: VelloColors.text),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
      trailing: Icon(
        Directionality.of(context) == TextDirection.rtl
            ? VIcons.caretLeftBold
            : VIcons.caretRightBold,
        color: VelloColors.muted,
        size: 18,
      ),
      onTap: onTap,
    );
  }
}

/// Friends who joined with the player's code, with their progress to the
/// 1,000 coins that unlock the bonus.
class _Friends extends StatelessWidget {
  const _Friends();

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final app = AppScope.of(context);
    return FutureBuilder<List<Invite>>(
      future: app.repo.invites().catchError((_) => const <Invite>[]),
      builder: (context, snap) {
        final list = snap.data;
        if (list == null) return const SizedBox.shrink();
        return Column(
          key: const Key('friends'),
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 8),
            Text(
              s.t('yourFriends').replaceAll('{n}', '${list.length}'),
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            if (list.isEmpty)
              Text(
                s.t('noFriends'),
                style: TextStyle(color: VelloColors.muted, fontSize: 13),
              ),
            for (final f in list)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    Avatar(f.avatar, size: 36),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '\u200E@${f.handle}',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 4),
                          if (f.rewarded)
                            Text(
                              s.t('friendBonus'),
                              style: TextStyle(
                                color: VelloColors.green,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            )
                          else
                            ClipRRect(
                              borderRadius: BorderRadius.circular(3),
                              child: LinearProgressIndicator(
                                value: (f.progress / 1000).clamp(0, 1),
                                minHeight: 4,
                                color: VelloColors.cyan,
                                backgroundColor: VelloColors.cardHigh,
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    if (!f.rewarded)
                      Text(
                        '${formatCoins(f.progress)} / 1,000',
                        style: TextStyle(
                          color: VelloColors.muted,
                          fontSize: 12,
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
}

/// Bottom sheet: change the public name and pick an avatar.
Future<void> showEditProfile(BuildContext context, Profile p) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: VelloColors.bg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _EditProfile(p),
    );

class _EditProfile extends StatefulWidget {
  const _EditProfile(this.p);
  final Profile p;

  @override
  State<_EditProfile> createState() => _EditProfileState();
}

class _EditProfileState extends State<_EditProfile> {
  late final _name = TextEditingController(text: widget.p.displayName ?? '');
  late String? _avatar = widget.p.avatar;
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final s = S.of(context);
    final app = AppScope.of(context);
    final name = _name.text.trim();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await app.repo.updateProfile(
        name: name == (widget.p.displayName ?? '') ? null : name,
        avatar: _avatar == widget.p.avatar ? null : _avatar,
      );
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      Navigator.pop(context);
      app.bump();
      messenger.showSnackBar(SnackBar(content: Text(s.t('profileSaved'))));
    } catch (e) {
      if (mounted) setState(() => _error = s.error(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        20,
        20,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            s.t('editProfile'),
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 16),
          Text(
            s.t('pickAvatar'),
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              for (final id in avatarIds)
                GestureDetector(
                  key: Key('avatar_$id'),
                  onTap: () => setState(() => _avatar = id),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: _avatar == id
                            ? VelloColors.text
                            : Colors.transparent,
                        width: 2.5,
                      ),
                    ),
                    child: Avatar(id, size: 52),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 18),
          TextField(
            key: const Key('name_input'),
            controller: _name,
            maxLength: 20,
            decoration: InputDecoration(
              labelText: s.t('yourName'),
              helperText: s.t('nameRule'),
              prefixText: '@',
              errorText: _error,
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              key: const Key('profile_save'),
              onPressed: _busy ? null : _save,
              child: Text(s.t('save')),
            ),
          ),
        ],
      ),
    );
  }
}

/// Rounds and best score per game, most played first.
/// Last 5 weeks as a grid of days, darker pink on days with more coins.
/// Oldest day top left, today bottom right with a ring.
class _ActivityCalendar extends StatefulWidget {
  const _ActivityCalendar();

  @override
  State<_ActivityCalendar> createState() => _ActivityCalendarState();
}

class _ActivityCalendarState extends State<_ActivityCalendar> {
  Future<Map<String, int>>? _future;
  int? _balance;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final app = AppScope.of(context);
    // Reload when coins change; the old grid stays up meanwhile so the
    // page does not jump.
    if (_future == null || _balance != app.balance) {
      _balance = app.balance;
      _future = app.repo.dailyCoins().catchError((_) => <String, int>{});
    }
    return FutureBuilder<Map<String, int>>(
      future: _future,
      builder: (context, snap) {
        final data = snap.data;
        if (data == null) return const SizedBox.shrink();
        final now = DateTime.now().toUtc();
        final today = DateTime.utc(now.year, now.month, now.day);
        final days = [
          for (var i = activityDays - 1; i >= 0; i--)
            today.subtract(Duration(days: i)),
        ];
        final active = days.where((d) => (data[utcDayKey(d)] ?? 0) > 0);
        final fmt = DateFormat.MMMd(s.lang);
        return Padding(
          key: const Key('activity_cal'),
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      s.t('activityTitle'),
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  Text(
                    s
                        .t('activeDays')
                        .replaceAll('{n}', '${active.length}')
                        .replaceAll('{total}', '$activityDays'),
                    key: const Key('active_days'),
                    style: TextStyle(color: VelloColors.muted, fontSize: 12),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              GridView.count(
                crossAxisCount: 7,
                shrinkWrap: true,
                // Wide, short cells: a strip, not a wall of squares.
                childAspectRatio: 1.8,
                mainAxisSpacing: 4,
                crossAxisSpacing: 4,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  for (final d in days)
                    () {
                      final coins = data[utcDayKey(d)] ?? 0;
                      final level = activityLevel(coins);
                      final isToday = d == today;
                      return Tooltip(
                        message: '${fmt.format(d)}: ${formatCoins(coins)}',
                        child: Container(
                          key: Key('day_${utcDayKey(d)}'),
                          decoration: BoxDecoration(
                            color: level == 0
                                ? VelloColors.cardHigh
                                : VelloColors.pink.withValues(
                                    alpha: const <double>[
                                      0,
                                      .3,
                                      .5,
                                      .75,
                                      1,
                                    ][level],
                                  ),
                            borderRadius: BorderRadius.circular(5),
                            border: isToday
                                ? Border.all(color: VelloColors.text, width: 2)
                                : null,
                          ),
                        ),
                      );
                    }(),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _GameStats extends StatelessWidget {
  const _GameStats();

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final app = AppScope.of(context);
    return FutureBuilder<List<GameStat>>(
      future: app.repo.gameStats().catchError((_) => const <GameStat>[]),
      builder: (context, snap) {
        final list = snap.data;
        if (list == null) return const SizedBox.shrink();
        return Padding(
          key: const Key('game_stats'),
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                s.t('yourGames'),
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              if (list.isEmpty)
                Text(
                  s.t('noGameStats'),
                  style: TextStyle(color: VelloColors.muted, fontSize: 13),
                ),
              for (final st in list.take(5))
                () {
                  final g = gamesCatalog
                      .where((x) => x.id == st.game)
                      .firstOrNull;
                  return Padding(
                    key: Key('stat_${st.game}'),
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        AppIcon(
                          g?.icon ?? VIcons.gameControllerFill,
                          color: g?.color ?? VelloColors.pink,
                          size: 38,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                g == null ? st.game : s.t(g.titleKey),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                '${s.t('statRounds').replaceAll('{n}', '${st.rounds}')}  ·  ${s.t('statBest').replaceAll('{n}', '${st.best}')}',
                                style: TextStyle(
                                  color: VelloColors.muted,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        CoinAmount(st.coins, size: 14),
                      ],
                    ),
                  );
                }(),
            ],
          ),
        );
      },
    );
  }
}
