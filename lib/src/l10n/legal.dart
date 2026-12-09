/// Terms of use and privacy policy shown in the app.
///
/// Before launch: have a lawyer review both, put the operating company's legal
/// name and address where it says "Vello", and publish the same text on a web
/// page (both app stores ask for a privacy policy URL).
library;

const legalUpdated = '2026-12-10';

typedef LegalSection = (String title, String body);

const legalDocs = <String, Map<String, List<LegalSection>>>{
  'terms': {'ar': _termsAr, 'en': _termsEn},
  'privacy': {'ar': _privacyAr, 'en': _privacyEn},
};

const _termsAr = <LegalSection>[
  (
    'من نحن',
    'Vello تطبيق مجاني تكسب فيه عملات من الألعاب والاستبيانات والعروض والإعلانات، وتستبدلها بمكافآت. باستخدامك التطبيق أنت توافق على هذي الشروط. إذا ما توافق، لا تستخدم التطبيق.',
  ),
  (
    'من يقدر يستخدم التطبيق',
    'لازم يكون عمرك 18 سنة أو أكثر، أو السن القانوني في بلدك إذا كان أكبر. حساب واحد فقط لكل شخص ولكل جهاز. ممنوع الحساب المشترك أو الحسابات الوهمية.',
  ),
  (
    'العملات',
    'العملات نقاط مكافأة داخل التطبيق، مو فلوس ولا لها قيمة نقدية إلا لما تستبدلها من متجر المكافآت. ما تنباع ولا تنتقل لحساب ثاني. السعر الحالي: 1,000 عملة = 1 دولار، والحد الأدنى للسحب 1,000 عملة. نقدر نغيّر الأسعار والحدود مع إشعار مسبق داخل التطبيق.',
  ),
  (
    'العروض والاستبيانات',
    'العروض والاستبيانات تقدمها شركات شريكة، وهي اللي تقرر إذا المهمة اكتملت. ممكن يتأخر تأكيد بعض العروض لأيام. إذا الشريك ألغى مكافأة (مثلاً بسبب استرجاع مبلغ أو تلاعب)، نخصم العملات المقابلة.',
  ),
  (
    'السحب',
    'نراجع كل طلب سحب قبل الإرسال، وأول طلب ممكن ياخذ من 24 إلى 72 ساعة. لازم تدخل إيميل صحيح باسمك. إذا رفضنا الطلب ترجع العملات لرصيدك، إلا إذا كان الرفض بسبب مخالفة.',
  ),
  (
    'الممنوعات',
    'ممنوع: أكثر من حساب، الـ VPN أو البروكسي لتغيير الدولة، المحاكيات، البوتات والسكربتات، التلاعب بالألعاب أو العروض، أو بيع الحساب. المخالفة تعني إيقاف الحساب وإلغاء العملات وطلبات السحب المعلقة.',
  ),
  (
    'إيقاف الحساب وحذفه',
    'نقدر نوقف أي حساب يخالف الشروط. وتقدر أنت تحذف حسابك متى ما تبي من الإعدادات > الأمان. الحذف نهائي ويلغي رصيدك.',
  ),
  (
    'حدود المسؤولية',
    'نقدم التطبيق "كما هو". ما نضمن توفر العروض دائماً ولا عدد معين من العملات. ما نتحمل مسؤولية تطبيقات أو مواقع الشركاء.',
  ),
  (
    'التعديلات والتواصل',
    'ممكن نحدّث هذي الشروط، ونبلغك داخل التطبيق قبل أي تغيير مهم. للأسئلة: support@vello.app',
  ),
];

const _termsEn = <LegalSection>[
  (
    'About Vello',
    'Vello is a free app where you earn coins from games, surveys, offers and ads, and redeem them for rewards. By using the app you accept these terms. If you do not accept them, do not use the app.',
  ),
  (
    'Who can use it',
    'You must be 18 or older, or the age of majority where you live if higher. One account per person and per device. Shared or fake accounts are not allowed.',
  ),
  (
    'Coins',
    'Coins are in-app reward points, not money, and have no cash value until redeemed in the rewards store. They cannot be sold or moved to another account. Current rate: 1,000 coins = \$1; minimum cash out is 1,000 coins. We may change rates and limits with notice in the app.',
  ),
  (
    'Offers and surveys',
    'Offers and surveys are provided by partner companies, who decide whether a task was completed. Some offers take days to confirm. If a partner reverses a reward (for example after a refund or fraud), we remove the matching coins.',
  ),
  (
    'Cash out',
    'We review every cash-out request before sending it; the first one can take 24 to 72 hours. Use a valid email in your own name. If we reject a request, the coins go back to your balance unless the rejection is for a rule violation.',
  ),
  (
    'Not allowed',
    'Multiple accounts, VPNs or proxies to change country, emulators, bots or scripts, manipulating games or offers, or selling accounts. Violations lead to suspension and loss of coins and pending cash-outs.',
  ),
  (
    'Suspension and deletion',
    'We may suspend accounts that break these terms. You can delete your account at any time in Settings > Security. Deletion is permanent and removes your balance.',
  ),
  (
    'Liability',
    'The app is provided "as is". We do not guarantee that offers are always available or any amount of coins. We are not responsible for partner apps or websites.',
  ),
  (
    'Changes and contact',
    'We may update these terms and will tell you in the app before important changes. Questions: support@vello.app',
  ),
];

