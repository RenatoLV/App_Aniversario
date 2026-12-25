import 'bloc_drawing.dart';
import 'bloc_board.dart';
import 'bloc_people.dart';
import 'paw_background.dart';
import 'block_blaster_background.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import 'game.dart';
import 'store.dart';
import 'cat_character.dart';
import 'christmas_decor.dart';
import 'backend.dart';
import 'wordle.dart';
import 'game_result.dart';
import 'brand_title.dart';
import 'card_trades.dart';
import 'sweet_screen.dart';
import 'cat_room.dart';
import 'maruversary.dart';
import 'patio_screen.dart';
import 'leap_screen.dart';
import 'card_palette.dart';
import 'card_ar.dart';
import 'card_ar_photo_review.dart';
import 'game_leaderboard.dart';
import 'menu_swipe.dart';
import 'collection_album.dart';
import 'pack_opening.dart';
import 'pack_styles.dart';
import 'ten_pack_table.dart';
import 'motion_accents.dart';
import 'game_audio.dart';
import 'progress_sync.dart';
import 'progress_review_dialog.dart';
import 'tablet_board.dart';
import 'audio_settings_panel.dart';
import 'app_updates.dart';
import 'cat_care_screen.dart';
import 'card_media.dart';
import 'celestial_reveal.dart';
import 'pack_destination.dart';
import 'app_theme.dart';
import 'home_catalog.dart';
import 'football_screen.dart';
import 'patio_weather.dart';
import 'marus_zombies/mz_screen.dart';
import 'bomber/bomber_screen.dart';
import 'lucky_palace/lucky_palace_screen.dart';
import 'lucky_palace/casino_balance_badge.dart';
import 'lucky_palace/scratch/scratch_screen.dart';
import 'uncanny_golf/ucg_screen.dart';
import 'space_invaders/space_invaders_screen.dart';

const ink = AppColors.ink, cream = AppColors.cream, green = AppColors.green;
const tileColors = [
  Color(0xfff3e8ff),
  Color(0xffff6482),
  Color(0xffffbd3c),
  Color(0xff38df8b),
  Color(0xff32c8ff),
  Color(0xffbd7cff),
  Color(0xffff7b36),
  Color(0xfff5e94f),
];
Color cardColor(int id) => tileColors[1 + id % (tileColors.length - 1)];
Color rarityColor(CardRarity rarity) => switch (rarity) {
  CardRarity.common => const Color(0xffbee7fa),
  CardRarity.epic => const Color(0xffbf67ff),
  CardRarity.legendary => const Color(0xffffd55e),
  CardRarity.uncommon => const Color(0xff83e4ae),
  CardRarity.rare => const Color(0xff5fafff),
  CardRarity.mythic => const Color(0xffff83be),
  CardRarity.celestial => const Color(0xffa0fff2),
};

enum _CollectionSort { rarity, name, copies }

class CoinIcon extends StatelessWidget {
  final double size;
  const CoinIcon({super.key, this.size = 20});

  @override
  Widget build(BuildContext context) => Image.asset(
    'assets/moneda.gif',
    width: size,
    height: size,
    fit: BoxFit.contain,
    filterQuality: FilterQuality.high,
    cacheWidth: (size * MediaQuery.devicePixelRatioOf(context)).ceil(),
  );
}

class RinconApp extends StatefulWidget {
  final GameStore store;
  const RinconApp({super.key, required this.store});

  @override
  State<RinconApp> createState() => _RinconAppState();
}

class _RinconAppState extends State<RinconApp> {
  final _audioRoute = GameAudioRouteObserver();
  final _routeAccent = _RouteAccent();
  GameStore get store => widget.store;

  @override
  void dispose() {
    _routeAccent.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'Anivermaru',
    navigatorObservers: [_audioRoute, _routeAccent],
    builder: (context, child) => CatCareScope(
      care: store.catCare,
      child: Listener(
        onPointerDown: (_) => GameAudio.instance.unlock(),
        child: MaruversaryDay(
          builder: (context, celebrating) => MaruversaryEntrance(
            enabled: celebrating,
            child: ChristmasEntrance(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  child!,
                  _RouteAccentLayer(accent: _routeAccent),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
    theme: AppTheme.light(),
    home: RinconHome(store: store),
  );
}

typedef _RouteAccentEvent = ({int serial, String? route, bool back});

class _RouteAccent extends NavigatorObserver {
  final event = ValueNotifier<_RouteAccentEvent?>(null);
  int _serial = 0;

  void _play(
    Route<dynamic> route,
    Route<dynamic>? previous, {
    required bool back,
  }) {
    if (route is! PageRoute || previous is! PageRoute) return;
    final serial = ++_serial;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_serial == serial) {
        event.value = (serial: serial, route: route.settings.name, back: back);
      }
    });
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _play(route, previousRoute, back: false);

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _play(route, previousRoute, back: true);

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    if (newRoute != null) _play(newRoute, oldRoute, back: false);
  }

  void dispose() {
    _serial++;
    event.dispose();
  }
}

class _RouteAccentLayer extends StatelessWidget {
  const _RouteAccentLayer({required this.accent});

  final _RouteAccent accent;

  @override
  Widget build(BuildContext context) =>
      ValueListenableBuilder<_RouteAccentEvent?>(
        valueListenable: accent.event,
        builder: (context, event, _) {
          if (event == null) {
            return const SizedBox.shrink();
          }
          final (motif, color) = switch (event.route) {
            '/patio' ||
            '/goal' ||
            '/uncanny-golf' => (MotionMotif.leaf, const Color(0xff389c75)),
            '/wordle' => (MotionMotif.ribbon, const Color(0xff6c57a4)),
            '/sweet' => (MotionMotif.bubble, const Color(0xffce648f)),
            '/leap' || '/bomber' || '/space-invaders' => (MotionMotif.ring, const Color(0xff4298ba)),
            '/lucky-palace' ||
            '/lucky-palace/scratch' ||
            '/lucky-palace/prizes' => (
              MotionMotif.glint,
              const Color(0xffb68843),
            ),
            _ => (MotionMotif.paw, const Color(0xff7c68ac)),
          };
          return Positioned(
            top: MediaQuery.paddingOf(context).top + 4,
            left: event.back ? 0 : null,
            right: event.back ? null : 0,
            width: 96,
            height: 80,
            child: MotionPulse(
              key: const ValueKey('route-motion-accent'),
              event: event.serial,
              motif: motif,
              color: color,
              variant: event.serial,
              origin: Alignment(event.back ? -.20 : .20, .55),
            ),
          );
        },
      );
}

class RinconHome extends StatefulWidget {
  final GameStore store;
  final Future<Map<String, dynamic>?> Function(bool, Future<String?> Function())
  authorizeSharing;
  const RinconHome({
    super.key,
    required this.store,
    this.authorizeSharing = Backend.authorizeSharing,
  });
  @override
  State<RinconHome> createState() => _RinconHomeState();
}

class _RinconHomeState extends State<RinconHome>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  Timer? _cloudRetry;
  bool _refreshingCloud = false;
  final _blocKey = GlobalKey<BlocBoardState>();
  int page = 0;
  int _sharedRequest = 0;
  ScaffoldFeatureController<SnackBar, SnackBarClosedReason>? _accessNotice;
  void _invalidateSharedRequest() {
    _sharedRequest++;
    _accessNotice?.close();
    _accessNotice = null;
  }

  void _selectPage(int next) {
    if (next == page || _openingPack) return;
    _invalidateSharedRequest();
    setState(() => page = next);
    MaruversaryEntrance.replay(context);
  }

  String _collectionQuery = '';
  final TextEditingController _collectionSearch = TextEditingController();
  CardRarity? _collectionRarity;
  _CollectionSort _collectionSort = _CollectionSort.rarity;
  bool _collectionOwnedOnly = false;
  String? _selectedCollection;
  int? _albumFocus;
  bool _filtersOpen = false;
  late final AnimationController _packAnimation;
  int _packSoundFlags = 0;
  late final PageController _packCarousel;
  final _packStageKey = GlobalKey();
  int _selectedPackVolume = 0;
  bool _openingPack = false;
  bool _skipWrapper = false, _celestialWrapper = false;
  final _packStyles = OpeningBag(PackStyle.values);
  final _multiStyles = OpeningBag(MultiPackStyle.values);
  PackStyle _packStyle = PackStyle.peel;
  MultiPackStyle? _multiStyle;
  void _finishWrapper() {
    if (!_packAnimation.isAnimating) return;
    _skipWrapper = true;
    _packAnimation.value = 1;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_openingPack && MediaQuery.disableAnimationsOf(context)) {
      _finishWrapper();
    }
  }

  bool _gameRouteOpen = false;
  late final PatioWeather _patioWeather = PatioWeather(s.prefs);
  late bool _santaBannerDismissed =
      s.prefs.getBool('christmas.santaGiftBannerSeen.2026') ?? false;

  bool get _catsWearingSantaGift {
    for (final cat in CatKind.values) {
      final outfit = s.catCare.outfit(cat);
      if (outfit.head != 'santa_hat' || outfit.eyes != 'santa_beard') {
        return false;
      }
    }
    return true;
  }

