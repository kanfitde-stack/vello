import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../icons.dart';

import '../data/models.dart';
import '../l10n/legal.dart';
import '../l10n/strings.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../version.dart';
import 'support_sheet.dart';

const supportEmail = 'support@vello.app';

class _Group extends StatelessWidget {
  const _Group(this.title, this.children);
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
          child: Text(
            title,
            style: TextStyle(
              color: VelloColors.muted,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Material(
            color: VelloColors.card,
            borderRadius: BorderRadius.circular(14),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (var i = 0; i < children.length; i++) ...[
                  if (i > 0) const Divider(height: 1, indent: 56),
                  children[i],
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.color,
  });
  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      leading: Icon(icon, color: color ?? VelloColors.text),
      title: Text(
        title,
        style: TextStyle(fontWeight: FontWeight.w600, color: color),
      ),
      subtitle: subtitle == null
          ? null
          : Text(
              subtitle!,
              style: TextStyle(color: VelloColors.muted, fontSize: 12),
            ),
      trailing:
          trailing ??
          (onTap == null
              ? null
              : Icon(
                  Directionality.of(context) == TextDirection.rtl
                      ? VIcons.caretLeftBold
                      : VIcons.caretRightBold,
                  color: VelloColors.muted,
                  size: 18,
                )),
    );
  }
}

