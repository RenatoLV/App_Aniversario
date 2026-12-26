import 'dart:convert';
import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'game_audio.dart';
import 'achievements.dart';
import 'daily_goals.dart';
import 'football_game.dart';
import 'game.dart';
import 'backend.dart';
import 'meme_cards.dart';
import 'celestial_cards.dart';
export 'celestial_cards.dart';
import 'cat_character.dart';
import 'progress_sync.dart';
import 'app_state.dart';
import 'local_vault.dart';
import 'note_cloud.dart';
import 'lucky_palace/lucky_prizes.dart';

const anniversaryCollectionId = 'momazos-v1-anniversary';
const anniversaryCollectionTitle = 'MOMAZOS VOL. 1';
const anniversaryCollectionEdition = 'EDICIÓN ANIVERSARIO';
const anniversaryCollectionV2Id = 'momazos-v2-anniversary';
const anniversaryCollectionV2Title = 'MOMAZOS VOL. 2';

const _sampleNames = [
  'Modo siesta',
  'La mirada del juicio',
  'Somos un equipo',
  'Cinco minutos más',
  'Dueño del sillón',
  'Mi lugar favorito',
];
// Celestial IDs use their own range so later static/GIF imports cannot shift
// cards that players already own.
final cardNames = Map<int, String>.unmodifiable({
  for (var i = 0; i < _sampleNames.length; i++) i: _sampleNames[i],
  for (var i = 0; i < memeNames.length; i++) i + sampleCardCount: memeNames[i],
  for (final card in celestialCatalog) card.id: card.name,
});
final _celestials = {for (final card in celestialCatalog) card.id: card};
String cardName(int id) => cardNames[id] ?? 'Carta desconocida';
CelestialCardDefinition? celestialCard(int id) => _celestials[id];
bool isCelestialCard(int id) => _celestials.containsKey(id);
const cardIcons = ['😴', '😼', '🐾', '🥱', '👑', '💛'];
const sampleCardCount = 6;
final anniversaryCollectionCards = List<int>.unmodifiable([
  for (var i = 0; i < memeVolumes.length; i++)
    if (memeVolumes[i] == 1) i + sampleCardCount,
  for (final card in celestialCatalog)
    if (card.volume == 1) card.id,
]);
final anniversaryCollectionV2Cards = List<int>.unmodifiable([
  for (var i = 0; i < memeVolumes.length; i++)
    if (memeVolumes[i] == 2) i + sampleCardCount,
  for (final card in celestialCatalog)
    if (card.volume == 2) card.id,
]);

List<int> cardsForCollection(String collectionId) => switch (collectionId) {
  anniversaryCollectionId => anniversaryCollectionCards,
  anniversaryCollectionV2Id => anniversaryCollectionV2Cards,
  _ => const <int>[],
};
String? cardAsset(int id) => isCelestialCard(id)
    ? celestialCard(id)!.asset
    : id < sampleCardCount || id >= sampleCardCount + memeAssets.length
    ? null
    : memeAssets[id - sampleCardCount];

enum CardRarity { common, epic, legendary, uncommon, rare, mythic, celestial }

enum CardFinish { normal, silver, gold }

extension CardFinishLook on CardFinish {
  String get label => switch (this) {
    CardFinish.normal => 'Clásica',
    CardFinish.silver => 'Foil plateada',
    CardFinish.gold => 'Foil dorada',
  };
}

extension CardRarityLook on CardRarity {
  String get label => switch (this) {
    CardRarity.common => 'Común',
    CardRarity.epic => 'Épica',
    CardRarity.legendary => 'Legendaria',
    CardRarity.uncommon => 'Poco común',
    CardRarity.rare => 'Rara',
    CardRarity.mythic => 'Mítica',
    CardRarity.celestial => 'Celestial',
  };
  int get rank => switch (this) {
    CardRarity.common => 0,
    CardRarity.uncommon => 1,
    CardRarity.rare => 2,
    CardRarity.epic => 3,
    CardRarity.legendary => 4,
    CardRarity.mythic => 5,
    CardRarity.celestial => 6,
  };
}

class PocketNote {
  bool deleted;
  String text;
  double x, y;
  String? cloudId;
  String? imageBase64;
  String? _localImageKey, _localImage;
  Uint8List? _bytes;
  String? _bytesOf;

  /// Decoded once per photo: a new list on each rebuild would make Flutter
  /// decode the picture again on every frame of a drag.
  Uint8List? get imageBytes {
    final image = imageBase64;
    if (image == null) return null;
    if (!identical(image, _bytesOf)) {
      _bytesOf = image;
      try {
        _bytes = base64Decode(image);
      } on FormatException {
        _bytes = null;
      }
    }
    return _bytes;
  }

  Map<String, dynamic> _localJson(
    Map<String, String> media, {
    required bool pending,
  }) {
    final data = toJson()..remove('imageBase64');
    // A removed photo that is safe in the cloud needs no copy on the phone.
    final image = deleted && mediaPath != null && !pending ? null : imageBase64;
    if (image == null) return data;
    if (_localImageKey == null || image != _localImage) {
      final random = Random.secure();
      _localImageKey =
          'bloc.media.${List.generate(4, (_) => random.nextInt(1 << 30).toRadixString(36)).join('-')}';
      _localImage = image;
    }
    media[_localImageKey!] = image;
    return data..['imageKey'] = _localImageKey;
  }

  /// What it carries: `photo`, `drawing`, `color:N` for a plain note of that
  /// paper, or `card:ID:finish` for a sticker. The rules of the shared bloc
  /// only accept this field, so the paper travels in it.
  String? mediaKind;
  String? mediaPath;
  double scale;

  /// Who changed it last (uid) and when, in milliseconds.
  String? editor;
  int? updatedAt;

  static const papers = 3;
  int? _paper;

  /// Paper of the note. It no longer depends on its place in the list: older
  /// shared notes take it from their id, the same on every phone.
  int get colorIndex {
    if (mediaKind?.startsWith('color:') ?? false) {
      return (int.tryParse(mediaKind!.substring(6)) ?? 0).abs() % papers;
    }
    return _paper ??
        (cloudId ?? '').codeUnits.fold(0, (a, b) => a + b) % papers;
  }

  static String stickerKind(int cardId, CardFinish finish) =>
      'card:$cardId:${finish.name}';

  /// The card stuck here, if it is one this version knows.
  ({int id, CardFinish finish})? get sticker {
    final parts = mediaKind?.split(':');
    if (parts == null || parts.length != 3 || parts.first != 'card') {
      return null;
    }
    final id = int.tryParse(parts[1]);
    if (id == null ||
        id < 0 ||
        id >= sampleCardCount && cardAsset(id) == null) {
      return null;
    }
    return (
      id: id,
      finish:
          CardFinish.values.where((f) => f.name == parts[2]).firstOrNull ??
          CardFinish.normal,
    );
  }

  PocketNote(
    this.text,
    this.x,
    this.y, {
    this.cloudId,
    this.imageBase64,
    this.mediaKind,
    this.mediaPath,
    this.scale = 1,
    this.deleted = false,
    this.editor,
    this.updatedAt,
  });
  Map<String, dynamic> toJson() => {
    'editor': ?editor,
    'updatedAt': ?updatedAt,
    'colorIndex': colorIndex,
    'deleted': deleted,
    'text': text,
    'x': x,
    'y': y,
    'cloudId': cloudId,
    'imageBase64': imageBase64,
    'mediaKind': mediaKind,
    'mediaPath': mediaPath,
    'scale': scale,
  };
}

class PackResult {
  final int cardId;
  final CardRarity rarity;
  final CardFinish finish;
  final CatKind opener;
  const PackResult(this.cardId, this.rarity, this.finish, this.opener);
  String get variant => '$cardId:${rarity.name}:${finish.name}';
}

/// Which draws were not owned yet, given the variants owned before. A better
/// rarity or a foil of a known card is new too.
List<bool> newVariants(Map<String, int> owned, List<PackResult> results) {
  final seen = {
    for (final entry in owned.entries)
      if (entry.value > 0) entry.key,
  };
  return [for (final result in results) seen.add(result.variant)];
}