  Future<void> _equipSantaGift() async {
    for (final cat in CatKind.values) {
      final current = s.catCare.outfit(cat);
      await s.catCare.applyOutfit(
        cat,
        CatOutfit(
          neck: current.neck,
          head: 'santa_hat',
          eyes: 'santa_beard',
          body: current.body,
        ),
      );
    }
    if (!mounted) return;
    ChristmasEntrance.replay(context);
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('¡Gorrito y barba de Papá Noel puestos en Maru y Lady!'),
      ),
    );
  }

  Future<void> _dismissSantaBanner() async {
    await s.prefs.setBool('christmas.santaGiftBannerSeen.2026', true);
    if (mounted) setState(() => _santaBannerDismissed = true);
  }
  Map<String, dynamic>? _cloudMember;
  String? _cloudError;
  bool _cloudBusy = false;
  bool _progressQueued = false;
  bool _progressDialogOpen = false;
  ({String? user, int revision, String payload})? _shownProgress;
  Timer? _collectionPlayTimer;
  int _collectionShuffle = 0;
  bool _inspectingCollection = false;
  GameStore get s => widget.store;
  CatKind get _packCat => s.totalCards.isEven ? CatKind.lady : CatKind.maru;
  String get _packCatName => _packCat == CatKind.lady ? 'Lady' : 'Maru';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    s.cloud.addListener(_queueProgressReview);
    _cloudRetry = Timer.periodic(const Duration(seconds: 12), (_) {
      _queueProgressReview();
      if (Backend.uid != null &&
          (_cloudMember == null || _cloudError != null)) {
        unawaited(_refreshCloud());
      }
    });
    _packAnimation = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3100),
    )..addListener(_packSoundTick);
    _packCarousel = PageController();
    _refreshCloud();
    _collectionPlayTimer = Timer.periodic(const Duration(seconds: 28), (_) {
      if (mounted && page == 2 && ModalRoute.of(context)?.isCurrent == true) {
        setState(() => _collectionShuffle++);
      }
    });
  }

  Map<String, dynamic>? _localMembership(String? uid) {
    if (uid == null) return null;
    bool valid(Object? member) =>
        member is Map<String, dynamic> &&
        member['user_id'] == uid &&
        Backend.validSpaceId(member['space_id']);
    if (valid(_cloudMember)) return _cloudMember;
    final saved = s.prefs.getString('firebase.membership.$uid');
    if (saved != null) {
      try {
        final member = jsonDecode(saved);
        return valid(member) ? member as Map<String, dynamic> : null;
      } on FormatException {
        return null;
      }
    }
    final room = s.prefs.getString('firebase.noteSpace');
    if (s.prefs.getString('firebase.owner') != uid ||
        !Backend.validSpaceId(room)) {
      return null;
    }
    return {
      'user_id': uid,
      'space_id': room,
      'nickname': Backend.auth.currentUser?.displayName ?? 'Jugador',
    };
  }

  Future<void> _refreshCloud() async {
    if (!Backend.configured || _refreshingCloud || !mounted) return;
    final uid = Backend.uid;
    bool currentAccount() => mounted && Backend.uid == uid;
    _refreshingCloud = true;
    try {
      // A remembered login and room must work even on a fully offline launch.
      await s.cloud.start();
      if (!currentAccount()) return;
      final cached = _localMembership(uid);
      if (cached != null && !identical(cached, _cloudMember)) {
        Backend.rememberProfile(cached);
        await s.connectCloud(cached['space_id'] as String);
        if (!currentAccount()) return;
        setState(() => _cloudMember = cached);
      }
      final member = await Backend.membership();
      if (!currentAccount()) return;
      if (member != null) {
        if (member['user_id'] != uid) return;
        await s.prefs.setString('firebase.membership.$uid', jsonEncode(member));
        if (!currentAccount()) return;
        await s.connectCloud(member['space_id'] as String);
      }
      if (currentAccount()) {
        setState(() {
          _cloudMember = member;
          _cloudError = null;
        });
      }
    } catch (_) {
      if (currentAccount()) {
        setState(
          () => _cloudError =
              'No pudimos sincronizar. Tu progreso sigue guardado aquí.',
        );
      }
    } finally {
      _refreshingCloud = false;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_refreshCloud());
      unawaited(s.cloud.sync());
      unawaited(s.retryNotes());
    } else if (state == AppLifecycleState.hidden) {
      // Al salir de la app no hay otra ocasión de subir lo pendiente.
      unawaited(s.cloud.sync());
    }
  }

  Future<void> _activateCloud() async {
    setState(() {
      _cloudBusy = true;
      _cloudError = null;
    });
    try {
      await Backend.activate('', '', chooseNickname: _chooseNickname);
      await _refreshCloud();
    } catch (error) {
      final message = Backend.loginErrorMessage(error);
      if (mounted) {
        setState(() => _cloudError = message);
      }
    } finally {
      if (mounted) setState(() => _cloudBusy = false);
      _queueProgressReview();
    }
  }

  void _queueProgressReview() {
    final review = s.cloud.review;
    if (!mounted ||
        _progressQueued ||
        _progressDialogOpen ||
        review == null ||
        _reviewId(review) == _shownProgress) {
      return;
    }
    _progressQueued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _progressQueued = false;
      if (!mounted ||
          _cloudBusy ||
          _openingPack ||
          _gameRouteOpen ||
          _selectedCollection != null ||
          ModalRoute.of(context)?.isCurrent != true ||
          !identical(review, s.cloud.review)) {
        return;
      }
      unawaited(_openProgressReview(review));
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  ({String? user, int revision, String payload}) _reviewId(
    ProgressReview review,
  ) => (
    user: Backend.uid,
    revision: review.revision,
    payload: review.remotePayload,
  );

  Future<void> _openProgressReview(ProgressReview review) async {
    if (_progressDialogOpen ||
        _gameRouteOpen ||
        !identical(s.cloud.review, review)) {
      return;
    }
    _progressDialogOpen = true;
    _shownProgress = _reviewId(review);
    try {
      final choice = await showProgressReview(
        context,
        review,
        apply: (choice) async {
          final saved = await s.cloud.resolve(
            review,
            keepLocal: choice == ProgressChoice.keepLocal,
          );
          if (saved) return null;
          return identical(s.cloud.review, review)
              ? s.cloud.status
              : 'Los guardados cambiaron. Cierra este menú y vuelve a revisarlos.';
        },
      );
      if (!mounted || choice == null) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            choice == ProgressChoice.recover
                ? 'Recuperamos el guardado de tu cuenta.'
                : s.cloud.status,
          ),
        ),
      );
    } finally {
      _progressDialogOpen = false;
      if (mounted) _queueProgressReview();
    }
  }

  void _previewProgressReview() {
    String example(int cards, int candy, int zombies, int wins, int record) =>
        jsonEncode({
          'rincon.v1': jsonEncode({
            'cards': {for (var i = 0; i < cards; i++) '$i': 1},
            'best': record,
          }),
          'sweet.v1': jsonEncode({'level': candy}),
          'marusZombies.v1': jsonEncode({
            'stars': {for (var i = 0; i < zombies; i++) '$i': 3},
          }),
          'wordle.v1': jsonEncode({'wins': wins}),
        });
    showProgressReview(
      context,
      ProgressReview(
        localPayload: example(8, 2, 1, 1, 620),
        remotePayload: example(34, 7, 5, 4, 1840),
        revision: 1,
      ),
    );
  }

  Future<String?> _chooseNickname() async {
    if (!mounted) return null;
    final controller = TextEditingController(
      text: _cloudMember?['nickname'] as String? ?? '',
    );
    final form = GlobalKey<FormState>();
    final result = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('Tu nombre de usuario'),
        content: Form(
          key: form,
          child: TextFormField(
            controller: controller,
            autofocus: true,
            maxLength: 24,
            decoration: const InputDecoration(
              labelText: '¿Cómo quieres aparecer?',
              helperText: 'Se usará en tu perfil y en los récords.',
            ),
            validator: (value) => (value?.trim().length ?? 0) < 2
                ? 'Escribe al menos 2 caracteres.'
                : null,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate()) {
                Navigator.pop(context, controller.text.trim());
              }
            },
            child: const Text('Guardar nombre'),
          ),
        ],
      ),
    );
    // The closing dialog can still reference its controller during its transition.
    Future<void>.delayed(const Duration(seconds: 1), controller.dispose);
    return result;
  }

  Future<void> _editNickname() async {
    final name = await _chooseNickname();
    if (name == null) return;
    try {
      await Backend.updateNickname(name);
      await _refreshCloud();
    } catch (_) {
      if (mounted) {
        setState(
          () =>
              _cloudError = 'No pudimos guardar el nombre. Revisa la conexión.',
        );
      }
    }
  }

  Future<void> _joinSpace() async {
    var invitation = '';
    final join = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Compartir nuestro bloc'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Comparte este código solo con quien quieras invitar. Podrá ver y editar el mural.',
            ),
            const SizedBox(height: 12),
            SelectableText(Backend.space ?? ''),
            TextButton.icon(
              onPressed: () =>
                  Clipboard.setData(ClipboardData(text: Backend.space ?? '')),
              icon: const Icon(Icons.copy),
              label: const Text('Copiar mi código'),
            ),
            TextField(
              onChanged: (value) => invitation = value,
              decoration: const InputDecoration(
                labelText: 'O pega el código de otra persona',
              ),
            ),
            const Text(
              'Al unirte verás su mural. Conservaremos una copia local del mural anterior.',
              style: TextStyle(fontSize: 12),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cerrar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Unirme'),
          ),
        ],
      ),
    );
    if (join != true) return;
    try {
      await Backend.joinSpace(invitation);
      await _refreshCloud();
    } catch (error) {
      AccessFailure.capture('unirse-con-codigo', error);
      if (mounted) {
        setState(
          () => _cloudError =
              'No pudimos unirnos. Revisa el código y la conexión.',
        );
      }
    }
  }

  Future<void> _play(String route, Widget screen) async {
    if (_gameRouteOpen) return;
    _gameRouteOpen = true;
    s.cloud.allowRestore = false;
    try {
      await Navigator.push(
        context,
        MaterialPageRoute<void>(
          settings: RouteSettings(name: route),
          builder: (_) => screen,
        ),
      );
    } finally {
      _gameRouteOpen = false;
      s.cloud.allowRestore = true;
      await s.cloud.sync();
      _queueProgressReview();
    }
  }

  @override
  void didUpdateWidget(covariant RinconHome oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.store == s) return;
    oldWidget.store.cloud.removeListener(_queueProgressReview);
    s.cloud.addListener(_queueProgressReview);
    _shownProgress = null;
    _queueProgressReview();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    s.cloud.removeListener(_queueProgressReview);
    _cloudRetry?.cancel();
    _collectionPlayTimer?.cancel();
    _packAnimation.dispose();
    _packCarousel.dispose();
    _collectionSearch.dispose();
    _patioWeather.dispose();
    super.dispose();
  }

  String? get _lastGameId => s.prefs.getString('home.lastGame');

  Future<void> _launchGame(HomeGameEntry game) async {
    if (_gameRouteOpen) return;
    await s.prefs.setString('home.lastGame', game.id);
    if (mounted) setState(() {});
    switch (game.id) {
      case 'blocks-v1':
        await _play('/blocks', BlockScreen(store: s));
      case 'wordlady':
        await _play('/wordle', WordleScreen(store: s));
      case 'candy-churu-cat':
        await _play('/sweet', SweetScreen(store: s));
      case 'ascenso-maruzon':
        await _play('/leap', LeapScreen(store: s));
      case 'miau-invaders':
        await _play('/space-invaders', SpaceInvadersScreen(store: s));
      case 'marus-zombies':
        await _play('/marus-zombies', MarusZombiesScreen(store: s));
      case 'football':
        _patioWeather.start();
        await _play('/goal', FootballScreen(store: s, weather: _patioWeather));
      case 'bomber-miau':
        await _play('/bomber', BomberScreen(store: s));
      case 'lucky-palace':
        await _play('/lucky-palace', LuckyPalaceScreen(store: s));
      case 'lucky-palace-scratch':
        await _play('/lucky-palace/scratch', ScratchScreen(store: s));
      case 'uncanny-cat-golf':
        await _play('/uncanny-golf', UncannyGolfScreen(store: s));
    }
  }

  void _showAchievementsDialog() {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Logros · premio único'),
        content: SizedBox(
          width: 360,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Los premios se suman automáticamente al monedero una sola vez.',
                ),
                for (final entry in GameStore.achievementRewards.entries)
                  ListTile(
                    leading: Icon(
                      s.achievementUnlocked(entry.key)
                          ? Icons.check_circle
                          : Icons.emoji_events_outlined,
                      color: s.achievementUnlocked(entry.key)
                          ? AppColors.green
                          : AppColors.inkMuted,
                    ),
                    title: Text(entry.value.$1),
                    subtitle: Text(
                      '+${entry.value.$2} monedas · ${s.achievementUnlocked(entry.key) ? 'Conseguido' : 'Pendiente'}',
                    ),
                  ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Listo'),
          ),
        ],
      ),
    );
  }

  void _showProfileSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: ListenableBuilder(
            listenable: s.cloud,
            builder: (context, _) {
              final member = _cloudMember;
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Cuenta y progreso', style: AppTheme.heading(22)),
                  const SizedBox(height: AppSpace.sm),
                  if (member == null) ...[
                    Text(
                      _cloudError ??
                          'Inicia sesión con Google para respaldar tus cartas, monedas y récords.',
                      style: const TextStyle(color: AppColors.inkMuted),
                    ),
                    const SizedBox(height: AppSpace.md),
                    FilledButton.icon(
                      onPressed: _cloudBusy
                          ? null
                          : () {
                              Navigator.pop(sheetContext);
                              _activateCloud();
                            },
                      icon: const Icon(Icons.cloud_outlined),
                      label: Text(
                        _cloudError == null
                            ? 'Continuar con Google'
                            : 'Reintentar',
                      ),
                    ),
                  ] else ...[
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const CircleAvatar(
                        backgroundColor: AppColors.surfaceTint,
                        child: Icon(Icons.cloud_done, color: AppColors.green),
                      ),
                      title: Text(
                        'Conectado como ${member['nickname']}',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        Backend.auth.currentUser?.email ??
                            'Tu cuenta y progreso sincronizado.',
                      ),
                    ),
                    const SizedBox(height: AppSpace.xs),
                    Text(
                      s.cloud.status,
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.inkMuted,
                      ),
                    ),
                    if (s.pendingNoteCount > 0) ...[
                      const SizedBox(height: AppSpace.xs),
                      Text(
                        '${s.pendingNoteCount} nota(s) pendiente(s) de sincronizar',
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.inkMuted,
                        ),
                      ),
                    ],
                    if (_cloudError != null) ...[
                      const SizedBox(height: AppSpace.sm),
                      Text(
                        _cloudError!,
                        style: const TextStyle(
                          fontSize: 13,
                          color: Color(0xff9b2c2c),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                    const SizedBox(height: AppSpace.md),
                    OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(sheetContext);
                        _editNickname();
                      },
                      icon: const Icon(Icons.edit_outlined),
                      label: const Text('Cambiar nombre de usuario'),
                    ),
                    const SizedBox(height: AppSpace.sm),
                    TextButton.icon(
                      onPressed: _cloudBusy
                          ? null
                          : () async {
                              Navigator.pop(sheetContext);
                              setState(() => _cloudBusy = true);
                              try {
                                await s.disconnectCloud();
                                if (mounted) {
                                  setState(() {
                                    _cloudMember = null;
                                  });
                                }
                              } finally {
                                if (mounted) setState(() => _cloudBusy = false);
                              }
                            },
                      icon: const Icon(Icons.logout_rounded),
                      label: const Text('Cerrar sesión'),
                    ),
                  ],
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  void _showMoreSheet() {
    final unlocked = GameStore.achievementRewards.keys
        .where(s.achievementUnlocked)
        .length;
    final total = GameStore.achievementRewards.length;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 4,
                ),
                child: Text('Más opciones', style: AppTheme.heading(20)),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 6,
                ),
                child: Wrap(
                  spacing: AppSpace.md,
                  runSpacing: AppSpace.sm,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const CoinIcon(size: 19),
                        const SizedBox(width: 6),
                        Text(
                          '${s.coins} monedas',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: AppColors.ink,
                          ),
                        ),
                      ],
                    ),
                    const CasinoBalanceBadge(),
                  ],
                ),
              ),
              const Divider(),
              ListTile(
                leading: const Icon(
                  Icons.emoji_events_rounded,
                  color: AppColors.green,
                ),
                title: const Text('Logros y recompensas'),
                subtitle: Text('$unlocked de $total conseguidos'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _showAchievementsDialog();
                },
              ),
              if (Backend.configured)
                ListTile(
                  leading: Icon(
                    _cloudMember == null
                        ? Icons.cloud_outlined
                        : Icons.cloud_done,
                    color: AppColors.green,
                  ),
                  title: Text(
                    _cloudMember == null
                        ? 'Cuenta y respaldo'
                        : 'Conectado como ${_cloudMember!['nickname']}',
                  ),
                  subtitle: Text(
                    _cloudMember == null
                        ? 'Inicia sesión para guardar tu progreso'
                        : 'Ver sincronización o cerrar sesión',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _showProfileSheet();
                  },
                ),
              const AppUpdateButton(asListTile: true),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final showInlineChips = width >= 380 && textScale <= 1.3;
    return ListenableBuilder(
      listenable: s,
      builder: (context, _) => MenuSwipe(
        onStep: (step) => _selectPage((page + step).clamp(0, 3)),
        child: Scaffold(
          appBar: AppBar(
            title: SizedBox(height: 48, child: BrandTitle(prefs: s.prefs)),
            actions: [
              Semantics(
                label: 'Monedas: ${s.coins}',
                excludeSemantics: true,
                child: Container(
                  key: const ValueKey('home-coins-badge'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceWarm,
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const CoinIcon(size: 18),
                      const SizedBox(width: 4),
                      Text(
                        '${s.coins}',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: AppColors.ink,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (showInlineChips) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceWarm,
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: const CasinoBalanceBadge(),
                ),
              ],
              const AudioSettingsButton(),
              IconButton(
                key: const ValueKey('home-more-button'),
                tooltip: 'Más opciones',
                icon: const Icon(Icons.more_vert_rounded),
                onPressed: _showMoreSheet,
              ),
              const SizedBox(width: 4),
            ],
          ),
          body: PawBackground(
            startPalette: page,
            child: SafeArea(
              child: Column(
                children: [
                  if (s.saveError != null || s.noteSyncError != null)
                    MaterialBanner(
                      content: Text((s.saveError ?? s.noteSyncError)!),
                      actions: [
                        TextButton(
                          onPressed: s.retrySavedData,
                          child: const Text('Reintentar'),
                        ),
                      ],
                    ),
                  Expanded(
                    child: Center(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: page == 3
                              ? 1440
                              : page == 1
                              ? 1000
                              : page == 0
                              ? 880
                              : 650,
                        ),
                        child: TweenAnimationBuilder<double>(
                          key: ValueKey(page),
                          duration: MediaQuery.disableAnimationsOf(context)
                              ? Duration.zero
                              : const Duration(milliseconds: 180),
                          curve: Curves.easeOutCubic,
                          tween: Tween(begin: 0, end: 1),
                          builder: (context, t, child) {
                            final (motif, color) = switch (page) {
                              0 => (MotionMotif.leaf, const Color(0xff3c9876)),
                              1 => (MotionMotif.glint, const Color(0xffb4873d)),
                              2 => (
                                MotionMotif.ribbon,
                                const Color(0xff9270b0),
                              ),
                              _ => (MotionMotif.paw, const Color(0xffad7481)),
                            };
                            return Stack(
                              children: [
                                Opacity(opacity: .84 + .16 * t, child: child),
                                if (t > 0 && t < 1)
                                  Positioned(
                                    right: 10,
                                    top: 4,
                                    width: 96,
                                    height: 76,
                                    child: MotionAccent(
                                      progress: t,
                                      motif: motif,
                                      color: color,
                                      variant: page,
                                      origin: const Alignment(0, .6),
                                    ),
                                  ),
                              ],
                            );
                          },
                          child: switch (page) {
                            0 => home(),
                            1 => packs(),
                            2 => collection(),
                            _ => notes(),
                          },
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: page,
            onDestinationSelected: _selectPage,
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.cottage_outlined),
                selectedIcon: Icon(Icons.cottage_rounded),
                label: 'Inicio',
              ),
              NavigationDestination(
                icon: Icon(Icons.auto_awesome_outlined),
                selectedIcon: Icon(Icons.auto_awesome_rounded),
                label: 'Sobres',
              ),
              NavigationDestination(
                icon: Icon(Icons.style_outlined),
                selectedIcon: Icon(Icons.style_rounded),
                label: 'Colección',
              ),
              NavigationDestination(
                icon: Icon(Icons.edit_note_outlined),
                selectedIcon: Icon(Icons.edit_note_rounded),
                label: 'Nuestro bloc',
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openLeaderboard(String gameId, String title) {
    showDialog<void>(
      context: context,
      builder: (_) => GameLeaderboardDialog(
        gameId: gameId,
        title: title,
        spaceId: _cloudMember?['space_id'] as String?,
        // Sube el récord recién hecho antes de calcular el puesto.
        ready: Backend.uid == null ? null : s.cloud.sync(),
      ),
    );
  }

  void _showAccessNotice(String message, String action, VoidCallback onAction) {
    final messenger = ScaffoldMessenger.of(context);
    messenger.removeCurrentSnackBar();
    final notice = messenger.showSnackBar(
      SnackBar(
        content: Text(message),
        action: SnackBarAction(label: action, onPressed: onAction),
      ),
    );
    _accessNotice = notice;
    unawaited(
      notice.closed.then((_) {
        if (identical(_accessNotice, notice)) _accessNotice = null;
      }),
    );
  }

  Future<void> _openSharedFeature({
    required bool trade,
    bool signIn = false,
  }) async {
    if (ModalRoute.of(context)?.isCurrent != true) return;
    final uid = Backend.uid;
    final local = trade ? null : _localMembership(uid);
    if (local != null) {
      _invalidateSharedRequest();
      Backend.space = local['space_id'] as String;
      await _showBlocPeople();
      return;
    }
    if (_cloudBusy) return;
    final request = ++_sharedRequest;
    final origin = page;
    final album = _selectedCollection;
    bool current() =>
        mounted &&
        request == _sharedRequest &&
        page == origin &&
        _selectedCollection == album &&
        (uid == null || Backend.uid == uid) &&
        ModalRoute.of(context)?.isCurrent == true;
    void retry() {
      if (current()) _openSharedFeature(trade: trade, signIn: true);
    }

    if (!signIn && uid == null) {
      _showAccessNotice(
        trade
            ? 'Necesitas iniciar sesión para intercambiar'
            : 'Necesitas iniciar sesión para compartir',
        'Iniciar sesión',
        retry,
      );
      return;
    }
    setState(() => _cloudBusy = true);
    try {
      final member = await widget.authorizeSharing(
        !trade,
        () async => current() ? await _chooseNickname() : null,
      );
      if (!current()) return;
      if (member != null) {
        final memberUid = Backend.uid;
        if (memberUid == null || member['user_id'] != memberUid) return;
        await s.prefs.setString(
          'firebase.membership.$memberUid',
          jsonEncode(member),
        );
        if (!current() || Backend.uid != memberUid) return;
        await s.connectCloud(member['space_id'] as String);
        if (!current() || Backend.uid != memberUid) return;
        setState(() {
          _cloudMember = member;
          _cloudError = null;
        });
      }
    } catch (error) {
      final failure = AccessFailure.capture(
        trade ? 'intercambiar' : 'compartir',
        error,
      );
      if (current()) {
        _showAccessNotice(
          failure.message,
          failure == AccessFailure.cancelled ? 'Iniciar sesión' : 'Reintentar',
          retry,
        );
      }
      return;
    } finally {
      if (mounted) setState(() => _cloudBusy = false);
    }
    if (!mounted || !current()) return;
    if (trade) {
      await Navigator.push(
        context,
        MaterialPageRoute<void>(builder: (_) => CardTradeScreen(store: s)),
      );
    } else {
      await _showBlocPeople();
    }
    if (mounted) _queueProgressReview();
  }

  Future<void> _showBlocPeople() async {
    final joined = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => BlocPeopleSheet(onCode: _joinSpace),
    );
    if (joined == true) await _refreshCloud();
  }

  void _openCare(
    CatKind cat, {
    HouseRoom room = HouseRoom.food,
    bool decorating = false,
  }) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CatCareScreen(
          store: s,
          initialCat: cat,
          initialRoom: room,
          startDecorating: decorating,
          weather: _patioWeather,
        ),
      ),
    );
  }

  CatKind get _hungryCat =>
      s.catCare.needs(CatKind.lady).food < s.catCare.needs(CatKind.maru).food
      ? CatKind.lady
      : CatKind.maru;

  Widget home() {
    final lastGame = homeGameById(_lastGameId);
    final blockActive = s.game.score > 0 && !s.game.over;
    final continueGame = lastGame ?? homeGameCatalog.first;
    final hasHistory = lastGame != null || blockActive;
    final continueSubtitle = continueGame.id == 'blocks-v1'
        ? (blockActive
              ? 'Partida en curso · Récord local: ${s.best} puntos.'
              : 'Récord local: ${s.best} puntos. Completa líneas y suma moneditas.')
        : continueGame.description;
    final continueAction = lastGame != null || blockActive
        ? 'Retomar'
        : 'Jugar ahora';

    return ListView(
      key: const PageStorageKey('home-scroll'),
      padding: const EdgeInsets.fromLTRB(
        AppSpace.lg,
        AppSpace.md,
        AppSpace.lg,
        AppSpace.xxl,
      ),
      children: [
        MaruversaryDay(
          builder: (context, celebrating) => celebrating
              ? MaruversaryWelcome(store: s)
              : const SizedBox.shrink(),
        ),
        CatRoom(
          hungryCat: s.catCare.needs(_hungryCat).food < 55 ? _hungryCat : null,
          onOpenPatio: () => _play(
            '/patio',
            PatioScreen(store: s, weather: _patioWeather),
          ),
          onOpenCare: () => _openCare(_hungryCat, room: HouseRoom.living),
          onDecorate: () => _openCare(
            _hungryCat,
            room: HouseRoom.living,
            decorating: true,
          ),
          onFeedCat: _openCare,
          ownedCards: s.cards.keys.toList(),
          cardBuilder: (id) => _CardArt(cardId: id, thumbnail: true),
          weather: _patioWeather,
          initialWindowScene: s.prefs.getInt('home.windowScene') ?? 0,
          onWindowSceneChanged: (i) => s.prefs.setInt('home.windowScene', i),
        ),
        if (!_santaBannerDismissed)
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.md),
            child: ChristmasWelcomeGiftBanner(
              alreadyEquipped: _catsWearingSantaGift,
              onEquipCats: _equipSantaGift,
              onDismiss: _dismissSantaBanner,
            ),
          ),
        if (const bool.fromEnvironment('ANIVERMARU_LOCAL_PREVIEW'))
          TextButton.icon(
            onPressed: _previewProgressReview,
            icon: const Icon(Icons.cloud_download_outlined),
            label: const Text('Probar menú de recuperación'),
          ),
        ListenableBuilder(
          listenable: s.cloud,
          builder: (context, _) {
            final review = s.cloud.review;
            if (review == null) return const SizedBox.shrink();
            return Padding(
              padding: const EdgeInsets.only(top: AppSpace.md),
              child: Card(
                child: ListTile(
                  leading: const Icon(Icons.cloud_download_outlined),
                  title: const Text('Revisar los guardados'),
                  subtitle: Text(s.cloud.status),
                  onTap: () => _openProgressReview(review),
                ),
              ),
            );
          },
        ),
        if (Backend.initializationError != null)
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.md),
            child: Card(
              child: ListTile(
                leading: const Icon(Icons.cloud_off_outlined),
                title: Text(Backend.initializationError!),
                trailing: TextButton(
                  onPressed: _cloudBusy
                      ? null
                      : () async {
                          setState(() => _cloudBusy = true);
                          try {
                            await Backend.initialize();
                            await _refreshCloud();
                          } finally {
                            if (mounted) setState(() => _cloudBusy = false);
                          }
                        },
                  child: const Text('Reintentar'),
                ),
              ),
            ),
          ),
        if (Backend.configured) ...[
          const SizedBox(height: AppSpace.md),
          Card(
            child: ListTile(
              leading: Icon(
                _cloudMember == null ? Icons.cloud_outlined : Icons.cloud_done,
                color: AppColors.green,
              ),
              title: Text(
                _cloudMember == null
                    ? 'Continuar con Google'
                    : 'Conectado como ${_cloudMember!['nickname']}',
              ),
              subtitle: Text(
                _cloudError ??
                    (_cloudMember == null
                        ? 'Guarda tu progreso en tu cuenta.'
                        : (s.pendingNoteCount > 0
                              ? '${s.pendingNoteCount} nota(s) pendiente(s) · Ver perfil'
                              : 'Cuenta sincronizada · Ver perfil')),
              ),
              trailing: _cloudBusy
                  ? const SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(strokeWidth: 2.5),
                    )
                  : (_cloudError != null && _cloudMember == null
                        ? TextButton(
                            onPressed: _activateCloud,
                            child: const Text('Reintentar'),
                          )
                        : const Icon(Icons.chevron_right)),
              onTap: _cloudBusy
                  ? null
                  : (_cloudMember == null
                        ? _activateCloud
                        : _showProfileSheet),
            ),
          ),
        ],
        const SizedBox(height: AppSpace.lg),
        HomeContinueCard(
          game: continueGame,
          hasHistory: hasHistory,
          subtitle: continueSubtitle,
          actionLabel: continueAction,
          onPlay: () => _launchGame(continueGame),
          onLeaderboard: continueGame.showLeaderboard
              ? () => _openLeaderboard(continueGame.id, continueGame.title)
              : null,
        ),
        const SizedBox(height: AppSpace.xl),
        Wrap(
          spacing: AppSpace.sm,
          runSpacing: AppSpace.xs,
          crossAxisAlignment: WrapCrossAlignment.center,
          alignment: WrapAlignment.spaceBetween,
          children: [
            Text('Juegos', style: AppTheme.heading(22)),
            Text(
              '${homeGameCatalog.length} modos disponibles',
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppColors.inkMuted,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpace.md),
        HomeGameGrid(
          games: homeGameCatalog,
          blockBest: s.best,
          blockInProgress: blockActive,
          onPlay: _launchGame,
          onLeaderboard: (game) => _openLeaderboard(game.id, game.title),
        ),
        const SizedBox(height: AppSpace.md),
        Wrap(
          spacing: AppSpace.md,
          runSpacing: AppSpace.sm,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text('Pequeñas alegrías', style: AppTheme.heading(20)),
            Text(
              '${s.cards.length}/${cardNames.length} cartas',
              style: const TextStyle(
                color: AppColors.green,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpace.md),
        Card(
          child: ListTile(
            contentPadding: const EdgeInsets.all(AppSpace.lg),
            leading: const Icon(
              Icons.card_giftcard,
              color: AppColors.green,
              size: 32,
            ),
            title: const Text('Una sorpresa para ti'),
            subtitle: const Text(
              'Abre tu primer sobre con las monedas de bienvenida.',
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _selectPage(1),
          ),
        ),
        const SizedBox(height: AppSpace.xl),
        const Text(
          'LO QUE VIENE',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.5,
            color: AppColors.green,
          ),
        ),
        const ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(Icons.favorite_border),
          title: Text('Flechitas de aniversario'),
          subtitle: Text('En preparación · mapas con formas especiales'),
          trailing: Icon(Icons.lock_outline, size: 18),
        ),
        const ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(Icons.grid_view),
          title: Text('Memoria de nosotros'),
          subtitle: Text('En preparación · parejas de recuerdos'),
          trailing: Icon(Icons.lock_outline, size: 18),
        ),
        const SizedBox(height: AppSpace.md),
        const Text(
          'Tus partidas y cartas siguen guardándose en este dispositivo.\nEl espacio compartido se activa con un código privado.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 12,
            color: AppColors.inkMuted,
            height: 1.5,
          ),
        ),
      ],
    );
  }

  void _selectPackVolume(int index) {
    if (!mounted || _openingPack || index < 0 || index > 1) return;
    setState(() => _selectedPackVolume = index);
    if (_packCarousel.hasClients) {
      if (MediaQuery.disableAnimationsOf(context)) {
        _packCarousel.jumpToPage(index);
        return;
      }
      _packCarousel.animateToPage(
        index,
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeInOutCubic,
      );
    }
  }

  void _packSoundTick() {
    if (_skipWrapper ||
        !_openingPack ||
        page != 1 ||
        MediaQuery.disableAnimationsOf(context)) {
      return;
    }
    final cues = [
      ..._multiStyle?.cues ?? _packStyle.cues,
      (.72, GameSfx.reveal),
      (.8, GameSfx.kitten),
    ];
    for (final (i, cue) in cues.indexed) {
      if (_packAnimation.value >= cue.$1 && _packSoundFlags & (1 << i) == 0) {
        _packSoundFlags |= 1 << i;
        GameAudio.instance.play(cue.$2);
      }
    }
  }

  Future<PackDestination?> _revealPack(
    PackResult result,
    String collectionId, {
    required int copies,
    required int total,
    int? position,
    int? count,
  }) => showDialog<PackDestination>(
    context: context,
    barrierColor: const Color(0xee120a31),
    barrierDismissible: position == null,
    builder: (context) => CardRevealDialog(
      key: position == null ? null : ValueKey('pack-reveal-$position'),
      queuePosition: position,
      queueCount: count,
      cardId: result.cardId,
      copies: copies,
      total: total,
      opener: result.opener,
      rarity: result.rarity,
      collectionId: collectionId,
      finish: result.finish,
    ),
  );

  Future<void> _openPack({bool ten = false, bool celestial = false}) async {
    final price = celestial
        ? GameStore.celestialPackPrice
        : ten
        ? s.tenPackPrice
        : s.packPrice;
    if (_openingPack || s.coins < price) return;
    final opener = _packCat;
    final collectionId = _selectedPackVolume == 0
        ? anniversaryCollectionId
        : anniversaryCollectionV2Id;
    _packSoundFlags = 0;
    _skipWrapper = false;
    _celestialWrapper = celestial;
    if (ten) {
      _multiStyle = _multiStyles.next();
    } else {
      _multiStyle = null;
      _packStyle = _packStyles.next();
    }
    _packAnimation.duration = Duration(milliseconds: ten ? 3900 : 3100);
    GameAudio.instance.play(GameSfx.kitten);
    setState(() => _openingPack = true);
    HapticFeedback.mediumImpact();
    try {
      if (!MediaQuery.disableAnimationsOf(context)) {
        final stage = _packStageKey.currentContext;
        if (stage != null) {
          unawaited(
            Scrollable.ensureVisible(
              stage,
              alignment: 0,
              duration: const Duration(milliseconds: 230),
              curve: Curves.easeOutCubic,
            ),
          );
        }
        await _packAnimation.forward(from: 0).orCancel;
      }
    } on TickerCanceled {
      if (!_skipWrapper) return;
    }
    if (!mounted) return;
    final copiesAtDraw = Map<int, int>.of(s.cards);
    final priorTotal = s.totalCards;
    final List<PackResult> results;
    if (ten) {
      results = s.openTenPacks(opener: opener, collectionId: collectionId);
    } else {
      final id = celestial
          ? s.openCelestialPack(opener: opener, collectionId: collectionId)
          : s.openPack(opener: opener, collectionId: collectionId);
      results = id == null
          ? []
          : [PackResult(id, s.lastOpenedRarity, s.lastOpenedFinish, opener)];
    }
    _packAnimation.reset();
    try {
      if (results.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'El sobre no se pudo abrir. Revisa el saldo y vuelve a intentarlo.',
            ),
          ),
        );
        return;
      }
      HapticFeedback.heavyImpact();
      final copies = [
        for (final result in results)
          copiesAtDraw.update(result.cardId, (v) => v + 1, ifAbsent: () => 1),
      ];
      Future<PackDestination?> reveal(int index, {bool queued = false}) =>
          _revealPack(
            results[index],
            collectionId,
            copies: copies[index],
            total: priorTotal + index + 1,
            position: queued ? index + 1 : null,
            count: queued ? results.length : null,
          );
      if (!ten) {
        if (await reveal(0) == PackDestination.album && mounted) {
          _selectAlbum(collectionId, results.single.cardId);
        }
      } else {
        if (!MediaQuery.disableAnimationsOf(context)) {
          await showDialog<void>(
            context: context,
            useSafeArea: false,
            barrierDismissible: false,
            builder: (_) => TenPackTable(
              rarities: [for (final result in results) result.rarity],
              volume: _selectedPackVolume,
              colorOf: rarityColor,
            ),
          );
        }
        for (var index = 0; index < results.length && mounted; index++) {
          final destination = await reveal(index, queued: true);
          if (destination != PackDestination.next) break;
        }
        if (!mounted) return;
        final discoveries = copies.where((n) => n == 1).length;
        final focus = await showModalBottomSheet<int>(
          context: context,
          isScrollControlled: true,
          showDragHandle: true,
          builder: (sheetContext) => SafeArea(
            child: SizedBox(
              height: MediaQuery.sizeOf(sheetContext).height * .8,
              child: Column(
                children: [
                  const Padding(
                    padding: EdgeInsets.all(12),
                    child: Text(
                      '¡Tus 10 cartas!',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  Text(
                    '$discoveries nuevas · ${results.length - discoveries} repetidas',
                    textAlign: TextAlign.center,
                  ),

                  Expanded(
                    child: ListView.builder(
                      itemCount: results.length,
                      itemBuilder: (_, index) {
                        final result = results[index];
                        return ListTile(
                          leading: SizedBox(
                            width: 56,
                            height: 64,
                            child: CardMedia(
                              cardId: result.cardId,
                              thumbnail: true,
                            ),
                          ),
                          title: Text(
                            '${index + 1}. ${cardName(result.cardId)}',
                          ),
                          subtitle: Text(
                            '${copies[index] == 1 ? 'Nueva' : 'Repetida'} · ${result.rarity.label} · ${result.finish.label}',
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () async {
                            final choice = await reveal(index);
                            if (choice == PackDestination.album &&
                                sheetContext.mounted) {
                              Navigator.pop(sheetContext, result.cardId);
                            }
                          },
                        );
                      },
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Wrap(
                      alignment: WrapAlignment.center,
                      children: [
                        TextButton(
                          onPressed: () => Navigator.pop(sheetContext),
                          child: const Text('Seguir abriendo'),
                        ),
                        FilledButton(
                          onPressed: () =>
                              Navigator.pop(sheetContext, results.first.cardId),
                          child: const Text('Ver en el álbum'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
        if (focus != null && mounted) _selectAlbum(collectionId, focus);
      }
    } finally {
      if (mounted) setState(() => _openingPack = false);
    }
  }

  void _selectAlbum(String? volume, [int? cardId]) {
    _invalidateSharedRequest();
    setState(() {
      _selectedCollection = volume;
      _albumFocus = cardId;
      page = 2;
    });
  }

  Widget packs() => LayoutBuilder(
    builder: (context, bounds) {
      final wide = bounds.maxWidth >= 720;
      final stage = SizedBox(
        key: _packStageKey,
        height: wide
            ? math.min(420.0, bounds.maxHeight)
            : (bounds.maxHeight * .53).clamp(155.0, 320.0),
        child: Stack(
          alignment: Alignment.center,
          children: [
            PageView.builder(
              key: const PageStorageKey('pack-volumes'),
              controller: _packCarousel,
              itemCount: 2,
              physics: _openingPack
                  ? const NeverScrollableScrollPhysics()
                  : null,
              onPageChanged: (index) {
                if (!_openingPack) setState(() => _selectedPackVolume = index);
              },
              itemBuilder: (_, index) => PackOpeningStage(
                volume: index,
                celestial:
                    _openingPack &&
                    _celestialWrapper &&
                    index == _selectedPackVolume,
                cat: _packCat,
                opening: _openingPack && index == _selectedPackVolume,
                animation: _packAnimation,
                style: _packStyle,
                multi: _multiStyle,
              ),
            ),
            if (_openingPack)
              Positioned(
                right: 4,
                bottom: 0,
                child: FilledButton.tonalIcon(
                  key: const ValueKey('skip-wrapper'),
                  onPressed: _finishWrapper,
                  icon: const Icon(Icons.skip_next_rounded),
                  label: const Text('Revelar ahora'),
                ),
              ),
            if (!_openingPack && _selectedPackVolume > 0)
              Positioned(
                left: 0,
                child: _PackCarouselArrow(
                  label: 'Ver volumen anterior',
                  icon: Icons.chevron_left,
                  onPressed: () => _selectPackVolume(0),
                ),
              ),
            if (!_openingPack && _selectedPackVolume < 1)
              Positioned(
                right: 0,
                child: _PackCarouselArrow(
                  label: 'Ver volumen siguiente',
                  icon: Icons.chevron_right,
                  onPressed: () => _selectPackVolume(1),
                ),
              ),
          ],
        ),
      );
      final actions = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'MOMAZOS VOL. ${_selectedPackVolume + 1}',
            textAlign: TextAlign.center,
            style: AppTheme.heading(22),
          ),
          Text('Turno de $_packCatName', textAlign: TextAlign.center),
          const SizedBox(height: 8),
          FilledButton.icon(
            onPressed: s.coins < s.packPrice || _openingPack ? null : _openPack,
            icon: Icon(_openingPack ? Icons.auto_awesome : Icons.card_giftcard),
            label: Text(
              _openingPack
                  ? '¡Brillando tu sorpresa…!'
                  : 'Abrir sobre · ${s.packPrice} monedas',
            ),
          ),
          if (s.coins < s.packPrice && !_openingPack)
            Text(
              'Te faltan ${s.packPrice - s.coins} monedas',
              textAlign: TextAlign.center,
            ),
          const SizedBox(height: 14),
          _PackOffer(
            buyKey: const ValueKey('open-ten-packs'),
            title: 'Lote de 10',
            icon: Icons.style_rounded,
            description:
                'Diez cartas de este volumen. Puedes verlas juntas al abrir.',
            label: 'Abrir 10 sobres · ${s.tenPackPrice} monedas',
            cost: s.tenPackPrice,
            coins: s.coins,
            busy: _openingPack,
            onBuy: () => _openPack(ten: true),
          ),
          const SizedBox(height: 8),
          _PackOffer(
            buyKey: const ValueKey('open-celestial-pack'),
            title: 'Edición celestial',
            icon: Icons.auto_awesome_rounded,
            description:
                'Una celestial garantizada de este volumen. Puede repetirse.',
            label: 'Sobre celestial · 5.000 monedas',
            cost: GameStore.celestialPackPrice,
            coins: s.coins,
            busy: _openingPack,
            celestial: true,
            onBuy: () => _openPack(celestial: true),
          ),
          ExpansionTile(
            key: const PageStorageKey('pack-price-details'),
            tilePadding: const EdgeInsets.symmetric(horizontal: 4),
            title: const Text('Precios y probabilidades'),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
                child: Text(
                  'El primer sobre cuesta 20 monedas. Cada apertura sube el precio en 5, hasta 70. Mañana vuelve a 20. El lote suma los diez precios consecutivos.\n\n'
                  'Celestial: 1 % por sobre normal. Legendaria o superior en ${25 - s.packsSinceLegendary} aperturas como máximo. El sobre celestial especial conserva tu garantía y tu precio diario.',
                  style: const TextStyle(height: 1.45),
                ),
              ),
            ],
          ),
        ],
      );
      return ListView(
        key: const PageStorageKey('packs-scroll'),
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
        children: [
          if (wide)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: stage),
                const SizedBox(width: 32),
                Expanded(child: actions),
              ],
            )
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [stage, actions],
            ),
        ],
      );
    },
  );
  Future<void> _viewCardVariants(int id) async {
    final variants = s.variantsFor(id);
    String? selected;
    if (variants.length > 1) {
      selected = await showModalBottomSheet<String>(
        context: context,
        showDragHandle: true,
        builder: (context) => SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              ListTile(
                title: Text(cardName(id)),
                subtitle: const Text('Elige una variante para verla'),
              ),
              for (final key in variants)
                ListTile(
                  title: Text(
                    '${CardRarity.values.byName(key.split(':')[1]).label} · ${CardFinish.values.byName(key.split(':')[2]).label}',
                  ),
                  trailing: Text('×${s.cardVariants[key]}'),
                  onTap: () => Navigator.pop(context, key),
                ),
            ],
          ),
        ),
      );
      if (selected == null || !mounted) return;
    } else if (variants.isNotEmpty) {
      selected = variants.first;
    }
    if (!mounted) return;
    setState(() => _inspectingCollection = true);
    Uint8List? arPhoto;
    try {
      arPhoto = await showDialog<Uint8List>(
        context: context,
        builder: (_) => _InspectCardDialog(
          cardId: id,
          copies: selected == null ? s.cards[id]! : s.cardVariants[selected]!,
          rarity: selected == null
              ? s.rarities[id] ?? CardRarity.common
              : CardRarity.values.byName(selected.split(':')[1]),
          finish: selected == null
              ? CardFinish.normal
              : CardFinish.values.byName(selected.split(':')[2]),
          opener: s.cardOpeners[id] == null
              ? null
              : CatKind.values[s.cardOpeners[id]!],
          collectionId: s.cardCollections[id] ?? anniversaryCollectionId,
          variantKeys: variants,
          variantCopies: s.cardVariants,
          selectedKey: selected,
        ),
      );
    } finally {
      if (mounted) setState(() => _inspectingCollection = false);
    }
    if (arPhoto == null || !mounted) return;
    final note = _newMediaNote(
      'Carta AR · ${cardNames[id]}',
      base64Encode(arPhoto),
      'photo',
    );
    setState(() => s.notes.add(note));
    try {
      await s.saveNote(note, waitForSync: false);
      _blocKey.currentState?.focus(note);
      if (mounted) {
        _selectPage(3);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Foto AR guardada en Nuestro bloc.')),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'No pudimos guardar la foto. Revisa el espacio disponible y vuelve a intentar.',
            ),
          ),
        );
      }
    }
  }

  Widget _collectionCard(int i, List<int> playfulOwned, {bool animate = true}) {
    final unlocked = s.cards.containsKey(i);
    return _CollectionCatPlay(
      key: ValueKey('cat-card-$i'),
      cardId: i,
      enabled:
          !_inspectingCollection && animate && playfulOwned.take(2).contains(i),
      cat: playfulOwned.isNotEmpty && i == playfulOwned.first
          ? CatKind.maru
          : CatKind.lady,
      routine: (_collectionShuffle + i) % 3,
      delay: playfulOwned.isNotEmpty && i == playfulOwned.first ? 0 : 1,
      child: InkWell(
        onTap: unlocked ? () => _viewCardVariants(i) : null,
        borderRadius: BorderRadius.circular(20),
        child: _RarityFrame(
          rarity: unlocked
              ? s.rarities[i] ?? CardRarity.common
              : CardRarity.common,
          locked: !unlocked,
          child: _PaletteSurface(
            cardId: i,
            enabled: unlocked,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: unlocked
                        ? _CardArt(cardId: i, thumbnail: true)
                        : const Center(
                            child: Text(
                              '?',
                              style: TextStyle(fontSize: 46, color: green),
                            ),
                          ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    unlocked ? cardName(i) : 'Por descubrir',
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: unlocked ? Colors.white : ink,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    unlocked
                        ? '${(s.rarities[i] ?? CardRarity.common).label.toUpperCase()}  ·  ×${s.cards[i]} · ${s.variantsFor(i).length} variantes'
                        : 'Abre un sobre',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                      color: unlocked
                          ? rarityColor(s.rarities[i] ?? CardRarity.common)
                          : ink,
                    ),
                  ),
                  if (unlocked) ...[
                    const SizedBox(height: 4),
                    Text(
                      s.cardOpeners[i] == null
                          ? 'Descubierta por Maru & Lady'
                          : 'La abrió ${CatKind.values[s.cardOpeners[i]!] == CatKind.maru ? 'Maru' : 'Lady'}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xffffedbe),
                        fontSize: 9,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget collection() {
    if (_selectedCollection != null) {
      final ids = cardsForCollection(_selectedCollection!);
      return CollectionAlbum(
        key: ValueKey(_selectedCollection),
        title: _selectedCollection == anniversaryCollectionV2Id
            ? 'Momazos Vol. 2'
            : 'Momazos Vol. 1',
        teal: _selectedCollection == anniversaryCollectionV2Id,
        cardIds: ids,
        focusCard: _albumFocus,
        ownedIds: s.cards.keys.toSet(),
        onClose: () => _selectAlbum(null),
        cardBuilder: (id, companions, active) =>
            _collectionCard(id, companions, animate: active),
      );
    }
    final query = _collectionQuery.trim().toLowerCase();
    final volumeSelected = _selectedCollection != null;
    final rarityCounts = {
      for (final rarity in CardRarity.values)
        rarity: s.cards.keys
            .where((id) => (s.rarities[id] ?? CardRarity.common) == rarity)
            .length,
    };
    final order = cardNames.keys.toList()
      ..removeWhere((i) {
        final owned = s.cards.containsKey(i);
        if (_selectedCollection != null &&
            !cardsForCollection(_selectedCollection!).contains(i)) {
          return true;
        }
        if (_collectionOwnedOnly && !owned) return true;
        if (_collectionRarity != null &&
            (!owned ||
                (s.rarities[i] ?? CardRarity.common) != _collectionRarity)) {
          return true;
        }
        return query.isNotEmpty &&
            (!owned || !cardName(i).toLowerCase().contains(query));
      })
      ..sort((a, b) {
        final owned =
            (s.cards.containsKey(b) ? 1 : 0) - (s.cards.containsKey(a) ? 1 : 0);
        if (owned != 0) return owned;
        final result = switch (_collectionSort) {
          _CollectionSort.rarity =>
            (s.rarities[b] ?? CardRarity.common).rank.compareTo(
              (s.rarities[a] ?? CardRarity.common).rank,
            ),
          _CollectionSort.name => cardName(
            a,
          ).toLowerCase().compareTo(cardName(b).toLowerCase()),
          _CollectionSort.copies => (s.cards[b] ?? 0).compareTo(
            s.cards[a] ?? 0,
          ),
        };
        return result == 0 ? a.compareTo(b) : result;
      });
    final playfulOwned = order.where(s.cards.containsKey).toList();
    return CustomScrollView(
      key: const PageStorageKey("collection-scroll"),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
          sliver: SliverList.list(
            children: [
              Text('Nuestros tesoros', style: AppTheme.heading(26)),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    '${s.cards.length} de ${cardNames.length} recuerdos descubiertos',
                  ),
                  _CollectionBadge(label: '+1', unlocked: s.totalCards >= 1),
                  _CollectionBadge(label: '+6', unlocked: s.totalCards >= 6),
                  _CollectionBadge(label: '+9', unlocked: s.totalCards >= 9),
                ],
              ),
              const SizedBox(height: 12),
              for (final volumeId in [
                anniversaryCollectionId,
                anniversaryCollectionV2Id,
              ])
                Builder(
                  builder: (context) {
                    final volumeCards = cardsForCollection(volumeId);
                    final volumeOwned = volumeCards
                        .where(s.cards.containsKey)
                        .length;
                    final volumeSelected = _selectedCollection == volumeId;
                    final isV2 = volumeId == anniversaryCollectionV2Id;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: InkWell(
                        onTap: () =>
                            _selectAlbum(volumeSelected ? null : volumeId),
                        borderRadius: BorderRadius.circular(22),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 250),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: volumeSelected
                                  ? const [Color(0xff3b8eea), Color(0xffcb61ed)]
                                  : isV2
                                  ? const [Color(0xff147d78), Color(0xff274b9e)]
                                  : const [
                                      Color(0xff39236d),
                                      Color(0xff7040aa),
                                    ],
                            ),
                            borderRadius: BorderRadius.circular(22),
                            border: Border.all(
                              color: volumeSelected
                                  ? const Color(0xffffdf78)
                                  : const Color(0xffb9e8f5),
                              width: volumeSelected ? 2.5 : 1.5,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(
                                  0xff8f4ddb,
                                ).withValues(alpha: volumeSelected ? .35 : .16),
                                blurRadius: 18,
                                offset: const Offset(0, 7),
                              ),
                            ],
                          ),
                          child: Row(
                            children: [
                              Container(
                                constraints: const BoxConstraints(
                                  minWidth: 66,
                                  minHeight: 74,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      Color(0xff3c91ee),
                                      Color(0xffdf6de2),
                                    ],
                                  ),
                                  borderRadius: BorderRadius.circular(13),
                                  border: Border.all(
                                    color: const Color(0xffffe17d),
                                  ),
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const Icon(
                                      Icons.pets,
                                      color: Colors.white,
                                      size: 28,
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      isV2 ? 'VOL. 2' : 'VOL. 1',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'ÁLBUM',
                                      style: TextStyle(
                                        color: Color(0xffd6f6ff),
                                        fontSize: 12,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: .8,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      isV2
                                          ? 'Momazos Vol. 2'
                                          : 'Momazos Vol. 1',
                                      style: AppTheme.heading(
                                        18,
                                        color: Colors.white,
                                      ),
                                    ),
                                    Text(
                                      isV2
                                          ? 'Edición Papu · Aniversario'
                                          : 'Edición Aniversario',
                                      style: const TextStyle(
                                        color: Color(0xffffe9ad),
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(9),
                                      child: LinearProgressIndicator(
                                        value: volumeCards.isEmpty
                                            ? 0
                                            : volumeOwned / volumeCards.length,
                                        minHeight: 7,
                                        backgroundColor: Colors.white
                                            .withValues(alpha: .18),
                                        valueColor:
                                            const AlwaysStoppedAnimation(
                                              Color(0xffffdf78),
                                            ),
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '$volumeOwned / ${volumeCards.length} descubiertas',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Icon(
                                volumeSelected
                                    ? Icons.grid_view_rounded
                                    : Icons.menu_book_rounded,
                                color: Colors.white,
                                size: 21,
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              if (volumeSelected) ...[
                const SizedBox(height: 9),
                Row(
                  children: [
                    const Icon(
                      Icons.visibility_off_outlined,
                      size: 17,
                      color: ink,
                    ),
                    const SizedBox(width: 6),
                    const Expanded(
                      child: Text(
                        'Las cartas no descubiertas permanecen ocultas para evitar spoilers.',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.inkMuted,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () => _selectAlbum(null),
                      child: const Text('Ver todas'),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 12),
              if (s.lastOpenedCardId case final int id
                  when s.cards.containsKey(id))
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: SizedBox(
                    width: 46,
                    child: CardMedia(cardId: id, thumbnail: true),
                  ),
                  title: const Text('Última carta obtenida'),
                  subtitle: Text(cardName(id)),
                  trailing: const Icon(Icons.menu_book),
                  onTap: () => _selectAlbum(
                    s.cardCollections[id] ?? anniversaryCollectionId,
                    id,
                  ),
                ),
              if (s.cards.isNotEmpty)
                Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton.icon(
                    onPressed: _cloudBusy
                        ? null
                        : () => _openSharedFeature(trade: true),
                    icon: const Icon(Icons.swap_horiz_rounded),
                    label: Text(
                      _cloudBusy ? 'Conectando…' : 'Intercambiar cartas',
                    ),
                  ),
                ),
              if (s.cards.isEmpty)
                FilledButton.icon(
                  onPressed: () => _selectPage(1),
                  icon: const Icon(Icons.card_giftcard),
                  label: const Text('Conseguir mi primera carta'),
                )
              else ...[
                Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton.icon(
                    onPressed: () =>
                        setState(() => _filtersOpen = !_filtersOpen),
                    icon: Icon(_filtersOpen ? Icons.expand_less : Icons.tune),
                    label: Text(
                      _filtersOpen ? 'Ocultar filtros' : 'Filtrar cartas',
                    ),
                  ),
                ),
                if (_filtersOpen) ...[
                  TextField(
                    controller: _collectionSearch,
                    decoration: InputDecoration(
                      hintText: 'Buscar entre tus cartas',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: _collectionQuery.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Limpiar búsqueda',
                              onPressed: () {
                                _collectionSearch.clear();
                                setState(() => _collectionQuery = '');
                              },
                              icon: const Icon(Icons.close),
                            ),
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: const BorderSide(color: Color(0xffded5c6)),
                      ),
                    ),
                    onChanged: (value) =>
                        setState(() => _collectionQuery = value),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 7,
                    runSpacing: 7,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      ChoiceChip(
                        label: const Text('Todas'),
                        selected: _collectionRarity == null,
                        onSelected: (_) =>
                            setState(() => _collectionRarity = null),
                      ),
                      for (final rarity in CardRarity.values)
                        ChoiceChip(
                          avatar: Icon(
                            Icons.auto_awesome,
                            size: 16,
                            color: rarityColor(rarity),
                          ),
                          label: Text(
                            '${rarity.label} ${rarityCounts[rarity]}',
                          ),
                          selected: _collectionRarity == rarity,
                          onSelected: (_) =>
                              setState(() => _collectionRarity = rarity),
                        ),
                      FilterChip(
                        label: const Text('Descubiertas'),
                        selected: _collectionOwnedOnly,
                        onSelected: (value) =>
                            setState(() => _collectionOwnedOnly = value),
                      ),
                      DropdownButton<_CollectionSort>(
                        value: _collectionSort,
                        borderRadius: BorderRadius.circular(14),
                        onChanged: (value) {
                          if (value != null) {
                            setState(() => _collectionSort = value);
                          }
                        },
                        items: const [
                          DropdownMenuItem(
                            value: _CollectionSort.rarity,
                            child: Text('Orden: calidad'),
                          ),
                          DropdownMenuItem(
                            value: _CollectionSort.name,
                            child: Text('Orden: nombre'),
                          ),
                          DropdownMenuItem(
                            value: _CollectionSort.copies,
                            child: Text('Orden: copias'),
                          ),
                        ],
                      ),
                      Text(
                        '${order.length} resultados',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.inkMuted,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                ],
              ],
              const SizedBox(height: 24),
            ],
          ),
        ),
        if (s.cards.isEmpty)
          const SliverToBoxAdapter(child: SizedBox.shrink())
        else if (order.isEmpty)
          SliverToBoxAdapter(
            child: const Padding(
              padding: EdgeInsets.symmetric(vertical: 48),
              child: Center(
                child: Text(
                  'No encontramos cartas con esos filtros 🐾',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.inkMuted),
                ),
              ),
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
            sliver: SliverLayoutBuilder(
              builder: (context, constraints) => SliverGrid(
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: constraints.crossAxisExtent >= 1050
                      ? 5
                      : constraints.crossAxisExtent >= 740
                      ? 4
                      : constraints.crossAxisExtent >= 520
                      ? 3
                      : 2,
                  childAspectRatio: .58,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                ),
                delegate: SliverChildBuilderDelegate((context, displayIndex) {
                  final i = order[displayIndex];
                  return _collectionCard(i, playfulOwned);
                }, childCount: order.length),
              ),
            ),
          ),
      ],
    );
  }

  Future<void> editNote([PocketNote? note]) async {
    var draft = note?.text ?? '';
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: Text(note == null ? 'Déjale algo bonito' : 'Editar nota'),
        content: TextFormField(
          initialValue: draft,
          onChanged: (value) => draft = value,
          maxLength: 300,
          maxLines: 4,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'Hoy me acordé de ti porque…',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, draft.trim()),
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    if (result != null && (result.isNotEmpty || note?.imageBase64 != null)) {
      PocketNote edited;
      if (note == null) {
        edited = PocketNote(
          result,
          .08 + (s.notes.length % 3) * .12,
          .05 + (s.notes.length % 4) * .18,
        );
        s.notes.add(edited);
      } else {
        note.text = result;
        edited = note;
      }
      s.saveNote(edited, fields: note == null ? null : {'body'});
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _blocKey.currentState?.focus(edited),
      );
    }
  }

  PocketNote _newMediaNote(
    String label,
    String imageBase64,
    String mediaKind,
  ) => PocketNote(
    label,
    .08 + (s.notes.length % 3) * .12,
    .05 + (s.notes.length % 4) * .18,
    imageBase64: imageBase64,
    mediaKind: mediaKind,
  );

  Future<void> _pickNoteImage(ImageSource source) async {
    try {
      final photo = await ImagePicker().pickImage(
        source: source,
        imageQuality: 68,
        maxWidth: 1200,
        maxHeight: 1200,
      );
      if (photo == null || !mounted) return;
      final bytes = await photo.readAsBytes();
      final note = _newMediaNote(
        source == ImageSource.camera ? 'Nuestra foto' : 'Un recuerdo',
        base64Encode(bytes),
        'photo',
      );
      setState(() => s.notes.add(note));
      await s.saveNote(note, waitForSync: false);
      _blocKey.currentState?.focus(note);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No pudimos adjuntar esa imagen.')),
      );
    }
  }

  Future<void> _choosePhotoSource() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Wrap(
          children: [
            const ListTile(
              title: Text(
                'Añadir una foto',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Sacar una foto'),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Elegir de la galería'),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source != null) await _pickNoteImage(source);
  }

  Future<void> _drawNote([PocketNote? note]) async {
    if (note != null && note.imageBase64 == null && note.mediaPath != null) {
      // Abrir un lienzo vacío reemplazaría el dibujo que todavía no carga.
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('El dibujo todavía no termina de cargar.'),
          action: SnackBarAction(
            label: 'Reintentar',
            onPressed: s.retryPhotos,
          ),
        ),
      );
      return;
    }
    final bytes = await showDialog<Uint8List>(
      context: context,
      barrierDismissible: false,
      builder: (_) => BlocDrawingDialog(
        initialImage: note?.imageBase64 == null
            ? null
            : base64Decode(note!.imageBase64!),
      ),
    );
    if (bytes == null || !mounted) return;
    if (note == null) {
      final created = _newMediaNote(
        'Nuestro dibujo',
        base64Encode(bytes),
        'drawing',
      );
      setState(() => s.notes.add(created));
      await s.saveNote(created, waitForSync: false);
      _blocKey.currentState?.focus(created);
    } else {
      setState(() {
        note.imageBase64 = base64Encode(bytes);
        note.mediaPath = null; // Es otra imagen: sube sin bajar la anterior.
        note.mediaKind = 'drawing';
      });
      await s.saveNote(
        note,
        waitForSync: false,
        fields: {'mediaKind', 'mediaPath'},
      );
      _blocKey.currentState?.focus(note);
    }
  }

  bool _isDrawing(PocketNote note) =>
      note.mediaKind == 'drawing' ||
      (note.mediaKind == null && note.text == 'Nuestro dibujo');

  Widget notes() => BlocBoard(
    key: _blocKey,
    store: s,
    onAdd: () => editNote(),
    onDraw: _drawNote,
    onPhoto: _choosePhotoSource,
    onShare: () => _openSharedFeature(trade: false),
    onEdit: (n) => _isDrawing(n) ? _drawNote(n) : editNote(n),
    status:
        _cloudError ??
        (_cloudMember == null
            ? 'Guardado en este dispositivo · conecta Google para compartir'
            : s.pendingNoteCount > 0
            ? 'Bloc compartido · ${s.pendingNoteCount} por subir'
            : 'Bloc compartido · los cambios se sincronizan'),
  );
}

class _CollectionCatPlay extends StatefulWidget {
  final Widget child;
  final int cardId, delay;
  final bool enabled;
  final CatKind cat;
  final int routine;
  const _CollectionCatPlay({
    super.key,
    required this.child,
    required this.cardId,
    required this.delay,
    required this.enabled,
    required this.cat,
    required this.routine,
  });
  @override
  State<_CollectionCatPlay> createState() => _CollectionCatPlayState();
}

class _CollectionCatPlayState extends State<_CollectionCatPlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _play = AnimationController(
    vsync: this,
    duration: Duration(seconds: 24 + widget.delay * 4),
  );
  @override
  void initState() {
    super.initState();
    if (widget.enabled) _play.repeat();
  }

  @override
  void didUpdateWidget(_CollectionCatPlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.enabled && !oldWidget.enabled) {
      _play.repeat();
    } else if (!widget.enabled && oldWidget.enabled) {
      _play.stop();
      _play.value = 0;
    }
  }

  @override
  void dispose() {
    _play.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _play,
    builder: (context, _) {
      final t = _play.value;
      final active = widget.enabled && t > .12;
      final p = active ? ((t - .12) / .88) : 0.0;
      final arrive = Curves.easeOutCubic.transform((p / .22).clamp(0.0, 1.0));
      final leave = Curves.easeInCubic.transform(
        ((p - .78) / .22).clamp(0.0, 1.0),
      );
      final contact = ((p - .22) / .56).clamp(0.0, 1.0);
      final lift = active && p > .22 && p < .78
          ? math.sin(contact * math.pi)
          : 0.0;
      final stealing = widget.routine == 0;
      final batting = widget.routine == 1;
      final side = widget.cat == CatKind.maru ? -1.0 : 1.0;
      final nudge = batting ? math.sin(contact * math.pi * 4) * lift : lift;
      return Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: Transform.translate(
              offset: Offset(
                side *
                    nudge *
                    (stealing
                        ? 15
                        : batting
                        ? 8
                        : 2),
                -lift *
                    (stealing
                        ? 14
                        : batting
                        ? 3
                        : 7),
              ),
              child: Transform.rotate(
                angle: side * nudge * (stealing ? .08 : .035),
                child: widget.child,
              ),
            ),
          ),
          if (active)
            Positioned(
              right: widget.cat == CatKind.lady
                  ? -8 - (1 - arrive + leave) * 32
                  : null,
              left: widget.cat == CatKind.maru
                  ? -8 - (1 - arrive + leave) * 32
                  : null,
              bottom: -4 + (widget.routine == 2 ? lift * 15 : lift * 5),
              child: IgnorePointer(
                child: Opacity(
                  opacity: (arrive * (1 - leave)).clamp(0.0, 1.0),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (stealing && lift > .05)
                        Transform.rotate(
                          angle: side * -.12,
                          child: Opacity(
                            opacity: lift,
                            child: Container(
                              width: 33,
                              height: 43,
                              padding: const EdgeInsets.all(2),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(5),
                                boxShadow: const [
                                  BoxShadow(
                                    color: Color(0x33000000),
                                    blurRadius: 5,
                                  ),
                                ],
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(3),
                                child: _CardArt(cardId: widget.cardId),
                              ),
                            ),
                          ),
                        ),
                      CatActor(
                        cat: widget.cat,
                        size: 70,
                        action: CatAction.collection,
                        active: p > .22 && p < .78,
                        packProgress: contact,
                        focus: -side * .7,
                        showLabel: false,
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      );
    },
  );
}

class _PackOffer extends StatelessWidget {
  const _PackOffer({
    required this.buyKey,
    required this.title,
    required this.icon,
    required this.description,
    required this.label,
    required this.cost,
    required this.coins,
    required this.busy,
    required this.onBuy,
    this.celestial = false,
  });
  final Key buyKey;
  final String title, description, label;
  final IconData icon;
  final int cost, coins;
  final bool busy, celestial;
  final VoidCallback onBuy;

  @override
  Widget build(BuildContext context) {
    final accent = celestial
        ? const Color(0xff58417f)
        : const Color(0xff365e51);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: celestial ? const Color(0xfff4eefa) : const Color(0xffedf4ed),
        border: Border.all(color: accent.withValues(alpha: .23)),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(icon, color: accent),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      color: accent,
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              description,
              style: const TextStyle(color: Color(0xff434b47), height: 1.35),
            ),
            const SizedBox(height: 8),
            FilledButton(
              key: buyKey,
              onPressed: busy || coins < cost ? null : onBuy,
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 48),
                backgroundColor: accent,
              ),
              child: Text(label, textAlign: TextAlign.center),
            ),
            if (cost > coins && !busy)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'Te faltan ${cost - coins} monedas',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: accent, fontWeight: FontWeight.w600),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _PackCarouselArrow extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onPressed;
  const _PackCarouselArrow({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    child: Material(
      color: const Color(0xeefffaf1),
      shape: const CircleBorder(),
      elevation: 5,
      child: IconButton(
        onPressed: onPressed,
        icon: Icon(icon),
        color: const Color(0xff57338f),
        tooltip: label,
      ),
    ),
  );
}

