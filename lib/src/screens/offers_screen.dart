import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../icons.dart';

import '../data/models.dart';
import '../data/rewards_repository.dart';
import '../l10n/strings.dart';
import '../state/app_state.dart';
import '../theme.dart';
import 'support_sheet.dart';

IconData genreIcon(String genre) => switch (genre) {
  'genre_shooter' => VIcons.crosshairFill,
  'genre_sandbox' => VIcons.cubeFill,
  'genre_strategy' => VIcons.castleTurretFill,
  'genre_battle' => VIcons.fireFill,
  _ => VIcons.gameControllerFill,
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
    this.showProgress = true,
    this.onLongPress,
  });
  final GameOffer offer;

  /// Hide or show again from the list (long press).
  final VoidCallback? onLongPress;
  final double bannerHeight;
  final bool tappable;

  /// Off in fixed-height carousels.
  final bool showProgress;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return GestureDetector(
      key: Key('offer_${offer.id}'),
      onTap: tappable ? () => context.push('/offer/${offer.id}') : null,
      onLongPress: onLongPress,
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
                  if (offer.badge != null)
                    PositionedDirectional(
                      end: 12,
                      top: 10,
                      child: _Badge(offer.badge!),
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
                  if (tappable)
                    _SaveButton(offer.id)
                  else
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
            if (showProgress && offer.doneSteps > 0) _Progress(offer),
          ],
        ),
      ),
    );
  }
}