const _privacyAr = <LegalSection>[
  (
    'ملخص',
    'نجمع أقل قدر من البيانات نحتاجه عشان نشغّل التطبيق، ونحسب عملاتك، ونرسل مكافآتك، ونمنع التلاعب. ما نبيع بياناتك.',
  ),
  (
    'وش نجمع',
    'الحساب: الإيميل أو حساب Google/Apple اللي سجلت فيه.\nالنشاط: الألعاب، العملات، العروض المكتملة، طلبات السحب.\nالجهاز: نوع الجهاز، النظام، معرّف الإعلانات، عنوان IP والدولة التقريبية منه.\nالسحب: إيميل PayPal أو الإيميل اللي توصله بطاقة الهدية.',
  ),
  (
    'ليش نستخدمها',
    'نشغّل حسابك ونحسب رصيدك، نرسل المكافآت، نكشف الحسابات المكررة والتلاعب، نعرض عروض وإعلانات تناسب دولتك، ونرد على طلبات الدعم.',
  ),
  (
    'مع من نشاركها',
    'الاستضافة وقاعدة البيانات: Supabase.\nالإعلانات: Google AdMob.\nشركاء العروض والاستبيانات: نعطيهم معرّف مستخدم مجهول عشان يأكدون مهامك.\nمزودي المكافآت: PayPal وموزعي بطاقات الهدايا، فقط عند السحب.\nوالجهات الرسمية إذا طلب القانون.',
  ),
  (
    'مدة الحفظ',
    'نحفظ بياناتك طول ما حسابك موجود. لما تحذف حسابك نحذف بياناتك، ونحتفظ فقط بسجلات المدفوعات اللي يطلبها القانون.',
  ),
  (
    'حقوقك',
    'تقدر تطلب نسخة من بياناتك أو تصحيحها، وتقدر تحذف حسابك بنفسك من الإعدادات > الأمان. وتقدر توقف الإعلانات المخصصة من إعدادات جوالك.',
  ),
  (
    'الأطفال',
    'التطبيق مو موجّه لمن هم أقل من 18 سنة، وما نجمع بياناتهم عن قصد.',
  ),
  (
    'الأمان',
    'الاتصال مشفّر، وكل عمليات العملات تتم على الخادم بقواعد صارمة، وما أحد يقدر يشوف بياناتك غيرك.',
  ),
  ('التواصل', 'لأي سؤال عن الخصوصية: privacy@vello.app'),
];

const _privacyEn = <LegalSection>[
  (
    'Summary',
    'We collect the least data we need to run the app, count your coins, send your rewards and stop fraud. We do not sell your data.',
  ),
  (
    'What we collect',
    'Account: the email or Google/Apple account you sign in with.\nActivity: games, coins, completed offers, cash-out requests.\nDevice: model, OS, advertising ID, IP address and the approximate country from it.\nCash out: the PayPal email or the email that receives a gift card.',
  ),
  (
    'Why',
    'To run your account and balance, send rewards, detect duplicate accounts and fraud, show offers and ads for your country, and answer support requests.',
  ),
  (
    'Who we share it with',
    'Hosting and database: Supabase.\nAds: Google AdMob.\nOffer and survey partners: an anonymous user ID so they can confirm your tasks.\nReward providers: PayPal and gift card distributors, only when you cash out.\nAuthorities when the law requires it.',
  ),
  (
    'How long we keep it',
    'As long as your account exists. When you delete your account we delete your data, keeping only payment records the law requires.',
  ),
  (
    'Your rights',
    'You can ask for a copy of your data or a correction, and delete your account yourself in Settings > Security. You can turn off personalised ads in your phone settings.',
  ),
  (
    'Children',
    'The app is not meant for anyone under 18 and we do not knowingly collect their data.',
  ),
  (
    'Security',
    'Connections are encrypted, every coin change happens on the server under strict rules, and only you can see your data.',
  ),
  ('Contact', 'Privacy questions: privacy@vello.app'),
];
