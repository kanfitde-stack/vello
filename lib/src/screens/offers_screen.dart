import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../data/models.dart';
import '../data/rewards_repository.dart';
import '../l10n/strings.dart';
import '../state/app_state.dart';
import '../theme.dart';

IconData genreIcon(String genre) => switch (genre) {
  'genre_shooter' => Icons.gps_fixed_rounded,
  'genre_sandbox' => Icons.view_in_ar_rounded,
  'genre_strategy' => Icons.castle_rounded,
  'genre_battle' => Icons.local_fire_department_rounded,
  _ => Icons.sports_esports_rounded,
};

String stepText(S s, OfferStep step) =>
    step.text ?? s.t('step_${step.kind}').replaceAll('{n}', '${step.n}');

/// Square game icon: brand color with the title's initials. The provider's
/// real icon replaces it in production.
class GameTile extends StatelessWidget {
  const GameTile(this.offer, {super.key, this.size = 48});
  final GameOffer offer;
  final double size;

  @override
  Widget build(BuildContext context) {
    final initials = offer.title
        .split(RegExp(r'[\s:]+'))
        .where((w) => w.isNotEmpty && w[0] != w[0].toLowerCase())
        .take(2)
        .map((w) => w[0])
        .join();
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Color(offer.color),
        borderRadius: BorderRadius.circular(size * 0.24),
        border: Border.all(color: Colors.white24, width: 1),
      ),
      child: Text(
        initials.toUpperCase(),
        style: TextStyle(
          color: Colors.white,
          fontSize: size * 0.36,
          fontWeight: FontWeight.w900,
          height: 1,
        ),
      ),
    );
  }
}