class _SaveButton extends StatelessWidget {
  const _SaveButton(this.offerId);
  final String offerId;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final app = AppScope.of(context);
    final on = app.isSaved(offerId);
    return IconButton(
      key: Key('save_$offerId'),
      tooltip: s.t(on ? 'unsaveOffer' : 'saveOffer'),
      onPressed: () => app.toggleSaved(offerId),
      icon: AnimatedSwitcher(
        duration: const Duration(milliseconds: 180),
        transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
        child: Icon(
          on ? VIcons.heartFill : VIcons.heart,
          key: ValueKey(on),
          color: on ? VelloColors.pink : VelloColors.muted,
          size: 22,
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

/// Pink "Hot" or white "New" tag on an offer banner.
class _Badge extends StatelessWidget {
  const _Badge(this.kind);
  final String kind;

  @override
  Widget build(BuildContext context) {
    final hot = kind == 'hot';
    return Container(
      key: Key('badge_$kind'),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: hot ? VelloColors.pink : Colors.white,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (hot) ...[
            const Icon(VIcons.fireFill, color: Colors.white, size: 12),
            const SizedBox(width: 3),
          ],
          Text(
            S.of(context).t('badge_$kind'),
            style: TextStyle(
              color: hot ? Colors.white : Colors.black,
              fontSize: 11,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

/// The "Play & earn" tab: search, genre filter, then the offer cards.
class GameOffersList extends StatefulWidget {
  const GameOffersList({super.key});

  @override
  State<GameOffersList> createState() => _GameOffersListState();
}

class _GameOffersListState extends State<GameOffersList> {
  final _search = TextEditingController();
  String? _genre;

  /// Biggest total reward first instead of the default order.
  bool _topFirst = false;

  /// Only offers the player saved.
  bool _savedOnly = false;

  /// Only offers that can be finished within a week.
  bool _quickOnly = false;

  /// Show offers the player hid, dimmed, so they can bring them back.
  bool _showHidden = false;

  void _toggleHide(AppState app, GameOffer o) {
    final s = S.of(context);
    final hiding = !app.isHidden(o.id);
    app.toggleHidden(o.id);
    HapticFeedback.selectionClick();
    final messenger = ScaffoldMessenger.of(context)..hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        key: const Key('hide_snack'),
        // With an action the snack bar would stay until tapped.
        persist: false,
        content: Text(
          s
              .t(hiding ? 'offerHidden' : 'offerShown')
              .replaceAll('{name}', o.title),
        ),
        action: hiding
            ? SnackBarAction(
                key: const Key('hide_undo'),
                label: s.t('undo'),
                onPressed: () => app.toggleHidden(o.id),
              )
            : null,
      ),
    );
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  bool _matches(S s, GameOffer o) {
    final q = _search.text.trim().toLowerCase();
    if (_genre != null && o.genre != _genre) return false;
    if (q.isEmpty) return true;
    return o.title.toLowerCase().contains(q) ||
        o.studio.toLowerCase().contains(q) ||
        s.t(o.genre).toLowerCase().contains(q);
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final app = AppScope.of(context);
    return FutureBuilder<List<GameOffer>>(
      // Rebuilt when the balance changes, so progress stays current.
      key: ValueKey(app.balance),
      future: app.repo.gameOffers(),
      builder: (context, snap) {
        if (!snap.hasData) return const Skeleton(blocks: [48, 190, 190]);
        final all = snap.data!;
        if (all.isEmpty) {
          return EmptyState(
            icon: VIcons.gameControllerFill,
            text: s.t('noOffers'),
          );
        }
        final genres = {for (final o in all) o.genre}.toList();
        final offers = all
            .where((o) => _matches(s, o))
            .where((o) => !_savedOnly || app.isSaved(o.id))
            .where((o) => !_quickOnly || o.daysToComplete <= quickOfferDays)
            .where((o) => _showHidden || !app.isHidden(o.id))
            .toList();
        final hiddenCount = all.where((o) => app.isHidden(o.id)).length;
        if (_topFirst) {
          offers.sort((a, b) => b.totalCoins.compareTo(a.totalCoins));
        }
        // Finished offers go to the end; nothing left to earn there.
        final sorted = [
          ...offers.where((o) => !o.finished),
          ...offers.where((o) => o.finished),
        ];
        offers
          ..clear()
          ..addAll(sorted);
        Widget chip(String? g) {
          final on = _genre == g;
          return Padding(
            padding: const EdgeInsetsDirectional.only(end: 8),
            child: ChoiceChip(
              key: Key('genre_${g ?? 'all'}'),
              label: Text(g == null ? s.t('all') : s.t(g)),
              selected: on,
              showCheckmark: false,
              selectedColor: VelloColors.text,
              labelStyle: TextStyle(
                color: on ? VelloColors.bg : VelloColors.text,
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
              onSelected: (_) => setState(() => _genre = g),
            ),
          );
        }

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: [
            Text(
              s.t('playEarnSub'),
              style: TextStyle(color: VelloColors.muted, fontSize: 13),
            ),
            const SizedBox(height: 10),
            Container(
              decoration: BoxDecoration(
                color: VelloColors.card,
                borderRadius: BorderRadius.circular(12),
              ),
              child: ExpansionTile(
                key: const Key('tips'),
                shape: const Border(),
                collapsedShape: const Border(),
                leading: const Icon(
                  VIcons.lightningFill,
                  color: VelloColors.gold,
                ),
                title: Text(
                  s.t('tipsTitle'),
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                expandedCrossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final i in [1, 2, 3, 4])
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        '$i. ${s.t('tip$i')}',
                        style: TextStyle(color: VelloColors.muted, height: 1.4),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('offer_search'),
              controller: _search,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: s.t('searchGames'),
                prefixIcon: const Icon(VIcons.magnifyingGlass),
                isDense: true,
                suffixIcon: _search.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: s.t('clearSearch'),
                        icon: const Icon(VIcons.xBold, size: 16),
                        onPressed: () => setState(_search.clear),
                      ),
              ),
            ),
            const SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 8),
                    child: FilterChip(
                      key: const Key('sort_top'),
                      avatar: Icon(
                        VIcons.coinsFill,
                        size: 16,
                        color: _topFirst ? VelloColors.bg : VelloColors.gold,
                      ),
                      label: Text(s.t('topReward')),
                      selected: _topFirst,
                      showCheckmark: false,
                      selectedColor: VelloColors.gold,
                      labelStyle: TextStyle(
                        color: _topFirst ? VelloColors.bg : VelloColors.text,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                      onSelected: (v) => setState(() => _topFirst = v),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 8),
                    child: FilterChip(
                      key: const Key('filter_saved'),
                      avatar: Icon(
                        VIcons.heartFill,
                        size: 16,
                        color: _savedOnly ? Colors.white : VelloColors.pink,
                      ),
                      label: Text(
                        '${s.t('savedOffers')} (${app.savedOffers.length})',
                      ),
                      selected: _savedOnly,
                      showCheckmark: false,
                      selectedColor: VelloColors.pink,
                      labelStyle: TextStyle(
                        color: _savedOnly ? Colors.white : VelloColors.text,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                      onSelected: (v) => setState(() => _savedOnly = v),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 8),
                    child: FilterChip(
                      key: const Key('filter_quick'),
                      avatar: Icon(
                        VIcons.timerFill,
                        size: 16,
                        color: _quickOnly ? VelloColors.bg : VelloColors.cyan,
                      ),
                      label: Text(s.t('quickOffers')),
                      selected: _quickOnly,
                      showCheckmark: false,
                      selectedColor: VelloColors.cyan,
                      labelStyle: TextStyle(
                        color: _quickOnly ? VelloColors.bg : VelloColors.text,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                      onSelected: (v) => setState(() => _quickOnly = v),
                    ),
                  ),
                  chip(null),
                  for (final g in genres) chip(g),
                ],
              ),
            ),
            const SizedBox(height: 14),
            if (offers.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 24),
                child: Text(
                  s.t('noResults'),
                  key: const Key('offers_none'),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: VelloColors.muted),
                ),
              ),
            for (final o in offers) ...[
              Opacity(
                opacity: app.isHidden(o.id) ? 0.45 : 1,
                child: GameOfferCard(
                  offer: o,
                  onLongPress: () => _toggleHide(app, o),
                ),
              ),
              const SizedBox(height: 14),
            ],
            if (hiddenCount > 0)
              Center(
                child: TextButton.icon(
                  key: const Key('show_hidden'),
                  onPressed: () => setState(() => _showHidden = !_showHidden),
                  icon: Icon(
                    _showHidden ? VIcons.eyeSlash : VIcons.eye,
                    size: 18,
                    color: VelloColors.muted,
                  ),
                  label: Text(
                    _showHidden
                        ? s.t('hideHiddenOffers')
                        : s
                              .t('showHiddenOffers')
                              .replaceAll('{n}', '$hiddenCount'),
                    style: TextStyle(color: VelloColors.muted),
                  ),
                ),
              )
            else if (offers.length > 1)
              Center(
                child: Text(
                  s.t('hideOfferTip'),
                  key: const Key('hide_tip'),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: VelloColors.muted, fontSize: 12),
                ),
              ),
          ],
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
      if (coins > 0) {
        messenger.showSnackBar(
          SnackBar(content: Text('+$coins ${s.t('coins')}')),
        );
      }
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
      appBar: AppBar(
        title: Text(offer.title),
        actions: [
          IconButton(
            key: const Key('offer_share'),
            tooltip: s.t('shareOffer'),
            icon: const Icon(VIcons.shareFatFill),
            onPressed: () async {
              final app = AppScope.of(context);
              final messenger = ScaffoldMessenger.of(context);
              var code = '';
              try {
                code = (await app.repo.profile()).referralCode;
              } catch (_) {
                // Offline: share without a code.
              }
              final text = s
                  .t(code.isEmpty ? 'shareOfferNoCode' : 'shareOfferText')
                  .replaceAll('{game}', offer.title)
                  .replaceAll('{n}', formatCoins(offer.totalCoins))
                  .replaceAll('{code}', code);
              await Clipboard.setData(ClipboardData(text: text));
              messenger.showSnackBar(
                SnackBar(content: Text(s.t('challengeCopied'))),
              );
            },
          ),
        ],
      ),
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
              if (offer.doneSteps > 0 || offer.finished)
                Center(
                  child: TextButton(
                    key: const Key('offer_missing'),
                    onPressed: () => showSupportForm(
                      context,
                      topic: 'coins',
                      text: s
                          .t('missingCoinsText')
                          .replaceAll('{game}', offer.title),
                    ),
                    child: Text(s.t('missingCoins')),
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
                            VIcons.checkBold,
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
