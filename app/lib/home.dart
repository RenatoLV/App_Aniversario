import 'bloc_drawing.dart';
import 'bloc_board.dart';
import 'bloc_people.dart';
import 'paw_background.dart';
import 'block_blaster_background.dart';
import 'block_blaster_stage.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import 'game.dart';
import 'store.dart';
import 'cat_character.dart';
import 'christmas_decor.dart';
import 'christmas_season.dart';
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
import 'card_foil.dart';
import 'card_palette.dart';
import 'card_reveal_art.dart';
import 'card_ar.dart';
import 'card_ar_photo_review.dart';
import 'game_leaderboard.dart';
import 'menu_swipe.dart';
import 'collection_album.dart';
import 'pack_opening.dart';
import 'pack_styles.dart';
import 'pack_summary.dart';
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
import 'daily_board.dart';
import 'daily_goals.dart';
import 'lucky_palace/data/lucky_daily_wheel.dart';
import 'app_state.dart';
import 'lucky_palace/data/lucky_database.dart';
import 'lucky_palace/data/lucky_mirror.dart';
import 'home_catalog.dart';
import 'coin_badge.dart';
import 'game_pause_sheet.dart';
import 'pc_controls.dart';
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
  Color(0xffff8fd0),
  Color(0xff4fe3d0),
  Color(0xff8fa2ff),
  Color(0xffb6e35a),
  Color(0xffff9a8a),
  Color(0xffe08bff),
  Color(0xff6fd6a0),
  Color(0xffffcf70),
  Color(0xffff5f5f),
];

