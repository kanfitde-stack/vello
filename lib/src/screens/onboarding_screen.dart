import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../icons.dart';

import '../l10n/strings.dart';
import '../state/app_state.dart';
import '../theme.dart';

/// First-launch intro: three full-screen pages, story-style progress bars.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});
  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _pages = PageController();
  int _page = 0;

  static const _slides = [
    (VIcons.gameControllerFill, Color(0xFFFF5A36), 'onb1Title', 'onb1Desc'),
    (VIcons.clipboardTextFill, Color(0xFF0FB5C9), 'onb2Title', 'onb2Desc'),
    (VIcons.giftFill, VelloColors.pink, 'onb3Title', 'onb3Desc'),
  ];

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    await AppScope.of(context).completeOnboarding();
    if (mounted) {
      context.go(AppScope.of(context).needsLogin ? '/login' : '/home');
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final last = _page == _slides.length - 1;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              child: Row(
                children: [
                  for (var i = 0; i < _slides.length; i++)
                    Expanded(
                      child: Container(
                        height: 3,
                        margin: const EdgeInsets.symmetric(horizontal: 2),
                        decoration: BoxDecoration(
                          color: i <= _page
                              ? VelloColors.text
                              : VelloColors.line,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Row(
              children: [
                TextButton(
                  key: const Key('onb_lang'),
                  onPressed: AppScope.of(context).toggleLocale,
                  child: Text(
                    s.lang == 'ar' ? 'English' : 'العربية',
                    style: TextStyle(
                      color: VelloColors.text,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const Spacer(),
                TextButton(
                  onPressed: _finish,
                  child: Text(
                    s.t('skip'),
                    style: TextStyle(color: VelloColors.muted),
                  ),
                ),
              ],
            ),
            Expanded(
              child: PageView(
                controller: _pages,
                onPageChanged: (i) => setState(() => _page = i),
                children: [
                  for (final (icon, color, title, desc) in _slides)
                    Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 180,
                            height: 180,
                            decoration: BoxDecoration(
                              color: color,
                              borderRadius: BorderRadius.circular(44),
                            ),
                            child: Icon(icon, size: 96, color: Colors.white),
                          ),
                          const SizedBox(height: 40),
                          Text(
                            s.t(title),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.w900,
                              height: 1.2,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            s.t(desc),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: VelloColors.muted,
                              fontSize: 16,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: SizedBox(
                width: double.infinity,
                height: 50,
                child: FilledButton(
                  key: const Key('onb_next'),
                  onPressed: last
                      ? _finish
                      : () => _pages.nextPage(
                          duration: const Duration(milliseconds: 250),
                          curve: Curves.easeOut,
                        ),
                  child: Text(last ? s.t('getStarted') : s.t('next')),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