class BlockScreen extends StatefulWidget {
  final GameStore store;
  const BlockScreen({super.key, required this.store});
  @override
  State<BlockScreen> createState() => _BlockScreenState();
}

class _BlockScreenState extends State<BlockScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _juice;
  Timer? _comboTimer;
  bool _showCombo = false;
  late bool _wide = store.prefs.getBool('ui.blocks.wide') ?? false;
  bool _gameOverShown = false;
  CatKind _clearCat = CatKind.lady;
  int _clearVariation = 0;
  int? _hover;
  GameStore get store => widget.store;

  Future<void> _playBlockSound(bool clear) async {
    GameAudio.instance.play(clear ? GameSfx.clear : GameSfx.place);
    if (clear) GameAudio.instance.play(GameSfx.kitten);
  }

  @override
  void initState() {
    super.initState();
    _juice = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && store.game.over) _showGameOver();
    });
  }

  @override
  void dispose() {
    _comboTimer?.cancel();
    _juice.dispose();
    super.dispose();
  }

  void _place(int x, int y) {
    if (!store.place(x, y)) {
      HapticFeedback.lightImpact();
      return;
    }
    _juice.forward(from: 0);
    unawaited(_playBlockSound(store.game.lastClearedCount > 0));
    if (store.game.lastClearedCount > 0) {
      _clearCat = _clearCat == CatKind.lady ? CatKind.maru : CatKind.lady;
      _clearVariation = (_clearVariation + 1) % 3;
      _juice.duration = Duration(
        milliseconds: store.game.lastClearedCount >= 3 ? 1900 : 1300,
      );
      _juice.forward(from: 0);
      HapticFeedback.heavyImpact();
      _comboTimer?.cancel();
      setState(() => _showCombo = true);
      _comboTimer = Timer(const Duration(milliseconds: 1450), () {
        if (mounted) setState(() => _showCombo = false);
      });
    } else {
      HapticFeedback.selectionClick();
      setState(() => _showCombo = false);
    }
    if (store.game.over) {
      Future.delayed(
        Duration(
          milliseconds: store.game.lastClearedCount > 0
              ? _juice.duration!.inMilliseconds + 80
              : 350,
        ),
        () {
          if (mounted && store.game.over) _showGameOver();
        },
      );
    }
  }

  List<Widget> _catClearParty(
    Size board,
    double size,
    double t,
    double opacity,
    List<int> rows,
    List<int> columns,
  ) {
    final lines = [
      for (final row in rows) (horizontal: true, index: row),
      for (final col in columns) (horizontal: false, index: col),
    ];
    final special = lines.length >= 3;
    final sweepEnd = special ? .62 : .84;
    final children = <Widget>[];
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      final reverse = (i + _clearVariation).isOdd;
      final sweep = ((t - .08 - i * .025) / (sweepEnd - .12)).clamp(0.0, 1.0);
      final travel = reverse ? 1 - sweep : sweep;
      var x = line.horizontal
          ? travel * (board.width + size) - size
          : (line.index + .5) * board.width / 8 - size / 2;
      var y = line.horizontal
          ? (line.index + .5) * board.height / 8 - size * .55
          : travel * (board.height + size) - size;
      var angle = reverse ? -.15 : .15;
      // Every cleared line gets its own helper; both cats share double clears.
      final cat = i.isEven
          ? _clearCat
          : (_clearCat == CatKind.maru ? CatKind.lady : CatKind.maru);
      if (special && t > .62) {
        if (i > 1) continue;
        final finale = ((t - .62) / .38).clamp(0.0, 1.0);
        final side = i == 0 ? -1.0 : 1.0;
        final center = Offset(board.width / 2, board.height / 2);
        final radius = board.width * .22;
        switch (_clearVariation) {
          case 0: // A shared leap with a somersault.
            x = center.dx + side * radius - size / 2;
            y = center.dy - size / 2 - math.sin(finale * math.pi) * radius;
            angle = side * finale * math.pi * 2;
          case 1: // Chase each other around a sparkling circle.
            final orbit = finale * math.pi * 2 + i * math.pi;
            x = center.dx + math.cos(orbit) * radius - size / 2;
            y = center.dy + math.sin(orbit) * radius * .65 - size / 2;
            angle = math.sin(orbit) * .3;
          default: // Meet in the middle and bounce paws together.
            x = center.dx + side * radius * (1 - finale * .6) - size / 2;
            y =
                center.dy -
                size / 2 -
                math.sin(finale * math.pi * 3).abs() * size * .4;
            angle = side * math.sin(finale * math.pi * 3) * .35;
        }
      } else if (_clearVariation == 1) {
        y += math.sin(sweep * math.pi * 4) * size * .12;
      } else if (_clearVariation == 2) {
        angle += math.sin(sweep * math.pi * 6) * .18;
      }
      children.add(
        Positioned(
          left: x,
          top: y,
          child: Opacity(
            opacity: opacity,
            child: Transform.rotate(
              angle: angle,
              child: CatActor(
                cat: cat,
                size: size,
                action: CatAction.blocks,
                active: true,
                showLabel: false,
              ),
            ),
          ),
        ),
      );
    }
    if (special && t > .62) {
      children.add(
        Positioned(
          left: 0,
          right: 0,
          bottom: board.height * .15,
          child: Opacity(
            opacity: opacity,
            child: Text(
              [
                '¡Salto de bigotes! ✨',
                '¡Persecución estelar! 🐾',
                '¡Choca esas patitas! 💛',
              ][_clearVariation],
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w900,
                shadows: [Shadow(color: Colors.purple, blurRadius: 8)],
              ),
            ),
          ),
        ),
      );
    }
    return children;
  }

  Future<void> _showGameOver() async {
    if (_gameOverShown || !mounted) return;
    _gameOverShown = true;
    HapticFeedback.mediumImpact();
    final choice = await showDialog<int>(
      context: context,
      barrierColor: const Color(0xee130b2a),
      builder: (dialogContext) => _GameOverDialog(
        score: store.game.score,
        best: store.best,
        coins: store.coins,
        onAgain: () => Navigator.pop(dialogContext, 1),
        onHome: () => Navigator.pop(dialogContext, 2),
      ),
    );
    if (!mounted) return;
    if (choice == 1) {
      store.newGame();
      setState(() => _gameOverShown = false);
    } else if (choice == 2) {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: store,
    builder: (context, _) {
      final g = store.game;
      final size = MediaQuery.sizeOf(context);
      final safe = MediaQuery.paddingOf(context);
      final wide = canExpandBoard(context) && _wide;
      final width = math.min(
        size.width - safe.horizontal,
        wide ? 1180.0 : 520.0,
      );
      final split = wide && width >= TabletBoardLayout.minimumSplitWidth;
      final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
      final available =
          width -
          32 -
          (split ? TabletBoardLayout.panelWidth + TabletBoardLayout.gap : 0);
      final heightBudget = size.height - safe.vertical - (split ? 96 : 210);
      final compactBody = size.height - safe.vertical - kToolbarHeight - 24;
      final mobileBoardMax = (compactBody - 216).clamp(190.0, 520.0);
      final boardSize = wide
          ? math.min(
              math.min(700.0, available),
              // The single-column layout can scroll on shorter tablets.
              split ? heightBudget : math.max(520.0, heightBudget),
            )
          : math.min(available, mobileBoardMax);
      final boardStep = (boardSize - 18) / 8;
      final lockPortraitScroll = !wide && textScale < 1.5;
      return Scaffold(
        backgroundColor: const Color(0xff211342),
        appBar: AppBar(
          title: const Text(
            'BLOCK BLASTER MARU EDITIONS',
            style: TextStyle(
              fontWeight: FontWeight.w900,
              letterSpacing: 1.4,
              color: Colors.white,
            ),
          ),
          actions: [
            if (canExpandBoard(context))
              TabletBoardToggle(
                expanded: _wide,
                onToggle: () {
                  setState(() => _wide = !_wide);
                  store.prefs.setBool('ui.blocks.wide', _wide);
                },
              ),
            const AudioSettingsButton(color: Colors.white),
          ],
          backgroundColor: const Color(0xff38206c),
          foregroundColor: Colors.white,
        ),
        body: BlockBlasterBackground(
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: width),
              child: TabletBoardLayout(
                padding: EdgeInsets.fromLTRB(
                  16,
                  wide ? 12 : 8,
                  16,
                  wide ? 24 : 10,
                ),
                physics: lockPortraitScroll
                    ? const NeverScrollableScrollPhysics()
                    : null,
                split: split,
                header: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'PUNTUACIÓN',
                            style: TextStyle(
                              color: Color(0xffc1a9ff),
                              fontWeight: FontWeight.w800,
                              fontSize: 10,
                              letterSpacing: 2,
                            ),
                          ),
                          AnimatedSwitcher(
                            duration: const Duration(milliseconds: 220),
                            transitionBuilder: (child, animation) =>
                                ScaleTransition(scale: animation, child: child),
                            child: Text(
                              '${g.score}',
                              key: ValueKey(g.score),
                              style: const TextStyle(
                                fontSize: 34,
                                height: 1.2,
                                fontWeight: FontWeight.w900,
                                color: Colors.white,
                                shadows: [
                                  Shadow(
                                    color: Color(0xffa947ff),
                                    blurRadius: 16,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const CoinIcon(size: 22),
                              const SizedBox(width: 4),
                              Text(
                                '${store.coins}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xffffdf7c),
                                  fontSize: 17,
                                ),
                              ),
                            ],
                          ),
                          Text(
                            'RÉCORD  ${store.best}',
                            style: const TextStyle(
                              color: Color(0xffc1a9ff),
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 1,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  if (split) ...[
                    const SizedBox(height: 7),
                    _CatPair(
                      compact: true,
                      caption: '¡Zarpazo listo!',
                      action: CatAction.blocks,
                      active: _showCombo,
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 13,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xff342057),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: const Color(0xff644493)),
                      ),
                      child: Row(
                        children: [
                          const Text('🐾', style: TextStyle(fontSize: 20)),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              g.selected == null
                                  ? 'Arrastra una pieza al tablero o elígela y toca dónde colocarla.'
                                  : '¡Esa pieza! Arrástrala o toca una casilla para hacerla encajar.',
                              style: const TextStyle(
                                color: Color(0xfff0e8ff),
                                fontSize: 12,
                                height: 1.35,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                  ] else
                    const SizedBox(height: 8),
                ],
                board: Center(
                  child: SizedBox.square(
                    key: const ValueKey('block-board-area'),
                    dimension: boardSize,
                    child: AnimatedBuilder(
                      animation: _juice,
                      builder: (context, child) {
                        final t = _juice.value;
                        return Transform.translate(
                          offset: Offset(
                            math.sin(t * math.pi * 10) *
                                (1 - t) *
                                (g.lastClearedCount > 0 ? 7 : 3),
                            0,
                          ),
                          child: child,
                        );
                      },
                      child: AspectRatio(
                        aspectRatio: 1,
                        child: Container(
                          padding: const EdgeInsets.all(7),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [
                                Color(0xff5840a3),
                                Color(0xff26305f),
                                Color(0xff17456c),
                              ],
                            ),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: const Color(0xff8d73ff),
                              width: 2,
                            ),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x994d22c8),
                                blurRadius: 22,
                                offset: Offset(0, 9),
                              ),
                              BoxShadow(
                                color: Color(0x5545ddff),
                                blurRadius: 15,
                                spreadRadius: -4,
                              ),
                            ],
                          ),
                          child: Stack(
                            children: [
                              GridView.builder(
                                physics: const NeverScrollableScrollPhysics(),
                                itemCount: 64,
                                gridDelegate:
                                    const SliverGridDelegateWithFixedCrossAxisCount(
                                      crossAxisCount: 8,
                                      crossAxisSpacing: 0,
                                      mainAxisSpacing: 0,
                                    ),
                                itemBuilder: (context, i) {
                                  final x = i % 8,
                                      y = i ~/ 8,
                                      selected = g.selected;
                                  final canGhost =
                                      _hover != null &&
                                      selected != null &&
                                      g.tray[selected] != null &&
                                      g.fits(
                                        g.tray[selected]!,
                                        _hover! % 8,
                                        _hover! ~/ 8,
                                      );
                                  final ghost =
                                      canGhost &&
                                      BlockGame.shapes[g.tray[selected]!].any(
                                        (c) =>
                                            _hover! % 8 + c.x == x &&
                                            _hover! ~/ 8 + c.y == y,
                                      );
                                  return DragTarget<int>(
                                    onWillAcceptWithDetails: (details) {
                                      final slot = details.data;
                                      if (slot < 0 ||
                                          slot >= 3 ||
                                          g.tray[slot] == null) {
                                        return false;
                                      }
                                      store.selectPiece(slot);
                                      setState(() => _hover = i);
                                      return g.fits(g.tray[slot]!, x, y);
                                    },
                                    onLeave: (_) {
                                      if (_hover == i) {
                                        setState(() => _hover = null);
                                      }
                                    },
                                    onAcceptWithDetails: (details) {
                                      store.selectPiece(details.data);
                                      _place(x, y);
                                      setState(() => _hover = null);
                                    },
                                    builder: (context, candidates, rejected) => Semantics(
                                      label:
                                          'Casilla ${x + 1}, ${y + 1}${g.board[i] > 0 ? ', ocupada' : ''}',
                                      button: true,
                                      child: GestureDetector(
                                        behavior: HitTestBehavior.opaque,
                                        onTap: () => _place(x, y),
                                        child: Padding(
                                          padding: const EdgeInsets.all(1.5),
                                          child: AnimatedContainer(
                                            key: ValueKey(
                                              'tile-$i-${g.board[i]}-${ghost ? 1 : 0}',
                                            ),
                                            duration: const Duration(
                                              milliseconds: 155,
                                            ),
                                            curve: Curves.easeOutBack,
                                            decoration: BoxDecoration(
                                              gradient: ghost
                                                  ? const LinearGradient(
                                                      begin: Alignment.topLeft,
                                                      end:
                                                          Alignment.bottomRight,
                                                      colors: [
                                                        Color(0xff92fff4),
                                                        Color(0xff32d9ff),
                                                        Color(0xff536cff),
                                                      ],
                                                    )
                                                  : g.board[i] > 0
                                                  ? _gemGradient(g.board[i])
                                                  : const LinearGradient(
                                                      begin: Alignment.topLeft,
                                                      end:
                                                          Alignment.bottomRight,
                                                      colors: [
                                                        Color(0xff292249),
                                                        Color(0xff302650),
                                                      ],
                                                    ),
                                              borderRadius:
                                                  BorderRadius.circular(5),
                                              border: Border.all(
                                                color: ghost
                                                    ? Colors.white
                                                    : g.board[i] > 0
                                                    ? Colors.white.withValues(
                                                        alpha: .84,
                                                      )
                                                    : const Color(0xff473a71),
                                                width: ghost ? 2 : 1.2,
                                              ),
                                              boxShadow: ghost || g.board[i] > 0
                                                  ? [
                                                      BoxShadow(
                                                        color:
                                                            (ghost
                                                                    ? const Color(
                                                                        0xff3affeb,
                                                                      )
                                                                    : tileColors[g
                                                                          .board[i]])
                                                                .withValues(
                                                                  alpha: .42,
                                                                ),
                                                        blurRadius: ghost
                                                            ? 12
                                                            : 7,
                                                        spreadRadius: ghost
                                                            ? 1
                                                            : 0,
                                                        offset: const Offset(
                                                          0,
                                                          2,
                                                        ),
                                                      ),
                                                    ]
                                                  : null,
                                            ),
                                            child: g.board[i] > 0
                                                ? Center(
                                                    child: Icon(
                                                      Icons.pets,
                                                      size: 13,
                                                      color: Colors.white
                                                          .withValues(
                                                            alpha: .48,
                                                          ),
                                                    ),
                                                  )
                                                : ghost
                                                ? const Center(
                                                    child: Icon(
                                                      Icons.pets,
                                                      size: 13,
                                                      color: Color(0xff294078),
                                                    ),
                                                  )
                                                : null,
                                          ),
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),
                              Positioned.fill(
                                child: IgnorePointer(
                                  child: AnimatedBuilder(
                                    animation: _juice,
                                    builder: (context, _) => CustomPaint(
                                      painter: _ClearingTilesPainter(
                                        progress: _juice.value,
                                        tiles: g.lastClearedTiles,
                                        rows: g.lastClearedRows,
                                        columns: g.lastClearedColumns,
                                      ),
                                      foregroundPainter: BoardSparkPainter(
                                        progress: _juice.value,
                                        seed: g.score,
                                        active:
                                            _juice.value > 0 &&
                                            _juice.value < 1,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              if (g.lastClearedCount > 0)
                                Positioned.fill(
                                  child: IgnorePointer(
                                    child: AnimatedBuilder(
                                      animation: _juice,
                                      builder: (context, _) {
                                        final t = _juice.value;
                                        final swipe = ((t - .15) / .51).clamp(
                                          0.0,
                                          1.0,
                                        );
                                        final opacity =
                                            (t / .13).clamp(0.0, 1.0) *
                                            (1 -
                                                ((t - .78) / .22).clamp(
                                                  0.0,
                                                  1.0,
                                                ));
                                        return LayoutBuilder(
                                          builder: (context, c) {
                                            final catSize = (c.maxWidth / 5)
                                                .clamp(68.0, 90.0);
                                            final row =
                                                g.lastClearedRows.isNotEmpty
                                                ? g.lastClearedRows.first
                                                : null;
                                            final col =
                                                g.lastClearedColumns.isNotEmpty
                                                ? g.lastClearedColumns.first
                                                : null;
                                            final left = row != null
                                                ? swipe *
                                                          (c.maxWidth +
                                                              catSize) -
                                                      catSize
                                                : (col! + .5) * c.maxWidth / 8 -
                                                      catSize * .5;
                                            final top = row != null
                                                ? (row + .5) * c.maxHeight / 8 -
                                                      catSize * .55
                                                : swipe *
                                                          (c.maxHeight +
                                                              catSize) -
                                                      catSize;
                                            return Stack(
                                              children: [
                                                Positioned.fill(
                                                  child: MotionAccent(
                                                    progress: ((t - .25) / .70)
                                                        .clamp(0.0, 1.0),
                                                    motif:
                                                        g.lastClearedCount > 1
                                                        ? MotionMotif.ribbon
                                                        : _clearVariation.isEven
                                                        ? MotionMotif.glint
                                                        : MotionMotif.paw,
                                                    color: const Color(
                                                      0xffffeab0,
                                                    ),
                                                    variant: _clearVariation,
                                                    origin: Alignment(
                                                      col == null
                                                          ? .1
                                                          : (col + .5) / 4 - 1,
                                                      row == null
                                                          ? .22
                                                          : (row + .5) / 4 - 1,
                                                    ),
                                                  ),
                                                ),
                                                if (g.lastClearedCount == 1)
                                                  Positioned(
                                                    left: left,
                                                    top: top,
                                                    child: Opacity(
                                                      opacity: opacity.clamp(
                                                        0.0,
                                                        1.0,
                                                      ),
                                                      child: CatActor(
                                                        cat: _clearCat,
                                                        size: catSize,
                                                        action:
                                                            CatAction.blocks,
                                                        active: true,
                                                        showLabel: false,
                                                      ),
                                                    ),
                                                  ),
                                                if (g.lastClearedCount >= 2)
                                                  ..._catClearParty(
                                                    c.biggest,
                                                    catSize,
                                                    t,
                                                    opacity.clamp(0.0, 1.0),
                                                    g.lastClearedRows,
                                                    g.lastClearedColumns,
                                                  ),
                                              ],
                                            );
                                          },
                                        );
                                      },
                                    ),
                                  ),
                                ),
                              if (_showCombo)
                                Positioned(
                                  top: 9,
                                  left: 0,
                                  right: 0,
                                  child: Center(
                                    child: _ComboBanner(
                                      lines: g.lastClearedCount,
                                      combo: g.combo,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                controls: [
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var t = 0; t < 3; t++)
                        Expanded(
                          child: Center(
                            child: SizedBox(
                              width: 92,
                              height: 82,
                              child: g.tray[t] == null
                                  ? const Center(
                                      child: Icon(
                                        Icons.check_circle,
                                        color: Color(0xff46e2ae),
                                        size: 25,
                                      ),
                                    )
                                  : Draggable<int>(
                                      data: t,
                                      maxSimultaneousDrags: 1,
                                      dragAnchorStrategy:
                                          (draggable, context, position) =>
                                              Offset(
                                                boardStep / 2,
                                                boardStep / 2,
                                              ),
                                      feedbackOffset: Offset.zero,
                                      onDragStarted: () => store.selectPiece(t),
                                      onDraggableCanceled: (_, _) =>
                                          setState(() => _hover = null),
                                      onDragEnd: (_) =>
                                          setState(() => _hover = null),
                                      feedback: Material(
                                        color: Colors.transparent,
                                        child: _PiecePreview(
                                          shape: g.tray[t]!,
                                          width:
                                              boardStep *
                                              (BlockGame.shapes[g.tray[t]!]
                                                      .map((c) => c.x)
                                                      .reduce(math.max) +
                                                  1),
                                          height:
                                              boardStep *
                                              (BlockGame.shapes[g.tray[t]!]
                                                      .map((c) => c.y)
                                                      .reduce(math.max) +
                                                  1),
                                          elevated: true,
                                        ),
                                      ),
                                      childWhenDragging: Opacity(
                                        opacity: .24,
                                        child: _pieceCard(g, t),
                                      ),
                                      child: GestureDetector(
                                        onTap: () => store.selectPiece(t),
                                        child: _pieceCard(g, t),
                                      ),
                                    ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 7),
                  if (g.over)
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xff452261),
                        borderRadius: BorderRadius.circular(15),
                        border: Border.all(color: const Color(0xffffb94e)),
                      ),
                      child: const Text(
                        '¡Buen intento, michi! No quedan movimientos. Tus monedas y tu récord se guardaron.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                          height: 1.45,
                        ),
                      ),
                    ),
                  Center(
                    child: TextButton.icon(
                      style: TextButton.styleFrom(
                        foregroundColor: const Color(0xff54e7f3),
                      ),
                      onPressed: () async {
                        if (g.score > 0 && !g.over) {
                          final yes = await showDialog<bool>(
                            context: context,
                            builder: (context) => AlertDialog(
                              title: const Text('¿Empezar otra partida?'),
                              content: const Text(
                                'Conservas monedas y récord. Se vaciará este tablero.',
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () =>
                                      Navigator.pop(context, false),
                                  child: const Text('Seguir jugando'),
                                ),
                                FilledButton(
                                  onPressed: () => Navigator.pop(context, true),
                                  child: const Text('Nueva partida'),
                                ),
                              ],
                            ),
                          );
                          if (yes != true) return;
                        }
                        store.newGame();
                      },
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('NUEVA PARTIDA'),
                    ),
                  ),
                  if (split)
                    const Text(
                      'ARRASTRA · ENCAJA · HAZ COMBO',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Color(0xffae9bd6),
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.4,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );

  Widget _pieceCard(BlockGame game, int index) {
    final shape = game.tray[index]!;
    final selected = game.selected == index;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 170),
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: selected
              ? [const Color(0xffffda7a), const Color(0xffff9d41)]
              : [const Color(0xff39265e), const Color(0xff29224a)],
        ),
        border: Border.all(
          color: selected ? const Color(0xfffff1a2) : const Color(0xff7157a5),
          width: selected ? 2.5 : 1.3,
        ),
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          if (selected)
            const BoxShadow(
              color: Color(0xbbffbd44),
              blurRadius: 17,
              spreadRadius: 1,
            ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Expanded(
            child: Center(
              child: _PiecePreview(shape: shape, width: 62, height: 48),
            ),
          ),
          Text(
            'PIEZA ${index + 1}',
            style: TextStyle(
              fontSize: 8,
              fontWeight: FontWeight.w900,
              letterSpacing: 1,
              color: selected
                  ? const Color(0xff492c54)
                  : const Color(0xffe9dcff),
            ),
          ),
        ],
      ),
    );
  }
}

LinearGradient _gemGradient(int value) {
  final c = tileColors[value];
  return LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color.lerp(c, Colors.white, .46)!,
      c,
      Color.lerp(c, Colors.black, .29)!,
    ],
  );
}

class _PiecePreview extends StatelessWidget {
  final int shape;
  final double width, height;
  final bool elevated;
  const _PiecePreview({
    required this.shape,
    required this.width,
    required this.height,
    this.elevated = false,
  });
  @override
  Widget build(BuildContext context) {
    final cells = BlockGame.shapes[shape];
    final maxX = cells.map((c) => c.x).reduce(math.max) + 1;
    final maxY = cells.map((c) => c.y).reduce(math.max) + 1;
    final side = math.min(width / maxX, height / maxY);
    return SizedBox(
      width: width,
      height: height,
      child: Stack(
        alignment: Alignment.center,
        children: [
          for (final cell in cells)
            Positioned(
              left: (width - maxX * side) / 2 + cell.x * side,
              top: (height - maxY * side) / 2 + cell.y * side,
              child: Container(
                width: side - 2.5,
                height: side - 2.5,
                decoration: BoxDecoration(
                  gradient: _gemGradient(shape + 1),
                  borderRadius: BorderRadius.circular(math.max(3, side * .14)),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: .7),
                    width: 1,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: tileColors[shape + 1].withValues(
                        alpha: elevated ? .8 : .35,
                      ),
                      blurRadius: elevated ? 15 : 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _GameOverDialog extends StatelessWidget {
  final int score, best, coins;
  final VoidCallback onAgain, onHome;
  const _GameOverDialog({
    required this.score,
    required this.best,
    required this.coins,
    required this.onAgain,
    required this.onHome,
  });

  @override
  Widget build(BuildContext context) => Dialog(
    backgroundColor: Colors.transparent,
    insetPadding: const EdgeInsets.all(18),
    child: GameResultCard(
      game: ResultTheme.blocks,
      title: '¡Otra pieza, michi!',
      detail: 'Block Blaster · No quedan espacios para estas piezas',
      stat: '$score puntos',
      caption:
          '${score >= best ? '¡Nuevo récord!' : 'Récord: $best'}\n$coins monedas guardadas para tus premios.',
      again: 'Otra partida',
      onAgain: onAgain,
      onHome: onHome,
    ),
  );
}

class _ComboBanner extends StatelessWidget {
  final int lines, combo;
  const _ComboBanner({required this.lines, required this.combo});

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: .45, end: 1),
    duration: const Duration(milliseconds: 430),
    curve: Curves.elasticOut,
    builder: (context, value, child) =>
        Transform.scale(scale: value, child: child),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 19, vertical: 9),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xfffff37a), Color(0xffffa329), Color(0xffff579b)],
        ),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: Colors.white, width: 2),
        boxShadow: const [
          BoxShadow(color: Color(0xbbff8b37), blurRadius: 20, spreadRadius: 2),
          BoxShadow(
            color: Color(0xdd2a1246),
            blurRadius: 4,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Text(
        combo > 1
            ? '¡COMBO x$combo! · $lines LÍNEAS'
            : '¡ZARPAZO! · $lines ${lines == 1 ? 'LÍNEA' : 'LÍNEAS'}',
        style: const TextStyle(
          color: Color(0xff491447),
          fontWeight: FontWeight.w900,
          fontSize: 15,
          letterSpacing: 1,
          shadows: [Shadow(color: Color(0x88ffffff), blurRadius: 5)],
        ),
      ),
    ),
  );
}

class _ClearingTilesPainter extends CustomPainter {
  final double progress;
  final Map<int, int> tiles;
  final List<int> rows, columns;
  const _ClearingTilesPainter({
    required this.progress,
    required this.tiles,
    required this.rows,
    required this.columns,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (tiles.isEmpty || progress >= 1) return;
    final cell = (size.width - 21) / 8;
    final step = cell + 3;
    final burst = ((progress - .42) / .58).clamp(0.0, 1.0);
    for (final tile in tiles.entries) {
      final x = tile.key % 8, y = tile.key ~/ 8;
      final rect = Rect.fromLTWH(x * step, y * step, cell, cell);
      final color = tileColors[tile.value];
      if (burst < .25) {
        final opacity = (1 - burst * 4).clamp(0.0, 1.0);
        final block = Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color.lerp(color, Colors.white, .38)!.withValues(alpha: opacity),
              color.withValues(alpha: opacity),
            ],
          ).createShader(rect);
        canvas.drawRRect(
          RRect.fromRectAndRadius(rect, const Radius.circular(5)),
          block,
        );
        canvas.drawLine(
          rect.topLeft.translate(3, 2),
          rect.topRight.translate(-3, 2),
          Paint()
            ..color = Colors.white.withValues(alpha: opacity * .8)
            ..strokeWidth = 2,
        );
        if (progress > .24) {
          final crack = Paint()
            ..color = Colors.white.withValues(alpha: (progress - .24) * 3)
            ..strokeWidth = 1.5;
          canvas.drawLine(rect.topCenter, rect.center.translate(-3, 2), crack);
          canvas.drawLine(
            rect.center.translate(-3, 2),
            rect.bottomRight.translate(-4, -2),
            crack,
          );
        }
      }
      if (burst > 0) {
        for (var shard = 0; shard < 4; shard++) {
          final angle = (tile.key * .7 + shard * math.pi / 2);
          final center = rect.center.translate(
            math.cos(angle) * burst * 28,
            math.sin(angle) * burst * 31,
          );
          final scale = (1 - burst) * cell * .28;
          final triangle = Path()
            ..moveTo(center.dx, center.dy - scale)
            ..lineTo(center.dx + scale, center.dy + scale)
            ..lineTo(center.dx - scale, center.dy + scale * .4)
            ..close();
          canvas.drawPath(
            triangle,
            Paint()..color = color.withValues(alpha: 1 - burst),
          );
        }
      }
    }
    final scan = ((progress - .16) / .48).clamp(0.0, 1.0);
    if (scan > 0 && scan < 1) {
      final glow = Paint()
        ..color = const Color(0xff4be7ff).withValues(alpha: 1 - scan * .3)
        ..strokeWidth = 12
        ..strokeCap = StrokeCap.round
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12);
      final core = Paint()
        ..color = Colors.white.withValues(alpha: 1 - scan * .3)
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round;
      for (final row in rows) {
        final y = (row + .5) * step;
        final end = Offset(size.width * scan, y);
        canvas.drawLine(Offset(0, y), end, glow);
        canvas.drawLine(Offset(0, y), end, core);
      }
      for (final column in columns) {
        final x = (column + .5) * step;
        final end = Offset(x, size.height * scan);
        canvas.drawLine(Offset(x, 0), end, glow);
        canvas.drawLine(Offset(x, 0), end, core);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _ClearingTilesPainter old) =>
      old.progress != progress ||
      old.tiles != tiles ||
      old.rows != rows ||
      old.columns != columns;
}

class BoardSparkPainter extends CustomPainter {
  final double progress;
  final int seed;
  final bool active;
  const BoardSparkPainter({
    required this.progress,
    required this.seed,
    required this.active,
  });
  @override
  void paint(Canvas canvas, Size size) {
    if (!active) return;
    final rng = math.Random(seed);
    for (var i = 0; i < 34; i++) {
      final x = rng.nextDouble() * size.width;
      final startY = rng.nextDouble() * size.height;
      final y = startY - progress * (32 + rng.nextDouble() * 110);
      final radius = (1 + rng.nextDouble() * 3.8) * (1 - progress * .6);
      final colors = [
        const Color(0xffffe95c),
        const Color(0xff4ff8ff),
        const Color(0xffff7fe8),
        Colors.white,
      ];
      final p = Paint()
        ..color = colors[i % colors.length].withValues(
          alpha: (1 - progress).clamp(0.0, 1.0),
        );
      canvas.drawCircle(Offset(x, y), radius, p);
    }
  }

  @override
  bool shouldRepaint(covariant BoardSparkPainter old) =>
      old.progress != progress || old.active != active || old.seed != seed;
}

class HoloPatternPainter extends CustomPainter {
  final double progress;
  const HoloPatternPainter({required this.progress});
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = Colors.white.withValues(alpha: .22);
    for (var i = 0; i < 14; i++) {
      final x = ((i * 47.0 + progress * 240) % (size.width + 50)) - 25;
      final y = (i * 83.0) % size.height;
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(.64);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(0, 0, i % 3 == 0 ? 3 : 1.4, 27),
          const Radius.circular(3),
        ),
        p,
      );
      canvas.restore();
    }
    final shine = Paint()
      ..shader = LinearGradient(
        begin: Alignment(-1.4 + progress * 3, -.9),
        end: Alignment(-.7 + progress * 3, .9),
        colors: [
          Colors.transparent,
          Colors.white.withValues(alpha: .34),
          Colors.transparent,
        ],
        stops: const [0, .5, 1],
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, shine);
  }

  @override
  bool shouldRepaint(covariant HoloPatternPainter old) =>
      old.progress != progress;
}

class _RevealSparklePainter extends CustomPainter {
  final double progress;
  final Color color;
  const _RevealSparklePainter({required this.progress, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < 9; i++) {
      final phase = (progress * 1.35 + i * .137) % 1;
      if (phase > .56) continue;
      final x = (i * 73.0 + size.width * .12) % size.width;
      final y = (i * 109.0 + size.height * .08) % size.height;
      final strength = math.sin(phase / .56 * math.pi).clamp(0.0, 1.0);
      final radius = 2.2 + strength * (i.isEven ? 4.2 : 2.6);
      final paint = Paint()
        ..color = Color.lerp(
          color,
          Colors.white,
          .55,
        )!.withValues(alpha: strength * .78)
        ..strokeWidth = 1.4
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(Offset(x - radius, y), Offset(x + radius, y), paint);
      canvas.drawLine(Offset(x, y - radius), Offset(x, y + radius), paint);
      if (i % 3 == 0) {
        canvas.drawCircle(
          Offset(x, y),
          radius * 1.7,
          Paint()
            ..color = color.withValues(alpha: strength * .15)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _RevealSparklePainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.color != color;
}

class _CollectionBadge extends StatelessWidget {
  final String label;
  final bool unlocked;
  const _CollectionBadge({required this.label, required this.unlocked});
  @override
  Widget build(BuildContext context) => AnimatedContainer(
    duration: const Duration(milliseconds: 300),
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
    decoration: BoxDecoration(
      color: unlocked ? const Color(0xffffe585) : const Color(0xffebe8e0),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(
        color: unlocked ? const Color(0xffffae45) : const Color(0xffd8d4c9),
      ),
    ),
    child: Text(
      unlocked ? '$label ✨' : label,
      style: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w900,
        color: unlocked ? const Color(0xff603584) : const Color(0xff948d9e),
      ),
    ),
  );
}

class _PaletteSurface extends StatelessWidget {
  final int cardId;
  final bool enabled;
  final Widget child;
  const _PaletteSurface({
    required this.cardId,
    required this.enabled,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    if (!enabled) return child;
    final fallback = cardColor(cardId);
    return FutureBuilder<CardPalette>(
      future: CardPaletteExtractor.load(cardId, fallback),
      builder: (context, snapshot) {
        final palette =
            snapshot.data ??
            CardPalette(
              primary: fallback,
              secondary: Color.lerp(fallback, const Color(0xff26304b), .62)!,
              accent: Color.lerp(fallback, Colors.white, .45)!,
            );
        return AnimatedContainer(
          duration: const Duration(milliseconds: 420),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [palette.primary, palette.secondary],
            ),
          ),
          child: child,
        );
      },
    );
  }
}

class _RarityFrame extends StatefulWidget {
  final CardRarity rarity;
  final bool locked;
  final bool forceShine;
  final Widget child;
  const _RarityFrame({
    required this.rarity,
    required this.child,
    this.locked = false,
    this.forceShine = false,
  });

  @override
  State<_RarityFrame> createState() => _RarityFrameState();
}

class _RarityFrameState extends State<_RarityFrame>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shine;
  @override
  void initState() {
    super.initState();
    _shine = AnimationController(
      vsync: this,
      duration: Duration(
        milliseconds: widget.rarity == CardRarity.legendary ? 6500 : 8000,
      ),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncShine();
  }

  @override
  void didUpdateWidget(covariant _RarityFrame oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncShine();
  }

  void _syncShine() {
    final shouldShine =
        !MediaQuery.disableAnimationsOf(context) &&
        (widget.rarity != CardRarity.common || widget.forceShine) &&
        !widget.locked;
    if (shouldShine && !_shine.isAnimating) _shine.repeat();
    if (!shouldShine && _shine.isAnimating) _shine.stop();
  }

  @override
  void dispose() {
    _shine.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _shine,
    builder: (context, _) {
      final rare =
          (widget.rarity != CardRarity.common || widget.forceShine) &&
          !widget.locked;
      final glow = rarityColor(widget.rarity);
      return Container(
        decoration: BoxDecoration(
          gradient: widget.locked
              ? const LinearGradient(
                  colors: [Color(0xffeae9e1), Color(0xffe1dfd9)],
                )
              : widget.rarity == CardRarity.common
              ? const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color(0xff344b68),
                    Color(0xff1d2944),
                    Color(0xff34556b),
                  ],
                )
              : LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color.lerp(glow, const Color(0xff261940), .45)!,
                    const Color(0xff261940),
                    Color.lerp(glow, const Color(0xff261940), .68)!,
                  ],
                ),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: rare ? glow : const Color(0xffd4d3cf),
            width: widget.rarity == CardRarity.legendary && !widget.locked
                ? 3
                : 1.5,
          ),
          boxShadow: rare
              ? [
                  BoxShadow(
                    color: glow.withValues(
                      alpha: .22 + .16 * math.sin(_shine.value * math.pi).abs(),
                    ),
                    blurRadius: 14,
                    spreadRadius: 1,
                  ),
                ]
              : null,
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: Stack(
            children: [
              widget.child,
              if (rare)
                Positioned.fill(
                  child: IgnorePointer(
                    child: CustomPaint(
                      painter: _CardShinePainter(
                        _shine.value,
                        glow,
                        widget.rarity == CardRarity.legendary ? .27 : .13,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    },
  );
}

class _CardShinePainter extends CustomPainter {
  final double progress, strength;
  final Color color;
  _CardShinePainter(this.progress, this.color, this.strength);
  @override
  void paint(Canvas canvas, Size size) {
    final x = (progress * 1.7 - .35) * size.width;
    final path = Path()
      ..moveTo(x - 30, 0)
      ..lineTo(x + 32, 0)
      ..lineTo(x - 20, size.height)
      ..lineTo(x - 82, size.height)
      ..close();
    canvas.drawPath(
      path,
      Paint()
        ..shader = LinearGradient(
          colors: [
            Colors.transparent,
            color.withValues(alpha: strength),
            Colors.white.withValues(alpha: strength * .55),
            Colors.transparent,
          ],
        ).createShader(Rect.fromLTWH(x - 82, 0, 114, size.height)),
    );
  }

  @override
  bool shouldRepaint(covariant _CardShinePainter old) =>
      progress != old.progress;
}

class _CardArt extends StatelessWidget {
  final int cardId;
  final Key? imageKey;
  final bool thumbnail;
  const _CardArt({required this.cardId, this.imageKey, this.thumbnail = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: double.infinity,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white, width: 2),
        boxShadow: const [
          BoxShadow(
            color: Color(0x44000000),
            blurRadius: 5,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(7),
        child: ColoredBox(
          color: const Color(0xff281a43),
          child: CardMedia(
            cardId: cardId,
            imageKey: imageKey,
            thumbnail: thumbnail,
          ),
        ),
      ),
    );
  }
}

class _RarityBurstPainter extends CustomPainter {
  final double progress;
  final CardRarity rarity;
  _RarityBurstPainter({required this.progress, required this.rarity});
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final paint = Paint()
      ..color = rarityColor(rarity).withValues(alpha: .12 + rarity.rank * .025)
      ..strokeWidth = 1.5 + rarity.rank;
    final count = 5 + rarity.rank * 4;
    for (var i = 0; i < count; i++) {
      final angle = i * math.pi * 2 / count + progress * math.pi * 2;
      final direction = Offset(math.cos(angle), math.sin(angle));
      final pulse = .55 + .45 * math.sin(progress * math.pi * 2 + i);
      canvas.drawLine(
        center + direction * 72,
        center + direction * (90 + pulse * (20 + rarity.rank * 14)),
        paint,
      );
    }
    if (rarity.rank >= 3) {
      canvas.drawCircle(
        center,
        85 + progress * 50,
        paint..style = PaintingStyle.stroke,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _RarityBurstPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.rarity != rarity;
}

class _FoilArt extends StatefulWidget {
  final int cardId;
  final CardFinish finish;
  final Key? imageKey;
  const _FoilArt({required this.cardId, required this.finish, this.imageKey});
  @override
  State<_FoilArt> createState() => _FoilArtState();
}

class _FoilArtState extends State<_FoilArt>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shine = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 7),
  );
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncShine();
  }

  @override
  void didUpdateWidget(covariant _FoilArt oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncShine();
  }

  void _syncShine() {
    final shine =
        widget.finish != CardFinish.normal &&
        !MediaQuery.disableAnimationsOf(context);
    if (shine && !_shine.isAnimating) _shine.repeat();
    if (!shine && _shine.isAnimating) _shine.stop();
  }

  @override
  void dispose() {
    _shine.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _shine,
    child: _CardArt(cardId: widget.cardId, imageKey: widget.imageKey),
    builder: (context, art) => ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Stack(
        fit: StackFit.expand,
        children: [
          art!,
          if (widget.finish != CardFinish.normal) ...[
            IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  border: Border.all(
                    width: 4,
                    color: widget.finish == CardFinish.gold
                        ? const Color(0xffffda68)
                        : const Color(0xffdce9f6),
                  ),
                  gradient: LinearGradient(
                    begin: Alignment(-3 + _shine.value * 6, -1),
                    end: Alignment(-1 + _shine.value * 6, 1),
                    colors: [
                      Colors.transparent,
                      (widget.finish == CardFinish.gold
                              ? const Color(0xffffdd68)
                              : const Color(0xffd9f0ff))
                          .withValues(alpha: .48),
                      Colors.white.withValues(alpha: .65),
                      Colors.transparent,
                    ],
                    stops: const [0, .4, .5, 1],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    ),
  );
}

class _InspectCardDialog extends StatefulWidget {
  final int cardId;
  final int copies;
  final CardRarity rarity;
  final CatKind? opener;
  final String collectionId;
  final CardFinish finish;
  final List<String> variantKeys;
  final Map<String, int> variantCopies;
  final String? selectedKey;
  const _InspectCardDialog({
    required this.cardId,
    required this.copies,
    required this.rarity,
    required this.opener,
    required this.collectionId,
    this.finish = CardFinish.normal,
    this.variantKeys = const [],
    this.variantCopies = const {},
    this.selectedKey,
  });

  @override
  State<_InspectCardDialog> createState() => _InspectCardDialogState();
}

class _InspectCardDialogState extends State<_InspectCardDialog>
    with SingleTickerProviderStateMixin {
  double _turn = 0;
  double _tilt = 0;
  double _zoom = 1;
  double _zoomBase = 1;
  late final AnimationController _auto;
  late CardPalette _palette;
  Timer? _idle;
  double _spinBase = 0;
  final _arTextureKey = GlobalKey();
  final _arArtworkKey = GlobalKey();
  bool _arBusy = false;
  late int _variantIndex;

  String? get _variantKey =>
      widget.variantKeys.isEmpty ? null : widget.variantKeys[_variantIndex];
  CardRarity get _activeRarity => _variantKey == null
      ? widget.rarity
      : CardRarity.values.byName(_variantKey!.split(':')[1]);
  CardFinish get _activeFinish => _variantKey == null
      ? widget.finish
      : CardFinish.values.byName(_variantKey!.split(':')[2]);
  int get _activeCopies => _variantKey == null
      ? widget.copies
      : (widget.variantCopies[_variantKey] ?? widget.copies);

  Future<void> _openAr() async {
    if (_arBusy) return;
    _pauseSpin();
    if (!CardAr.supportedPlatform) {
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Realidad aumentada'),
          content: const Text(
            'Abre esta opción en la app Android. La versión web y iOS todavía no incluyen este modo.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Entendido'),
            ),
          ],
        ),
      );
      if (mounted) _scheduleSpin();
      return;
    }
    final consent = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Tu carta en el mundo real'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'La carta aparece directamente sobre tu cámara, sin buscar superficies. Desliza para girarla 360°, pellizca para cambiar su tamaño y usa Mover para colocarla donde quieras.\n\nSolo guardaremos la foto si eliges «Guardar en el bloc». Si tu bloc está conectado, esa foto se sincronizará con Firebase y será visible para las personas de tu espacio compartido.',
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Abrir cámara AR'),
          ),
        ],
      ),
    );
    if (consent != true || !mounted) {
      if (mounted) _scheduleSpin();
      return;
    }
    setState(() {
      _arBusy = true;
      _turn = 0;
      _tilt = 0;
      _zoom = 1;
    });
    try {
      await WidgetsBinding.instance.endOfFrame;
      final boundary =
          _arTextureKey.currentContext!.findRenderObject()!
              as RenderRepaintBoundary;
      Uint8List? animatedTexture;
      Rect? animatedRect;
      if (isCelestialCard(widget.cardId)) {
        final art =
            _arArtworkKey.currentContext!.findRenderObject()! as RenderBox;
        final origin = art.localToGlobal(Offset.zero, ancestor: boundary);
        animatedRect = Rect.fromLTWH(
          origin.dx / boundary.size.width,
          origin.dy / boundary.size.height,
          art.size.width / boundary.size.width,
          art.size.height / boundary.size.height,
        );
        final bytes = await rootBundle.load(cardAsset(widget.cardId)!);
        animatedTexture = bytes.buffer.asUint8List(
          bytes.offsetInBytes,
          bytes.lengthInBytes,
        );
      }
      final image = await boundary.toImage(pixelRatio: 2);
      late Uint8List texture;
      try {
        texture = (await image.toByteData(
          format: ui.ImageByteFormat.png,
        ))!.buffer.asUint8List();
      } finally {
        image.dispose();
      }
      setState(() => _turn = math.pi);
      await WidgetsBinding.instance.endOfFrame;
      final backImage = await boundary.toImage(pixelRatio: 2);
      late Uint8List backTexture;
      try {
        backTexture = (await backImage.toByteData(
          format: ui.ImageByteFormat.png,
        ))!.buffer.asUint8List();
      } finally {
        backImage.dispose();
      }
      setState(() => _turn = 0);
      final photo = await CardAr.capture(
        texture,
        backTexture: backTexture,
        animatedTexture: animatedTexture,
        animatedRect: animatedRect,
      );
      if (photo == null || !mounted) return;
      final save = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (_) => CardArPhotoReview(photo: photo),
      );
      if (save == true && mounted) Navigator.pop(context, photo);
    } on PlatformException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.message ?? 'No se pudo abrir AR.')),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'No pudimos preparar la carta para AR. Vuelve a intentar.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _arBusy = false);
        _scheduleSpin();
      }
    }
  }

  String get _openerName => widget.opener == null
      ? 'Maru & Lady'
      : widget.opener == CatKind.maru
      ? 'Maru'
      : 'Lady';

  String get _collectionTitle => switch (widget.collectionId) {
    anniversaryCollectionId => anniversaryCollectionTitle,
    anniversaryCollectionV2Id => anniversaryCollectionV2Title,
    _ => anniversaryCollectionTitle,
  };

  String get _collectionEdition => switch (widget.collectionId) {
    anniversaryCollectionId => anniversaryCollectionEdition,
    anniversaryCollectionV2Id => 'EDICIÓN PAPU',
    _ => anniversaryCollectionEdition,
  };

  @override
  void initState() {
    super.initState();
    _variantIndex = widget.selectedKey == null
        ? 0
        : math.max(0, widget.variantKeys.indexOf(widget.selectedKey!));
    _palette = CardPalette(
      primary: cardColor(widget.cardId),
      secondary: const Color(0xff49317b),
      accent: Color.lerp(cardColor(widget.cardId), Colors.white, .48)!,
    );
    CardPaletteExtractor.load(widget.cardId, cardColor(widget.cardId)).then((
      palette,
    ) {
      if (mounted) setState(() => _palette = palette);
    });
    _auto =
        AnimationController(vsync: this, duration: const Duration(seconds: 14))
          ..addListener(
            () => setState(() {
              _turn = _spinBase + _auto.value * math.pi * 2;
              _tilt = .16 * math.sin(_auto.value * math.pi * 2);
            }),
          );
  }

  bool? _reduceSpin;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduced = MediaQuery.disableAnimationsOf(context);
    if (_reduceSpin == reduced) return;
    _reduceSpin = reduced;
    if (reduced) {
      _pauseSpin();
    } else if (!_arBusy) {
      _scheduleSpin();
    }
  }

  void _scheduleSpin() {
    _idle?.cancel();
    if (_reduceSpin == true) return;
    _idle = Timer(const Duration(seconds: 5), () {
      if (!mounted) return;
      _spinBase = _turn;
      _auto.repeat();
    });
  }

  void _touch() {
    _pauseSpin();
    _scheduleSpin();
  }

  void _pauseSpin() {
    _idle?.cancel();
    _auto.stop();
  }

  Widget _collectionBack() => Stack(
    fit: StackFit.expand,
    children: [
      Positioned(
        top: -65,
        right: -48,
        child: Container(
          width: 190,
          height: 190,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: const Color(0xffd76dff).withValues(alpha: .16),
          ),
        ),
      ),
      Positioned(
        bottom: -72,
        left: -55,
        child: Container(
          width: 185,
          height: 185,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: const Color(0xff54d9ff).withValues(alpha: .13),
          ),
        ),
      ),
      Positioned(
        top: -20,
        left: 126,
        child: Transform.rotate(
          angle: .18,
          child: Container(
            width: 42,
            height: 410,
            color: Colors.white.withValues(alpha: .055),
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.auto_awesome, color: Color(0xffa8edff), size: 13),
                SizedBox(width: 7),
                Flexible(
                  child: Text(
                    'SOBRE SORPRESA',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Color(0xffbdefff),
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.5,
                    ),
                  ),
                ),
                SizedBox(width: 7),
                Icon(Icons.auto_awesome, color: Color(0xffa8edff), size: 13),
              ],
            ),
            Expanded(
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Container(
                    width: 82,
                    height: 82,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: const LinearGradient(
                        colors: [Color(0xffff80d7), Color(0xff8c65ff)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      border: Border.all(
                        color: const Color(0xffffed9c),
                        width: 2,
                      ),
                      boxShadow: const [
                        BoxShadow(color: Color(0x88dc56ff), blurRadius: 22),
                      ],
                    ),
                    child: const Icon(
                      Icons.pets_rounded,
                      color: Colors.white,
                      size: 48,
                    ),
                  ),
                ),
              ),
            ),
            Text(
              _collectionTitle,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 23,
                height: 1,
                fontWeight: FontWeight.w900,
                letterSpacing: .7,
                shadows: [Shadow(color: Color(0xffe55cfa), blurRadius: 12)],
              ),
            ),
            const SizedBox(height: 5),
            Text(
              _collectionEdition,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Color(0xffffe48d),
                fontSize: 14,
                fontWeight: FontWeight.w900,
                letterSpacing: 1.1,
              ),
            ),
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: .1),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: const Color(0xffffed9c).withValues(alpha: .75),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.auto_awesome,
                    color: Color(0xffffed9c),
                    size: 14,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      widget.opener == null
                          ? 'DESCUBIERTA POR MARU & LADY'
                          : 'LA ABRIÓ ${_openerName.toUpperCase()}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 9,
                        fontWeight: FontWeight.w900,
                        letterSpacing: .7,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ],
  );

  Widget _collectionFront() => Stack(
    fit: StackFit.expand,
    children: [
      Positioned.fill(
        child: CustomPaint(
          painter: HoloPatternPainter(
            progress: ((_turn / (math.pi * 2)) % 1).abs(),
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 38, 12, 10),
        child: Column(
          children: [
            Expanded(
              child: _FoilArt(
                cardId: widget.cardId,
                finish: _activeFinish,
                imageKey: _arArtworkKey,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              cardName(widget.cardId),
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 19,
                fontWeight: FontWeight.w900,
                shadows: [Shadow(color: Color(0xff321453), blurRadius: 8)],
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (widget.opener != null)
                  CatActor(
                    cat: widget.opener!,
                    size: 28,
                    action: CatAction.collection,
                    active: true,
                    showLabel: false,
                  )
                else
                  const Icon(Icons.pets, color: Color(0xffffe79b), size: 20),
                const SizedBox(width: 5),
                Flexible(
                  child: Text(
                    widget.opener == null
                        ? 'Descubierta por $_openerName'
                        : 'La abrió $_openerName',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Color(0xffffedbe),
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 5),
            Text(
              '$_collectionTitle · ${widget.collectionId == anniversaryCollectionV2Id ? 'VOL. 02' : 'VOL. 01'}',
              style: const TextStyle(
                color: Color(0xfffff0bf),
                fontSize: 9,
                letterSpacing: .8,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
        ),
      ),
      Positioned(
        top: 7,
        right: 8,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                _palette.accent,
                Color.lerp(_palette.primary, Colors.black, .28)!,
              ],
            ),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: Colors.white.withValues(alpha: .75)),
            boxShadow: const [
              BoxShadow(color: Color(0x66000000), blurRadius: 9),
            ],
          ),
          child: Text(
            '${_activeRarity.label.toUpperCase()} · ×$_activeCopies',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 8,
              fontWeight: FontWeight.w900,
              letterSpacing: .6,
            ),
          ),
        ),
      ),
      Positioned.fill(
        child: IgnorePointer(
          child: Container(
            margin: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(17),
              border: Border.all(
                color: Colors.white.withValues(alpha: .32),
                width: 1.2,
              ),
            ),
          ),
        ),
      ),
    ],
  );

  @override
  void dispose() {
    _idle?.cancel();
    _auto.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const actionStyle = ButtonStyle(
      minimumSize: WidgetStatePropertyAll(Size(48, 48)),
      visualDensity: VisualDensity.standard,
    );
    final front = math.cos(_turn) >= 0;
    final card = Container(
      width: 270,
      height: 355,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: front
            ? LinearGradient(
                colors: [_palette.accent, _palette.primary, _palette.secondary],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              )
            : const LinearGradient(
                colors: [Color(0xff563394), Color(0xff211246)],
              ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: rarityColor(_activeRarity), width: 4),
        boxShadow: [
          BoxShadow(
            color: _palette.accent.withValues(alpha: .58),
            blurRadius: 30,
          ),
        ],
      ),
      child: front ? _collectionFront() : _collectionBack(),
    );
    return Dialog(
      backgroundColor: const Color(0xff21183e),
      insetPadding: const EdgeInsets.all(16),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(12, 16, 12, 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${_activeRarity.label} · ${cardNames[widget.cardId]}',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  IconButton(
                    style: actionStyle,
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close, color: Colors.white),
                    tooltip: 'Cerrar',
                  ),
                ],
              ),
              const SizedBox(height: 10),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onDoubleTap: () {
                  _touch();
                  setState(() => _zoom = _zoom > 1.1 ? 1 : 1.38);
                },
                onScaleStart: (_) {
                  _pauseSpin();
                  _zoomBase = _zoom;
                },
                onScaleEnd: (_) => _scheduleSpin(),
                onScaleUpdate: (details) => setState(() {
                  if (details.pointerCount >= 2) {
                    _zoom = (_zoomBase * details.scale).clamp(.72, 1.5);
                  } else {
                    _turn += details.focalPointDelta.dx * .015;
                    _tilt = (_tilt - details.focalPointDelta.dy * .007).clamp(
                      -.35,
                      .35,
                    );
                  }
                }),
                child: Transform(
                  alignment: Alignment.center,
                  transform: Matrix4.identity()
                    ..setEntry(3, 2, .0012)
                    ..scaleByDouble(_zoom, _zoom, _zoom, 1)
                    ..rotateX(_tilt)
                    ..rotateY(front ? _turn : _turn + math.pi),
                  child: _RarityFrame(
                    rarity: _activeRarity,
                    forceShine: _auto.isAnimating,
                    child: RepaintBoundary(key: _arTextureKey, child: card),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              if (widget.variantKeys.length > 1) ...[
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton(
                      style: actionStyle,
                      tooltip: 'Carta acumulada anterior',
                      onPressed: () => setState(() {
                        _variantIndex =
                            (_variantIndex - 1 + widget.variantKeys.length) %
                            widget.variantKeys.length;
                        _turn = 0;
                      }),
                      icon: const Icon(
                        Icons.chevron_left_rounded,
                        color: Colors.white,
                      ),
                    ),
                    Flexible(
                      child: Text(
                        'Carta ${_variantIndex + 1} de ${widget.variantKeys.length}',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Color(0xffffe79b),
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    IconButton(
                      style: actionStyle,
                      tooltip: 'Carta acumulada siguiente',
                      onPressed: () => setState(() {
                        _variantIndex =
                            (_variantIndex + 1) % widget.variantKeys.length;
                        _turn = 0;
                      }),
                      icon: const Icon(
                        Icons.chevron_right_rounded,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ],
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 6,
                children: [
                  for (final finish in CardFinish.values)
                    _FinishChip(
                      finish: finish,
                      owned: widget.variantKeys.any(
                        (key) => key.contains(
                          ':${_activeRarity.name}:${finish.name}',
                        ),
                      ),
                      active: finish == _activeFinish,
                    ),
                ],
              ),
              const SizedBox(height: 4),
              TextButton.icon(
                style: actionStyle,
                onPressed: _arBusy ? null : _openAr,
                icon: const Icon(Icons.view_in_ar, color: Color(0xffffe79b)),
                label: Text(
                  _arBusy ? 'Preparando cámara…' : 'AR · Cámara 3D',
                  style: const TextStyle(color: Color(0xffffe79b)),
                ),
              ),
              const Text(
                'Desliza para girar · pellizca para acercar',
                textAlign: TextAlign.center,
                style: TextStyle(color: Color(0xffffe79b), fontSize: 12),
              ),
              Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  IconButton(
                    style: actionStyle,
                    onPressed: () {
                      _touch();
                      setState(() => _turn -= math.pi / 2);
                    },
                    icon: const Icon(Icons.rotate_left, color: Colors.white),
                    tooltip: 'Girar a la izquierda',
                  ),
                  IconButton(
                    style: actionStyle,
                    onPressed: () {
                      _touch();
                      setState(() => _zoom = (_zoom - .15).clamp(.72, 1.5));
                    },
                    icon: const Icon(Icons.zoom_out, color: Colors.white),
                    tooltip: 'Alejar',
                  ),
                  Text(
                    '${(_zoom * 100).round()}%',
                    style: const TextStyle(
                      color: Color(0xffffe79b),
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  IconButton(
                    style: actionStyle,
                    onPressed: () {
                      _touch();
                      setState(() => _zoom = (_zoom + .15).clamp(.72, 1.5));
                    },
                    icon: const Icon(Icons.zoom_in, color: Colors.white),
                    tooltip: 'Acercar',
                  ),
                  IconButton(
                    style: actionStyle,
                    onPressed: () {
                      _touch();
                      setState(() => _turn += math.pi / 2);
                    },
                    icon: const Icon(Icons.rotate_right, color: Colors.white),
                    tooltip: 'Girar a la derecha',
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FinishChip extends StatelessWidget {
  final CardFinish finish;
  final bool owned, active;
  const _FinishChip({
    required this.finish,
    required this.owned,
    required this.active,
  });

  @override
  Widget build(BuildContext context) => Chip(
    avatar: Icon(
      owned
          ? (finish == CardFinish.gold ? Icons.auto_awesome : Icons.style)
          : Icons.help_outline,
      size: 15,
      color: active ? const Color(0xff3b205f) : const Color(0xffffe79b),
    ),
    label: Text(owned ? finish.label : '?'),
    labelStyle: TextStyle(
      color: active ? const Color(0xff3b205f) : const Color(0xffffe79b),
      fontSize: 10,
      fontWeight: FontWeight.w800,
    ),
    backgroundColor: active ? const Color(0xffffe79b) : const Color(0x332f1b58),
    side: BorderSide(color: owned ? const Color(0xffffe79b) : Colors.white24),
  );
}

class CardRevealDialog extends StatefulWidget {
  final int cardId, copies, total;
  final int? queuePosition, queueCount;
  final CatKind opener;
  final CardRarity rarity;
  final CardFinish finish;
  final String collectionId;
  const CardRevealDialog({
    super.key,
    required this.cardId,
    required this.copies,
    required this.total,
    this.queuePosition,
    this.queueCount,
    required this.opener,
    required this.rarity,
    this.finish = CardFinish.normal,
    this.collectionId = anniversaryCollectionId,
  });

  @override
  State<CardRevealDialog> createState() => _CardRevealDialogState();
}

class _CardRevealDialogState extends State<CardRevealDialog>
    with SingleTickerProviderStateMixin {
  late final AnimationController _foil;
  late CardPalette _palette;
  double _pointerX = 0;
  double _pointerY = 0;

  void _tiltCard(Offset position) {
    setState(() {
      _pointerY = ((position.dx - 105) / 105).clamp(-1.0, 1.0) * .24;
      _pointerX = ((132 - position.dy) / 132).clamp(-1.0, 1.0) * .20;
    });
  }

  void _resetTilt() {
    if (_pointerX == 0 && _pointerY == 0) return;
    setState(() {
      _pointerX = 0;
      _pointerY = 0;
    });
  }

  int get cardId => widget.cardId;
  int get copies => widget.copies;
  int get total => widget.total;

  @override
  void initState() {
    super.initState();
    _palette = CardPalette(
      primary: cardColor(cardId),
      secondary: const Color(0xff49317b),
      accent: Color.lerp(cardColor(cardId), Colors.white, .48)!,
    );
    if (widget.rarity != CardRarity.celestial) {
      CardPaletteExtractor.load(cardId, cardColor(cardId)).then((palette) {
        if (mounted) setState(() => _palette = palette);
      });
    }
    _foil = AnimationController(
      vsync: this,
      duration: Duration(
        milliseconds: widget.rarity == CardRarity.legendary
            ? 7200
            : widget.rarity == CardRarity.epic
            ? 8200
            : 9400,
      ),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context) ||
        widget.rarity == CardRarity.celestial) {
      _foil.stop();
    } else if (!_foil.isAnimating) {
      _foil.repeat();
    }
  }

  @override
  void dispose() {
    _foil.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    if (widget.rarity == CardRarity.celestial) {
      return CelestialRevealDialog(
        cardId: cardId,
        copies: copies,
        collectionId: widget.collectionId,
        queuePosition: widget.queuePosition,
        queueCount: widget.queueCount,
      );
    }
    final bonus = total == 6 || total == 9;
    final v =
        (cardId * 37 +
                copies * 13 +
                total * 5 +
                widget.finish.index * 3 +
                widget.rarity.index +
                (widget.queuePosition ?? 0) * 11)
            .abs() %
        4;
    final rarityAccent = rarityColor(widget.rarity);
    final dialogTop = Color.lerp(
      switch (v) {
        1 => const Color(0xff2c387a),
        2 => const Color(0xff672768),
        3 => const Color(0xff1e4959),
        _ => const Color(0xff49277c),
      },
      _palette.primary,
      .16,
    )!;
    final dialogBottom = Color.lerp(
      switch (v) {
        1 => const Color(0xff12193d),
        2 => const Color(0xff281137),
        3 => const Color(0xff102235),
        _ => const Color(0xff201447),
      },
      _palette.secondary,
      .14,
    )!;
    final openerAction = switch (v) {
      1 => CatAction.collection,
      2 => CatAction.blocks,
      3 => CatAction.notes,
      _ => CatAction.pack,
    };
    final openerMood = switch (v) {
      1 => '¡Qué suerte!',
      2 => '¡Brilla hermoso!',
      3 => '¡Tesoro del sobre!',
      _ => '¡Recién abierto!',
    };
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(18),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(27),
        child: Container(
          width: 340,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: v.isEven ? Alignment.topLeft : Alignment.topRight,
              end: v.isEven ? Alignment.bottomRight : Alignment.bottomLeft,
              colors: [dialogTop, dialogBottom],
            ),
            borderRadius: BorderRadius.circular(27),
            border: Border.all(
              color: Color.lerp(const Color(0xffffdf78), rarityAccent, .45)!,
              width: 2,
            ),
            boxShadow: [
              BoxShadow(
                color: Color.lerp(
                  const Color(0xbb9f39ff),
                  rarityAccent,
                  .38,
                )!.withValues(alpha: .72),
                blurRadius: 35,
                spreadRadius: 3,
              ),
            ],
          ),
          child: Stack(
            children: [
              Positioned.fill(
                child: IgnorePointer(
                  child: AnimatedBuilder(
                    animation: _foil,
                    builder: (context, _) => CustomPaint(
                      painter: _CardRevealBackdropPainter(
                        variant: v,
                        progress: reduced ? .22 : _foil.value,
                        accent: rarityAccent,
                        paletteAccent: _palette.accent,
                      ),
                    ),
                  ),
                ),
              ),
              SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '¡${widget.rarity.label.toUpperCase()}!',
                      style: TextStyle(
                        color: rarityAccent,
                        fontWeight: FontWeight.w900,
                        fontSize: 19,
                        letterSpacing: 2,
                        shadows: [
                          Shadow(
                            color: Color.lerp(
                              const Color(0xfffc57e5),
                              rarityAccent,
                              .4,
                            )!,
                            blurRadius: 12,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 5),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: .1),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: rarityAccent.withValues(alpha: .35),
                        ),
                      ),
                      child: Text(
                        widget.finish.label,
                        style: const TextStyle(
                          color: Color(0xffffedbe),
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        CatActor(
                          cat: widget.opener,
                          size: 54,
                          action: openerAction,
                          active: true,
                          showLabel: false,
                          turn: v.isEven ? -.16 : .16,
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'La abrió ${widget.opener == CatKind.lady ? 'Lady' : 'Maru'}',
                                style: const TextStyle(
                                  color: Color(0xffffedbe),
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12,
                                ),
                              ),
                              Text(
                                openerMood,
                                style: TextStyle(
                                  color: rarityAccent.withValues(alpha: .95),
                                  fontWeight: FontWeight.w700,
                                  fontSize: 10.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    _RewardTurn(
                      reduced: reduced,
                      rarity: widget.rarity,
                      volume: widget.collectionId,
                      child: MouseRegion(
                        onHover: reduced
                            ? null
                            : (event) => _tiltCard(event.localPosition),
                        onExit: (_) => _resetTilt(),
                        child: Listener(
                          onPointerMove: reduced
                              ? null
                              : (event) => _tiltCard(event.localPosition),
                          onPointerCancel: (_) => _resetTilt(),
                          onPointerUp: (_) => _resetTilt(),
                          child: AnimatedBuilder(
                            animation: _foil,
                            builder: (context, child) {
                              if (reduced) return child!;
                              final orbit =
                                  _foil.value * math.pi * 2 + v * (math.pi / 4);
                              final breathe =
                                  1 +
                                  math.sin(orbit - math.pi / 2) *
                                      (v == 3 ? .026 : .018);
                              final float =
                                  math.sin(orbit * 2) * (v == 1 ? 4.2 : 3.0);
                              final swayZ =
                                  math.sin(orbit * 2 + .8) *
                                  (v == 2 ? .026 : .018);
                              return Transform(
                                alignment: Alignment.center,
                                transform: Matrix4.identity()
                                  ..setEntry(3, 2, .0018)
                                  ..translateByDouble(0, float, 0, 1)
                                  ..scaleByDouble(breathe, breathe, breathe, 1)
                                  ..rotateX(_pointerX + math.sin(orbit) * .055)
                                  ..rotateY(_pointerY + math.cos(orbit) * .09)
                                  ..rotateZ(swayZ),
                                child: child,
                              );
                            },
                      child: _RarityFrame(
                        rarity: widget.rarity,
                        child: Container(
                          width: 210,
                          constraints: const BoxConstraints(minHeight: 265),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [
                                _palette.accent,
                                _palette.primary,
                                _palette.secondary,
                              ],
                            ),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: rarityColor(widget.rarity),
                              width: 3,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: _palette.accent.withValues(alpha: .65),
                                blurRadius: 25,
                                spreadRadius: 1,
                              ),
                              const BoxShadow(
                                color: Color(0xff21123e),
                                blurRadius: 9,
                                offset: Offset(0, 8),
                              ),
                            ],
                          ),
                          child: Stack(
                            children: [
                              Positioned.fill(
                                child: AnimatedBuilder(
                                  animation: _foil,
                                  builder: (context, _) => Stack(
                                    fit: StackFit.expand,
                                    children: [
                                      CustomPaint(
                                        painter: HoloPatternPainter(
                                          progress: _foil.value,
                                        ),
                                      ),
                                      CustomPaint(
                                        painter: _RevealSparklePainter(
                                          progress: _foil.value,
                                          color: rarityColor(widget.rarity),
                                        ),
                                      ),
                                      CustomPaint(
                                        painter: _RarityBurstPainter(
                                          progress: _foil.value,
                                          rarity: widget.rarity,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              Center(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    SizedBox(
                                      height: 172,
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                        ),
                                        child: _FoilArt(
                                          cardId: cardId,
                                          finish: widget.finish,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                      ),
                                      child: Text(
                                        cardName(cardId),
                                        textAlign: TextAlign.center,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 16,
                                          fontWeight: FontWeight.w900,
                                          shadows: [
                                            Shadow(
                                              color: Color(0xff321453),
                                              blurRadius: 8,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                    Text(
                                      'SOBRE SORPRESA · ${widget.collectionId == anniversaryCollectionV2Id ? 'VOL. 02' : 'VOL. 01'}',
                                      style: const TextStyle(
                                        color: Color(0xfffff0bf),
                                        fontSize: 8,
                                        letterSpacing: 1.2,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Positioned(
                                right: 9,
                                top: 9,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xff3a206d),
                                    borderRadius: BorderRadius.circular(18),
                                  ),
                                  child: Text(
                                    '×$copies',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 17),
              Text(
                copies == 1
                    ? 'Nueva en tu colección'
                    : 'Copia $copies en tu colección',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Color(0xffffefb0),
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                  letterSpacing: .7,
                  shadows: [Shadow(color: Color(0xffff72d6), blurRadius: 11)],
                ),
              ),
              if (bonus)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    total == 6
                        ? '¡Colección en marcha! Ya juntaste 6 cartas.'
                        : '¡Increíble! Ya llevas 9 cartas en total.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Color(0xffddd2ff),
                      fontSize: 12,
                    ),
                  ),
                ),
              const SizedBox(height: 12),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: Color.lerp(
                    const Color(0xffffdc70),
                    rarityAccent,
                    v == 1 ? .22 : 0,
                  )!,
                  foregroundColor: const Color(0xff452278),
                  minimumSize: const Size(0, 48),
                ),
                onPressed: () => Navigator.pop(
                  context,
                  widget.queuePosition == null
                      ? PackDestination.album
                      : PackDestination.next,
                ),
                icon: const Icon(Icons.auto_awesome),
                label: Text(
                  widget.queuePosition == null
                      ? 'Ver en el álbum'
                      : 'SIGUIENTE · ${widget.queuePosition}/${widget.queueCount}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1,
                  ),
                ),
              ),
              TextButton(
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, 48),
                ),
                onPressed: () => Navigator.pop(
                  context,
                  widget.queuePosition == null
                      ? PackDestination.stay
                      : PackDestination.summary,
                ),
                child: Text(
                  widget.queuePosition == null
                      ? 'Seguir abriendo'
                      : 'Ver las ${widget.queueCount}',
                  style: const TextStyle(color: Colors.white),
                ),
              ),
            ],
          ),
        ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CardRevealBackdropPainter extends CustomPainter {
  final int variant;
  final double progress;
  final Color accent;
  final Color paletteAccent;
  const _CardRevealBackdropPainter({
    required this.variant,
    required this.progress,
    required this.accent,
    required this.paletteAccent,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width * .5, size.height * .46);
    final pulse = math.sin(progress * math.pi * 2);
    canvas.drawCircle(
      center,
      size.width * .48,
      Paint()
        ..shader = RadialGradient(
          colors: [
            paletteAccent.withValues(alpha: .16),
            accent.withValues(alpha: .06),
            Colors.transparent,
          ],
          stops: const [0.0, 0.55, 1.0],
        ).createShader(
          Rect.fromCircle(center: center, radius: size.width * .48),
        ),
    );

    final starPaint = Paint()..color = accent.withValues(alpha: .28);
    final softPaint = Paint()..color = Colors.white.withValues(alpha: .09);
    final strokePaint = Paint()
      ..color = Colors.white.withValues(alpha: .10)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3;

    if (variant == 0) {
      // Rayos orbitales estelares
      for (var i = 0; i < 8; i++) {
        final angle = i * math.pi / 4 + progress * math.pi * .25;
        final p1 = center + Offset(math.cos(angle) * 58, math.sin(angle) * 58);
        final p2 = center + Offset(math.cos(angle) * 145, math.sin(angle) * 145);
        canvas.drawLine(p1, p2, strokePaint);
      }
      for (final pos in [
        Offset(size.width * .14, size.height * .16 + pulse * 3),
        Offset(size.width * .86, size.height * .20 - pulse * 3),
        Offset(size.width * .18, size.height * .80 - pulse * 2),
        Offset(size.width * .84, size.height * .76 + pulse * 2),
      ]) {
        _star(canvas, pos, 5.5, starPaint);
      }
    } else if (variant == 1) {
      // Anillos orbitales + destellos
      for (final r in [72.0, 108.0, 146.0]) {
        canvas.drawCircle(center, r + pulse * 2.5, strokePaint);
      }
      for (var i = 0; i < 6; i++) {
        final angle = i * math.pi / 3 + progress * math.pi * 2;
        final at = center + Offset(math.cos(angle) * 108, math.sin(angle) * 108);
        _star(canvas, at, i.isEven ? 5.0 : 3.5, starPaint);
      }
    } else if (variant == 2) {
      // Constelacion de patitas y chispas
      final spots = [
        Offset(size.width * .16, size.height * .18),
        Offset(size.width * .84, size.height * .18),
        Offset(size.width * .14, size.height * .72),
        Offset(size.width * .86, size.height * .74),
      ];
      for (var i = 0; i < spots.length; i++) {
        _paw(
          canvas,
          spots[i] + Offset(0, pulse * (i.isEven ? 3 : -3)),
          i.isEven ? -.25 : .25,
          softPaint,
        );
      }
      _star(canvas, Offset(size.width * .5, size.height * .1), 4.5, starPaint);
    } else {
      // Rombo celestial + lluvia de confeti suave
      for (var i = 0; i < 10; i++) {
        final angle = i * .628 + progress * math.pi;
        final dist = 82.0 + (i % 3) * 28.0;
        final at = center + Offset(math.cos(angle) * dist, math.sin(angle) * dist);
        canvas.drawPath(
          Path()
            ..moveTo(at.dx, at.dy - 5)
            ..lineTo(at.dx + 4, at.dy)
            ..lineTo(at.dx, at.dy + 5)
            ..lineTo(at.dx - 4, at.dy)
            ..close(),
          i.isEven ? starPaint : softPaint,
        );
      }
    }
  }

  void _star(Canvas canvas, Offset at, double r, Paint paint) {
    canvas.drawPath(
      Path()
        ..moveTo(at.dx, at.dy - r)
        ..lineTo(at.dx + r * .34, at.dy - r * .34)
        ..lineTo(at.dx + r, at.dy)
        ..lineTo(at.dx + r * .34, at.dy + r * .34)
        ..lineTo(at.dx, at.dy + r)
        ..lineTo(at.dx - r * .34, at.dy + r * .34)
        ..lineTo(at.dx - r, at.dy)
        ..lineTo(at.dx - r * .34, at.dy - r * .34)
        ..close(),
      paint,
    );
  }

  void _paw(Canvas canvas, Offset at, double angle, Paint paint) {
    canvas.save();
    canvas.translate(at.dx, at.dy);
    canvas.rotate(angle);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: 12, height: 10),
      paint,
    );
    for (final toe in const [
      Offset(-7, -8),
      Offset(-2.4, -10),
      Offset(2.4, -10),
      Offset(7, -8),
    ]) {
      canvas.drawCircle(toe, 2.4, paint);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_CardRevealBackdropPainter old) =>
      old.variant != variant ||
      old.progress != progress ||
      old.accent != accent ||
      old.paletteAccent != paletteAccent;
}

/// The artwork turns over while the reward actions stay still and tappable.
class _RewardTurn extends StatelessWidget {
  const _RewardTurn({
    required this.reduced,
    required this.rarity,
    required this.volume,
    required this.child,
  });
  final bool reduced;
  final CardRarity rarity;
  final String volume;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    if (reduced) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 630 + rarity.rank * 65),
      curve: Curves.easeInOutCubic,
      child: child,
      builder: (context, t, front) {
        final back = t < .5;
        return Transform.translate(
          offset: Offset(0, (1 - t) * 12),
          child: Transform.scale(
            scaleX: math.cos(t * math.pi).abs().clamp(.025, 1.0),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Opacity(opacity: back ? 0 : 1, child: front!),
                if (back)
                  Positioned.fill(
                    child: ExcludeSemantics(
                      child: DecoratedBox(
                        key: const ValueKey('reward-card-back'),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              volume == anniversaryCollectionV2Id
                                  ? const Color(0xff266e72)
                                  : const Color(0xff794486),
                              const Color(0xff282449),
                            ],
                          ),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: const Color(0xffead19a),
                            width: 2,
                          ),
                        ),
                        child: const Center(child: PackPaw(size: 56)),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _CatPair extends StatelessWidget {
  final bool compact;
  final String? caption;
  final CatAction action;
  final bool active;
  const _CatPair({
    this.compact = false,
    this.caption,
    this.action = CatAction.idle,
    this.active = false,
  });

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.symmetric(
      horizontal: compact ? 10 : 12,
      vertical: compact ? 6 : 18,
    ),
    decoration: BoxDecoration(
      color: const Color(0xfffffdf8),
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: const Color(0xffe7dfcf)),
    ),
    child: compact
        ? Row(
            children: [
              CatActor(
                cat: CatKind.maru,
                size: 62,
                action: action,
                active: active,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      caption ?? 'Maru & Lady',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        color: ink,
                      ),
                    ),
                    const SizedBox(height: 3),
                    const Text(
                      'Tócalos y mira qué hacen 🐾',
                      style: TextStyle(fontSize: 10, color: Color(0xff69776d)),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              CatActor(
                cat: CatKind.lady,
                size: 62,
                action: action,
                active: active,
              ),
            ],
          )
        : LayoutBuilder(
            builder: (context, constraints) {
              final actorSize = math.min(
                185.0,
                (constraints.maxWidth - 30) / 2,
              );
              return Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      CatActor(
                        cat: CatKind.maru,
                        size: actorSize,
                        action: action,
                        active: active,
                        movable: action == CatAction.idle,
                      ),
                      const Icon(
                        Icons.favorite,
                        color: Color(0xffef8eaa),
                        size: 27,
                      ),
                      CatActor(
                        cat: CatKind.lady,
                        size: actorSize,
                        action: action,
                        active: active,
                        movable: action == CatAction.idle,
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    caption ?? 'Maru & Lady',
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: ink,
                    ),
                  ),
                  Text(
                    action == CatAction.idle
                        ? 'Tócalos para acariciar · mantén pulsado y arrastra · dos toques para dormir'
                        : 'Tócalos y mira qué hacen 🐾',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 11, color: Color(0xff69776d)),
                  ),
                ],
              );
            },
          ),
  );
}

class LaserMouse extends StatefulWidget {
  const LaserMouse({super.key});
  @override
  State<LaserMouse> createState() => _LaserMouseState();
}

class _LaserMouseState extends State<LaserMouse>
    with SingleTickerProviderStateMixin {
  late final AnimationController _run;
  @override
  void initState() {
    super.initState();
    _run = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1750),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _run.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _run,
    builder: (context, _) => Row(
      children: [
        CatActor(
          cat: CatKind.lady,
          size: 76,
          action: CatAction.notes,
          active: _run.value < .13,
          focus: 1,
          showLabel: false,
        ),
        const SizedBox(width: 4),
        Expanded(
          child: LayoutBuilder(
            builder: (context, c) {
              final travel = (c.maxWidth - 24).clamp(0.0, double.infinity);
              return SizedBox(
                height: 84,
                child: Stack(
                  children: [
                    Positioned(
                      left: 0,
                      right: 0,
                      top: 48,
                      child: Container(
                        height: 1,
                        color: const Color(0x557a5964),
                      ),
                    ),
                    Positioned(
                      left: travel * _run.value,
                      top: 27 + math.sin(_run.value * math.pi * 2) * 6,
                      child: Transform.flip(
                        flipX: _run.status == AnimationStatus.reverse,
                        child: const _RealMouse(size: 30),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        const SizedBox(width: 4),
        CatActor(
          cat: CatKind.maru,
          size: 76,
          action: CatAction.notes,
          active: _run.value > .87,
          focus: -1,
          showLabel: false,
        ),
      ],
    ),
  );
}

class _RealMouse extends StatelessWidget {
  final double size;
  const _RealMouse({required this.size});

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: CustomPaint(painter: _RealMousePainter()),
  );
}

class _RealMousePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final body = Paint()..color = const Color(0xff81726d);
    final pink = Paint()..color = const Color(0xffe8a0aa);
    final line = Paint()
      ..color = const Color(0xff5b4b47)
      ..strokeWidth = size.width * .065
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(
      Path()
        ..moveTo(size.width * .18, size.height * .58)
        ..cubicTo(
          -size.width * .12,
          size.height * .34,
          size.width * .04,
          size.height * .12,
          size.width * .22,
          size.height * .28,
        ),
      line,
    );
    canvas.drawOval(
      Rect.fromLTWH(
        size.width * .18,
        size.height * .30,
        size.width * .68,
        size.height * .48,
      ),
      body,
    );
    canvas.drawCircle(
      Offset(size.width * .63, size.height * .30),
      size.width * .12,
      pink,
    );
    canvas.drawCircle(
      Offset(size.width * .80, size.height * .47),
      size.width * .04,
      Paint()..color = Colors.black,
    );
    canvas.drawCircle(
      Offset(size.width * .88, size.height * .57),
      size.width * .045,
      pink,
    );
    for (final dy in [-.06, .03, .12]) {
      canvas.drawLine(
        Offset(size.width * .82, size.height * (.58 + dy)),
        Offset(size.width, size.height * (.52 + dy)),
        line..strokeWidth = 1,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