/// Cards keep their first seven colors, whatever pieces are added.
Color cardColor(int id) => tileColors[1 + id % 7];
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
    // With a mouse, lists and carousels can also be dragged.
    scrollBehavior: const MaterialScrollBehavior().copyWith(
      dragDevices: PointerDeviceKind.values.toSet(),
    ),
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
            '/leap' ||
            '/bomber' ||
            '/space-invaders' => (MotionMotif.ring, const Color(0xff4298ba)),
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
  late final _packStyles = {
    for (final cat in CatKind.values)
      cat: OpeningBag(
        PackStyle.of(cat),
        prefs: s.prefs,
        key: 'packs.styles.${cat.name}',
      ),
  };
  late final _multiStyles = OpeningBag(
    MultiPackStyle.values,
    prefs: s.prefs,
    key: 'packs.styles.ten',
  );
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
        content: Text(
          '¡Gorrito y barba de Viejito Pascuero puestos en Maru y Lady!',
        ),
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
    LuckyMirror.restore(s.prefs);
    _cloudRetry = Timer.periodic(const Duration(seconds: 12), (_) {
      if (!appOnScreen) return;
      _queueProgressReview();
      // While the name is being chosen there is nothing to sync yet.
      if (Backend.uid != null &&
          !_cloudBusy &&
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
    unawaited(_checkWheel());
    _collectionPlayTimer = Timer.periodic(const Duration(seconds: 28), (_) {
      if (mounted &&
          appOnScreen &&
          page == 2 &&
          ModalRoute.of(context)?.isCurrent == true) {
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
      // Connecting starts the sync: an account without a profile has none yet.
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
      unawaited(s.cloud.syncScoresNow());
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
        scrollable: true,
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
        scrollable: true,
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
      if (mounted) setState(() {}); // It shows what changed meanwhile.
      s.cloud.allowRestore = true;
      await _settle();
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
    // The browser cannot run it, so it is nothing to go back to.
    if (!kIsWeb || game.id != 'uncanny-cat-golf') {
      try {
        await s.prefs.setString('home.lastGame', game.id);
      } catch (_) {
        // A full browser storage must not keep the game from opening.
      }
    }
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

  Future<void> _showAchievements() async {
    await s.settleAchievements();
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => AchievementsScreen(store: s)),
    );
    if (mounted) _tellNews();
  }

  /// Collects what the last game reached and says it once, back in the menu.
  Future<void> _settle() async {
    unawaited(_checkWheel());
    await s.settleAchievements();
    if (mounted) _tellNews();
  }

  void _tellNews() {
    final news = s.takeNews();
    if (news.isEmpty) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        content: Text(
          '${news.take(3).join('\n')}'
          '${news.length > 3 ? '\ny ${news.length - 3} más' : ''}',
        ),
      ),
    );
  }

  void _openGoal(DailyGoal goal) {
    final game = gameOfGoal(goal);
    if (game != null) {
      _launchGame(game);
    } else if (goal == DailyGoal.packs) {
      _selectPage(1);
    } else {
      _openCare(_hungryCat, room: HouseRoom.living);
    }
  }

  bool _wheelReady = false;
  Future<void> _checkWheel() async {
    try {
      final known = LuckyMirror.changes.value;
      final ready = known != null
          ? known.wheelDay != luckyDay(DateTime.now())
          : await LuckyDailyWheel(
              LuckyDatabase(await openLuckyDatabase()),
            ).available();
      if (mounted && ready != _wheelReady) setState(() => _wheelReady = ready);
    } catch (_) {
      // Only a reminder; the prize screen explains and retries.
    }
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
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: Text('Más opciones', style: AppTheme.heading(20)),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                child: Wrap(
                  spacing: AppSpace.md,
                  runSpacing: AppSpace.sm,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    CoinBadge(s.coins, framed: false),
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
                  _showAchievements();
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

  /// The last menu built, for when a game covers it.
  Widget? _menu;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final showInlineChips = width >= 380 && textScale <= 1.3;
    // A tablet on its side has width to spare and little height.
    final rail = width >= 840 && width > MediaQuery.sizeOf(context).height;
    const tabs = [
      (Icons.cottage_outlined, Icons.cottage_rounded, 'Inicio'),
      (Icons.auto_awesome_outlined, Icons.auto_awesome_rounded, 'Sobres'),
      (Icons.style_outlined, Icons.style_rounded, 'Colección'),
      (Icons.edit_note_outlined, Icons.edit_note_rounded, 'Nuestro bloc'),
    ];
    return ListenableBuilder(
      listenable: s,
      builder: (context, _) =>
          // Under a game nobody sees the menu, yet every coin rebuilt it all.
          // The same widget again tells Flutter that there is nothing to do.
          _gameRouteOpen && _menu != null
          ? _menu!
          : _menu = MenuSwipe(
              onStep: (step) => _selectPage((page + step).clamp(0, 3)),
              child: Scaffold(
                appBar: AppBar(
                  title: SizedBox(
                    height: 48,
                    child: BrandTitle(prefs: s.prefs),
                  ),
                  actions: [
                    CoinBadge(
                      s.coins,
                      key: const ValueKey('home-coins-badge'),
                      size: 13,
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
                    child: Row(
                      children: [
                        if (rail)
                          LayoutBuilder(
                            builder: (context, room) => SingleChildScrollView(
                              child: ConstrainedBox(
                                constraints: BoxConstraints(
                                  minHeight: room.maxHeight,
                                ),
                                child: IntrinsicHeight(
                                  child: NavigationRail(
                                    selectedIndex: page,
                                    onDestinationSelected: _selectPage,
                                    labelType: NavigationRailLabelType.all,
                                    groupAlignment: 0,
                                    destinations: [
                                      for (final (icon, chosen, label) in tabs)
                                        NavigationRailDestination(
                                          icon: Icon(icon),
                                          selectedIcon: Icon(chosen),
                                          label: Text(label),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        Expanded(
                          child: Column(
                            children: [
                              if ((s.saveError ??
                                      s.muralError ??
                                      s.noteSyncError)
                                  case final String problem)
                                MaterialBanner(
                                  content: Text(problem),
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
                                          // Room for four or five columns of cards.
                                          : 1120,
                                    ),
                                    child: TweenAnimationBuilder<double>(
                                      key: ValueKey(page),
                                      duration:
                                          MediaQuery.disableAnimationsOf(
                                            context,
                                          )
                                          ? Duration.zero
                                          : const Duration(milliseconds: 180),
                                      curve: Curves.easeOutCubic,
                                      tween: Tween(begin: 0, end: 1),
                                      builder: (context, t, child) {
                                        final (motif, color) = switch (page) {
                                          0 => (
                                            MotionMotif.leaf,
                                            const Color(0xff3c9876),
                                          ),
                                          1 => (
                                            MotionMotif.glint,
                                            const Color(0xffb4873d),
                                          ),
                                          2 => (
                                            MotionMotif.ribbon,
                                            const Color(0xff9270b0),
                                          ),
                                          _ => (
                                            MotionMotif.paw,
                                            const Color(0xffad7481),
                                          ),
                                        };
                                        return Stack(
                                          children: [
                                            Opacity(
                                              opacity: .84 + .16 * t,
                                              child: child,
                                            ),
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
                                                  origin: const Alignment(
                                                    0,
                                                    .6,
                                                  ),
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
                      ],
                    ),
                  ),
                ),
                bottomNavigationBar: rail
                    ? null
                    : NavigationBar(
                        selectedIndex: page,
                        onDestinationSelected: _selectPage,
                        destinations: [
                          for (final (icon, chosen, label) in tabs)
                            NavigationDestination(
                              icon: Icon(icon),
                              selectedIcon: Icon(chosen),
                              label: label,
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
        // Sube el récord recién hecho antes de calcular el puesto.
        sendScores: s.cloud.syncScoresNow,
        onSignIn: _cloudBusy ? null : _activateCloud,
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

  Future<void> _openCare(
    CatKind cat, {
    HouseRoom room = HouseRoom.food,
    bool decorating = false,
  }) async {
    await Navigator.of(context).push(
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
    if (mounted) setState(() {});
    await _settle();
  }

  /// «Cuidar» goes where something can be done: the bath when that is the
  /// most urgent need, the kitchen otherwise.
  void _openNeediest() {
    final care = s.catCare;
    final dirty =
        care.needs(CatKind.lady).clean < care.needs(CatKind.maru).clean
        ? CatKind.lady
        : CatKind.maru;
    final clean = care.needs(dirty).clean;
    if (clean < 40 && clean < care.needs(_hungryCat).food) {
      _openCare(dirty, room: HouseRoom.bath);
    } else {
      _openCare(_hungryCat);
    }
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
          onOpenPatio: () async {
            await _play(
              '/patio',
              PatioScreen(store: s, weather: _patioWeather),
            );
            // A game played out there is now the one to resume.
            if (mounted) setState(() {});
          },
          onOpenCare: _openNeediest,
          onDecorate: () =>
              _openCare(_hungryCat, room: HouseRoom.living, decorating: true),
          onFeedCat: _openCare,
          ownedCards: s.cards.keys.toList(),
          cardBuilder: (id) => _CardArt(cardId: id, thumbnail: true),
          weather: _patioWeather,
          initialWindowScene: s.prefs.getInt('home.windowScene') ?? 0,
          onWindowSceneChanged: (i) => s.prefs.setInt('home.windowScene', i),
        ),
        if (!_santaBannerDismissed && isChristmasSeason)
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
                  : (_cloudMember == null ? _activateCloud : _showProfileSheet),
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
        const SizedBox(height: AppSpace.lg),
        DailyBoard(
          store: s,
          onGoal: _openGoal,
          onAchievements: _showAchievements,
          extras: [
            if (!wordleDailyDone(s.prefs, s.clock()))
              (
                'Palabra del día',
                Icons.abc_rounded,
                () => _launchGame(homeGameById('wordlady')!),
              ),
            if (_wheelReady)
              (
                'Ruleta gratis',
                Icons.casino_rounded,
                () => _launchGame(homeGameById('lucky-palace')!),
              ),
          ],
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
              '${s.cards.length}/${_catalogCards.length} cartas',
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
    animationStyle: position == null
        ? null
        : const AnimationStyle(
            duration: Duration(milliseconds: 260),
            reverseDuration: Duration(milliseconds: 320),
          ),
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
      _packStyle = _packStyles[opener]!.next(avoid: _packStyle);
    }
    _packAnimation.duration = Duration(milliseconds: ten ? 3900 : 3100);
    GameAudio.instance.play(GameSfx.kitten);
    setState(() => _openingPack = true);
    unawaited(HapticFeedback.mediumImpact());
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
      if (!_skipWrapper) {
        if (mounted) setState(() => _openingPack = false);
        return;
      }
    }
    if (!mounted) return;
    final copiesAtDraw = Map<int, int>.of(s.cards);
    final variantsAtDraw = Map<String, int>.of(s.cardVariants);
    final priorTotal = s.totalCards;
    var again = false;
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
      unawaited(HapticFeedback.heavyImpact());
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
        final isNew = newVariants(variantsAtDraw, results);
        var onlyNew = false;
        for (var index = 0; index < results.length && mounted; index++) {
          // The best ones are always worth seeing, even repeated.
          if (onlyNew &&
              !isNew[index] &&
              results[index].rarity.rank < CardRarity.legendary.rank) {
            continue;
          }
          final destination = await reveal(index, queued: true);
          if (destination == PackDestination.nextNew) {
            onlyNew = true;
          } else if (destination != PackDestination.next) {
            break;
          }
        }
        if (!mounted) return;
        final focus = await showModalBottomSheet<int>(
          context: context,
          isScrollControlled: true,
          showDragHandle: true,
          builder: (sheetContext) => TenPackSummary(
            results: results,
            copies: copies,
            colorOf: rarityColor,
            nextPrice: s.tenPackPrice,
            canRepeat: s.coins >= s.tenPackPrice,
            onCard: (index) async {
              final choice = await reveal(index);
              if (choice == PackDestination.album && sheetContext.mounted) {
                Navigator.pop(sheetContext, results[index].cardId);
              }
            },
            onAlbum: () => Navigator.pop(sheetContext, results.first.cardId),
            onRepeat: () {
              again = true;
              Navigator.pop(sheetContext);
            },
          ),
        );
        if (focus != null && mounted) _selectAlbum(collectionId, focus);
      }
    } finally {
      if (mounted) setState(() => _openingPack = false);
    }
    if (!mounted) return;
    if (again) return _openPack(ten: true);
    // The cards are out of the way: tell what they unlocked right here.
    await _settle();
  }

  Future<void> _recycle() async {
    final extras = s.recyclable;
    if (extras.isEmpty) return;
    final count = extras.values.fold(0, (a, b) => a + b);
    final value = GameStore.recycleValue(extras);
    final byRarity = <CardRarity, int>{};
    for (final entry in extras.entries) {
      byRarity.update(
        CardRarity.values.byName(entry.key.split(':')[1]),
        (n) => n + entry.value,
        ifAbsent: () => entry.value,
      );
    }
    final rows = byRarity.entries.toList()
      ..sort((a, b) => a.key.rank.compareTo(b.key.rank));
    final yes = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        scrollable: true,
        title: const Text('Reciclar repetidas'),
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final row in rows)
              Text(
                '${row.value} ${row.key.label} · ${GameStore.recycleCoins(row.key)} c/u',
              ),
            const SizedBox(height: 12),
            const Text(
              'Te quedas con la mejor copia de cada carta y con todos los acabados especiales. Las copias recicladas no se pueden recuperar ni intercambiar.',
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Conservarlas'),
          ),
          FilledButton(
            key: const ValueKey('confirm-recycle'),
            onPressed: () => Navigator.pop(dialog, true),
            child: Text('Reciclar $count por ${coinsText(value)}'),
          ),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    final paid = await s.recycle(extras);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          paid == 0
              ? 'Esas copias ya no están repetidas.'
              : 'Reciclaste tus repetidas: +${coinsText(paid)}.',
        ),
      ),
    );
    // A trade must not offer copies that are gone.
    unawaited(s.cloud.sync());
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
              'Te faltan ${coinsText(s.packPrice - s.coins)}',
              textAlign: TextAlign.center,
            ),
          const SizedBox(height: 10),
          PackGuarantee(opened: s.packsSinceLegendary),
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
        isScrollControlled: true,
        useSafeArea: true,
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

  /// The finest foil owned of a card, which is the one the album shows.
  CardFinish _bestFinish(int id) => s
      .variantsFor(id)
      .map((key) => CardFinish.values.byName(key.split(':')[2]))
      .fold(CardFinish.normal, (a, b) => b.index > a.index ? b : a);

  /// Larger text gets taller cards instead of squeezing the picture.
  static SliverGridDelegate _cardGrid(BuildContext context, double width) {
    final columns = width >= 1050
        ? 5
        : width >= 740
        ? 4
        : width >= 520
        ? 3
        : 2;
    final card = (width - 12 * (columns - 1)) / columns;
    final extra = MediaQuery.textScalerOf(context).scale(14) / 14 - 1;
    return SliverGridDelegateWithFixedCrossAxisCount(
      crossAxisCount: columns,
      mainAxisExtent: card / .58 + 84 * extra.clamp(0.0, 1.5),
      crossAxisSpacing: 12,
      mainAxisSpacing: 12,
    );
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
                        ? _FoilArt(
                            cardId: i,
                            finish: _bestFinish(i),
                            thumbnail: true,
                            still: !animate,
                          )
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

  /// The first sample cards no longer come in any pack, so they only count for
  /// whoever kept one.
  List<int> get _catalogCards => [
    for (final id in cardNames.keys)
      if (id >= sampleCardCount || s.cards.containsKey(id)) id,
  ];

  Widget collection() {
    if (_selectedCollection != null) {
      final ids = cardsForCollection(_selectedCollection!);
      return Center(
        child: ConstrainedBox(
          // An open album keeps the proportions of its two pages.
          constraints: const BoxConstraints(maxWidth: 650),
          child: CollectionAlbum(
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
          ),
        ),
      );
    }
    final query = _collectionQuery.trim().toLowerCase();
    final rarityCounts = {
      for (final rarity in CardRarity.values)
        rarity: s.cards.keys
            .where((id) => (s.rarities[id] ?? CardRarity.common) == rarity)
            .length,
    };
    final catalog = _catalogCards;
    final order = catalog.toList()
      ..removeWhere((i) {
        final owned = s.cards.containsKey(i);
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
                    '${s.cards.length} de ${catalog.length} recuerdos descubiertos',
                  ),
                  _CollectionBadge(label: '+1', unlocked: s.totalCards >= 1),
                  _CollectionBadge(label: '+6', unlocked: s.totalCards >= 6),
                  _CollectionBadge(label: '+9', unlocked: s.totalCards >= 9),
                ],
              ),
              if (s.recyclable case final extras when extras.isNotEmpty)
                Align(
                  alignment: Alignment.centerLeft,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: OutlinedButton.icon(
                      key: const ValueKey('recycle-cards'),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(48, 48),
                      ),
                      onPressed: _recycle,
                      icon: const Icon(Icons.recycling_rounded),
                      label: Text(
                        'Reciclar repetidas · +${coinsText(GameStore.recycleValue(extras))}',
                      ),
                    ),
                  ),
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
                    final isV2 = volumeId == anniversaryCollectionV2Id;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: InkWell(
                        onTap: () => _selectAlbum(volumeId),
                        borderRadius: BorderRadius.circular(22),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 250),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: isV2
                                  ? const [Color(0xff147d78), Color(0xff274b9e)]
                                  : const [
                                      Color(0xff39236d),
                                      Color(0xff7040aa),
                                    ],
                            ),
                            borderRadius: BorderRadius.circular(22),
                            border: Border.all(
                              color: const Color(0xffb9e8f5),
                              width: 1.5,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(
                                  0xff8f4ddb,
                                ).withValues(alpha: .16),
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
                              const Icon(
                                Icons.menu_book_rounded,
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
              if (s.cards.isEmpty)
                FilledButton.icon(
                  onPressed: () => _selectPage(1),
                  icon: const Icon(Icons.card_giftcard),
                  label: const Text('Conseguir mi primera carta'),
                )
              else ...[
                Wrap(
                  spacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: _cloudBusy
                          ? null
                          : () => _openSharedFeature(trade: true),
                      icon: const Icon(Icons.swap_horiz_rounded),
                      label: Text(
                        _cloudBusy ? 'Conectando…' : 'Intercambiar cartas',
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: () =>
                          setState(() => _filtersOpen = !_filtersOpen),
                      icon: Icon(_filtersOpen ? Icons.expand_less : Icons.tune),
                      label: Text(
                        _filtersOpen ? 'Ocultar filtros' : 'Filtrar cartas',
                      ),
                    ),
                  ],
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
                      for (final rarity in [
                        ...CardRarity.values,
                      ]..sort((a, b) => a.rank.compareTo(b.rank)))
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
                gridDelegate: _cardGrid(context, constraints.crossAxisExtent),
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
    if (!mounted) return;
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
      unawaited(s.saveNote(edited, fields: note == null ? null : {'body'}));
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
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          child: Wrap(
            children: [
              const ListTile(
                title: Text(
                  'Añadir una foto',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
              // A computer would only open the same file picker again.
              if (!hasKeyboard)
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
          action: SnackBarAction(label: 'Reintentar', onPressed: s.retryPhotos),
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
                  'Te faltan ${coinsText(cost - coins)}',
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
    with TickerProviderStateMixin {
  late final BlockFx _fx = BlockFx(this);

  /// What you chose; without a choice, wide screens use their width.
  late bool? _wideChoice = store.prefs.getBool('ui.blocks.wide');
  bool get _wide =>
      _wideChoice ??
      MediaQuery.sizeOf(context).width >= TabletBoardLayout.minimumSplitWidth;

  /// This game went past the old record; reaching it exactly does not count.
  bool _beaten = false;
  bool _gameOverShown = false;
  CatKind _clearCat = CatKind.lady;
  int? _hover;
  double? _look;
  int _deal = 0;

  /// A finger would hide the piece, so it floats above it; a mouse does not.
  bool _touch = !RendererBinding.instance.mouseTracker.mouseIsConnected;
  final _boardKey = GlobalKey();
  GameStore get store => widget.store;

  void _playBlockSound(int lines) {
    GameAudio.instance.play(lines > 0 ? GameSfx.clear : GameSfx.place);
    if (lines > 0) GameAudio.instance.play(GameSfx.kitten);
    if (lines > 1 || lines > 0 && store.game.combo > 2) {
      GameAudio.instance.play(GameSfx.combo);
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && store.game.over) _showGameOver();
    });
  }

  @override
  void dispose() {
    _fx.dispose();
    super.dispose();
  }

  void _place(int x, int y) {
    final g = store.game;
    final slot = g.selected;
    final shape = slot == null ? null : g.tray[slot];
    final before = g.score, record = store.best;
    if (shape == null || !store.place(x, y)) {
      HapticFeedback.lightImpact();
      return;
    }
    if (g.score > record) _beaten = true;
    final lines = g.lastClearedCount;
    if (lines > 0) {
      _clearCat = _clearCat == CatKind.lady ? CatKind.maru : CatKind.lady;
    }
    final stage = blockStageOf(g.score);
    final move = BlockMove(
      placed: [
        for (final c in BlockGame.shapes[shape])
          (y + c.y) * BlockGame.size + x + c.x,
      ],
      color: shape + 1,
      points: g.score - before,
      cleared: g.lastClearedTiles,
      rows: g.lastClearedRows,
      columns: g.lastClearedColumns,
      combo: lines > 0 ? g.combo : 0,
      clean: g.lastCleanBoard,
      cat: _clearCat,
      shout: stage > blockStageOf(before)
          ? blockStages[stage].name
          : record > 0 && before < record && g.score > record
          ? '¡Nuevo récord!'
          : null,
    );
    _fx.add(move);
    _playBlockSound(lines);
    if (lines > 1) {
      HapticFeedback.heavyImpact();
    } else if (lines == 1) {
      HapticFeedback.mediumImpact();
    } else {
      HapticFeedback.selectionClick();
    }
    setState(() {
      _hover = null;
      if (g.tray.every((piece) => piece != null)) _deal++;
    });
    if (g.over) {
      Future.delayed(
        Duration(milliseconds: math.max(1000, (move.life * 1000).round())),
        () {
          if (mounted && store.game.over) _showGameOver();
        },
      );
    }
  }

  Future<void> _showGameOver() async {
    if (_gameOverShown || !mounted) return;
    _gameOverShown = true;
    unawaited(HapticFeedback.mediumImpact());
    final choice = await showDialog<int>(
      context: context,
      barrierColor: const Color(0xee130b2a),
      builder: (dialogContext) => _GameOverDialog(
        score: store.game.score,
        best: store.best,
        record: _beaten,
        coins: store.coins,
        onAgain: () => Navigator.pop(dialogContext, 1),
        onHome: () => Navigator.pop(dialogContext, 2),
      ),
    );
    if (!mounted) return;
    // Also when dismissed: "Nueva partida" must be able to end again.
    setState(() => _gameOverShown = false);
    if (choice == 1) {
      _newGame();
    } else if (choice == 2) {
      Navigator.pop(context);
    }
  }

  void _newGame() {
    _fx.clear();
    _deal++;
    _beaten = false;
    store.newGame();
  }

  void _options() => showGameOptions(
    context,
    dark: true,
    message: 'Tu partida se guarda sola.',
    restartLabel: 'Nueva partida',
    onRestart: _askNewGame,
    onExit: () => Navigator.pop(context),
  );

  Future<void> _askNewGame() async {
    final g = store.game;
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
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Seguir jugando'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Nueva partida'),
            ),
          ],
        ),
      );
      if (yes != true || !mounted) return;
    }
    _newGame();
  }

  static Size _pieceSize(int shape, double step) {
    final cells = BlockGame.shapes[shape];
    return Size(
      (cells.map((c) => c.x).reduce(math.max) + 1) * step,
      (cells.map((c) => c.y).reduce(math.max) + 1) * step,
    );
  }

  /// The mouse shows what a tap on that tile would do.
  void _aim(Offset? at, double step) {
    final g = store.game;
    final shape = g.selected == null ? null : g.tray[g.selected!];
    int? cell;
    if (at != null && shape != null) {
      final x = at.dx ~/ step, y = at.dy ~/ step;
      if (at.dx >= 0 && at.dy >= 0 && x < 8 && y < 8) {
        cell = BlockGhost.at(g, shape, y * 8 + x);
      }
    }
    if (cell == _hover) return;
    setState(() {
      _hover = cell;
      _look = cell == null ? null : (cell % 8 - 3) / 4;
    });
  }

  void _tapTile(int tile) {
    final g = store.game;
    final shape = g.selected == null ? null : g.tray[g.selected!];
    final cell = shape == null ? null : BlockGhost.at(g, shape, tile);
    _place((cell ?? tile) % 8, (cell ?? tile) ~/ 8);
  }

  /// Free cell nearest to the floating piece, not to the finger.
  int? _snap(DragTargetDetails<int> details, double step) {
    final box = _boardKey.currentContext?.findRenderObject() as RenderBox?;
    final shape = store.game.tray[details.data];
    if (box == null || shape == null) return null;
    final at = box.globalToLocal(details.offset) / step;
    return BlockGhost.snap(store.game, shape, at.dx, at.dy);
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
      final heightBudget = size.height - safe.vertical - (split ? 96 : 250);
      final compactBody = size.height - safe.vertical - kToolbarHeight - 24;
      final mobileBoardMax = (compactBody - 256).clamp(190.0, 520.0);
      final boardSize = wide
          ? math.min(
              math.min(700.0, available),
              // The single-column layout can scroll on shorter tablets.
              split ? heightBudget : math.max(520.0, heightBudget),
            )
          : math.min(available, mobileBoardMax);
      final boardStep = (boardSize - 18) / 8;
      // Tall phones have room to spare: bigger pieces are easier to grab.
      final double spare = split || textScale > 1.2
          ? 0
          : math.max(0, compactBody - 256 - boardSize);
      final trayHeight = 82 + math.min<double>(spare * .35, 46);
      // Only while everything is in sight: the closing message and very short
      // screens need to scroll down to "Nueva partida".
      final lockPortraitScroll =
          !wide && textScale < 1.5 && !g.over && compactBody >= 256 + 190;
      final stage = blockStageOf(g.score);
      final glow = blockStages[stage].glow;
      return EscapeShortcut(
        onEscape: _options,
        child: Scaffold(
          backgroundColor: const Color(0xff211342),
          appBar: AppBar(
            title: const FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                'BLOCK BLASTER MARU EDITIONS',
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1,
                  color: Colors.white,
                ),
              ),
            ),
            actions: [
              if (canExpandBoard(context))
                TabletBoardToggle(
                  expanded: _wide,
                  onToggle: () {
                    setState(() => _wideChoice = !_wide);
                    store.prefs.setBool('ui.blocks.wide', _wideChoice!);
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
                    _scoreRow(g, glow),
                    if (split) ...[
                      const SizedBox(height: 12),
                      Text(
                        g.selected == null
                            ? 'Arrastra una pieza al tablero, o elígela y toca dónde colocarla.'
                            : 'Toca una casilla para colocar la pieza elegida.',
                        style: const TextStyle(
                          color: Color(0xfff0e8ff),
                          fontSize: 13,
                          height: 1.35,
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],
                    Center(
                      child: SizedBox(
                        width: split ? null : boardSize,
                        child: BlockCatPerch(
                          fx: _fx,
                          combo: g.combo,
                          left: g.streakLeft,
                          look: _look,
                          color: glow,
                        ),
                      ),
                    ),
                  ],
                  board: Center(child: _board(g, boardSize, stage)),
                  controls: [
                    SizedBox(height: 10 + math.min<double>(spare * .15, 20)),
                    Row(
                      children: [
                        for (var t = 0; t < 3; t++)
                          Expanded(
                            child: SizedBox(
                              height: trayHeight,
                              child: g.tray[t] == null
                                  ? null
                                  : _trayPiece(g, t, boardStep, trayHeight),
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
                        onPressed: _askNewGame,
                        icon: const Icon(Icons.refresh_rounded),
                        label: const Text('NUEVA PARTIDA'),
                      ),
                    ),
                    const KeyboardHint(
                      'Arrastra una pieza o haz clic en ella y luego en el tablero · Esc: opciones',
                      dark: true,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    },
  );

  Widget _scoreRow(BlockGame g, Color glow) {
    Widget side(Widget icon, String value, String label, Alignment align) =>
        Expanded(
          child: Semantics(
            label: '$label $value',
            excludeSemantics: true,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: align,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  icon,
                  const SizedBox(width: 5),
                  Text(
                    value,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: Color(0xffffdf7c),
                      fontSize: 18,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
    return Row(
      children: [
        side(
          const Icon(
            Icons.emoji_events_rounded,
            color: Color(0xffffdf7c),
            size: 22,
          ),
          chileanNumber(store.best),
          'Récord',
          Alignment.centerLeft,
        ),
        Expanded(
          flex: 2,
          child: Center(
            child: BlockScore(score: g.score, glow: glow),
          ),
        ),
        side(
          const CoinIcon(size: 22),
          chileanNumber(store.coins),
          'Monedas',
          Alignment.centerRight,
        ),
      ],
    );
  }

  Widget _board(BlockGame g, double boardSize, int stage) {
    final still = MediaQuery.disableAnimationsOf(context);
    final step = (boardSize - 18) / 8;
    final glow = blockStages[stage].glow;
    final piece = g.selected == null ? null : g.tray[g.selected!];
    final ghost =
        _hover == null ||
            piece == null ||
            !g.fits(piece, _hover! % 8, _hover! ~/ 8)
        ? null
        : BlockGhost(g, piece, _hover! % 8, _hover! ~/ 8);
    return SizedBox.square(
      key: const ValueKey('block-board-area'),
      dimension: boardSize,
      child: AnimatedBuilder(
        animation: _fx,
        builder: (context, child) => Transform.translate(
          offset: still ? Offset.zero : _fx.push,
          child: child,
        ),
        child: DragTarget<int>(
          onWillAcceptWithDetails: (details) =>
              details.data >= 0 &&
              details.data < 3 &&
              g.tray[details.data] != null,
          onMove: (details) {
            final cell = _snap(details, step);
            if (cell == _hover) return;
            if (cell != null) HapticFeedback.selectionClick();
            setState(() {
              _hover = cell;
              if (cell != null) _look = (cell % 8 - 3) / 4;
            });
          },
          onLeave: (_) => setState(() => _hover = null),
          onAcceptWithDetails: (details) {
            final cell = _snap(details, step);
            if (cell == null) return;
            store.selectPiece(details.data);
            _place(cell % 8, cell ~/ 8);
          },
          builder: (context, _, _) => AnimatedContainer(
            duration: Duration(milliseconds: still ? 0 : 600),
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: Color.lerp(blockStages[stage].deep, Colors.black, .3),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: glow, width: 2),
              boxShadow: [
                BoxShadow(color: glow.withValues(alpha: .38), blurRadius: 22),
              ],
            ),
            child: MouseRegion(
              cursor: g.selected == null
                  ? MouseCursor.defer
                  : SystemMouseCursors.click,
              onHover: (event) => _aim(event.localPosition, step),
              onExit: (_) => _aim(null, step),
              child: Stack(
                key: _boardKey,
                clipBehavior: Clip.none,
                fit: StackFit.expand,
                children: [
                  TweenAnimationBuilder<double>(
                    tween: Tween(end: g.over ? 1 : 0),
                    duration: Duration(
                      milliseconds: still || !g.over ? 0 : 850,
                    ),
                    builder: (context, lost, _) => RepaintBoundary(
                      child: CustomPaint(
                        painter: BlockBoardPainter(
                          fx: _fx,
                          board: g.board,
                          colors: tileColors,
                          stage: stage,
                          ghost: ghost,
                          lost: lost,
                          still: still,
                        ),
                      ),
                    ),
                  ),
                  GridView.builder(
                    padding: EdgeInsets.zero,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: 64,
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 8,
                        ),
                    itemBuilder: (context, i) => Semantics(
                      label:
                          'Casilla ${i % 8 + 1}, ${i ~/ 8 + 1}${g.board[i] > 0 ? ', ocupada' : ''}',
                      button: true,
                      child: GestureDetector(
                        key: ValueKey('tile-$i'),
                        behavior: HitTestBehavior.opaque,
                        onTap: () => _tapTile(i),
                      ),
                    ),
                  ),
                  IgnorePointer(
                    child: RepaintBoundary(
                      child: CustomPaint(
                        painter: BlockPartyPainter(
                          fx: _fx,
                          colors: tileColors,
                          outfits: {
                            for (final cat in CatKind.values)
                              cat: CatCareScope.outfitOf(context, cat),
                          },
                          still: still,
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
    );
  }

  void _pointer(PointerEvent event) {
    final touch = event.kind != ui.PointerDeviceKind.mouse;
    if (touch != _touch) setState(() => _touch = touch);
  }

  Widget _trayPiece(BlockGame g, int t, double step, double tall) {
    final shape = g.tray[t]!;
    final piece = _pieceSize(shape, step);
    // Like the board, a piece without room says so before you try it.
    final usable = g.hasRoom(shape);
    final rise = _touch ? piece.height / 2 + 48 : 0.0;
    final still = MediaQuery.disableAnimationsOf(context);
    final selected = g.selected == t;
    final longest = BlockGame.shapes[shape]
        .map((c) => math.max(c.x, c.y) + 1)
        .reduce(math.max);
    final mini = math.min(step * .72, (tall - 20) / math.max(3.2, longest));
    final card = AnimatedContainer(
      duration: const Duration(milliseconds: 170),
      margin: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(
        color: const Color(0xff2a1f4c).withValues(alpha: selected ? .95 : .6),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: selected ? const Color(0xffffe28a) : const Color(0x557157a5),
          width: 2,
        ),
      ),
      alignment: Alignment.center,
      child: Opacity(
        opacity: usable ? 1 : .32,
        child: CustomPaint(
          size: _pieceSize(shape, mini),
          painter: _PiecePainter(shape),
        ),
      ),
    );
    return Semantics(
      key: ValueKey('block-piece-$t'),
      button: true,
      selected: selected,
      label:
          'Pieza ${t + 1}, ${BlockGame.shapes[shape].length} bloques${usable ? '' : ', no cabe'}',
      child: MouseRegion(
        onEnter: _pointer,
        child: Listener(
          onPointerHover: _pointer,
          onPointerDown: _pointer,
          child: Draggable<int>(
            data: t,
            // What does not fit anywhere stays in the tray.
            maxSimultaneousDrags: usable ? 1 : 0,
            dragAnchorStrategy: (_, _, _) =>
                Offset(piece.width / 2, piece.height / 2 + rise),
            feedbackOffset: Offset(0, -rise),
            onDragStarted: () => store.selectPiece(t),
            onDragEnd: (_) => setState(() {
              _hover = null;
              _look = null;
            }),
            feedback: TweenAnimationBuilder<double>(
              tween: Tween(begin: still ? 1 : .62, end: 1),
              duration: const Duration(milliseconds: 110),
              curve: Curves.easeOut,
              builder: (context, scale, child) =>
                  Transform.scale(scale: scale, child: child),
              child: CustomPaint(size: piece, painter: _PiecePainter(shape)),
            ),
            childWhenDragging: const SizedBox.expand(),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => store.selectPiece(t),
              child: TweenAnimationBuilder<double>(
                key: ValueKey('$_deal-$t'),
                tween: Tween(begin: still ? 1 : 0, end: 1),
                duration: Duration(milliseconds: 260 + t * 90),
                curve: Curves.easeOutBack,
                builder: (context, scale, child) =>
                    Transform.scale(scale: scale, child: child),
                child: card,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PiecePainter extends CustomPainter {
  const _PiecePainter(this.shape);
  final int shape;

  @override
  void paint(Canvas canvas, Size size) {
    final cells = BlockGame.shapes[shape];
    final step = size.width / (cells.map((c) => c.x).reduce(math.max) + 1);
    for (final cell in cells) {
      paintBlockTile(
        canvas,
        Rect.fromLTWH(cell.x * step + 1, cell.y * step + 1, step - 2, step - 2),
        tileColors[shape + 1],
      );
    }
  }

  @override
  bool shouldRepaint(_PiecePainter old) => old.shape != shape;
}

class _GameOverDialog extends StatelessWidget {
  final int score, best, coins;
  final bool record;
  final VoidCallback onAgain, onHome;
  const _GameOverDialog({
    required this.score,
    required this.best,
    required this.record,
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
          '${record ? '¡Nuevo récord!' : 'Récord: $best'}\n${coinsText(coins)} para tus premios.',
      again: 'Otra partida',
      onAgain: onAgain,
      onHome: onHome,
    ),
  );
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
              colors: cardPrintColors(palette),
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

class _FoilArt extends StatefulWidget {
  final int cardId;
  final CardFinish finish;
  final Key? imageKey;
  final bool thumbnail, still;
  const _FoilArt({
    required this.cardId,
    required this.finish,
    this.imageKey,
    this.thumbnail = false,
    this.still = false,
  });
  @override
  State<_FoilArt> createState() => _FoilArtState();
}

class _FoilArtState extends State<_FoilArt>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shine = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 7),
    // A foil that rests still shows its light halfway across.
    value: .3,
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
        !widget.still &&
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
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      _CardArt(
        cardId: widget.cardId,
        imageKey: widget.imageKey,
        thumbnail: widget.thumbnail,
      ),
      if (widget.finish != CardFinish.normal)
        IgnorePointer(
          child: RepaintBoundary(
            child: CustomPaint(painter: FoilPainter(widget.finish, _shine)),
          ),
        ),
    ],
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
      if (!mounted) return;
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
      if (!mounted) return;
      setState(() => _turn = math.pi);
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
      final backImage = await boundary.toImage(pixelRatio: 2);
      late Uint8List backTexture;
      try {
        backTexture = (await backImage.toByteData(
          format: ui.ImageByteFormat.png,
        ))!.buffer.asUint8List();
      } finally {
        backImage.dispose();
      }
      if (!mounted) return;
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
          // Only the card listens: the dialog around it does not change.
          ..addListener(() {
            _turn = _spinBase + _auto.value * math.pi * 2;
            _tilt = .16 * math.sin(_auto.value * math.pi * 2);
          });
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
        child: AnimatedBuilder(
          animation: _auto,
          builder: (context, _) => CustomPaint(
            painter: HoloPatternPainter(
              progress: ((_turn / (math.pi * 2)) % 1).abs(),
            ),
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
            gradient: LinearGradient(colors: cardPrintColors(_palette)),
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
    Widget face(bool front) => Container(
      width: 270,
      height: 355,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: front
            ? LinearGradient(
                colors: cardPrintColors(_palette),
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
    final faces = [face(true), face(false)];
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
              // The whole card in sight on the narrowest phones too.
              FittedBox(
                fit: BoxFit.scaleDown,
                child: GestureDetector(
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
                  child: AnimatedBuilder(
                    animation: _auto,
                    builder: (context, _) {
                      final front = math.cos(_turn) >= 0;
                      return Transform(
                        alignment: Alignment.center,
                        transform: Matrix4.identity()
                          ..setEntry(3, 2, .0012)
                          ..scaleByDouble(_zoom, _zoom, _zoom, 1)
                          ..rotateX(_tilt)
                          ..rotateY(front ? _turn : _turn + math.pi),
                        child: _RarityFrame(
                          rarity: _activeRarity,
                          forceShine: _auto.isAnimating,
                          child: RepaintBoundary(
                            key: _arTextureKey,
                            child: faces[front ? 0 : 1],
                          ),
                        ),
                      );
                    },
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
    with TickerProviderStateMixin {
  late final AnimationController _foil;

  /// Runs once: light, ribbon and cat arrive around the turning card.
  late final AnimationController _entrance = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1300),
  );
  late CardPalette _palette;
  double _pointerX = 0;
  double _pointerY = 0;

  void _tiltCard(Offset position, double width) {
    final x = width / 2, y = width * .71;
    setState(() {
      _pointerY = ((position.dx - x) / x).clamp(-1.0, 1.0) * .24;
      _pointerX = ((y - position.dy) / y).clamp(-1.0, 1.0) * .20;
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
      _entrance.value = 1;
    } else {
      if (!_foil.isAnimating) _foil.repeat();
      _entrance.forward();
    }
  }

  @override
  void dispose() {
    _foil.dispose();
    _entrance.dispose();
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
        finish: widget.finish,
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
    final glow = rarityColor(widget.rarity);
    final openerMood = switch (v) {
      1 => '¡Qué suerte!',
      2 => '¡Brilla hermoso!',
      3 => '¡Tesoro del sobre!',
      _ => '¡Recién abierto!',
    };
    final single = widget.queuePosition == null;
    return Semantics(
      scopesRoute: true,
      explicitChildNodes: true,
      child: Material(
        type: MaterialType.transparency,
        // The scene covers the barrier, so it closes the way the barrier does.
        child: Focus(
          autofocus: true,
          // Space and Enter go on, unless another button has the focus.
          onKeyEvent: (node, event) {
            if (event is! KeyDownEvent ||
                !node.hasPrimaryFocus ||
                (event.logicalKey != LogicalKeyboardKey.space &&
                    event.logicalKey != LogicalKeyboardKey.enter)) {
              return KeyEventResult.ignored;
            }
            Navigator.pop(
              context,
              single ? PackDestination.stay : PackDestination.next,
            );
            return KeyEventResult.handled;
          },
          child: DefaultTextStyle.merge(
            style: const TextStyle(fontWeight: FontWeight.w800),
            child: GestureDetector(
              excludeFromSemantics: true,
              behavior: HitTestBehavior.opaque,
              onTap: () {
                if (single) {
                  Navigator.maybePop(context);
                } else if (_entrance.isCompleted) {
                  Navigator.pop(context, PackDestination.next);
                }
              },
              child: Stack(
                fit: StackFit.expand,
                children: [
                  IgnorePointer(
                    child: AnimatedBuilder(
                      animation: Listenable.merge([_foil, _entrance]),
                      builder: (context, _) => CustomPaint(
                        painter: CardRevealScenePainter(
                          time: reduced ? .22 : _foil.value,
                          entrance: _entrance.value,
                          rank: widget.rarity.rank,
                          glow: glow,
                          accent: _palette.accent,
                          still: reduced,
                        ),
                      ),
                    ),
                  ),
                  LayoutBuilder(
                    builder: (context, bounds) {
                      final width = math
                          .min(
                            bounds.maxWidth * .68,
                            (bounds.maxHeight - 300) / 1.42,
                          )
                          .clamp(196.0, 290.0);
                      return Center(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 14,
                          ),
                          child: GestureDetector(
                            excludeFromSemantics: true,
                            onTap: () {},
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 340),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  ScaleTransition(
                                    scale: CurvedAnimation(
                                      parent: _entrance,
                                      curve: const Interval(
                                        .35,
                                        .75,
                                        curve: Curves.easeOutBack,
                                      ),
                                    ),
                                    child: RarityRibbon(
                                      rarity: widget.rarity,
                                      glow: glow,
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                  _cardWithCat(
                                    width,
                                    glow,
                                    openerMood,
                                    v,
                                    reduced,
                                  ),
                                  const SizedBox(height: 18),
                                  Text(
                                    copies == 1
                                        ? 'Nueva en tu colección'
                                        : 'Copia $copies en tu colección',
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      color: Color(0xffffefb0),
                                      fontSize: 16,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                  if (bonus)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 4),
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
                                  if (!single) ...[
                                    const SizedBox(height: 10),
                                    RevealQueue(
                                      position: widget.queuePosition!,
                                      count: widget.queueCount!,
                                      color: glow,
                                    ),
                                  ],
                                  const SizedBox(height: 12),
                                  FilledButton.icon(
                                    style: FilledButton.styleFrom(
                                      backgroundColor: const Color(0xffffdc70),
                                      foregroundColor: const Color(0xff452278),
                                      minimumSize: const Size(250, 52),
                                      elevation: 6,
                                      shadowColor: const Color(0xffffb53d),
                                      shape: const StadiumBorder(),
                                    ),
                                    onPressed: () => Navigator.pop(
                                      context,
                                      single
                                          ? PackDestination.album
                                          : PackDestination.next,
                                    ),
                                    icon: single
                                        ? const Icon(
                                            Icons.collections_bookmark_rounded,
                                          )
                                        : NextCardIcon(
                                            beat: reduced
                                                ? kAlwaysDismissedAnimation
                                                : _foil,
                                          ),
                                    label: Text(
                                      single
                                          ? 'Ver en el álbum'
                                          : 'SIGUIENTE · ${widget.queuePosition}/${widget.queueCount}',
                                      style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w900,
                                        letterSpacing: .6,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  if (widget.queuePosition != widget.queueCount)
                                    Padding(
                                      padding: const EdgeInsets.only(bottom: 8),
                                      child: TextButton.icon(
                                        key: const ValueKey('skip-repeated'),
                                        style: TextButton.styleFrom(
                                          minimumSize: const Size(0, 48),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 20,
                                          ),
                                          backgroundColor: const Color(
                                            0xb81b1033,
                                          ),
                                          foregroundColor: Colors.white,
                                        ),
                                        onPressed: () => Navigator.pop(
                                          context,
                                          PackDestination.nextNew,
                                        ),
                                        icon: const Icon(
                                          Icons.fast_forward_rounded,
                                        ),
                                        label: const Text('Saltar repetidas'),
                                      ),
                                    ),
                                  TextButton(
                                    // Rays and confetti pass right behind it.
                                    style: TextButton.styleFrom(
                                      minimumSize: const Size(0, 48),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 20,
                                      ),
                                      backgroundColor: const Color(0xb81b1033),
                                    ),
                                    onPressed: () => Navigator.pop(
                                      context,
                                      single
                                          ? PackDestination.stay
                                          : PackDestination.summary,
                                    ),
                                    child: Text(
                                      single
                                          ? 'Seguir abriendo'
                                          : 'Ver las ${widget.queueCount}',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// The cat that opened the pack looks over the top edge of the card.
  Widget _cardWithCat(
    double width,
    Color glow,
    String mood,
    int v,
    bool reduced,
  ) {
    final scale = MediaQuery.textScalerOf(context).scale(12) / 12;
    final perch = 56 + (scale - 1).clamp(0.0, 1.0) * 34;
    final arrive = CurvedAnimation(
      parent: _entrance,
      curve: const Interval(.55, 1, curve: Curves.easeOutBack),
    );
    return SizedBox(
      width: width,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: 4,
            top: perch - 60,
            child: AnimatedBuilder(
              animation: arrive,
              // Hidden behind the card until the card faces the player.
              builder: (context, cat) => Opacity(
                opacity: _entrance.value < .55 ? 0 : 1,
                child: Transform.translate(
                  offset: Offset(0, (1 - arrive.value) * 62),
                  child: cat,
                ),
              ),
              child: CatActor(
                cat: widget.opener,
                size: 92,
                action: CatAction.collection,
                active: true,
                showLabel: false,
                showShadow: false,
                turn: .16,
              ),
            ),
          ),
          Positioned(
            left: 98,
            right: -6,
            top: 0,
            // Ends above the seal on the corner of the card.
            height: perch - 16,
            child: FadeTransition(
              opacity: CurvedAnimation(
                parent: _entrance,
                curve: const Interval(.75, 1),
              ),
              child: Align(
                alignment: Alignment.centerLeft,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 5,
                    ),
                    decoration: const BoxDecoration(
                      color: Color(0xfffff7e4),
                      borderRadius: BorderRadius.only(
                        topLeft: Radius.circular(14),
                        topRight: Radius.circular(14),
                        bottomRight: Radius.circular(14),
                        bottomLeft: Radius.circular(2),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          mood,
                          style: const TextStyle(
                            color: Color(0xff452278),
                            fontWeight: FontWeight.w900,
                            fontSize: 13,
                          ),
                        ),
                        Text(
                          'La abrió ${widget.opener == CatKind.lady ? 'Lady' : 'Maru'}',
                          style: const TextStyle(
                            color: Color(0xff6b5a86),
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.only(top: perch),
            child: _CardPass(
              enabled: widget.queuePosition != null && !reduced,
              first: widget.queuePosition == 1,
              width: width,
              child: _RewardTurn(
                reduced: reduced,
                rarity: widget.rarity,
                volume: widget.collectionId,
                child: MouseRegion(
                  onHover: reduced
                      ? null
                      : (event) => _tiltCard(event.localPosition, width),
                  onExit: (_) => _resetTilt(),
                  child: Listener(
                    onPointerMove: reduced
                        ? null
                        : (event) => _tiltCard(event.localPosition, width),
                    onPointerCancel: (_) => _resetTilt(),
                    onPointerUp: (_) => _resetTilt(),
                    child: AnimatedBuilder(
                      animation: _foil,
                      builder: (context, child) {
                        if (reduced) return child!;
                        final orbit =
                            _foil.value * math.pi * 2 + v * (math.pi / 4);
                        return Transform(
                          alignment: Alignment.center,
                          transform: Matrix4.identity()
                            ..setEntry(3, 2, .0014)
                            ..translateByDouble(
                              0,
                              math.sin(orbit * 2) * 2,
                              0,
                              1,
                            )
                            ..rotateX(_pointerX + math.sin(orbit) * .045)
                            ..rotateY(_pointerY + math.cos(orbit) * .08)
                            ..rotateZ(math.sin(orbit * 2 + .8) * .012),
                          child: child,
                        );
                      },
                      child: RewardCard(
                        cardId: cardId,
                        copies: copies,
                        rarity: widget.rarity,
                        finish: widget.finish,
                        volume: widget.collectionId == anniversaryCollectionV2Id
                            ? 'VOL. 02'
                            : 'VOL. 01',
                        palette: _palette,
                        glow: glow,
                        shine: _foil,
                        width: width,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// In a pack of ten the seen card is thrown aside and the next one slides in.
class _CardPass extends StatelessWidget {
  const _CardPass({
    required this.enabled,
    required this.first,
    required this.width,
    required this.child,
  });
  final bool enabled, first;
  final double width;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final route = ModalRoute.of(context)?.animation;
    if (!enabled || route == null) return child;
    return AnimatedBuilder(
      animation: route,
      child: child,
      builder: (context, child) {
        final leaving = route.status == AnimationStatus.reverse;
        final away = 1 - route.value;
        if (away == 0 || (first && !leaving)) return child!;
        final far = Curves.easeIn.transform(away);
        return Transform.translate(
          offset: leaving
              ? Offset(-width * 1.5 * far, -width * .25 * far)
              : Offset(width * 1.2 * far, 0),
          child: Transform.rotate(
            angle: (leaving ? -.5 : .16) * far,
            child: child,
          ),
        );
      },
    );
  }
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
