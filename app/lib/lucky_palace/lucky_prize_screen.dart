import 'package:flutter/material.dart';
import '../pc_controls.dart';
import '../cat_character.dart';
import '../cat_clothing.dart';
import '../coin_badge.dart';
import '../store.dart';
import 'data/lucky_daily_wheel.dart';
import 'data/lucky_database.dart';
import 'data/lucky_prize_repository.dart';
import 'data/local_lucky_repository.dart';
import 'data/lucky_stats.dart';
import '../house_items_art.dart';
import 'lucky_daily_wheel_card.dart';
import 'lucky_prize_reveal.dart';
import 'lucky_prizes.dart';
import 'lucky_palace_theme.dart';

class LuckyPrizeScreen extends StatefulWidget {
  const LuckyPrizeScreen({
    super.key,
    required this.storage,
    required this.store,
    this.wheel,
  });
  final LuckyDailyWheel? wheel;
  final LuckyDatabase storage;
  final GameStore store;
  @override
  State<LuckyPrizeScreen> createState() => _LuckyPrizeScreenState();
}

class _LuckyPrizeScreenState extends State<LuckyPrizeScreen> {
  late final owner = widget.store.casinoPrizeOwner;
  late final repo = LuckyPrizeRepository(widget.storage, owner);
  final _showcaseKey = GlobalKey();
  late final wheel = widget.wheel ?? LuckyDailyWheel(widget.storage);
  LuckyPrizeProgress? progress;
  LuckyStats? stats;
  bool busy = true;
  String? error;

  // Interactive VIP showroom state (rotation + live outfit try-on).
  double _turn = 0;
  CatOutfit _tryOutfit = const CatOutfit(
    head: 'casino_crown',
    eyes: 'casino_starlight',
    neck: 'casino_love',
    body: 'casino_suit',
  );
  String? _tryingLabel = 'Gala Lucky Palace';

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _checkOwner() {
    if (widget.store.casinoPrizeOwner != owner) {
      throw StateError('La cuenta cambió. Vuelve a abrir Premios.');
    }
  }

  Future<void> _load() async {
    try {
      await repo.recoverPurchase(widget.store);
      final next = await repo.progress();
      final totals = await LuckyStats.load(widget.storage);
      _checkOwner();
      for (final id in next.claimed) {
        if (luckyPrizes.any((p) => p.id == id) &&
            (!widget.store.ownsCasinoPrize(id) ||
                widget.store.saveError != null)) {
          await widget.store.deliverCasinoPrize(id);
          _checkOwner();
        }
      }
      if (mounted) {
        setState(() {
          progress = next;
          stats = totals;
          busy = false;
          error = null;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          busy = false;
          error = 'No se pudo confirmar el premio. Tu canje se conserva. $e';
        });
      }
    }
  }