class GameStore extends ChangeNotifier {
  final SharedPreferences prefs;
  final LocalVault vault;
  late final CatCare catCare = CatCare(
    onChanged: () => save(mural: false),
    onPet: () => _advance(DailyGoal.pets, 1),
  );
  final NoteCloud _noteCloud;
  BlockGame game = BlockGame();
  int coins = 30, best = 0;
  final Set<String> _wordleRewards = {};
  final Set<String> _gameRewards = {};

  /// What the current Candy board already paid. Only one board exists at a
  /// time, so this replaces the permanent receipt that every blast used to add.
  ({String id, int coins, bool won, int wins}) _bomberClaim = (
    id: '',
    coins: 0,
    won: false,
    wins: 0,
  );
  ({String id, int blasts, bool won}) _sweetClaim = (
    id: '',
    blasts: 0,
    won: false,
  );
  static const maruversaryGiftId = 'maruversary:first-year:gift';

  /// One gift for each year together; the first keeps its old receipt.
  static String maruversaryGiftOf(int year) =>
      year <= 1 ? maruversaryGiftId : 'maruversary:year-$year:gift';
  bool ownsMaruversaryGift(int year) =>
      _gameRewards.contains(maruversaryGiftOf(year));
  bool get maruversaryGiftClaimed => ownsMaruversaryGift(1);
  Future<void> claimMaruversaryGift([int year = 1]) =>
      rewardGameCoins(maruversaryGiftOf(year), 1200);
  bool ownsCasinoPrize(String id) =>
      _gameRewards.contains(luckyPrize(id).claimId);
  String get casinoPrizeOwner => prefs.getString('firebase.owner') ?? 'guest';
  Future<void> deliverCasinoPrize(String id) async {
    final prize = luckyPrize(id);
    if (_gameRewards.add(prize.claimId)) {
      coins += prize.coins;
      if (prize.clothingId != null) {
        await catCare.unlockClothing(clothingById(prize.clothingId)!);
      }
      if (prize.decorId case final decor?) await catCare.unlockDecor(decor);
    }
    await save(mural: false);
    if (saveError != null) throw StateError(saveError!);
  }

  static const achievementRewards = <String, (String, int)>{
    'sweet:5': ('Candy: llegar al nivel 5', 500),
    'sweet:10': ('Candy: llegar al nivel 10', 1500),
    'bomber:5': ('Bomber: ganar 5 partidas', 500),
    'bomber:10': ('Bomber: ganar 10 partidas', 1500),
    'leap:1': ('Ascenso: Subida luminosa', 300),
    'leap:2': ('Ascenso: Las Compañías', 500),
    'leap:3': ('Ascenso: Ciudad gatuna', 700),
    'leap:4': ('Ascenso: Cima de Santiago', 900),
    'leap:5': ('Ascenso: Cielo estrellado', 1100),
    'leap:6': ('Ascenso: Universo', 1500),
    'leap:7': ('Ascenso: Cielo', 2000),
    spaceCampaignAchievement: ('Miau Invaders: salvar la galaxia', 1000),
    'sweet:20': ('Candy: terminar la campaña', 2500),
    'blocks:1000': ('Bloques: 1.000 puntos en una partida', 300),
    'blocks:5000': ('Bloques: 5.000 puntos en una partida', 1000),
    'wordlady:10': ('Wordlady: 10 palabras', 500),
    'wordlady:50': ('Wordlady: 50 palabras', 1500),
    'zombies:30': ('Zombies: 30 estrellas', 500),
    'zombies:90': ('Zombies: 90 estrellas', 1500),
    'football:streak5': ('Fútbol: 5 goles seguidos', 300),
    'football:goals100': ('Fútbol: 100 goles', 800),
    'cards:50': ('Colección: 50 cartas distintas', 500),
    'cards:200': ('Colección: 200 cartas distintas', 1500),
    'casita:wardrobe': ('Casita: 15 prendas en el ropero', 400),
    'space:level8': ('Miau Invaders: nivel 8 en Sin fin', 1000),
    'space:combo15': ('Miau Invaders: racha de 15', 400),
    'zombies:boss': ('Zombies: vencer al Dr. Cat-trófico', 1500),
    'football:shootout': ('Fútbol: ganar una tanda de 5', 300),
    'wordlady:notebook15': ('Wordlady: 15 chilenismos', 300),
    'wordlady:notebook40': ('Wordlady: 40 chilenismos', 700),
    'wordlady:notebookAll': ('Wordlady: el cuaderno completo', 2000),
    'cards:celestial': ('Colección: una carta celestial', 800),
    'bloc:first': ('Nuestro bloc: la primera nota', 200),
    'patio:catnip': ('Patio: cosechar hierba gatera', 200),
    'casino:jackpot': ('Lucky Palace: ganar 10 veces lo jugado', 500),
  };
  static const spaceCampaignAchievement = 'space:campaign';
  static const spaceRepeatVictoryCoins = 150;
  bool achievementUnlocked(String id) =>
      _gameRewards.contains('achievement:$id');
  int get bomberWins => _bomberClaim.wins;
  Future<void> unlockAchievement(String id) async {
    final reward = achievementRewards[id];
    if (reward == null) return;
    if (!achievementUnlocked(id)) _news.add('Logro: ${reward.$1}');
    await rewardGameCoins('achievement:$id', reward.$2);
  }

  /// Prizes won since the last time the menu told about them.
  final List<String> _news = [];
  List<String> takeNews() {
    final news = List.of(_news);
    _news.clear();
    return news;
  }

  /// Pays every goal already reached, whichever game reached it.
  Future<void> settleAchievements() async {
    final records = Achievement.recordsOf(this);
    var changed = false;
    for (final goal in Achievement.all) {
      if (goal.progress(this, records) < goal.target ||
          !_gameRewards.add('achievement:${goal.id}')) {
        continue;
      }
      coins += goal.coins;
      _news.add('Logro: ${goal.title}');
      changed = true;
    }
    if (changed) await save(mural: false);
  }

  /// Chilean words in Lady's notebook.
  int get chileanWords {
    try {
      final saved = jsonDecode(prefs.getString('wordle.v1') ?? '{}');
      final found = saved is Map ? saved['notebook'] : null;
      return found is List ? found.toSet().length : 0;
    } on FormatException {
      return 0;
    }
  }

  /// Stars of a mission of Marus vs Zombies.
  int zombieStars(int level) {
    try {
      final saved = jsonDecode(prefs.getString('marusZombies.v1') ?? '{}');
      final stars = saved is Map ? saved['stars'] : null;
      final won = stars is Map ? stars['$level'] : null;
      return won is int ? won : 0;
    } on FormatException {
      return 0;
    }
  }

  /// Furthest level of the campaign of Miau Invaders, from 1 to 5.
  int get spaceLevel => (prefs.getInt('space.unlocked') ?? 1).clamp(1, 5);

  /// Furthest level of Candy; past the last one the campaign is over.
  int get candyLevel {
    try {
      final saved = jsonDecode(prefs.getString('sweet.v1') ?? '{}');
      if (saved is! Map) return 1;
      return [saved['level'], saved['highest']].whereType<int>().fold(1, max);
    } on FormatException {
      return 1;
    }
  }

  DateTime Function() clock = DateTime.now;
  DailyProgress _daily = DailyProgress(0);
  DailyProgress get daily {
    final today = DailyGoal.dayOf(clock());
    return _daily.day == today ? _daily : _daily = DailyProgress(today);
  }

  /// Catnip of the patio: one watering a day, whenever you come back.
  static const catnipDays = 3, catnipCoins = 60;
  int _catnip = 0, _catnipDay = 0;
  int get catnipGrowth => _catnip;
  bool get canWaterCatnip => _catnipDay != DailyGoal.dayOf(clock());

  /// True when this watering was the last one and it was harvested.
  Future<bool> waterCatnip() async {
    if (!canWaterCatnip) return false;
    _catnipDay = DailyGoal.dayOf(clock());
    final harvest = ++_catnip >= catnipDays;
    if (harvest) {
      _catnip = 0;
      coins += catnipCoins;
    }
    await save(mural: false);
    if (harvest) await unlockAchievement('patio:catnip');
    return harvest;
  }

