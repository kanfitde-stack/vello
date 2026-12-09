import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../data/economy.dart';
import '../data/models.dart';
import '../l10n/strings.dart';
import '../state/app_state.dart';
import '../theme.dart';

class WithdrawScreen extends StatefulWidget {
  const WithdrawScreen({super.key});
  @override
  State<WithdrawScreen> createState() => _WithdrawScreenState();
}

class _WithdrawScreenState extends State<WithdrawScreen> {
  PayoutMethod _method = PayoutMethod.paypal;
  final _email = TextEditingController();
  final _amount = TextEditingController(text: '${Economy.minWithdrawCoins}');
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    _amount.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final s = S.of(context);
    final email = _email.text.trim();
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      setState(() => _error = s.t('err_bad_destination'));
      return;
    }
    final coins = int.tryParse(_amount.text.trim()) ?? 0;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await AppScope.of(context).run((r) => r.requestWithdrawal(
          coins: coins, method: _method, destination: email));
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(s.t('requestSent'))));
      context.pop();
    } catch (e) {
      setState(() => _error = s.error(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final balance = AppScope.of(context).balance;
    return Scaffold(
      appBar: AppBar(title: Text(s.t('withdraw'))),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Row(children: [Text('${s.t('balance')}: '), CoinAmount(balance)]),
        const SizedBox(height: 4),
        Text(s.t('minWithdraw'), style: TextStyle(color: Colors.grey.shade700)),
        const SizedBox(height: 20),
        Text(s.t('method'), style: const TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        SegmentedButton<PayoutMethod>(
          segments: [
            ButtonSegment(value: PayoutMethod.paypal, label: Text(s.t('paypal')), icon: const Icon(Icons.payments_rounded)),
            ButtonSegment(value: PayoutMethod.giftCard, label: Text(s.t('giftCard')), icon: const Icon(Icons.card_giftcard_rounded)),
          ],
          selected: {_method},
          onSelectionChanged: (v) => setState(() => _method = v.first),
        ),
        const SizedBox(height: 16),
        TextField(
          key: const Key('email'),
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          decoration: InputDecoration(
            labelText: _method == PayoutMethod.paypal ? s.t('paypalEmail') : s.t('giftEmail'),
            border: const OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          key: const Key('amount'),
          controller: _amount,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(labelText: s.t('amount'), border: const OutlineInputBorder()),
        ),
        if (_error != null) ...[
          const SizedBox(height: 12),
          Text(_error!, key: const Key('error'), style: const TextStyle(color: Colors.red)),
        ],
        const SizedBox(height: 20),
        FilledButton(
          key: const Key('submit'),
          onPressed: _busy ? null : _submit,
          style: FilledButton.styleFrom(backgroundColor: VelloColors.violet, foregroundColor: Colors.white),
          child: Text(s.t('submit')),
        ),
      ]),
    );
  }
}