  Future<void> _buyChipPack(LuckyChipPack pack) async {
    if (busy) return;
    if (widget.store.coins < pack.coinCost) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Necesitas ${pack.coinCost} monedas para comprar ${pack.chips} fichas.',
          ),
        ),
      );
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      _checkOwner();
      await repo.buyChips(widget.store, pack);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '¡Compraste +${pack.chips} fichas por ${pack.coinCost} monedas!',
            ),
          ),
        );
      }
      await _load();
    } catch (e) {
      if (mounted) {
        setState(() {
          busy = false;
          error = 'No se pudo confirmar la compra de fichas. $e';
        });
      }
    }
  }

  Future<void> _redeem(LuckyPrize prize) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      _checkOwner();
      if (!widget.store.ownsCasinoPrize(prize.id)) await repo.redeem(prize.id);
      _checkOwner();
      await widget.store.deliverCasinoPrize(prize.id);
      await _load();
      if (!mounted || error != null) return;
      final dress = await showLuckyPrizeReveal(
        context,
        prize,
        onKeep: () => widget.store.keepMoment(
          '🎰 Canjeamos ${prize.name} en Lucky Palace.',
        ),
      );
      if (dress && mounted) await _dress(clothingById(prize.clothingId)!);
    } catch (e) {
      if (mounted) {
        setState(() {
          busy = false;
          error =
              'No se completó la entrega. Reintenta para recuperarla sin otro cobro. $e';
        });
      }
    }
  }

  Future<void> _dress(CatClothing garment) async {
    for (final cat in CatKind.values) {
      if (widget.store.catCare.outfit(cat).at(garment.slot) != garment.id) {
        await widget.store.catCare.equip(cat, garment);
      }
    }
    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('¡Maru y Lady ya lucen su premio!')),
    );
  }

  Future<void> _refill() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final given = await LocalLuckyRoundRepository(widget.storage).refill();
      await _load();
      if (!given && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(LocalLuckyRoundRepository.refillRefused),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          busy = false;
          error = 'No se pudo recargar: $e';
        });
      }
    }
  }

  void _previewPrizeOnStage(CatClothing garment, String label) {
    setState(() {
      _tryOutfit = _tryOutfit.withItem(garment.slot, garment.id);
      _tryingLabel = label;
    });
    final ctx = _showcaseKey.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(
        ctx,
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
      );
    }
  }

  Widget _vipShowcase() {
    return Container(
      key: _showcaseKey,
      margin: const EdgeInsets.only(top: 14, bottom: 8),
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xff9f7a46), width: 1.5),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xff382548), Color(0xff23172e)],
        ),
      ),
      child: Column(
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [
              Text(
                'PASARELA VIP · ${_tryingLabel ?? 'Vista previa'}',
                style: LuckyPalette.text(14, title: true),
              ),
              TextButton.icon(
                onPressed: () => setState(() {
                  if (_tryingLabel == 'Conjunto actual') {
                    _tryOutfit = const CatOutfit(
                      head: 'casino_crown',
                      eyes: 'casino_starlight',
                      neck: 'casino_love',
                      body: 'casino_suit',
                    );
                    _tryingLabel = 'Gala Lucky Palace';
                  } else {
                    _tryOutfit = const CatOutfit();
                    _tryingLabel = 'Conjunto actual';
                  }
                }),
                icon: const Icon(
                  Icons.auto_awesome_rounded,
                  size: 16,
                  color: LuckyPalette.goldLight,
                ),
                label: Text(
                  _tryingLabel == 'Conjunto actual'
                      ? 'Ver Gala VIP'
                      : 'Sin accesorios VIP',
                  style: const TextStyle(
                    color: LuckyPalette.goldLight,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
          GestureDetector(
            onHorizontalDragUpdate: (d) => setState(() {
              _turn = (_turn + d.delta.dx / 110).clamp(-1.0, 1.0);
            }),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Wrap(
                spacing: 18,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  for (final cat in CatKind.values)
                    CatActor(
                      cat: cat,
                      size: 112,
                      turn: _turn,
                      outfit: _tryingLabel == 'Conjunto actual'
                          ? widget.store.catCare.outfit(cat)
                          : _tryOutfit,
                      showLabel: false,
                      sleeping: false,
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 6),
          _VipTurnControls(
            turn: _turn,
            onChanged: (next) => setState(() => _turn = next),
          ),
          const SizedBox(height: 4),
          Text(
            'Desliza sobre Maru y Lady o usa los botones para girarlos en 360°.',
            textAlign: TextAlign.center,
            style: LuckyPalette.text(11),
          ),
        ],
      ),
    );
  }

  Widget _nextPrize(LuckyPrizeProgress current) {
    final prize = luckyPrizes
        .where((p) => !widget.store.ownsCasinoPrize(p.id))
        .firstOrNull;
    if (prize == null) return const SizedBox.shrink();
    final games = (prize.games - current.games).clamp(0, prize.games);
    final chips = (prize.cost - current.balance).clamp(0, prize.cost);
    final missing = [
      if (games > 0) '$games ${games == 1 ? 'partida' : 'partidas'}',
      if (chips > 0) '$chips ${chips == 1 ? 'ficha' : 'fichas'}',
    ];
    final paid = current.claimed.contains(prize.id);
    return Card(
      key: const ValueKey('next-lucky-prize'),
      color: const Color(0xff38283d),
      margin: const EdgeInsets.symmetric(vertical: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Próximo premio · ${prize.name}',
              style: LuckyPalette.text(17, title: true),
            ),
            const SizedBox(height: 4),
            if (missing.isNotEmpty && !paid)
              Text(
                'Te falta${games + chips == 1 ? '' : 'n'} ${missing.join(' y ')}.',
                style: LuckyPalette.text(14),
              )
            else
              TextButton.icon(
                style: TextButton.styleFrom(
                  foregroundColor: LuckyPalette.goldLight,
                ),
                onPressed: busy ? null : () => _redeem(prize),
                icon: const Icon(Icons.redeem),
                label: Text(
                  paid
                      ? 'Recuperar premio'
                      : 'Canjear por ${prize.cost} fichas',
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _statsPanel(LuckyStats totals) {
    Widget row(String label, String value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(child: Text(label, style: LuckyPalette.text(14))),
          const SizedBox(width: 12),
          Text(
            value,
            style: LuckyPalette.text(
              15,
              title: true,
              color: LuckyPalette.goldLight,
            ),
          ),
        ],
      ),
    );
    return ExpansionTile(
      key: const PageStorageKey('lucky-stats'),
      iconColor: LuckyPalette.goldLight,
      collapsedIconColor: LuckyPalette.goldLight,
      leading: const Icon(
        Icons.insights_rounded,
        color: LuckyPalette.goldLight,
      ),
      title: Text('Tus jugadas', style: LuckyPalette.text(16, title: true)),
      childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      children: [
        row('Mejor premio', '${totals.best} fichas'),
        row('Jugadas con ganancia', '${totals.wins} de ${totals.plays}'),
        row('Giros pagados', '${totals.spins}'),
        row('Giros gratis', '${totals.freeSpins}'),
        row('Boletos raspados', '${totals.tickets}'),
        row('Fichas jugadas', '${totals.spent}'),
        row('Fichas ganadas', '${totals.won}'),
        row(
          'Balance jugando',
          '${totals.net > 0 ? '+' : ''}${totals.net} fichas',
        ),
      ],
    );
  }

  Widget _chipExchangeBox() {
    final coins = widget.store.coins;
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 10),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xff35273e), Color(0xff21182f)],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xff8d6d44)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(
                Icons.currency_exchange_rounded,
                color: LuckyPalette.goldLight,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Cajero de fichas',
                  style: LuckyPalette.text(18, title: true),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Tu monedero: $coins monedas',
            style: LuckyPalette.text(14, color: LuckyPalette.goldLight),
          ),
          const SizedBox(height: 8),
          Text(
            'Cambia monedas por fichas para jugar o canjear premios.',
            style: LuckyPalette.text(13),
          ),
          for (final pack in luckyChipPacks) ...[
            const Divider(color: Color(0xff604c64), height: 22),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(pack.icon, color: LuckyPalette.goldLight, size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${pack.name} · ${pack.chips} fichas',
                        style: LuckyPalette.text(15),
                      ),
                      Text(
                        coins < pack.coinCost
                            ? 'Te faltan ${coinsText(pack.coinCost - coins)}'
                            : 'Quedarían ${coins - pack.coinCost} monedas',
                        style: LuckyPalette.text(
                          13,
                          color: const Color(0xffe4cedd),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            OutlinedButton(
              key: ValueKey('buy-chips-${pack.chips}'),
              style: OutlinedButton.styleFrom(
                foregroundColor: LuckyPalette.goldLight,
                disabledForegroundColor: const Color(0xffc3afbf),
                side: BorderSide(
                  color: coins < pack.coinCost
                      ? const Color(0xff67566c)
                      : LuckyPalette.gold,
                ),
                minimumSize: const Size(0, 48),
              ),
              onPressed: busy || coins < pack.coinCost
                  ? null
                  : () => _buyChipPack(pack),
              child: Text(
                'Cambiar ${pack.coinCost} monedas',
                semanticsLabel:
                    'Cambiar ${pack.coinCost} monedas por ${pack.chips} fichas',
              ),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Theme(
    data: _casinoTheme(Theme.of(context)),
    child: EscapeToLeave(child: _page(context)),
  );

  ThemeData _casinoTheme(ThemeData base) => base.copyWith(
    chipTheme: ChipThemeData(
      backgroundColor: const Color(0xff38283d),
      side: const BorderSide(color: Color(0xff8d6d44)),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      labelStyle: LuckyPalette.text(14),
      iconTheme: const IconThemeData(color: LuckyPalette.goldLight, size: 18),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 48),
        backgroundColor: LuckyPalette.gold,
        foregroundColor: LuckyPalette.ink,
        textStyle: LuckyPalette.text(15),
        disabledBackgroundColor: const Color(0xff4a3851),
        disabledForegroundColor: const Color(0xffd8c6d6),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(64, 48),
        foregroundColor: LuckyPalette.goldLight,
      ),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: LuckyPalette.goldLight,
      linearTrackColor: Color(0xff4a3851),
    ),
  );

  Widget _page(BuildContext context) => Scaffold(
    backgroundColor: LuckyPalette.night,
    appBar: AppBar(
      backgroundColor: const Color(0xff21172d),
      foregroundColor: LuckyPalette.goldLight,
      title: Text(
        'Premios de Lucky Palace',
        style: LuckyPalette.text(18, title: true),
      ),
    ),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 650),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'EL TESORO DE MARU Y LADY',
                  style: LuckyPalette.text(23, title: true),
                ),
                const SizedBox(height: 8),
                Text(
                  'Cada giro de pago y cada raspe revelado suma una partida para desbloquear premios.',
                  style: LuckyPalette.text(15),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    Chip(
                      avatar: const Icon(Icons.toll),
                      label: Text('${progress?.balance ?? '…'} fichas'),
                    ),
                    Chip(
                      avatar: const CoinIcon(size: 20),
                      label: Text(coinsText(widget.store.coins)),
                    ),
                    Chip(
                      avatar: const Icon(Icons.casino),
                      label: Text('${progress?.games ?? '…'} partidas'),
                    ),
                    Chip(
                      avatar: const Icon(Icons.check_circle_outline),
                      label: Text(
                        '${luckyPrizes.where((p) => widget.store.ownsCasinoPrize(p.id)).length}/${luckyPrizes.length} premios',
                      ),
                    ),
                  ],
                ),
                LuckyDailyWheelCard(
                  wheel: wheel,
                  enabled: !busy,
                  onSettled: _load,
                ),
                if (progress case final current?) _nextPrize(current),
                ExpansionTile(
                  key: const PageStorageKey('lucky-cashier'),
                  iconColor: LuckyPalette.goldLight,
                  collapsedIconColor: LuckyPalette.goldLight,
                  leading: const Icon(
                    Icons.toll_rounded,
                    color: LuckyPalette.goldLight,
                  ),
                  title: Text(
                    'Comprar fichas',
                    style: LuckyPalette.text(16, title: true),
                  ),
                  children: [_chipExchangeBox()],
                ),
                _vipShowcase(),
                if (stats case final totals? when totals.plays > 0)
                  _statsPanel(totals),
                if (progress != null && progress!.balance < 25)
                  TextButton.icon(
                    onPressed: busy ? null : _refill,
                    icon: const Icon(Icons.add_circle_outline),
                    label: const Text(
                      'Recargar gratis +500 fichas para seguir jugando',
                    ),
                  ),
                if (busy)
                  const Padding(
                    padding: EdgeInsets.all(12),
                    child: LinearProgressIndicator(),
                  ),
                if (error != null) ...[
                  Text(error!, style: const TextStyle(color: Colors.amber)),
                  TextButton(
                    onPressed: busy
                        ? null
                        : () {
                            setState(() => busy = true);
                            _load();
                          },
                    child: const Text('Reintentar entrega'),
                  ),
                ],
                for (final prize in luckyPrizes)
                  if (!widget.store.ownsCasinoPrize(prize.id)) _card(prize),
                if (luckyPrizes.any((p) => widget.store.ownsCasinoPrize(p.id)))
                  ExpansionTile(
                    key: const PageStorageKey('lucky-owned'),
                    iconColor: LuckyPalette.goldLight,
                    collapsedIconColor: LuckyPalette.goldLight,
                    leading: const Icon(
                      Icons.check_circle_outline,
                      color: Color(0xff53cbae),
                    ),
                    title: Text(
                      'Ya son tuyos · ${luckyPrizes.where((p) => widget.store.ownsCasinoPrize(p.id)).length}',
                      style: LuckyPalette.text(16, title: true),
                    ),
                    children: [
                      for (final prize in luckyPrizes)
                        if (widget.store.ownsCasinoPrize(prize.id))
                          _card(prize),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  Widget _card(LuckyPrize prize) {
    final owned = widget.store.ownsCasinoPrize(prize.id);
    final paid = progress?.claimed.contains(prize.id) ?? false;
    final games = progress?.games ?? 0;
    final unlocked = games >= prize.games;
    final affordable = (progress?.balance ?? 0) >= prize.cost;
    final garment = clothingById(prize.clothingId);
    final outfit = garment == null
        ? const CatOutfit()
        : const CatOutfit().withItem(garment.slot, garment.id);
    return Card(
      margin: const EdgeInsets.only(top: 16),
      color: const Color(0xff30233c),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(
          color: owned ? const Color(0xff53cbae) : const Color(0xff806240),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                if (garment != null)
                  ClothingPreviewIcon(item: garment, size: 36)
                else if (prize.decorId case final decor?)
                  SizedBox(
                    width: 48,
                    height: 48,
                    child: CustomPaint(painter: HouseItemThumb(decor, null)),
                  )
                else
                  Icon(prize.icon, color: LuckyPalette.goldLight, size: 32),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    prize.name,
                    style: LuckyPalette.text(21, title: true),
                  ),
                ),
                if (garment != null)
                  IconButton(
                    key: ValueKey('try-prize-${prize.id}'),
                    tooltip: 'Probar en pasarela VIP',
                    onPressed: () => _previewPrizeOnStage(garment, prize.name),
                    icon: const Icon(
                      Icons.threesixty_rounded,
                      color: LuckyPalette.goldLight,
                    ),
                  ),
              ],
            ),
            if (garment != null)
              SizedBox(
                height: 112,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (final cat in CatKind.values)
                      CatActor(
                        cat: cat,
                        size: 104,
                        turn: _turn,
                        outfit: outfit,
                        showLabel: false,
                        sleeping: false,
                      ),
                  ],
                ),
              ),
            const SizedBox(height: 8),
            Text(prize.description, style: LuckyPalette.text(15)),
            const SizedBox(height: 12),
            LinearProgressIndicator(
              value: (games / prize.games).clamp(0, 1),
              color: LuckyPalette.goldLight,
            ),
            const SizedBox(height: 6),
            Text(
              owned || paid
                  ? 'Premio único'
                  : [
                      '$games/${prize.games} partidas',
                      '${progress?.balance ?? 0}/${prize.cost} fichas',
                    ].join(' · '),
              style: LuckyPalette.text(13),
            ),
            const SizedBox(height: 10),
            FilledButton.icon(
              key: ValueKey('prize-${prize.id}'),
              onPressed: busy || owned || !(paid || unlocked && affordable)
                  ? null
                  : () => _redeem(prize),
              icon: Icon(
                owned
                    ? Icons.check_circle
                    : !unlocked
                    ? Icons.lock_outline
                    : Icons.redeem,
              ),
              label: Text(
                owned
                    ? 'Conseguido'
                    : paid
                    ? 'Recuperar premio'
                    : !unlocked
                    ? 'Faltan ${prize.games - games} partidas'
                    : !affordable
                    ? 'Faltan ${prize.cost - (progress?.balance ?? 0)} fichas'
                    : 'Canjear por ${prize.cost} fichas',
              ),
            ),
            if (owned && prize.decorId != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'Está en la casita: Decorar › Objetos.',
                  textAlign: TextAlign.center,
                  style: LuckyPalette.text(13),
                ),
              ),
            if (owned && garment != null)
              TextButton(
                onPressed: busy ? null : () => _dress(garment),
                child: const Text('Vestir a Maru y Lady'),
              ),
          ],
        ),
      ),
    );
  }
}