  void _restoreCatnip(Object? saved) {
    if (saved is! Map) return;
    final day = saved['day'], growth = saved['growth'];
    if (day is int) _catnipDay = day;
    if (growth is int) _catnip = growth.clamp(0, catnipDays - 1);
  }

  /// Off in the tests of the games, whose coins must not depend on the date.
  @visibleForTesting
  static bool dailyGoalsEnabled = true;

  /// Counts for today's goals. Whoever calls it saves right after.
  void _advance(DailyGoal goal, int amount) {
    if (!dailyGoalsEnabled) return;
    final before = daily.completed, earned = daily.add(goal, amount);
    if (earned == 0) return;
    coins += earned;
    if (daily.completed > before) _news.add('Misión: ${goal.title}');
    if (earned > DailyGoal.coins) _news.add('¡Las 3 misiones de hoy!');
  }

  int get totalCards => cards.values.fold(0, (sum, copies) => sum + copies);
  Map<int, int> cards = {};
  Map<int, CardRarity> rarities = {};
  Map<int, int> cardOpeners = {};
  Map<int, String> cardCollections = {};
  int? lastOpenedCardId;
  CardRarity lastOpenedRarity = CardRarity.common;
  CardFinish lastOpenedFinish = CardFinish.normal;
  int packsSinceLegendary = 0;
  String? lastDiscountPackDay;
  int dailyPacksOpened = 0;
  int footballGoals = 0, footballBestStreak = 0;

  /// Kept while the app is open and never saved: leaving the pitch does not
  /// reset what the keeper learned.
  final footballKeeperMemory = FootballKeeperMemory();
  int _mzCoinsClaimed = 0;
  Map<String, int> _footballClaims = {};
  String _packDay(DateTime now) => '${now.year}-${now.month}-${now.day}';
  int packPriceAt(DateTime now) => lastDiscountPackDay == _packDay(now)
      ? (20 + 5 * dailyPacksOpened).clamp(20, 70)
      : 20;
  int get packPrice => packPriceAt(DateTime.now());
  static const celestialPackPrice = 5000;
  int tenPackPriceAt(DateTime now) {
    final opened = lastDiscountPackDay == _packDay(now) ? dailyPacksOpened : 0;
    return List.generate(
      10,
      (i) => (20 + 5 * (opened + i)).clamp(20, 70),
    ).fold(0, (sum, price) => sum + price);
  }

  int get tenPackPrice => tenPackPriceAt(DateTime.now());
  Map<String, int> cardVariants = {};
  Map<String, dynamic> _tradeReceipts = {};
  List<String> variantsFor(int id) =>
      cardVariants.keys.where((key) => key.startsWith('$id:')).toList();
  List<PocketNote> notes = [];
  bool _legacyMural = false;
  final Map<String, Set<String>> _noteFields = {};
  static const muralKey = 'rincon.bloc.v1';
  String? _cloudSpaceId;
  StreamSubscription<List<Map<String, dynamic>>>? _notesSubscription;
  List<Map<String, dynamic>> _latestCloudNotes = [];
  final Set<String> _dirtyNotes = {};
  final Set<String> _editingNotes = {};
  final Map<String, int> _noteRevisions = {};
  int get pendingNoteCount => _dirtyNotes.length;
  String? saveError;

