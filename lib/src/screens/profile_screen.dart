import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../data/models.dart';
import '../l10n/strings.dart';
import '../state/app_state.dart';
import '../theme.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _code = TextEditingController();
  String? _codeMsg;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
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
      appBar: AppBar(title: Text(s.t('profile'))),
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
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      color: VelloColors.cardHigh,
                    ),
                    child: const Icon(
                      Icons.person_rounded,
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
              const SizedBox(height: 20),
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
                      style: const TextStyle(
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
                                    style: const TextStyle(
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
                        style: const TextStyle(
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
                icon: Icons.language_rounded,
                title: s.t('language'),
                onTap: app.toggleLocale,
              ),
              _Row(
                icon: Icons.help_outline_rounded,
                title: s.t('help'),
                onTap: () => context.push('/help'),
              ),
              _Row(
                icon: Icons.mail_outline_rounded,
                title: s.t('contact'),
                onTap: () => context.push('/help'),
              ),
              _Row(
                icon: Icons.description_outlined,
                title: s.t('terms'),
                onTap: () => context.push('/help'),
              ),
              _Row(
                icon: Icons.lock_outline_rounded,
                title: s.t('privacy'),
                onTap: () => context.push('/help'),
              ),
              if (app.auth != null)
                _Row(
                  icon: Icons.logout_rounded,
                  title: s.t('signOut'),
                  onTap: () => app.auth!.signOut(),
                ),
              const SizedBox(height: 16),
              Center(
                child: Text(
                  '${s.t('version')} 0.1.0',
                  style: const TextStyle(
                    color: VelloColors.muted,
                    fontSize: 12,
                  ),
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
          Text(
            label,
            style: const TextStyle(color: VelloColors.muted, fontSize: 12),
          ),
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
      trailing: const Icon(
        Icons.chevron_right_rounded,
        color: VelloColors.muted,
      ),
      onTap: onTap,
    );
  }
}

/// FAQ + support. Terms and privacy text get their own pages before launch.
class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(s.t('help'))),
      body: ListView(
        children: [
          for (final i in [1, 2, 3])
            ExpansionTile(
              title: Text(
                s.t('faq${i}q'),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              iconColor: VelloColors.text,
              collapsedIconColor: VelloColors.muted,
              shape: const Border(),
              childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              expandedAlignment: AlignmentDirectional.centerStart,
              children: [
                Text(
                  s.t('faq${i}a'),
                  style: const TextStyle(color: VelloColors.muted),
                ),
              ],
            ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.mail_outline_rounded),
            title: Text(s.t('contact')),
            subtitle: const Text(
              'support@vello.app',
              style: TextStyle(color: VelloColors.muted),
            ),
          ),
        ],
      ),
    );
  }
}