class _VipTurnControls extends StatelessWidget {
  final double turn;
  final ValueChanged<double> onChanged;
  const _VipTurnControls({required this.turn, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final isBack = turn.abs() > 0.65;
    final isProfile = !isBack && turn.abs() >= 0.25;
    final isFront = !isBack && !isProfile;

    Widget control({
      required String label,
      required VoidCallback onTap,
      required Widget child,
      bool selected = false,
      bool toggles = false,
    }) => Semantics(
      button: true,
      label: label,
      selected: toggles ? selected : null,
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: selected ? const Color(0xff5a3c74) : Colors.transparent,
            borderRadius: BorderRadius.circular(24),
          ),
          child: Center(widthFactor: 1, heightFactor: 1, child: child),
        ),
      ),
    );

    Widget pill(String label, double target, bool selected) => control(
      label: 'Ver de ${label.toLowerCase()}',
      selected: selected,
      toggles: true,
      onTap: () => onChanged(target),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 13,
          fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
          color: LuckyPalette.goldLight,
        ),
      ),
    );

    Widget rotate(String label, IconData icon, double step) => control(
      label: label,
      onTap: () {
        final next = turn + step;
        onChanged(next.abs() > 1.0 ? -next.sign : next);
      },
      child: Icon(icon, size: 22, color: LuckyPalette.goldLight),
    );

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: const Color(0xff241730),
        borderRadius: BorderRadius.circular(27),
        border: Border.all(color: const Color(0xff806240)),
      ),
      child: Wrap(
        alignment: WrapAlignment.center,
        children: [
          rotate('Girar a la izquierda', Icons.rotate_left_rounded, -.45),
          pill('Frente', 0.0, isFront),
          pill('Perfil', 0.48, isProfile),
          pill('Espalda', 1.0, isBack),
          rotate('Girar a la derecha', Icons.rotate_right_rounded, .45),
        ],
      ),
    );
  }
}