  /// A photo or note that did not fit on the device. Kept apart so it never
  /// blocks coins, cards or purchases.
  String? muralError;
  String? _noteReadError;
  String? _noteWriteError;
  String? get noteSyncError => _noteWriteError ?? _noteReadError;
  bool _noteWatchFailed = false;
  Future<void> _pending = Future.value();
  String? _recoveryPending;
  late final ProgressSync cloud = ProgressSync(
    prefs,
    _reloadProgress,
    beforeRestore: () => _pending,
    vault: vault,
  );
  Timer? _noteRetry;
  bool _sendingNotes = false;
  Completer<void>? _noteIdle;
  GameStore(this.prefs, {NoteCloud? noteCloud, LocalVault? vault})
    : vault = vault ?? PrefsVault(prefs),
      _noteCloud = noteCloud ?? FirebaseNoteCloud() {
    final raw = prefs.getString('rincon.v1');
    if (raw == null && !prefs.containsKey(muralKey)) return;
    var recovered = false;
    Map<String, dynamic> decode(String? value) {
      if (value == null) return {};
      try {
        return jsonDecode(value) as Map<String, dynamic>;
      } catch (_) {
        recovered = true;
        return {};
      }
    }

    try {
      final j = decode(raw);
      final manifest = prefs.getString(muralKey);
      final mural = manifest == null ? j : decode(manifest);
      if (manifest != null && recovered) {
        prefs.setString('$muralKey.recovery', manifest);
      }
      _legacyMural = manifest == null && j.containsKey('notes');
      for (final name in [
        'coins',
        'best',
        'mzCoinsClaimed',
        'footballGoals',
        'footballBestStreak',
        'dailyPacksOpened',
        'packsSinceLegendary',
      ]) {
        final value = j[name];
        if (value != null && (value is! int || value < 0)) {
          j.remove(name);
          recovered = true;
        }
      }
      if (j['lastDiscountPackDay'] != null &&
          j['lastDiscountPackDay'] is! String) {
        j.remove('lastDiscountPackDay');
        recovered = true;
      }
      for (final entry in [
        (j, 'gameRewards'),
        (j, 'wordleRewards'),
        (mural, 'dirtyNotes'),
      ]) {
        final value = entry.$1[entry.$2];
        if (value == null) continue;
        final valid = value is List
            ? value.whereType<String>().toList()
            : <String>[];
        if (value is! List || valid.length != value.length) recovered = true;
        entry.$1[entry.$2] = valid;
      }
      for (final name in [
        'cards',
        'rarities',
        'cardOpeners',
        'cardCollections',
        'tradeReceipts',
        'cardVariants',
        'footballClaims',
      ]) {
        final value = j[name];
        if (value == null) continue;
        if (value is! Map<String, dynamic>) {
          j.remove(name);
          recovered = true;
          continue;
        }
        value.removeWhere((k, v) {
          final valid = switch (name) {
            'tradeReceipts' => v is Map,
            'cardCollections' => int.tryParse(k) != null && v is String,
            'cardVariants' =>
              RegExp(
                    r'^\d+:(common|uncommon|rare|epic|legendary|mythic|celestial):(normal|silver|gold)$',
                  ).hasMatch(k) &&
                  v is int &&
                  v > 0,
            'footballClaims' => v is int && v >= 0,
            _ => int.tryParse(k) != null && v is int && v >= 0,
          };
          if (!valid) recovered = true;
          return !valid;
        });
      }
      final rows = mural['notes'];
      if (rows != null) {
        final valid = rows is List
            ? rows
                  .whereType<Map<String, dynamic>>()
                  .where(
                    (n) =>
                        n['text'] is String &&
                        n['x'] is num &&
                        n['y'] is num &&
                        (n['scale'] == null || n['scale'] is num) &&
                        [
                          'cloudId',
                          'imageBase64',
                          'mediaKind',
                          'mediaPath',
                          'imageKey',
                        ].every((k) => n[k] == null || n[k] is String),
                  )
                  .toList()
            : [];
        if (rows is! List || valid.length != rows.length) {
          recovered = true;
          if (manifest != null) prefs.setString('$muralKey.recovery', manifest);
        }
        mural['notes'] = valid;
      }
      try {
        catCare.restore(j['catCare']);
      } catch (_) {
        recovered = true;
        catCare.restore(null);
      }
      _dirtyNotes.addAll(List<String>.from(mural['dirtyNotes'] ?? []));
      final fieldMasks = mural['fields'];
      if (fieldMasks is Map) {
        for (final entry in fieldMasks.entries) {
          if (entry.key is String &&
              entry.value is List &&
              _dirtyNotes.contains(entry.key)) {
            _noteFields[entry.key as String] = (entry.value as List)
                .whereType<String>()
                .toSet();
          }
        }
      }
      coins = j['coins'] as int? ?? 30;
      _mzCoinsClaimed = (j['mzCoinsClaimed'] as int?) ?? 0;
      _wordleRewards.addAll(List<String>.from(j['wordleRewards'] ?? []));
      // 1.12.4 kept one receipt per Miau Invaders coin; finished runs never pay
      // again, so dropping them frees space in the synced save.
      _gameRewards.addAll(
        List<String>.from(
          j['gameRewards'] ?? [],
        ).where((id) => !id.startsWith('space:')),
      );
      _restoreSweetClaim(j['sweetClaim']);
      _restoreBomberClaim(j['bomberClaim']);
      _daily = DailyProgress.fromJson(j['daily']) ?? _daily;
      _restoreCatnip(j['catnip']);
      best = j['best'] as int? ?? 0;
      lastOpenedCardId = j['lastOpenedCardId'] is int
          ? j['lastOpenedCardId']
          : null;
      packsSinceLegendary = (j['packsSinceLegendary'] as int?) ?? 0;
      lastDiscountPackDay = j['lastDiscountPackDay'] as String?;
      footballGoals = (j['footballGoals'] as int?) ?? 0;
      footballBestStreak = (j['footballBestStreak'] as int?) ?? 0;
      _footballClaims = ((j['footballClaims'] as Map<String, dynamic>?) ?? {})
          .map((k, v) => MapEntry(k, (v as num).toInt()));
      _trimReceipts();
      dailyPacksOpened =
          ((j['dailyPacksOpened'] as num?)?.toInt() ??
                  (lastDiscountPackDay == null ? 0 : 1))
              .clamp(0, 10);
      _tradeReceipts = Map<String, dynamic>.from(j['tradeReceipts'] ?? {});
      cardVariants = ((j['cardVariants'] as Map<String, dynamic>?) ?? {}).map(
        (k, v) => MapEntry(k, v as int),
      );
      cards = ((j['cards'] as Map<String, dynamic>?) ?? {}).map(
        (k, v) => MapEntry(int.parse(k), v as int),
      );
      rarities = ((j['rarities'] as Map<String, dynamic>?) ?? {}).map(
        (k, v) => MapEntry(
          int.parse(k),
          CardRarity.values[(v as int).clamp(0, CardRarity.values.length - 1)],
        ),
      );
      cardOpeners = ((j['cardOpeners'] as Map<String, dynamic>?) ?? {}).map(
        (k, v) => MapEntry(int.parse(k), (v as num).toInt().clamp(0, 1)),
      );
      cardCollections = ((j['cardCollections'] as Map<String, dynamic>?) ?? {})
          .map((k, v) => MapEntry(int.parse(k), v as String));
      for (final id in cards.keys) {
        cardCollections[id] = anniversaryCollectionV2Cards.contains(id)
            ? anniversaryCollectionV2Id
            : anniversaryCollectionId;
      }
      notes = ((mural['notes'] as List?) ?? []).indexed.map((
        (int, dynamic) row,
      ) {
        final (i, n) = row;
        return PocketNote(
            n['text'] as String,
            (n['x'] as num).toDouble(),
            (n['y'] as num).toDouble(),
            cloudId: n['cloudId'] as String?,
            imageBase64: n['imageKey'] is String
                ? this.vault.read(n['imageKey'])
                : n['imageBase64'] as String?,
            mediaKind: n['mediaKind'] as String?,
            mediaPath: n['mediaPath'] as String?,
            scale: (n['scale'] as num?)?.toDouble() ?? 1,
            deleted: n['deleted'] == true,
            editor: n['editor'] is String ? n['editor'] : null,
            updatedAt: n['updatedAt'] is int ? n['updatedAt'] : null,
          )
          .._paper = n['cloudId'] != null
              ? null
              : n['colorIndex'] is int
              ? (n['colorIndex'] as int).abs() % PocketNote.papers
              // The color it had until now.
              : i % PocketNote.papers
          .._localImageKey = n['imageKey'] as String?
          .._localImage = n['imageKey'] is String
              ? this.vault.read(n['imageKey'])
              : null;
      }).toList();
      try {
        if (j['game'] != null) {
          game = BlockGame()..restore(j['game'] as Map<String, dynamic>);
        }
      } catch (_) {
        _preserveDamagedSave(
          raw ?? '{}',
          'El tablero anterior necesita reiniciarse. Tus cartas y monedas están guardadas.',
        );
      }
      // Legacy saves may only have counts. Preserve missing copies and rebuild
      // derived counts and highest rarities from validated variants.
      final totals = <int, int>{};
      final bestByCard = <int, CardRarity>{};
      for (final entry in cardVariants.entries) {
        final parts = entry.key.split(':');
        final id = int.parse(parts.first),
            rarity = CardRarity.values.byName(parts[1]);
        totals[id] = (totals[id] ?? 0) + entry.value;
        if (!bestByCard.containsKey(id) || bestByCard[id]!.rank < rarity.rank) {
          bestByCard[id] = rarity;
        }
      }
      for (final entry in cards.entries) {
        final missing = entry.value - (totals[entry.key] ?? 0);
        if (missing <= 0) continue;
        final rarity = rarities[entry.key] ?? CardRarity.common;
        final variant = '${entry.key}:${rarity.name}:normal';
        cardVariants[variant] = (cardVariants[variant] ?? 0) + missing;
        totals[entry.key] = entry.value;
        if ((bestByCard[entry.key]?.rank ?? -1) < rarity.rank) {
          bestByCard[entry.key] = rarity;
        }
      }
      cards = totals;
      rarities = bestByCard;
      if (recovered) {
        _preserveDamagedSave(
          raw ?? '{}',
          'Se recuperaron las secciones válidas del guardado.',
        );
      }
    } catch (_) {
      _preserveDamagedSave(
        raw ?? '{}',
        'Parte del guardado necesita recuperación. Se conserva la copia original.',
      );
    }
  }

  void _preserveDamagedSave(String raw, String message) {
    saveError = message;
    _recoveryPending = raw;
    _pending = _pending.then((_) async {
      try {
        await _writeRecoveryCopy();
      } catch (_) {
        saveError =
            'Se reintentará guardar la copia antes de reemplazar el progreso.';
      }
    });
  }

  Future<void> _writeRecoveryCopy() async {
    final copy = _recoveryPending;
    if (copy == null) return;
    if (!await prefs.setString('rincon.recovery', copy)) {
      throw StateError('No se pudo guardar la copia de recuperación.');
    }
    if (_recoveryPending == copy) _recoveryPending = null;
  }

  Future<void> _connecting = Future.value();

  /// One connection at a time: two overlapping calls would leave two listeners
  /// and give every note a second id.
  Future<void> connectCloud(String spaceId) {
    final next = _connecting.catchError((_) {}).then((_) => _connect(spaceId));
    _connecting = next;
    return next;
  }

  Future<void> _connect(String spaceId) async {
    if (_cloudSpaceId == spaceId) return;
    await _noteIdle?.future;
    await cloud.start();
    await _notesSubscription?.cancel();
    final oldSpace = prefs.getString('firebase.noteSpace');
    if (oldSpace != null && oldSpace != spaceId) {
      await vault.write(
        'firebase.notes.recovery.$oldSpace',
        jsonEncode(notes.map((n) => n.toJson()).toList()),
      );
      notes = [];
      _dirtyNotes.clear();
      _editingNotes.clear();
      _noteFields.clear();
    }
    for (final note in notes) {
      if (oldSpace == null || note.cloudId == null) {
        _dirtyNotes.remove(note.cloudId);
        if (note.mediaKind == null && note.imageBase64 == null) {
          note.mediaKind = 'color:${note.colorIndex}';
        }
        note.cloudId = _noteCloud.newId();
        note.mediaPath = null;
        _dirtyNotes.add(note.cloudId!);
      }
    }
    _dirtyNotes.retainAll(
      notes.map((note) => note.cloudId).whereType<String>(),
    );
    await prefs.setString('firebase.noteSpace', spaceId);
    await save();
    _cloudSpaceId = spaceId;
    _latestCloudNotes = [];
    _missingMedia.clear();
    _watchFailures = _retryTicks = 0;
    _noteRevisions.clear();
    _noteReadError = null;
    _noteWriteError = null;
    _watchNotes(spaceId);
    _noteRetry?.cancel();
    _noteRetry = Timer.periodic(const Duration(seconds: 12), (_) {
      if (appOnScreen) _autoRetryNotes();
    });
    unawaited(_flushNotes());
    unawaited(_noteCloud.startPresence(spaceId).catchError((_) {}));
  }