/// Store-listing style card: banner on top, icon + name + "up to" below.
class GameOfferCard extends StatelessWidget {
  const GameOfferCard({
    super.key,
    required this.offer,
    this.bannerHeight = 128,
    this.tappable = true,
  });
  final GameOffer offer;
  final double bannerHeight;
  final bool tappable;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return GestureDetector(
      key: Key('offer_${offer.id}'),
      onTap: tappable ? () => context.push('/offer/${offer.id}') : null,
      child: Container(
        decoration: BoxDecoration(
          color: VelloColors.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: VelloColors.line),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              height: bannerHeight,
              color: Color(offer.color),
              child: Stack(
                children: [
                  PositionedDirectional(
                    end: -18,
                    top: -14,
                    child: Icon(
                      genreIcon(offer.genre),
                      size: bannerHeight * 1.2,
                      color: Colors.white.withValues(alpha: 0.16),
                    ),
                  ),
                  PositionedDirectional(
                    start: 12,
                    bottom: 10,
                    end: 12,
                    child: Text(
                      offer.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                        height: 1.1,
                      ),
                    ),
                  ),
                  PositionedDirectional(
                    start: 12,
                    top: 10,
                    child: _Chip(
                      s
                          .t('stepsCount')
                          .replaceAll('{n}', '${offer.steps.length}'),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
              child: Row(
                children: [
                  GameTile(offer, size: 44),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          offer.studio,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                          ),
                        ),
                        Text(
                          '${s.t(offer.genre)} · ${s.t('daysToComplete').replaceAll('{n}', '${offer.daysToComplete}')}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: VelloColors.muted,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        s.t('upTo'),
                        style: TextStyle(
                          color: VelloColors.muted,
                          fontSize: 11,
                        ),
                      ),
                      CoinAmount(
                        offer.totalCoins,
                        size: 17,
                        weight: FontWeight.w900,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (offer.doneSteps > 0) _Progress(offer),
          ],
        ),
      ),
    );
  }
}

class _Progress extends StatelessWidget {
  const _Progress(this.offer);
  final GameOffer offer;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      child: Row(
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: offer.doneSteps / offer.steps.length,
                minHeight: 5,
                color: VelloColors.pink,
                backgroundColor: VelloColors.cardHigh,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Text(
            s
                .t('stepsDone')
                .replaceAll('{a}', '${offer.doneSteps}')
                .replaceAll('{b}', '${offer.steps.length}'),
            style: TextStyle(color: VelloColors.muted, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: Colors.black54,
      borderRadius: BorderRadius.circular(6),
    ),
    child: Text(
      text,
      style: const TextStyle(
        color: Colors.white,
        fontSize: 11,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}

/// The "Play & earn" tab: a feed of game offer cards.
class GameOffersList extends StatelessWidget {
  const GameOffersList({super.key});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final app = AppScope.of(context);
    return FutureBuilder<List<GameOffer>>(
      // Rebuilt when the balance changes, so progress stays current.
      key: ValueKey(app.balance),
      future: app.repo.gameOffers(),
      builder: (context, snap) {
        if (!snap.hasData) {
          return const Center(
            child: CircularProgressIndicator(color: VelloColors.pink),
          );
        }
        final offers = snap.data!;
        if (offers.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Text(
                s.t('noOffers'),
                textAlign: TextAlign.center,
                style: TextStyle(color: VelloColors.muted),
              ),
            ),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          itemCount: offers.length + 1,
          separatorBuilder: (_, _) => const SizedBox(height: 14),
          itemBuilder: (context, i) {
            if (i == 0) {
              return Text(
                s.t('playEarnSub'),
                style: TextStyle(color: VelloColors.muted, fontSize: 13),
              );
            }
            return GameOfferCard(offer: offers[i - 1]);
          },
        );
      },
    );
  }
}

/// One offer: every goal with its reward, and the install button.
class OfferDetailScreen extends StatefulWidget {
  const OfferDetailScreen({super.key, required this.offerId});
  final String offerId;

  @override
  State<OfferDetailScreen> createState() => _OfferDetailScreenState();
}

class _OfferDetailScreenState extends State<OfferDetailScreen> {
  GameOffer? _offer;
  bool _missing = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _load();
  }

  @override
  void didUpdateWidget(OfferDetailScreen old) {
    super.didUpdateWidget(old);
    if (old.offerId != widget.offerId) _load();
  }

  Future<void> _load() async {
    final offers = await AppScope.of(context).repo.gameOffers();
    if (!mounted) return;
    setState(() {
      _offer = offers.where((o) => o.id == widget.offerId).firstOrNull;
      _missing = _offer == null;
    });
  }

  Future<void> _go() async {
    final app = AppScope.of(context);
    final s = S.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final repo = app.repo;
    if (repo is DemoRewardsRepository) {
      final coins = repo.completeNextOfferStep(widget.offerId);
      await app.refresh();
      await _load();
      if (coins > 0)
        messenger.showSnackBar(
          SnackBar(content: Text('+$coins ${s.t('coins')}')),
        );
      return;
    }
    // Production: open the provider's tracking link for this offer (it sends
    // the user to the store with attribution). Coins arrive by postback.
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final offer = _offer;
    if (offer == null) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(
          child: _missing
              ? Text(s.t('noOffers'))
              : const CircularProgressIndicator(color: VelloColors.pink),
        ),
      );
    }
    final isDemo = AppScope.of(context).repo is DemoRewardsRepository;
    return Scaffold(
      appBar: AppBar(title: Text(offer.title)),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: GameOfferCard(
              offer: offer,
              bannerHeight: 170,
              tappable: false,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    s.t('offerTotal'),
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 17,
                    ),
                  ),
                ),
                CoinAmount(offer.totalCoins, size: 20, weight: FontWeight.w900),
              ],
            ),
          ),
          for (var i = 0; i < offer.steps.length; i++)
            _StepRow(
              index: i,
              step: offer.steps[i],
              state: i < offer.doneSteps
                  ? _StepState.done
                  : i == offer.doneSteps
                  ? _StepState.next
                  : _StepState.locked,
              last: i == offer.steps.length - 1,
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: VelloColors.card,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s.t('offerRules'),
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    s.t('offerNote'),
                    style: TextStyle(
                      color: VelloColors.muted,
                      fontSize: 13,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (isDemo && !offer.finished)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    s.t('demoOfferNote'),
                    style: TextStyle(color: VelloColors.muted, fontSize: 11),
                  ),
                ),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton(
                  key: const Key('offer_go'),
                  style: FilledButton.styleFrom(
                    backgroundColor: VelloColors.pink,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    textStyle: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                    ),
                  ),
                  onPressed: offer.finished ? null : _go,
                  child: Text(
                    offer.finished
                        ? s.t('offerDone')
                        : offer.doneSteps == 0
                        ? s.t('installPlay')
                        : s.t('keepPlaying'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

enum _StepState { done, next, locked }

class _StepRow extends StatelessWidget {
  const _StepRow({
    required this.index,
    required this.step,
    required this.state,
    required this.last,
  });
  final int index;
  final OfferStep step;
  final _StepState state;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final done = state == _StepState.done;
    final next = state == _StepState.next;
    return IntrinsicHeight(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: 32,
              child: Column(
                children: [
                  const SizedBox(height: 12),
                  Container(
                    width: 28,
                    height: 28,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: done
                          ? VelloColors.green
                          : (next ? VelloColors.pink : VelloColors.cardHigh),
                    ),
                    child: done
                        ? const Icon(
                            Icons.check_rounded,
                            size: 18,
                            color: Colors.black,
                          )
                        : Text(
                            '${index + 1}',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                              color: next ? Colors.white : VelloColors.muted,
                            ),
                          ),
                  ),
                  if (!last)
                    Expanded(
                      child: Container(
                        width: 2,
                        color: done ? VelloColors.green : VelloColors.line,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Text(
                  stepText(s, step),
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: next ? FontWeight.w800 : FontWeight.w600,
                    color: state == _StepState.locked
                        ? VelloColors.muted
                        : VelloColors.text,
                    decoration: done ? TextDecoration.lineThrough : null,
                    decorationColor: VelloColors.muted,
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Align(
                alignment: Alignment.topCenter,
                child: Opacity(
                  opacity: done ? 0.5 : 1,
                  child: CoinPill(step.coins),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
