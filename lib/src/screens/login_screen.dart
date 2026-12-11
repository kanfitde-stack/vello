import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../icons.dart';

import '../data/rewards_repository.dart';
import '../l10n/strings.dart';
import '../state/app_state.dart';
import '../theme.dart';

/// Shows the Google and Apple buttons. Off until their OAuth apps are set up
/// in the Supabase dashboard; build with --dart-define=SOCIAL_LOGIN=true.
const _socialLogin = bool.fromEnvironment('SOCIAL_LOGIN');

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _email = TextEditingController();
  final _link = TextEditingController();
  bool _linkSent = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _link.dispose();
    super.dispose();
  }

  Future<void> _do(Future<void> Function() f) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await f();
    } catch (e) {
      if (mounted) setState(() => _error = S.of(context).error(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final auth = AppScope.of(context).auth!;
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 48, 24, 24),
          children: [
            const Center(child: VelloMark(size: 96, tile: true)),
            const SizedBox(height: 12),
            const Center(
              child: Text(
                'vello',
                style: TextStyle(
                  fontSize: 56,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -2,
                ),
              ),
            ),
            Center(
              child: Text(
                s.t('loginTagline'),
                textAlign: TextAlign.center,
                style: TextStyle(color: VelloColors.muted, fontSize: 15),
              ),
            ),
            const SizedBox(height: 48),
            // Google / Apple need their OAuth keys set in Supabase first.
            if (_socialLogin) ...[
              _ProviderButton(
                key: const Key('login_apple'),
                icon: VIcons.appleLogoFill,
                label: s.t('continueApple'),
                background: VelloColors.text,
                foreground: VelloColors.bg,
                onTap: _busy ? null : () => _do(auth.signInWithApple),
              ),
              const SizedBox(height: 10),
              _ProviderButton(
                key: const Key('login_google'),
                icon: VIcons.googleLogoBold,
                label: s.t('continueGoogle'),
                background: VelloColors.bg,
                foreground: VelloColors.text,
                border: true,
                onTap: _busy ? null : () => _do(auth.signInWithGoogle),
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  const Expanded(child: Divider()),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Text(
                      s.t('or'),
                      style: TextStyle(color: VelloColors.muted),
                    ),
                  ),
                  const Expanded(child: Divider()),
                ],
              ),
            ],
            const SizedBox(height: 24),
            TextField(
              key: const Key('login_email'),
              controller: _email,
              enabled: !_linkSent,
              keyboardType: TextInputType.emailAddress,
              decoration: InputDecoration(hintText: s.t('emailHint')),
            ),
            if (_linkSent) ...[
              const SizedBox(height: 14),
              Text(
                s.t('linkSentTo').replaceAll('{e}', _email.text.trim()),
                key: const Key('login_link_sent'),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                s.t('linkHelp'),
                textAlign: TextAlign.center,
                style: TextStyle(color: VelloColors.muted, fontSize: 13),
              ),
            ],
            // The iPhone home-screen version can't receive the link, so the
            // user pastes it here instead.
            if (_linkSent && kIsWeb) ...[
              const SizedBox(height: 18),
              TextField(
                key: const Key('login_link'),
                controller: _link,
                keyboardType: TextInputType.url,
                autocorrect: false,
                decoration: InputDecoration(hintText: s.t('pasteLinkHint')),
              ),
              const SizedBox(height: 6),
              Text(
                s.t('pasteLinkHelp'),
                textAlign: TextAlign.center,
                style: TextStyle(color: VelloColors.muted, fontSize: 13),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 50,
                child: FilledButton(
                  key: const Key('login_link_submit'),
                  onPressed: _busy
                      ? null
                      : () => _do(() => auth.signInWithPastedLink(_link.text)),
                  child: Text(s.t('signInWithLink')),
                ),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(_error!, style: const TextStyle(color: VelloColors.pink)),
            ],
            const SizedBox(height: 14),
            SizedBox(
              height: 50,
              child: FilledButton(
                key: const Key('login_submit'),
                onPressed: _busy
                    ? null
                    : () => _do(() async {
                        final email = _email.text.trim();
                        if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                            .hasMatch(email)) {
                          throw RewardsException('bad_destination');
                        }
                        await auth.sendEmailLink(email);
                        setState(() => _linkSent = true);
                      }),
                child: Text(_linkSent ? s.t('resendLink') : s.t('sendLink')),
              ),
            ),
            if (_linkSent)
              TextButton(
                onPressed: () => setState(() => _linkSent = false),
                child: Text(
                  s.t('changeEmail'),
                  style: TextStyle(color: VelloColors.muted),
                ),
              ),
            const SizedBox(height: 24),
            Text(
              s.t('loginLegal'),
              textAlign: TextAlign.center,
              style: TextStyle(color: VelloColors.muted, fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProviderButton extends StatelessWidget {
  const _ProviderButton({
    super.key,
    required this.icon,
    required this.label,
    required this.background,
    required this.foreground,
    required this.onTap,
    this.border = false,
  });
  final IconData icon;
  final String label;
  final Color background;
  final Color foreground;
  final VoidCallback? onTap;
  final bool border;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 50,
      child: OutlinedButton.icon(
        onPressed: onTap,
        icon: Icon(icon, color: foreground, size: 26),
        label: Text(
          label,
          style: TextStyle(color: foreground, fontWeight: FontWeight.w700),
        ),
        style: OutlinedButton.styleFrom(
          backgroundColor: background,
          side: BorderSide(color: border ? VelloColors.line : background),
        ),
      ),
    );
  }
}