  void _watchNotes(String spaceId) {
    _noteWatchFailed = false;
    _notesSubscription = _noteCloud
        .watch(
          spaceId,
          hasImage: (path) =>
              notes.any((n) => n.mediaPath == path && n.imageBase64 != null),
        )
        .listen(
          (rows) {
            _latestCloudNotes = rows;
            final errors = rows
                .map((r) => r['mediaLoadError'])
                .whereType<String>();
            _noteReadError = errors.isEmpty ? null : errors.first;
            _noteWatchFailed = rows.any(
              (r) => r['mediaLoadError'] is String && r['mediaMissing'] != true,
            );
            _missingMedia
              ..clear()
              ..addAll([
                for (final r in rows)
                  if (r['mediaLoadError'] is String) r['id'] as String,
              ]);
            _mergeCloudNotes();
          },
          onError: (Object error) {
            _noteWatchFailed = true;
            _noteReadError = Backend.noteErrorMessage(error);
            notifyListeners();
          },
        );
  }

  int _watchFailures = 0, _retryTicks = 0;
  final Set<String> _missingMedia = {};

  /// The photo could not be downloaded in the last attempt.
  bool photoFailed(PocketNote note) => _missingMedia.contains(note.cloudId);

  /// Pending notes go out every 12 s; a failing download waits longer each
  /// time, up to about five minutes.
  Future<void> _autoRetryNotes() async {
    if (_noteWatchFailed) {
      if (++_retryTicks < min(1 << _watchFailures, 25)) return _flushNotes();
      _retryTicks = 0;
      if (_watchFailures < 5) _watchFailures++;
    }
    await retryNotes();
  }

  /// Asks again for photos, including those reported as missing.
  Future<void> retryPhotos() async {
    _noteWatchFailed = true;
    _missingMedia.clear();
    notifyListeners();
    await retryNotes();
  }

  Future<void> retryNotes() async {
    if (_cloudSpaceId == null || _noteCloud.userId == null) return;
    if (_noteWatchFailed) {
      await _notesSubscription?.cancel();
      _watchNotes(_cloudSpaceId!);
    }
    await _flushNotes();
  }

  Future<void> retrySavedData() async {
    await save();
    await retryNotes();
  }

  void _mergeCloudNotes() {
    final localById = {
      for (final note in notes)
        if (note.cloudId != null) note.cloudId!: note,
    };
    final merged = <PocketNote>[];
    for (final row in _latestCloudNotes) {
      final id = row['id'] as String;
      final local = localById[id];
      final revision = row['revisionMicros'] as int?;
      final stale = revision != null && revision < (_noteRevisions[id] ?? 0);
      if (revision != null && !stale && row['fromCache'] != true) {
        _noteRevisions[id] = revision;
      }
      final next =
          local != null &&
              (_dirtyNotes.contains(id) || stale || row['fromCache'] == true)
          ? local
          : PocketNote(
              row['body'] as String,
              (row['x'] as num).toDouble(),
              (row['y'] as num).toDouble(),
              cloudId: id,
              imageBase64:
                  row['imageBase64'] as String? ??
                  (local?.mediaPath == row['mediaPath']
                      ? local?.imageBase64
                      : null),
              mediaKind: row['mediaKind'] as String?,
              mediaPath: row['mediaPath'] as String?,
              scale: (row['scale'] as num?)?.toDouble() ?? 1,
              deleted: row['deleted'] == true,
              editor: row['editor'] as String?,
              updatedAt: revision == null ? local?.updatedAt : revision ~/ 1000,
            );
      if (local != null &&
          next == local &&
          local.imageBase64 == null &&
          local.mediaPath == row['mediaPath']) {
        local.imageBase64 = row['imageBase64'] as String?;
      }
      // Preserve references held by an open editor, a drag or the undo action.
      if (local != null && next != local) {
        local.text = next.text;
        local.x = next.x;
        local.y = next.y;
        local.scale = next.scale;
        local.deleted = next.deleted;
        local.imageBase64 = next.imageBase64;
        local.mediaKind = next.mediaKind;
        local.mediaPath = next.mediaPath;
        local.editor = next.editor;
        local.updatedAt = next.updatedAt;
      }
      merged.add(local ?? next);
    }
    final remoteIds = merged.map((n) => n.cloudId).toSet();
    final cached = _latestCloudNotes.any((row) => row['fromCache'] == true);
    merged.addAll(
      notes.where(
        (note) =>
            note.cloudId == null ||
            ((_dirtyNotes.contains(note.cloudId) || cached) &&
                !remoteIds.contains(note.cloudId)),
      ),
    );
    notes = merged;
    if (notes.every(
      (n) => n.deleted || n.mediaPath == null || n.imageBase64 != null,
    )) {
      _watchFailures = 0;
    }
    save(progress: false);
  }

  /// A note ready to stick, placed so that it doesn't cover the last one.
  PocketNote newNote(String text, {String? imageBase64, String? mediaKind}) =>
      PocketNote(
        text,
        .08 + (notes.length % 3) * .12,
        .05 + (notes.length % 4) * .18,
        imageBase64: imageBase64,
        mediaKind:
            mediaKind ??
            (imageBase64 == null
                ? 'color:${notes.length % PocketNote.papers}'
                : 'photo'),
      );

  /// Sticks a note on the bloc from anywhere in the app.
  /// Throws when the device could not keep it: whoever pins says it's done.
  Future<void> pinNote(PocketNote note) async {
    notes.add(note);
    GameAudio.instance.play(GameSfx.paper);
    await saveNote(note, waitForSync: false);
    if (muralError == null && !(_legacyMural && saveError != null)) return;
    // Already in the cloud: it is kept there.
    if (note.cloudId != null && !_dirtyNotes.contains(note.cloudId)) return;
    // Trying again adds it anew, so this one must not stay as a double.
    notes.remove(note);
    _dirtyNotes.remove(note.cloudId);
    _noteFields.remove(note.cloudId);
    notifyListeners();
    throw StateError('nota sin guardar');
  }

  Future<void> saveNote(
    PocketNote note, {
    bool waitForSync = true,
    Set<String>? fields,
  }) async {
    _editingNotes.remove(note.cloudId);
    note.editor = _noteCloud.userId;
    note.updatedAt = DateTime.now().millisecondsSinceEpoch;
    if (_cloudSpaceId != null || note.cloudId != null) {
      if (fields != null &&
          note.cloudId != null &&
          (!_dirtyNotes.contains(note.cloudId) ||
              _noteFields.containsKey(note.cloudId))) {
        (_noteFields[note.cloudId!] ??= {}).addAll(fields);
      } else if (fields == null) {
        _noteFields.remove(note.cloudId);
      }
      note.cloudId ??= _noteCloud.newId();
      _dirtyNotes.add(note.cloudId!);
    }
    // A note has no coins or cards: the progress is not written again.
    await save(progress: false);
    if (waitForSync) {
      await _flushNotes();
    } else {
      unawaited(_flushNotes());
    }
  }

  void beginNoteEdit(PocketNote note) {
    if (_cloudSpaceId == null && note.cloudId == null) return;
    note.cloudId ??= _noteCloud.newId();
    if (_dirtyNotes.add(note.cloudId!) &&
        _latestCloudNotes.any((row) => row['id'] == note.cloudId)) {
      _noteFields[note.cloudId!] = {};
    }
    _editingNotes.add(note.cloudId!);
  }

  Future<void> deleteNote(PocketNote note) async {
    note.deleted = true;
    await saveNote(note, waitForSync: false, fields: {'deleted'});
  }

  Future<void> restoreNote(PocketNote note) async {
    note.deleted = false;
    await saveNote(note, waitForSync: false, fields: {'deleted'});
  }

