import 'package:material_ui/material_ui.dart';

/// Small hand-written translation table (Arabic first, English second).
class S {
  S(this.lang);
  final String lang;

  static S of(BuildContext context) =>
      S(Localizations.localeOf(context).languageCode);

  static const _t = <String, List<String>>{
    'appName': ['Vello', 'Vello'],
    'home': ['الرئيسية', 'Home'],
    'games': ['الألعاب', 'Games'],
    'earn': ['اكسب', 'Earn'],
    'wallet': ['المحفظة', 'Wallet'],
    'balance': ['رصيدك', 'Your balance'],
    'coins': ['عملة', 'coins'],
    'dailyBonus': ['مكافأة اليوم', 'Daily bonus'],
    'claim': ['استلم', 'Claim'],
    'claimed': ['استلمتها اليوم، ارجع بكرة', 'Claimed today, come back tomorrow'],
    'play': ['العب', 'Play'],
    'tapRush': ['اضغط بسرعة', 'Tap Rush'],
    'tapRushDesc': ['اضغط الدوائر قبل ما تختفي. 30 ثانية.', 'Tap the circles before they vanish. 30 seconds.'],
    'score': ['النقاط', 'Score'],
    'timeLeft': ['الوقت', 'Time'],
    'roundOver': ['انتهت الجولة', 'Round over'],
    'youEarned': ['كسبت', 'You earned'],
    'playAgain': ['العب مرة ثانية', 'Play again'],
    'surveys': ['استبيانات', 'Surveys'],
    'offers': ['عروض', 'Offers'],
    'minutes': ['دقيقة', 'min'],
    'start': ['ابدأ', 'Start'],
    'noTasks': ['ما فيه مهام حالياً', 'No tasks right now'],
    'history': ['السجل', 'History'],
    'withdraw': ['اسحب', 'Withdraw'],
    'withdrawals': ['طلبات السحب', 'Withdrawals'],
    'method': ['طريقة السحب', 'Payout method'],
    'paypal': ['PayPal', 'PayPal'],
    'giftCard': ['بطاقة هدايا', 'Gift card'],
    'paypalEmail': ['إيميل PayPal', 'PayPal email'],
    'giftEmail': ['الإيميل لاستلام البطاقة', 'Email to receive the card'],
    'amount': ['المبلغ (عملات)', 'Amount (coins)'],
    'minWithdraw': ['الحد الأدنى 1,000 عملة = 1 دولار', 'Minimum 1,000 coins = \$1'],
    'submit': ['أرسل الطلب', 'Submit request'],
    'requestSent': ['تم إرسال طلب السحب', 'Withdrawal requested'],
    'pending': ['بالانتظار', 'Pending'],
    'reviewing': ['قيد المراجعة', 'Under review'],
    'approved': ['تمت الموافقة', 'Approved'],
    'paid': ['تم الدفع', 'Paid'],
    'rejected': ['مرفوض', 'Rejected'],
    'err_below_minimum': ['المبلغ أقل من الحد الأدنى', 'Below the minimum'],
    'err_insufficient_balance': ['رصيدك ما يكفي', 'Not enough balance'],
    'err_bad_destination': ['اكتب إيميل صحيح', 'Enter a valid email'],
    'err_generic': ['صار خطأ، حاول مرة ثانية', 'Something went wrong, try again'],
    'src_game': ['لعبة', 'Game'],
    'src_survey': ['استبيان', 'Survey'],
    'src_offer': ['عرض', 'Offer'],
    'src_daily': ['مكافأة يومية', 'Daily bonus'],
    'src_referral': ['دعوة صديق', 'Referral'],
    'src_withdrawal': ['سحب', 'Withdrawal'],
    'src_adjustment': ['تعديل', 'Adjustment'],
    'empty': ['ما فيه شيء للحين', 'Nothing yet'],
    'demoMode': ['وضع التجربة: العملات وهمية', 'Demo mode: coins are not real'],
    'language': ['English', 'العربية'],
  };

  String t(String key) {
    final v = _t[key];
    if (v == null) return key;
    return lang == 'ar' ? v[0] : v[1];
  }

  String error(Object e) {
    final code = e.toString().replaceAll(RegExp(r'^RewardsException\(|\)$'), '');
    return _t.containsKey('err_$code') ? t('err_$code') : t('err_generic');
  }
}
