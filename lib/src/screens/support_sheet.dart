import 'package:material_ui/material_ui.dart';

import '../data/models.dart';
import '../icons.dart';
import '../l10n/strings.dart';
import '../state/app_state.dart';
import '../theme.dart';

/// Bottom sheet to message support: pick a topic, write, send. The reply
/// arrives later in the player's messages.
Future<void> showSupportForm(
  BuildContext context, {
  String topic = 'other',
  String text = '',
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: VelloColors.bg,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (c) => _SupportForm(topic: topic, text: text),
  );
}

class _SupportForm extends StatefulWidget {
  const _SupportForm({required this.topic, this.text = ''});
  final String topic;
  final String text;

  @override
  State<_SupportForm> createState() => _SupportFormState();
}

class _SupportFormState extends State<_SupportForm> {
  late String _topic = widget.topic;
  late final _text = TextEditingController(text: widget.text);
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final s = S.of(context);
    final app = AppScope.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await app.repo.submitTicket(_topic, _text.text);
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      Navigator.pop(context);
      messenger.showSnackBar(SnackBar(content: Text(s.t('ticketSent'))));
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
        key: const Key('support_form'),
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            s.t('supportTitle'),
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 4),
          Text(
            s.t('supportSub'),
            style: TextStyle(color: VelloColors.muted, fontSize: 13),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final t in SupportTicket.topics)
                ChoiceChip(
                  key: Key('topic_$t'),
                  label: Text(s.t('topic_$t')),
                  selected: _topic == t,
                  showCheckmark: false,
                  selectedColor: VelloColors.text,
                  labelStyle: TextStyle(
                    color: _topic == t ? VelloColors.bg : VelloColors.text,
                    fontWeight: FontWeight.w700,
                  ),
                  onSelected: (_) => setState(() => _topic = t),
                ),
            ],
          ),
          const SizedBox(height: 14),
          TextField(
            key: const Key('support_text'),
            controller: _text,
            minLines: 4,
            maxLines: 8,
            maxLength: 2000,
            decoration: InputDecoration(
              hintText: s.t('supportHint'),
              errorText: _error,
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              key: const Key('support_send'),
              onPressed: _busy ? null : _send,
              icon: const Icon(VIcons.paperPlaneTiltFill, size: 18),
              label: Text(s.t('send')),
            ),
          ),
        ],
      ),
    );
  }
}

/// One-time "Enjoying Vello?" after the first cash out request. "Not
/// really" opens the support form so the player can say why.
Future<void> askRating(BuildContext context) async {
  final s = S.of(context);
  final app = AppScope.of(context);
  await app.markAskedRating();
  if (!context.mounted) return;
  final liked = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      key: const Key('rate_dialog'),
      backgroundColor: VelloColors.card,
      icon: const Icon(VIcons.heartFill, color: VelloColors.pink, size: 40),
      title: Text(s.t('rateTitle')),
      content: Text(s.t('rateBody'), textAlign: TextAlign.center),
      actionsAlignment: MainAxisAlignment.center,
      actions: [
        TextButton(
          key: const Key('rate_no'),
          onPressed: () => Navigator.pop(c, false),
          child: Text(s.t('rateNo')),
        ),
        FilledButton(
          key: const Key('rate_yes'),
          onPressed: () => Navigator.pop(c, true),
          child: Text(s.t('rateYes')),
        ),
      ],
    ),
  );
  if (!context.mounted || liked == null) return;
  if (liked) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(s.t('rateThanks'))));
  } else {
    await showSupportForm(context, topic: 'idea');
  }
}