  Future<void> _flushNotes() async {
    while (_sendingNotes) {
      await _noteIdle!.future;
    }
    if (_cloudSpaceId == null ||
        _dirtyNotes.isEmpty ||
        _noteCloud.userId == null) {
      return;
    }
    _sendingNotes = true;
    _noteIdle = Completer<void>();
    String? errorMessage;
    try {
      for (final note
          in notes
              .where(
                (n) =>
                    _dirtyNotes.contains(n.cloudId) &&
                    !_editingNotes.contains(n.cloudId),
              )
              .toList()) {
        final data = note.toJson();
        final before = Map<String, dynamic>.of(data);
        final fields = _noteFields[note.cloudId];
        if (fields != null && fields.isNotEmpty) {
          data['fields'] = fields.toList();
        }
        var uploaded = false;
        try {
          await _noteCloud.put(_cloudSpaceId!, note.cloudId!, data);
          uploaded = true;
        } catch (error) {
          errorMessage ??= Backend.noteErrorMessage(error);
        }
        final unchanged = mapEquals(note.toJson(), before);
        // Reuse a successfully uploaded attachment even if the document write failed.
        if (data['imageBase64'] == note.imageBase64) {
          note.mediaPath = data['mediaPath'] as String?;
        }
        if (uploaded && unchanged) {
          _dirtyNotes.remove(note.cloudId);
          _noteFields.remove(note.cloudId);
        }
        await save();
      }
    } finally {
      _noteWriteError = errorMessage;
      _sendingNotes = false;
      _noteIdle?.complete();
      _noteIdle = null;
      notifyListeners();
    }
  }

  void _reloadProgress() {
    final restored = GameStore(prefs, vault: vault);
    coins = restored.coins;
    catCare.restore(restored.catCare.toJson(), notify: true);
    best = restored.best;
    lastOpenedCardId = restored.lastOpenedCardId;
    cards = restored.cards;
    rarities = restored.rarities;
    cardOpeners = restored.cardOpeners;
    cardCollections = restored.cardCollections;
    cardVariants = restored.cardVariants;
    _tradeReceipts = restored._tradeReceipts;
    packsSinceLegendary = restored.packsSinceLegendary;
    lastDiscountPackDay = restored.lastDiscountPackDay;
    dailyPacksOpened = restored.dailyPacksOpened;
    _mzCoinsClaimed = restored._mzCoinsClaimed;
    footballGoals = restored.footballGoals;
    footballBestStreak = restored.footballBestStreak;
    _footballClaims = restored._footballClaims;
    game = restored.game;
    _noteFields
      ..clear()
      ..addAll(restored._noteFields);
    notes = restored.notes;
    _legacyMural = restored._legacyMural;
    _dirtyNotes
      ..clear()
      ..addAll(restored._dirtyNotes);
    _wordleRewards
      ..clear()
      ..addAll(restored._wordleRewards);
    _gameRewards
      ..clear()
      ..addAll(restored._gameRewards);
    _sweetClaim = restored._sweetClaim;
    _bomberClaim = restored._bomberClaim;
    _daily = restored._daily;
    _catnip = restored._catnip;
    _catnipDay = restored._catnipDay;
    restored.dispose();
    notifyListeners();
  }

  Future<void> disconnectCloud() async {
    // A connection still opening would come back to life after leaving.
    await _connecting
        .catchError((_) {})
        .timeout(const Duration(seconds: 12), onTimeout: () {});
    // Último intento de subir lo pendiente; sin red no bloquea la salida.
    await cloud.sync().timeout(
      const Duration(seconds: 6),
      onTimeout: () => false,
    );
    _noteRetry?.cancel();
    await _notesSubscription?.cancel();
    await _noteIdle?.future.timeout(
      const Duration(seconds: 6),
      onTimeout: () {},
    );
    await cloud.stop();
    _cloudSpaceId = null;
    _noteReadError = null;
    _noteWriteError = null;
    await save();
    await Backend.signOut();
  }

  Future<bool> buyCatFood(CatFood food) async {
    if (coins < food.price) return false;
    coins -= food.price;
    // CatCare's callback persists coins and stock in the same cloud snapshot.
    await catCare.addFood(food);
    notifyListeners();
    return true;
  }

  Future<bool> buyCatClothing(CatClothing item) async {
    final garment = clothingById(item.id);
    if (garment == null) return false;
    if (catCare.ownsClothing(garment)) return true;
    if (garment.casinoExclusive) return false;
    if (coins < garment.price) return false;
    coins -= garment.price;
    await catCare.unlockClothing(garment);
    notifyListeners();
    return true;
  }

  bool hasDebit(String receipt) => _gameRewards.contains(receipt);

  Future<bool> debitOnce(String receipt, int amount) async {
    if (hasDebit(receipt)) {
      await _pending;
      return hasDebit(receipt) && saveError == null;
    }
    if (amount <= 0 || coins < amount) return false;
    coins -= amount;
    _gameRewards.add(receipt);
    _trimReceipts();
    await save(mural: false);
    if (saveError == null) return true;
    coins += amount;
    _gameRewards.remove(receipt);
    await save(mural: false);
    return false;
  }

  /// Photos are kept under their own keys. Without this, replaced or removed
  /// ones stayed on the phone forever.
  Future<void> _dropUnusedMedia(Set<String> used) async {
    // A damaged mural and the accounts archived on this device still need
    // their photos. Reading the keys as text also works on broken JSON.
    final kept = {...used};
    for (final key in prefs.getKeys()) {
      if (key != '$muralKey.recovery' && !key.startsWith('firebase.account.')) {
        continue;
      }
      final text = prefs.get(key);
      if (text is String) {
        kept.addAll(_mediaKeys.allMatches(text).map((m) => m[0]!));
      }
    }
    for (final key in vault.keys.toList()) {
      if (key.startsWith('bloc.media.') && !kept.contains(key)) {
        await vault.remove(key);
      }
    }
  }

  static final _mediaKeys = RegExp(r'bloc\.media\.[a-z0-9-]+');

  Future<void> _writeMural(Map<String, String> media, String manifest) async {
    for (final file in media.entries) {
      if (vault.read(file.key) == null) await vault.write(file.key, file.value);
    }
    if (prefs.getString(muralKey) != manifest &&
        !await prefs.setString(muralKey, manifest)) {
      throw StateError('mural');
    }
  }

  /// Receipts only matter while something can still ask for them: the current
  /// Wordlady round, a casino purchase left half way. Older ones made the
  /// synced save grow forever.
  void _trimReceipts() {
    void keepLast(Set<String> from, String prefix, int keep) {
      final found = from.where((id) => id.startsWith(prefix)).toList();
      from.removeAll(found.take(max(0, found.length - keep)));
    }

    // At most five hints per round, so this covers the last two.
    keepLast(_gameRewards, 'wordle.hint:', 10);
    keepLast(_gameRewards, 'chips:', 5);
    keepLast(_wordleRewards, '', 5);
    while (_footballClaims.length > 3) {
      _footballClaims.remove(_footballClaims.keys.first);
    }
  }

