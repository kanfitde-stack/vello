import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/models.dart';
import '../icons.dart';
import '../l10n/strings.dart';
import '../state/app_state.dart';
import '../theme.dart';

/// "Challenge a friend": copies the score with the player's invite code, so
/// a good round turns into an invite.
class ChallengeButton extends StatelessWidget {
  const ChallengeButton({
    super.key,
    required this.titleKey,
    required this.score,
  });

  final String titleKey;
  final int score;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    if (score <= 0) return const SizedBox.shrink();
    return TextButton.icon(
      key: const Key('challenge'),
      onPressed: () async {
        final app = AppScope.of(context);
        final messenger = ScaffoldMessenger.of(context);
        String code = '';
        try {
          code = (await app.repo.profile()).referralCode;
        } catch (_) {
          // Offline: send the score without a code.
        }
        final text = challengeText(
          template: s.t(code.isEmpty ? 'challengeNoCode' : 'challengeText'),
          game: s.t(titleKey),
          score: score,
          code: code,
        );
        await Clipboard.setData(ClipboardData(text: text));
        messenger.showSnackBar(SnackBar(content: Text(s.t('challengeCopied'))));
      },
      icon: const Icon(VIcons.shareFatFill, size: 18, color: VelloColors.pink),
      label: Text(
        s.t('challengeFriend'),
        style: const TextStyle(fontWeight: FontWeight.w800),
      ),
    );
  }
}
