import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../icons.dart';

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
          if (p == null)
            return const Center(child: CircularProgressIndicator());
          return ListView(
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
                  child: Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: VelloColors.cardHigh,
                    ),
                    child: Icon(
                      VIcons.userFill,
                      size: 44,
                      color: VelloColors.muted,
                    ),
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
                    value: '${app.withdrawals.length}',
                    label: s.t('cashouts'),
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
                      style: TextStyle(color: VelloColors.muted, fontSize: 13),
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
                                    style: TextStyle(color: VelloColors.muted),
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
                              textCapitalization: TextCapitalization.characters,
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
                        style: TextStyle(color: VelloColors.cyan, fontSize: 13),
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
                        style: TextStyle(color: VelloColors.cyan, fontSize: 13),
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