  /// [progress] is false for changes that only touch the mural, so receiving
  /// a note does not rewrite cards, coins and games.
  Future<void> save({bool mural = true, bool progress = true}) {
    final writeProgress = progress || _legacyMural;
    final media = <String, String>{};
    final manifest = mural || _legacyMural
        ? jsonEncode({
            'notes': notes
                .map(
                  (n) => n._localJson(
                    media,
                    pending: _dirtyNotes.contains(n.cloudId),
                  ),
                )
                .toList(),
            'dirtyNotes': _dirtyNotes.toList(),
            'fields': _noteFields.map((k, v) => MapEntry(k, v.toList())),
          })
        : null;
    final snapshot = !writeProgress
        ? null
        : jsonEncode({
            'coins': coins,
            'mzCoinsClaimed': _mzCoinsClaimed,
            'catCare': catCare.toJson(),
            'wordleRewards': _wordleRewards.toList(),
            'gameRewards': _gameRewards.toList(),
            'sweetClaim': {
              'id': _sweetClaim.id,
              'blasts': _sweetClaim.blasts,
              'won': _sweetClaim.won,
            },
            'bomberClaim': {
              'id': _bomberClaim.id,
              'coins': _bomberClaim.coins,
              'won': _bomberClaim.won,
              'wins': _bomberClaim.wins,
            },
            'daily': _daily.toJson(),
            'catnip': {'day': _catnipDay, 'growth': _catnip},
            'best': best,
            'lastOpenedCardId': ?lastOpenedCardId,
            'packsSinceLegendary': packsSinceLegendary,
            'lastDiscountPackDay': lastDiscountPackDay,
            'dailyPacksOpened': dailyPacksOpened,
            'footballGoals': footballGoals,
            'footballBestStreak': footballBestStreak,
            'footballClaims': _footballClaims,
            'cardVariants': cardVariants,
            'tradeReceipts': _tradeReceipts,
            'cards': cards.map((k, v) => MapEntry('$k', v)),
            'rarities': rarities.map((k, v) => MapEntry('$k', v.index)),
            'cardOpeners': cardOpeners.map((k, v) => MapEntry('$k', v)),
            'cardCollections': cardCollections.map((k, v) => MapEntry('$k', v)),
            'game': game.toJson(),
          });
    _pending = _pending.then((_) async {
      final before = (saveError, muralError);
      try {
        await _writeRecoveryCopy();
        if (manifest != null) {
          try {
            await _writeMural(media, manifest);
            muralError = null;
          } catch (_) {
            // Old saves hold the notes inside the progress: replacing it now
            // would lose them.
            if (_legacyMural) rethrow;
            await _reloadPrefs();
            muralError =
                'No se pudo guardar una nota o foto en este dispositivo. Libera espacio e inténtalo otra vez.';
          }
        }
        if (snapshot != null && !await prefs.setString('rincon.v1', snapshot)) {
          throw StateError('save');
        }
        if (manifest != null && muralError == null) {
          await _dropUnusedMedia(media.keys.toSet());
          _legacyMural = false;
        }
        // Saving a note says nothing about coins that failed to save before.
        if (snapshot != null) saveError = null;
      } catch (_) {
        await _reloadPrefs();
        saveError =
            'No se pudo guardar. Mantén la app abierta e inténtalo otra vez.';
      }
      // The change itself was announced below; only a new result matters here.
      if (before != (saveError, muralError)) notifyListeners();
    });
    notifyListeners();
    return _pending;
  }

  Future<void> _reloadPrefs() async {
    try {
      await prefs.reload();
    } catch (_) {}
  }

  Future<bool> buyWordleHint(String roundId, int position) =>
      debitOnce('wordle.hint:$roundId:$position', 50);

  static const wordleCoins = 100, wordleDailyCoins = 150;
  Future<void> rewardWordle(String roundId, {bool daily = false}) async {
    if (!_wordleRewards.add(roundId)) return;
    _trimReceipts();
    coins += daily ? wordleDailyCoins : wordleCoins;
    _advance(DailyGoal.words, 1);
    await save(mural: false);
  }

  /// Coins from runs that are never restored (Ascenso and Miau Invaders).
  /// [goal] counts [steps] towards today's missions.
  Future<void> collectLeapCoins(
    int amount, {
    DailyGoal? goal,
    int? steps,
  }) async {
    if (amount <= 0) return;
    coins += amount;
    if (goal != null) _advance(goal, steps ?? amount);
    await save(mural: false);
  }

  /// Persisted claim IDs prevent a restored result from paying twice.
  Future<void> rewardGameCoins(String claimId, int amount) async {
    if (amount <= 0) return;
    if (_gameRewards.add(claimId)) {
      coins += amount;
    } else if (saveError == null) {
      return;
    }
    await save(mural: false);
  }

  static const sweetBlastCoins = 5, sweetWinCoins = 100;

  /// Folds the receipts of older versions into one claim: they are kept in
  /// payment order, so the last one belongs to the board still being played.
  void _restoreSweetClaim(Object? saved) {
    if (saved case {
      'id': final String id,
      'blasts': final int blasts,
      'won': final bool won,
    } when blasts >= 0) {
      _sweetClaim = (id: id, blasts: blasts, won: won);
    }
    final receipt = RegExp(r'^sweet:(.+):(?:blast:(\d+)|win)$');
    _gameRewards.removeWhere((entry) {
      final match = receipt.firstMatch(entry);
      if (match == null) return false;
      final id = match[1]!, blast = match[2];
      final same = _sweetClaim.id == id;
      _sweetClaim = (
        id: id,
        blasts: max(
          same ? _sweetClaim.blasts : 0,
          int.tryParse(blast ?? '') ?? 0,
        ),
        won: same && _sweetClaim.won || blast == null,
      );
      return true;
    });
  }

  /// Pays what a Candy board earned since the last call, with a single save.
  /// [paidBlasts] is what the board itself remembers as already paid.
  Future<void> rewardSweet(
    String gameId, {
    required int blasts,
    required bool won,
    int paidBlasts = 0,
  }) async {
    if (_sweetClaim.id != gameId) {
      _sweetClaim = (id: gameId, blasts: max(0, paidBlasts), won: false);
    }
    final newBlasts = max(0, blasts - _sweetClaim.blasts);
    final winDue = won && !_sweetClaim.won;
    if (newBlasts == 0 && !winDue && saveError == null) return;
    coins += newBlasts * sweetBlastCoins + (winDue ? sweetWinCoins : 0);
    _advance(DailyGoal.blasts, newBlasts);
    _sweetClaim = (
      id: gameId,
      blasts: _sweetClaim.blasts + newBlasts,
      won: _sweetClaim.won || won,
    );
    await save(mural: false);
    if (saveError != null) throw StateError(saveError!);
  }

  static const bomberWinCoins = 150;

  /// Folds the per-coin receipts of older versions into one claim plus the
  /// number of wins, which feeds the ranking and two achievements.
  void _restoreBomberClaim(Object? saved) {
    if (saved case {
      'id': final String id,
      'coins': final int coins,
      'won': final bool won,
      'wins': final int wins,
    } when coins >= 0 && wins >= 0) {
      _bomberClaim = (id: id, coins: coins, won: won, wins: wins);
    }
    final receipt = RegExp(r'^bomber:(.+):[^:]+:(?:coin:(\d+)|win)$');
    _gameRewards.removeWhere((entry) {
      final match = receipt.firstMatch(entry);
      if (match == null) return false;
      final id = match[1]!, coin = match[2];
      final same = _bomberClaim.id == id;
      _bomberClaim = (
        id: id,
        coins: max(
          same ? _bomberClaim.coins : 0,
          int.tryParse(coin ?? '') ?? 0,
        ),
        won: same && _bomberClaim.won || coin == null,
        wins: _bomberClaim.wins + (coin == null ? 1 : 0),
      );
      return true;
    });
  }

  /// Pays what a match earned since the last call. [coins] is its running total.
  Future<void> rewardBomber(
    String matchId, {
    required int coins,
    required bool won,
    int winCoins = bomberWinCoins,
  }) async {
    final same = _bomberClaim.id == matchId,
        paid = same ? _bomberClaim.coins : 0,
        winDue = won && !(same && _bomberClaim.won);
    if (coins <= paid && !winDue && saveError == null) return;
    this.coins += max(0, coins - paid) + (winDue ? winCoins : 0);
    if (winDue) _advance(DailyGoal.arena, 1);
    _bomberClaim = (
      id: matchId,
      coins: max(coins, paid),
      won: won || same && _bomberClaim.won,
      wins: _bomberClaim.wins + (winDue ? 1 : 0),
    );
    await save(mural: false);
  }

  /// Cumulative durable entitlement from Marus; repeated transfers pay no extra.
  Future<void> rewardMarusCoins(int earned, {int defeats = 0}) async {
    final delta = max(0, earned - _mzCoinsClaimed);
    if (delta == 0 && saveError == null) return;
    coins += delta;
    if (delta > 0) _advance(DailyGoal.zombies, defeats);
    _mzCoinsClaimed = max(_mzCoinsClaimed, earned);
    await save(mural: false);
    if (saveError != null) throw StateError(saveError!);
  }