class _Switch extends StatelessWidget {
  const _Switch(this.prefKey, this.icon, this.titleKey, {this.def = true});
  final String prefKey;
  final IconData icon;
  final String titleKey;
  final bool def;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final on = app.pref(prefKey, def: def);
    return _Tile(
      key: Key('pref_$prefKey'),
      icon: icon,
      title: S.of(context).t(titleKey),
      onTap: () => app.setPref(prefKey, !on),
      trailing: Switch(
        value: on,
        activeThumbColor: Colors.white,
        activeTrackColor: VelloColors.pink,
        onChanged: (v) => app.setPref(prefKey, v),
      ),
    );
  }
}

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final app = AppScope.of(context);
    final lang = app.locale.languageCode;
    return Scaffold(
      appBar: AppBar(title: Text(s.t('settings'))),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          _Group(s.t('account'), [
            _Tile(
              icon: VIcons.user,
              title: app.auth?.email ?? s.t('demoAccount'),
              subtitle: app.auth?.email == null ? null : s.t('signedInAs'),
            ),
            _Tile(
              key: const Key('open_security'),
              icon: VIcons.shieldCheck,
              title: s.t('security'),
              onTap: () => context.push('/security'),
            ),
          ]),
          FutureBuilder<bool>(
            future: app.repo.isAdmin().catchError((_) => false),
            builder: (context, snap) => snap.data != true
                ? const SizedBox.shrink()
                : _Group(s.t('admTitle'), [
                    _Tile(
                      key: const Key('open_admin'),
                      icon: VIcons.shieldStarFill,
                      color: VelloColors.pink,
                      title: s.t('admOpen'),
                      subtitle: s.t('admOpenSub'),
                      onTap: () => context.push('/admin'),
                    ),
                  ]),
          ),
          _Group(s.t('preferences'), [
            _Tile(
              icon: VIcons.translate,
              title: s.t('appLanguage'),
              trailing: SegmentedButton<String>(
                key: const Key('lang_switch'),
                showSelectedIcon: false,
                style: SegmentedButton.styleFrom(
                  selectedBackgroundColor: VelloColors.pink,
                  selectedForegroundColor: Colors.white,
                  visualDensity: VisualDensity.compact,
                ),
                segments: const [
                  ButtonSegment(value: 'ar', label: Text('عربي')),
                  ButtonSegment(value: 'en', label: Text('EN')),
                ],
                selected: {lang},
                onSelectionChanged: (v) => app.setLocale(v.first),
              ),
            ),
          ]),
          _Group(s.t('appearance'), [
            Padding(
              padding: const EdgeInsets.all(12),
              child: SizedBox(
                width: double.infinity,
                child: SegmentedButton<String>(
                  key: const Key('theme_switch'),
                  showSelectedIcon: false,
                  style: SegmentedButton.styleFrom(
                    selectedBackgroundColor: VelloColors.pink,
                    selectedForegroundColor: Colors.white,
                  ),
                  segments: [
                    for (final (m, icon) in const [
                      ('system', VIcons.circleHalf),
                      ('light', VIcons.sunFill),
                      ('dark', VIcons.moonFill),
                    ])
                      ButtonSegment(
                        value: m,
                        icon: Icon(icon, size: 18),
                        label: Text(s.t('theme_$m')),
                      ),
                  ],
                  selected: {app.themeMode},
                  onSelectionChanged: (v) => app.setThemeMode(v.first),
                ),
              ),
            ),
          ]),
          _Group(s.t('notifications'), const [
            _Switch('notif_push', VIcons.bell, 'notifPush'),
            _Switch('notif_offers', VIcons.tag, 'notifOffers'),
            _Switch('notif_daily', VIcons.giftFill, 'notifDaily'),
          ]),
          _Group(s.t('games'), const [
            _Switch('sounds', VIcons.speakerHigh, 'sounds'),
            _Switch('vibration', VIcons.deviceMobileSpeaker, 'vibration'),
            _Switch('break_reminder', VIcons.coffeeFill, 'breakPref'),
            _Switch('text_large', VIcons.textAa, 'largeText', def: false),
          ]),
          _Group(s.t('about'), [
            _Tile(
              icon: VIcons.question,
              title: s.t('help'),
              onTap: () => context.push('/help'),
            ),
            _Tile(
              key: const Key('replay_tour'),
              icon: VIcons.playFill,
              title: s.t('replayTour'),
              onTap: () => app.replayOnboarding(),
            ),
            _Tile(
              icon: VIcons.fileText,
              title: s.t('terms'),
              onTap: () => context.push('/legal/terms'),
            ),
            _Tile(
              icon: VIcons.lockSimple,
              title: s.t('privacy'),
              onTap: () => context.push('/legal/privacy'),
            ),
          ]),
          if (app.auth != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
              child: OutlinedButton(
                onPressed: () => app.auth!.signOut(),
                child: Text(s.t('signOut')),
              ),
            ),
          const SizedBox(height: 28),
          const Center(child: VelloMark(size: 36, tile: true)),
          const SizedBox(height: 8),
          Center(
            child: Text(
              'Vello ${s.t('version')} $appVersion',
              style: TextStyle(color: VelloColors.muted, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}

/// "Hide my name on leaderboards": rank still counts, name and card don't.
class _BoardPrivacyTile extends StatefulWidget {
  const _BoardPrivacyTile();

  @override
  State<_BoardPrivacyTile> createState() => _BoardPrivacyTileState();
}

class _BoardPrivacyTileState extends State<_BoardPrivacyTile> {
  bool? _hide;
  bool _busy = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_hide != null) return;
    AppScope.of(context).repo
        .profile()
        .then((p) {
          if (mounted) setState(() => _hide = p.hideOnBoards);
        })
        .catchError((_) {});
  }

  Future<void> _set(bool v) async {
    final s = S.of(context);
    final repo = AppScope.of(context).repo;
    final messenger = ScaffoldMessenger.of(context);
    setState(() {
      _busy = true;
      _hide = v;
    });
    try {
      await repo.setBoardPrivacy(v);
    } catch (e) {
      if (mounted) setState(() => _hide = !v);
      messenger.showSnackBar(SnackBar(content: Text(s.error(e))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return SwitchListTile(
      key: const Key('hide_on_boards'),
      secondary: Icon(VIcons.eyeSlash, color: VelloColors.text),
      title: Text(
        s.t('hideOnBoards'),
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      subtitle: Text(
        s.t('hideOnBoardsDesc'),
        style: TextStyle(color: VelloColors.muted, fontSize: 12),
      ),
      value: _hide ?? false,
      onChanged: _hide == null || _busy ? null : _set,
    );
  }
}

class SecurityScreen extends StatelessWidget {
  const SecurityScreen({super.key});

  Future<void> _delete(BuildContext context) async {
    final s = S.of(context);
    final app = AppScope.of(context);
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: VelloColors.cardHigh,
        title: Text(s.t('deleteConfirmTitle')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              s.t('deleteConfirmBody'),
              style: TextStyle(color: VelloColors.muted),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('delete_input'),
              controller: ctrl,
              decoration: InputDecoration(hintText: s.t('deleteWord')),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(s.t('cancel')),
          ),
          TextButton(
            key: const Key('delete_confirm'),
            onPressed: () => Navigator.pop(
              ctx,
              ctrl.text.trim().toUpperCase() == s.t('deleteWord'),
            ),
            child: Text(
              s.t('deleteAccount'),
              style: const TextStyle(color: VelloColors.pink),
            ),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await app.repo.deleteAccount();
      await app.auth?.signOut();
      await app.refresh();
      messenger.showSnackBar(SnackBar(content: Text(s.t('accountDeleted'))));
      if (context.mounted) context.go('/home');
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(s.error(e))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final app = AppScope.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(s.t('security'))),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: VelloColors.card,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  Icon(
                    VIcons.sealCheckFill,
                    color: VelloColors.green,
                    size: 32,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      s.t('serverChecks'),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
          ),
          _Group(s.t('protectTitle'), [
            for (final (i, icon) in const [
              (1, VIcons.key),
              (2, VIcons.userMinus),
              (3, VIcons.globeSimple),
              (4, VIcons.at),
            ])
              _Tile(icon: icon, title: s.t('protect$i')),
          ]),
          _Group(s.t('privacyGroup'), const [_BoardPrivacyTile()]),
          _Group(s.t('account'), [
            if (app.auth != null)
              _Tile(
                icon: VIcons.devices,
                title: s.t('signOutAll'),
                subtitle: s.t('signOutAllDesc'),
                onTap: () => app.auth!.signOutEverywhere(),
              ),
            _Tile(
              key: const Key('copy_my_data'),
              icon: VIcons.downloadSimple,
              title: s.t('copyMyData'),
              subtitle: s.t('copyMyDataDesc'),
              onTap: () async {
                final messenger = ScaffoldMessenger.of(context);
                final p = await app.repo.profile();
                await Clipboard.setData(
                  ClipboardData(
                    text: myDataJson(
                      p,
                      app.history,
                      app.withdrawals,
                      DateTime.now(),
                    ),
                  ),
                );
                messenger.showSnackBar(
                  SnackBar(content: Text(s.t('dataCopied'))),
                );
              },
            ),
            _Tile(
              key: const Key('delete_account'),
              icon: VIcons.trash,
              title: s.t('deleteAccount'),
              subtitle: s.t('deleteAccountDesc'),
              color: VelloColors.pink,
              onTap: () => _delete(context),
            ),
          ]),
        ],
      ),
    );
  }
}

/// FAQ + contact.
class HelpScreen extends StatefulWidget {
  const HelpScreen({super.key});

  @override
  State<HelpScreen> createState() => _HelpScreenState();
}

class _HelpScreenState extends State<HelpScreen> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final q = _q.trim().toLowerCase();
    final faqs = [
      for (final i in [1, 2, 3, 4, 5, 6, 7, 8])
        if (q.isEmpty ||
            s.t('faq${i}q').toLowerCase().contains(q) ||
            s.t('faq${i}a').toLowerCase().contains(q))
          i,
    ];
    return Scaffold(
      appBar: AppBar(title: Text(s.t('help'))),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: VelloColors.card,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  const AppIcon(
                    VIcons.envelopeSimple,
                    color: VelloColors.pink,
                    size: 48,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          s.t('contact'),
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        Text(
                          supportEmail,
                          style: TextStyle(color: VelloColors.cyan),
                        ),
                        Text(
                          s.t('contactDesc'),
                          style: TextStyle(
                            color: VelloColors.muted,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: () async {
                      await Clipboard.setData(
                        const ClipboardData(text: supportEmail),
                      );
                      if (context.mounted) {
                        ScaffoldMessenger.of(
                          context,
                        ).showSnackBar(SnackBar(content: Text(s.t('copied'))));
                      }
                    },
                    child: Text(s.t('copy')),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                key: const Key('help_message'),
                onPressed: () => showSupportForm(context),
                icon: const Icon(VIcons.chatCircleTextFill, size: 18),
                label: Text(s.t('messageUs')),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
            child: Text(
              s.t('faqTitle'),
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: TextField(
              key: const Key('help_search'),
              onChanged: (v) => setState(() => _q = v),
              decoration: InputDecoration(
                hintText: s.t('searchHelp'),
                prefixIcon: const Icon(VIcons.magnifyingGlass),
                isDense: true,
              ),
            ),
          ),
          if (faqs.isEmpty)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                s.t('noResults'),
                key: const Key('help_none'),
                textAlign: TextAlign.center,
                style: TextStyle(color: VelloColors.muted),
              ),
            ),
          for (final i in faqs)
            ExpansionTile(
              key: Key('faq_$i'),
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
                  style: TextStyle(color: VelloColors.muted, height: 1.5),
                ),
              ],
            ),
          const Divider(),
          ListTile(
            leading: const Icon(VIcons.fileText),
            title: Text(s.t('terms')),
            onTap: () => context.push('/legal/terms'),
          ),
          ListTile(
            leading: const Icon(VIcons.lockSimple),
            title: Text(s.t('privacy')),
            onTap: () => context.push('/legal/privacy'),
          ),
        ],
      ),
    );
  }
}

/// Terms of use or privacy policy, in the app's language.
class LegalScreen extends StatelessWidget {
  const LegalScreen({super.key, required this.doc});
  final String doc;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final sections =
        legalDocs[doc]?[s.lang == 'ar' ? 'ar' : 'en'] ?? const <LegalSection>[];
    return Scaffold(
      appBar: AppBar(title: Text(s.t(doc == 'privacy' ? 'privacy' : 'terms'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
        children: [
          Text(
            '${s.t('lastUpdated')}: $legalUpdated',
            style: TextStyle(color: VelloColors.muted, fontSize: 12),
          ),
          for (final (i, (title, body)) in sections.indexed) ...[
            const SizedBox(height: 20),
            Text(
              '${i + 1}. $title',
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
            ),
            const SizedBox(height: 6),
            Text(
              body,
              style: TextStyle(
                color: VelloColors.text.withValues(alpha: 0.85),
                fontSize: 14,
                height: 1.6,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