  /// A plain goal, and what the golden target adds to it.
  static const footballGoalCoins = 25, footballTargetCoins = 15;
  Future<void> recordFootballGoal(
    String claimId,
    int streak, {
    int reward = footballGoalCoins,
  }) async {
    final separator = claimId.lastIndexOf(':');
    if (separator <= 0) return;
    final session = claimId.substring(0, separator);
    final attempt = int.tryParse(claimId.substring(separator + 1));
    if (attempt == null || attempt <= (_footballClaims[session] ?? 0)) return;
    // One high-water mark per run, rather than an ever-growing ID per goal.
    _footballClaims[session] = attempt;
    _trimReceipts();
    coins += reward.clamp(0, footballGoalCoins + footballTargetCoins);
    _advance(DailyGoal.goals, 1);
    footballGoals++;
    footballBestStreak = max(footballBestStreak, streak);
    await save(mural: false);
  }

  bool place(int x, int y) {
    final earned = game.place(x, y);
    if (earned == null) return false;
    coins += earned;
    if (game.score > best) game.beaten = true;
    best = max(best, game.score);
    _advance(DailyGoal.lines, game.lastClearedCount);
    // El récord sale con la sincronización, no en cada pieza.
    save(mural: false);
    return true;
  }

  int? openPack({
    Random? random,
    required CatKind opener,
    String collectionId = anniversaryCollectionId,
    DateTime? now,
  }) => _openPack(
    random: random,
    opener: opener,
    collectionId: collectionId,
    now: now,
  );

  List<PackResult> openTenPacks({
    Random? random,
    required CatKind opener,
    String collectionId = anniversaryCollectionId,
    DateTime? now,
  }) {
    final day = now ?? DateTime.now();
    if (coins < tenPackPriceAt(day) ||
        cardsForCollection(collectionId).isEmpty) {
      return const [];
    }
    final generator = random ?? Random();
    final results = <PackResult>[];
    for (var i = 0; i < 10; i++) {
      final cat = i.isEven
          ? opener
          : opener == CatKind.maru
          ? CatKind.lady
          : CatKind.maru;
      final id = _openPack(
        random: generator,
        opener: cat,
        collectionId: collectionId,
        now: day,
        persist: false,
      )!;
      results.add(PackResult(id, lastOpenedRarity, lastOpenedFinish, cat));
    }
    save(mural: false);
    return List.unmodifiable(results);
  }

  int? openCelestialPack({
    Random? random,
    required CatKind opener,
    String collectionId = anniversaryCollectionId,
  }) {
    final pool = cardsForCollection(
      collectionId,
    ).where(isCelestialCard).toList();
    if (coins < celestialPackPrice || pool.isEmpty) return null;
    final generator = random ?? Random();
    final id = pool[generator.nextInt(pool.length)];
    final finishRoll = generator.nextInt(100);
    lastOpenedRarity = CardRarity.celestial;
    lastOpenedFinish = finishRoll < 5
        ? CardFinish.gold
        : finishRoll < 20
        ? CardFinish.silver
        : CardFinish.normal;
    coins -= celestialPackPrice;
    // This separate purchase preserves normal prices and their pity counter.
    _addOpenedCard(id, opener, collectionId);
    save(mural: false);
    return id;
  }

  int? _openPack({
    Random? random,
    required CatKind opener,
    required String collectionId,
    DateTime? now,
    bool persist = true,
  }) {
    final day = now ?? DateTime.now();
    final price = packPriceAt(day);
    if (coins < price) return null;
    final generator = random ?? Random();
    final catalog = cardsForCollection(collectionId);
    if (catalog.isEmpty) return null;
    final roll = generator.nextInt(100);
    final celestial = roll == 0 && catalog.any(isCelestialCard);
    final pool = catalog
        .where((id) => isCelestialCard(id) == celestial)
        .toList();
    final id = pool[generator.nextInt(pool.length)];
    lastOpenedRarity = celestial
        ? CardRarity.celestial
        : roll < 2
        ? CardRarity.mythic
        // The 25th promises legendary or better: luck above it still counts.
        : packsSinceLegendary >= 24 || roll < 6
        ? CardRarity.legendary
        : roll < 18
        ? CardRarity.epic
        : roll < 38
        ? CardRarity.rare
        : roll < 65
        ? CardRarity.uncommon
        : CardRarity.common;
    packsSinceLegendary = lastOpenedRarity.rank >= CardRarity.legendary.rank
        ? 0
        : packsSinceLegendary + 1;
    final finishRoll = generator.nextInt(100);
    lastOpenedFinish = finishRoll < 5
        ? CardFinish.gold
        : finishRoll < 20
        ? CardFinish.silver
        : CardFinish.normal;
    coins -= price;
    dailyPacksOpened =
        (lastDiscountPackDay == _packDay(day) ? dailyPacksOpened + 1 : 1).clamp(
          0,
          10,
        );
    lastDiscountPackDay = _packDay(day);
    _addOpenedCard(id, opener, collectionId);
    if (persist) save(mural: false);
    return id;
  }

  void _addOpenedCard(int id, CatKind opener, String collectionId) {
    _advance(DailyGoal.packs, 1);
    lastOpenedCardId = id;
    final variant = '$id:${lastOpenedRarity.name}:${lastOpenedFinish.name}';
    cardVariants[variant] = (cardVariants[variant] ?? 0) + 1;
    cards[id] = (cards[id] ?? 0) + 1;
    cardOpeners.putIfAbsent(id, () => opener.index);
    cardCollections.putIfAbsent(id, () => collectionId);
    if (!rarities.containsKey(id) ||
        lastOpenedRarity.rank > rarities[id]!.rank) {
      rarities[id] = lastOpenedRarity;
    }
  }

  static int recycleCoins(CardRarity rarity) => switch (rarity) {
    CardRarity.common => 3,
    CardRarity.uncommon => 5,
    CardRarity.rare => 8,
    CardRarity.epic => 12,
    CardRarity.legendary => 20,
    CardRarity.mythic => 40,
    CardRarity.celestial => 500,
  };

  /// Extra plain copies, by variant. The best copy of each card stays, and a
  /// foil is never offered.
  Map<String, int> get recyclable {
    final extras = <String, int>{};
    for (final id in cards.keys) {
      final variants = variantsFor(id);
      if ((cards[id] ?? 0) < 2 || variants.isEmpty) continue;
      int worth(String key) {
        final parts = key.split(':');
        return CardRarity.values.byName(parts[1]).rank * 10 +
            CardFinish.values.byName(parts[2]).index;
      }

      final keep = variants.reduce((a, b) => worth(b) > worth(a) ? b : a);
      for (final key in variants) {
        if (!key.endsWith(':normal')) continue;
        final spare = cardVariants[key]! - (key == keep ? 1 : 0);
        if (spare > 0) extras[key] = spare;
      }
    }
    return extras;
  }

  static int recycleValue(Map<String, int> extras) => extras.entries.fold(
    0,
    (sum, e) =>
        sum +
        e.value * recycleCoins(CardRarity.values.byName(e.key.split(':')[1])),
  );

  /// Swaps [extras] for coins. Copies that are gone or not spare do not pay.
  Future<int> recycle(Map<String, int> extras) async {
    final spare = recyclable;
    final taken = {
      for (final e in extras.entries)
        if (min(e.value, spare[e.key] ?? 0) case final int n when n > 0)
          e.key: n,
    };
    if (taken.isEmpty) return 0;
    for (final e in taken.entries) {
      final left = cardVariants[e.key]! - e.value;
      left == 0 ? cardVariants.remove(e.key) : cardVariants[e.key] = left;
      final id = int.parse(e.key.split(':').first);
      cards[id] = cards[id]! - e.value;
    }
    final paid = recycleValue(taken);
    coins += paid;
    await save(mural: false);
    return paid;
  }

  /// Pins a line on Nuestro bloc, for the results worth keeping.
  Future<void> keepMoment(String text) => pinNote(newNote(text));

  void newGame() {
    game = BlockGame();
    save(mural: false);
  }

  void selectPiece(int index) {
    game.selected = index;
    notifyListeners();
  }

  @override
  void dispose() {
    _noteRetry?.cancel();
    _notesSubscription?.cancel();
    cloud.dispose();
    catCare.dispose();
    super.dispose();
  }
}
