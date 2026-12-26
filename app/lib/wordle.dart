import 'dart:async';
import 'paw_background.dart';
import 'christmas_decor.dart';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'cat_character.dart';
import 'store.dart';
import 'game_audio.dart';
import 'audio_settings_panel.dart';
import 'coin_badge.dart';
import 'game_pause_sheet.dart';
import 'wordle_entry.dart';
import 'game_result.dart';
import 'motion_accents.dart';
import 'opening_bag.dart';

// Accents are omitted for typing; Ñ remains a separate letter.
const _words = <String>[
  'GATOS',
  'PATAS',
  'MIMOS',
  'JUGAR',
  'AMIGA',
  'AMIGO',
  'BESOS',
  'FELIZ',
  'DULCE',
  'NUBES',
  'LUNAS',
  'SOLAR',
  'PLAYA',
  'CAMPO',
  'VERDE',
  'ROSAS',
  'FLORA',
  'ARBOL',
  'FRUTA',
  'FRESA',
  'MANGO',
  'LIMON',
  'MELON',
  'PERAS',
  'QUESO',
  'CREMA',
  'LECHE',
  'PLATO',
  'TAZAS',
  'HORNO',
  'FUEGO',
  'AGUAS',
  'NIEVE',
  'BRISA',
  'CALOR',
  'RELOJ',
  'LIBRO',
  'PAPEL',
  'NOTAS',
  'LAPIZ',
  'LETRA',
  'FRASE',
  'CANTO',
  'BAILE',
  'PIANO',
  'RADIO',
  'RITMO',
  'PASOS',
  'SALTO',
  'CORRE',
  'RATON',
  'PERRO',
  'CABRA',
  'TIGRE',
  'CEBRA',
  'OVEJA',
  'MOSCA',
  'ABEJA',
  'PECES',
  'PLUMA',
  'NIDOS',
  'COLAS',
  'GARZA',
  'BUHOS',
  'SELVA',
  'MONTE',
  'VALLE',
  'CUEVA',
  'PISTA',
  'CALLE',
  'CASAS',
  'TECHO',
  'SILLA',
  'MESAS',
  'COCHE',
  'BARCO',
  'AVION',
  'VIAJE',
  'MAPAS',
  'NORTE',
  'SURCO',
  'SUEÑO',
  'NIÑOS',
  'NIÑAS',
  'AÑEJO',
  'MAÑAS',
  'SEÑAL',
  'DUEÑO',
  'PAÑOS',
  'BAÑOS',
  'CIELO',
  'MUNDO',
  'HOGAR',
  'NOCHE',
  'TARDE',
  'ENERO',
  'MARZO',
  'ABRIL',
  'JUNIO',
  'JULIO',
  'SALUD',
  'MAGIA',
  'CALMA',
  'GANAS',
  'RISAS',
  'IDEAS',
  'UNION',
  'CERCA',
  'LEJOS',
  'NUEVO',
  'VIEJO',
  'LARGO',
  'CORTO',
  'ANCHO',
  'SUAVE',
  'BELLO',
  'LINDA',
  'LINDO',
  'BUENO',
  'BUENA',
  'LISTO',
  'LISTA',
  'LENTO',
  'RUBIO',
  'NEGRO',
  'BLUSA',
  'FALDA',
  'BOTAS',
  'GORRO',
  'BOLSA',
  'CAJAS',
  'SOBRE',
  'CARTA',
  'MONOS',
  'REINA',
  'REYES',
  'TORRE',
  'METRO',
  'CINCO',
  'SIETE',
  'NUEVE',
  'DOBLE',
  'MITAD',
  'PRIMO',
  'PRIMA',
  'MADRE',
  'PADRE',
  'PUNTO',
  'LINEA',
  'BORDE',
  'FORMA',
  'COLOR',
  'GRANO',
  'TRIGO',
  'ARROZ',
  'PASTA',
  'PANES',
  'SOPAS',
  'HUEVO',
  'POLLO',
  'CARNE',
  'SALSA',
  'ROCAS',
  'ARENA',
  'OLIVA',
  'PINOS',
  'RAMAS',
  'HOJAS',
  'BROTE',
];

/// Common words, all of them in the validation dictionary.
final _moreWords =
    ('ABAJO ABRIR ACERO ACIDO ACTOR AGUJA AHORA AJENO ALBUM ALDEA ALGAS '
            'ALMAS ALTAR ALTOS AMADO ANCLA ANDEN ANGEL ANIMO ANTES APOYO ARCOS '
            'ARDOR ARPON ASADO ASTRO ATLAS ATRAS AUTOR AUTOS AVENA AVISO AYUDA '
            'BALDE BALSA BANCO BANDA BARBA BARRO BASES BATIR BEBER BEBES BELLA '
            'BESAR BICHO BINGO BOCAS BOLAS BOLSO BOMBA BOTIN BOTON BRAVO BRAZO '
            'BREVE BRUJA BRUMA BURRO BUZON CABLE CACAO CAFES CAIDA CALDO CAMAS '
            'CANAL CANOA CARAS CAROS CARRO CAUSA CEDRO CEJAS CELDA CERDO CERRO '
            'CESTA CESTO CHAPA CHICA CHICO CHILE CICLO CINTA CIRCO CISNE CITAS '
            'CLARO CLASE CLAVE CLIMA CLIPS COBRE COCOS CODOS COFRE COMER COMIC '
            'COPAS CORAL COROS CORTE COSAS COSTA CREAR CROMO CRUCE CUERO CUNAS '
            'CURSO CURVA DAMAS DANZA DATOS DEDOS DESEO DIETA DISCO DIVAN DOLOR '
            'DUCHA DUDAS DUNAS EBANO ELLAS ELLOS ENTRE EPOCA ERIZO ERROR ETAPA '
            'EXITO FALLO FALTA FAROL FAROS FAVOR FECHA FERIA FIBRA FICHA FIDEO '
            'FILAS FINAL FINCA FLOTA FLUJO FOCAS FONDO FOTOS FRENO FRIOS FUERA '
            'FUNDA GALLO GANAR GANSO GESTO GIRAR GIROS GLOBO GOLPE GOMAS GOTAS '
            'GRADO GRAPA GRASA GRITO GRUPO GRUTA GUIAS GUION GUISO GUSTO HABAS '
            'HACER HACHA HADAS HASTA HELAR HEROE HIELO HIENA HIGOS HIJOS HILOS '
            'HIMNO HONGO HONOR HORAS HOTEL HUECO HUESO HUMOR HUMOS IGUAL ISLAS '
            'JABON JAMON JARRA JAULA JOVEN JOYAS JUEGO JUGOS JUNTO JUSTO LABIO '
            'LANAS LANZA LARVA LATAS LAVAR LAZOS LEGAL LENTE LEYES LIBRE LIGAS '
            'LIRIO LISOS LLAMA LLAVE LLENO LOCAL LOMAS LOROS LUCES LUGAR LUNAR '
            'LUNES MANOS MANSO MANTA MARCA MARCO MAREA MASAS MAYOR MAZOS MECHA '
            'MEDIA MEDIO MEJOR MENOR MENOS MENTA METAL METAS METER MICRO MIEDO '
            'MIMAR MIRAR MISMO MITOS MIXTO MODAS MOLDE MOMIA MONJE MORAS MORSA '
            'MOTOR MOTOS MOVIL MUELA MUJER MURAL MUSEO MUSGO NACER NADAR NARIZ '
            'NATAL NAVES NIETA NIETO NOBLE NOTAR NOVIA NOVIO NUNCA OASIS OBRAS '
            'OCASO OLLAS ONDAS OPERA ORDEN OREJA ORUGA OSTRA OTOÑO OTROS OVALO '
            'PAJAR PALAS PALCO PALMA PALOS PANAL PANDA PARED PARRA PARTE PASEO '
            'PASTO PATIO PATOS PAUSA PAVOS PECAS PECHO PEDAL PEDIR PEINE PELAR '
            'PELOS PERLA PESAS PESCA PIEZA PILAS PINTA PINZA PIPAS PIÑAS PLANO '
            'PLAZA PLAZO PLENO PODER POEMA POETA POLAR POLEN POLVO PONER POSTE '
            'POZOS PRADO PRESA PRISA PULPO PUMAS QUENA RADAR RAMPA RANAS RAROS '
            'RASGO RAYAS RAYOS RAZON RECTO REDES REGLA REINO REMAR REMOS RENOS '
            'RENTA RESTO RETOS REZAR RIEGO RIZOS ROBLE ROBOT RODEO ROJOS ROLLO '
            'ROMBO RONDA ROPAS RUEDA RUGIR RUIDO RUMBO RUTAS SABER SABIO SABOR '
            'SACOS SALAS SALIR SALON SANOS SAUCE SECOS SEDAS SELLO SERIE SETAS '
            'SEÑOR SIDRA SIGLO SIGNO SITIO SOCIO SOFAS SOLOS SOMOS SONAR SUBIR '
            'SUCIO SUDOR SUELO SUERO SUEÑA SUMAS TALCO TALLA TALLO TANGO TAPAS '
            'TARRO TECLA TEJER TELAR TEMAS TEMOR TENIS TENOR TEXTO TIBIO TINTA '
            'TIRAS TOCAR TODOS TOMAR TONOS TOQUE TORTA TOSCO TOTAL TRAJE TRAMO '
            'TRAPO TRATO TRIBU TRONO TROZO TRUCO TUNEL TURNO UNICO UNIDO USUAL '
            'VACAS VACIO VAGON VALOR VAPOR VASOS VECES VELAS VELOZ VENDA VENIR '
            'VENTA VERSO VIDAS VIDEO VIRUS VISTA VIVIR VIVOS VOCAL VOCES VOLAR '
            'VUELO YATES YEMAS YERNO YOGUR ZANJA ZORRO ZURDO ')
        .trim()
        .split(' ');

/// Chilean words that can be the answer, with what they mean.
const _chileanWords = {
  'PALTA': 'El fruto verde de la once: aguacate en otros países.',
  'FOMES': 'Sin gracia, aburridos.',
  'BACAN': 'Muy bueno, estupendo.',
  'GUATA': 'La barriga.',
  'LUCAS': 'Billetes de mil pesos.',
  'PISCO': 'El aguardiente de uva del Norte Chico.',
  'CHATO': 'Aburrido, harto de algo.',
  'PIOLA': 'Tranquilo, sin llamar la atención.',
  'PEGAS': 'Trabajos.',
  'CABRO': 'Niño o joven.',
  'CHALA': 'Sandalia.',
  'CUECA': 'El baile nacional.',
  'PEUCO': 'Un ave rapaz de los campos chilenos.',
  'CHUPE': 'Guiso cremoso con pan y queso, como el de jaiba.',
  'YAPAS': 'Lo que se da de regalo al comprar.',
  'BOLDO': 'Árbol cuyas hojas se toman en agüita.',
  'CABRA': 'Niña o joven.',
  'CACHO': 'Un problema, un lío: «qué cacho».',
  'CHAPE': 'Trenza del pelo.',
  'CHELA': 'Cerveza.',
  'CHIVA': 'Una excusa o una mentira.',
  'CHORO': 'Un marisco; también algo entretenido o alguien atrevido.',
  'CHURU': 'La golosina cremosa que vuelve locos a Maru y Lady.',
  'CHUTA': '¡Ups! Lo que se dice cuando algo sale mal.',
  'CLETA': 'Bicicleta.',
  'COMBO': 'Un puñetazo.',
  'CUCHO': 'Gato, michi.',
  'CUICO': 'Persona de plata o que lo aparenta.',
  'DEGUS': 'Roedores chilenos de cola con pincel.',
  'DIUCA': 'Pajarito gris que canta al amanecer.',
  'ERIZO': 'Marisco de lenguas amarillas que se come con limón.',
  'FONDA': 'Local de comida y baile para el Dieciocho.',
  'GALLO': 'Un tipo, una persona cualquiera.',
  'GAMBA': 'Cien pesos.',
  'GUIÑA':
      'El gato silvestre más chico de América; vive en los bosques del sur.',
  'HUASO': 'El jinete y campesino de la zona central.',
  'HUIRO': 'Alga de las playas chilenas.',
  'JAIBA': 'Cangrejo; rica en pastel.',
  'JOTES': 'Aves carroñeras; también galanes insistentes.',
  'LACHO': 'Enamorado, coqueto.',
  'LATAS': 'Aburrimientos: «qué lata».',
  'LESOS': 'Tontos, distraídos.',
  'LITRE': 'Árbol que da alergia si no lo saludas.',
  'LOCOS': 'Marisco chileno que se come con mayonesa.',
  'LOICA': 'Pájaro de pecho rojo.',
  'LUCHE': 'Alga comestible; también el juego de saltar en casilleros.',
  'MACHA': 'Marisco que se sirve a la parmesana.',
  'MALON': 'Fiesta donde cada uno lleva algo.',
  'MANTA': 'La prenda que usa el huaso sobre los hombros.',
  'MAQUI': 'Fruto morado del sur que tiñe la lengua.',
  'MICHI': 'Gatito. En esta casa, Maru y Lady.',
  'MICRO': 'El bus de la ciudad.',
  'MOTES': 'Granos de trigo pelados; van con huesillos.',
  'MURTA': 'Fruto rojo y aromático del sur; ideal para mermelada.',
  'NALCA': 'Planta de hojas gigantes; su tallo se come con sal.',
  'ONCES': 'La comida de la tarde, con pan y té.',
  'PAILA': 'Fuente donde llegan los huevos o el marisco caliente.',
  'PALOS': 'Millones de pesos.',
  'PATAS': 'Descaro: «qué patas».',
  'PEBRE': 'Salsa de cilantro, cebolla y ají para el pan.',
  'PENCA': 'Malo, de poca gracia.',
  'PEUMO': 'Árbol nativo de frutos rojos.',
  'PIURE': 'Marisco rojo de sabor fuerte.',
  'PLATA': 'Dinero.',
  'PUCHA': '¡Qué pena! Se dice cuando algo no resulta.',
  'PUCHO': 'Cigarrillo.',
  'PUDUS': 'Los ciervos más chicos del mundo.',
  'QUILA': 'Caña enredada de los bosques del sur.',
  'QUINA': 'Quinientos pesos.',
  'RAULI': 'Árbol del sur de madera rojiza.',
  'RUCAS': 'Casas tradicionales mapuches.',
  'SAPOS': 'Quienes se meten en lo ajeno.',
  'SCHOP': 'Cerveza de barril.',
  'TACOS': 'Atochamientos de autos.',
  'TALLA': 'Broma, chiste rápido.',
  'TATAS': 'Los abuelos.',
  'TENCA': 'Pájaro que imita el canto de otros.',
  'TINCA': '«Me tinca»: me parece, tengo la corazonada.',
  'TOLLO': 'Mentira, cuento exagerado.',
  'TUTOS': 'Los muslos del pollo.',
  'ULMOS': 'Árboles del sur que dan una miel famosa.',
  'YUNTA': 'El amigo inseparable.',
  'ÑUBLE': 'Región de Chillán.',
};

/// How many there are to discover in Lady's notebook.
int get chileanWordCount => _chileanWords.length;
bool isChileanWord(String word) => _chileanWords.containsKey(word);

String normalizeWordle(String word) => word
    .trim()
    .toUpperCase()
    .replaceAll('Á', 'A')
    .replaceAll('É', 'E')
    .replaceAll('Í', 'I')
    .replaceAll('Ó', 'O')
    .replaceAll('Ú', 'U')
    .replaceAll('Ü', 'U');
Future<void>? _dictionaryLoad;

Future<void> _readVocabulary() async {
  // It already holds every five-letter word of both Hunspell dictionaries.
  final raw = await rootBundle.loadString('assets/wordle_expanded.txt');
  // The file is kept ready to use (a test checks it): cleaning nine thousand
  // lines here held the first frames of the game.
  _dictionary.addAll(
    const LineSplitter().convert(raw).where((word) => word.length == 5),
  );
}

final _dictionary = {
  ...wordleAnswers,
  'QUINA', 'LUCHA', 'MOTES', 'LACHO', 'ÑUBLE', //
};

// Hunspell validates guesses, but includes rare words unsuitable as answers.
// Keep the answer pool curated independently of the loaded dictionaries.
final wordleAnswers = Set<String>.unmodifiable({
  ..._words,
  ..._moreWords,
  ..._chileanWords.keys,
});

String _dayKey(DateTime now) =>
    '${now.year}-${'${now.month}'.padLeft(2, '0')}-${'${now.day}'.padLeft(2, '0')}';

/// The same word for everybody on the same date and version of the app.
String wordleDailyAnswer(DateTime now) {
  final words = wordleAnswers.toList()..sort();
  final day =
      DateTime.utc(now.year, now.month, now.day).millisecondsSinceEpoch ~/
      Duration.millisecondsPerDay;
  // A prime step visits every word before repeating one.
  return words[day * 263 % words.length];
}

/// Whether today's word was already played, won or not.
bool wordleDailyDone(SharedPreferences prefs, DateTime now) {
  try {
    final saved = jsonDecode(prefs.getString('wordle.v1') ?? '{}');
    return saved is Map && saved['dailyDone'] == _dayKey(now);
  } catch (_) {
    return false;
  }
}

/// Results since version 1.17; older wins only count in the total.
class WordleStats {
  WordleStats([Object? saved]) {
    if (saved is! Map) return;
    int read(String key) => saved[key] is int ? max(0, saved[key] as int) : 0;
    streak = read('streak');
    best = max(streak, read('best'));
    lost = read('lost');
    final list = saved['in'];
    if (list is List && list.length == 6) {
      for (var i = 0; i < 6; i++) {
        if (list[i] is int) wonIn[i] = max(0, list[i] as int);
      }
    }
  }
  int streak = 0, best = 0, lost = 0;

  /// Words found on the first try, the second...
  final wonIn = List<int>.filled(6, 0);
  int get played => lost + wonIn.reduce((a, b) => a + b);

  void add({required bool won, required int tries}) {
    if (won) {
      wonIn[tries - 1]++;
      best = max(best, ++streak);
    } else {
      lost++;
      streak = 0;
    }
  }

  Map<String, dynamic> toJson() => {
    'streak': streak,
    'best': best,
    'lost': lost,
    'in': wonIn,
  };
}

/// The squares of a round, without giving the word away.
String wordleShare(List<String> guesses, String answer, {String? day}) {
  final won = guesses.contains(answer);
  return [
    'Wordlady${day == null ? '' : ' del $day'} · ${won ? guesses.length : 'X'}/6',
    for (final guess in guesses)
      wordleMarks(guess, answer).map((m) => const ['⬜', '🟨', '🟩'][m]).join(),
  ].join('\n');
}

/// First reserve exact matches, then consume remaining copies of each letter.
List<int> wordleMarks(String guess, String answer) {
  final marks = List.filled(5, 0);
  final remaining = <String, int>{};
  for (var i = 0; i < 5; i++) {
    if (guess[i] == answer[i]) {
      marks[i] = 2;
    } else {
      remaining.update(answer[i], (n) => n + 1, ifAbsent: () => 1);
    }
  }
  for (var i = 0; i < 5; i++) {
    if (marks[i] == 2) continue;
    if ((remaining[guess[i]] ?? 0) > 0) {
      marks[i] = 1;
      remaining[guess[i]] = remaining[guess[i]]! - 1;
    }
  }
  return marks;
}

class WordleScreen extends StatefulWidget {
  final GameStore store;
  const WordleScreen({super.key, required this.store});
  @override
  State<WordleScreen> createState() => _WordleScreenState();
}

class _WordleScreenState extends State<WordleScreen>
    with TickerProviderStateMixin {
  final _focus = FocusNode();
  late final AnimationController _reaction;
  String _mood = 'idle';
  bool _loading = true;
  String? _dictionaryError;
  String _roundId = DateTime.now().microsecondsSinceEpoch.toString();
  List<int> _hints = [];
  String _hintDay = '';
  int _hintsUsed = 0;
  String get _today {
    final now = widget.store.clock();
    return '${now.year}-${now.month}-${now.day}';
  }

  late final OpeningBag<String> _bag = OpeningBag(
    wordleAnswers.toList(),
    prefs: widget.store.prefs,
    key: 'wordle.bag',
  );

  /// Date of the daily word on the board; null in a free round.
  String? _dailyDay;

  /// The free round that waits while the daily word is played.
  Map<String, dynamic>? _parked;
  String? _dailyDone;
  WordleStats _stats = WordleStats();
  bool get _dailyPending =>
      _dailyDay == null && _dailyDone != _dayKey(widget.store.clock());
  int get _reward =>
      _dailyDay == null ? GameStore.wordleCoins : GameStore.wordleDailyCoins;

  int get _remainingHints => _hintDay == _today ? 2 - _hintsUsed : 2;
  late String _answer;
  List<String> _guesses = [];
  WordleEntry _entry = WordleEntry();
  bool _hintBusy = false, _resultShown = false;
  late final AnimationController _flight;
  final _stageKey = GlobalKey();
  final _ladyKey = GlobalKey();
  final _tiles = List.generate(30, (_) => GlobalKey());
  Offset? _from, _to;
  int? _flyingIndex;
  String _message = 'Maru y Lady te acompañan: ¡encuentra la palabra!';
  int _wins = 0;

  /// Chilean words written or revealed so far.
  final Set<String> _notebook = {};

  /// Turns the squares of the last guess, one after another.
  late final AnimationController _flip;

  /// What the color says, in words, for whoever cannot see it.
  String _tileLabel(int row, int col, {required bool turned}) {
    final place = 'Fila ${row + 1}, letra ${col + 1}';
    if (row < _guesses.length) {
      final letter = _guesses[row][col];
      if (!turned) return '$place: $letter';
      return '$place: $letter, ${const ['no está', 'está en otro lugar', 'correcta'][wordleMarks(_guesses[row], _answer)[col]]}';
    }
    if (row > _guesses.length) return '$place: vacía';
    final letter = _entry.cells[col];
    if (letter.isEmpty) return '$place: vacía';
    return _entry.locked.contains(col)
        ? '$place: $letter, fijada por Lady'
        : '$place: $letter';
  }

  double _turn(int row, int col) =>
      row != _guesses.length - 1 || !_flip.isAnimating
      ? 1
      : (_flip.value * 9 - col * 1.25).clamp(0.0, 4.0) / 4;

  /// The letter just written grows for an instant; the answer passes a wave
  /// along its row once it has turned over.
  Matrix4 _joy(int row, int col) {
    if (MediaQuery.disableAnimationsOf(context)) return Matrix4.identity();
    if (row == _guesses.length - 1 && _won && _reaction.isAnimating) {
      final t = ((_reaction.value - .1 - col * .1) / .3).clamp(0.0, 1.0);
      return Matrix4.translationValues(0, -sin(t * pi) * 13, 0);
    }
    return Matrix4.identity();
  }

  bool get _won => _guesses.contains(_answer);
  bool get _finished => _won || _guesses.length == 6;

  @override
  void initState() {
    super.initState();
    _reaction = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    );
    _flip = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );
    _flip.addStatusListener((_) {
      if (mounted) setState(() {}); // The keys take their colours at the end.
    });
    _flight = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1300),
    );
    _loadDictionary();
  }

  Future<void> _loadDictionary() async {
    try {
      await (_dictionaryLoad ??= _readVocabulary());
    } catch (_) {
      _dictionaryLoad = null;
      _dictionaryError = 'No se pudo cargar el diccionario ampliado.';
    }
    if (!mounted) return;
    var restored = false;
    try {
      final raw = widget.store.prefs.getString('wordle.v1');
      if (raw != null) {
        final saved = jsonDecode(raw) as Map<String, dynamic>;
        _wins = saved['wins'] as int? ?? 0;
        _stats = WordleStats(saved['stats']);
        _dailyDone = saved['dailyDone'] as String?;
        if (saved['notebook'] case final List<dynamic> found) {
          _notebook.addAll(
            found.whereType<String>().where(_chileanWords.containsKey),
          );
        }
        final parked = saved['parked'];
        if (parked is Map<String, dynamic>) _parked = parked;
        restored = _restoreRound(saved);
      }
    } catch (_) {
      /* A damaged save starts a fresh puzzle. */
    }
    if (!restored) _startFree();
    _revealHints();
    if (_finished) _message = _result;
    _hintDay = widget.store.prefs.getString('wordle.hintDay') ?? '';
    _hintsUsed = (widget.store.prefs.getInt('wordle.hintsUsed') ?? 0).clamp(
      0,
      2,
    );
    await _save();
    if (!mounted) return;
    setState(() => _loading = false);
    if (_finished) unawaited(_showResult());
  }

  bool _dictionaryBusy = false;
  Future<void> _retryDictionary() async {
    if (_dictionaryBusy) return;
    setState(() => _dictionaryBusy = true);
    String? problem;
    try {
      await (_dictionaryLoad ??= _readVocabulary());
    } catch (_) {
      _dictionaryLoad = null;
      problem = 'Todavía no se pudo cargar el diccionario ampliado.';
    }
    if (!mounted) return;
    setState(() {
      _dictionaryBusy = false;
      _dictionaryError = problem;
    });
    _focus.requestFocus();
  }

  /// False when the round is damaged or belongs to another version.
  bool _restoreRound(Map<String, dynamic> saved) {
    try {
      final answer = saved['answer'] as String;
      final guesses = List<String>.from(saved['guesses'] as List);
      final daily = saved['daily'] as String?;
      if (!wordleAnswers.contains(answer) ||
          guesses.length > 6 ||
          // Without the long list its words cannot be checked: keep the round.
          !guesses.every(
            _dictionaryError == null
                ? _dictionary.contains
                : RegExp(r'^[A-ZÑ]{5}$').hasMatch,
          ) ||
          // Yesterday's word is over, finished or not.
          (daily != null && daily != _dayKey(widget.store.clock()))) {
        return false;
      }
      final roundId = saved['roundId'] as String?;
      final hints = List<int>.from(
        saved['hints'] as List? ?? [],
      ).where((i) => i >= 0 && i < 5).toSet().toList();
      _answer = answer;
      _guesses = guesses;
      _dailyDay = daily;
      _roundId = roundId ?? _roundId;
      _hints = hints;
      return true;
    } catch (_) {
      return false;
    }
  }

  void _startFree() {
    _flip.value = 1;
    final parked = _parked;
    _parked = null;
    if (parked != null && _restoreRound(parked) && !_finished) return;
    _answer = _bag.next();
    _guesses = [];
    _dailyDay = null;
    _roundId = DateTime.now().microsecondsSinceEpoch.toString();
    _hints = [];
  }

  void _revealHints() {
    _entry = WordleEntry();
    for (var i = 0; i < 5; i++) {
      if (widget.store.hasDebit('wordle.hint:$_roundId:$i') &&
          !_hints.contains(i)) {
        _hints.add(i);
      }
    }
    for (final i in _hints) {
      _entry.reveal(i, _answer[i]);
    }
  }

  /// Leaves the free round waiting and brings today's word.
  void _playDaily() {
    if (_loading || _hintBusy || !_dailyPending) return;
    _flip.value = 1;
    setState(() {
      _parked = _finished ? null : _round;
      _dailyDay = _dayKey(widget.store.clock());
      _answer = wordleDailyAnswer(widget.store.clock());
      _guesses = [];
      _roundId = 'daily:$_dailyDay';
      _hints = [];
      _mood = 'idle';
      _resultShown = false;
      _revealHints();
      _message = 'La palabra de hoy es la misma para los dos.';
    });
    _save();
    _focus.requestFocus();
  }

  Map<String, dynamic> get _round => {
    'answer': _answer,
    'guesses': _guesses,
    'roundId': _roundId,
    'hints': _hints,
    if (_dailyDay != null) 'daily': _dailyDay,
  };

  String get _result => _won
      ? '¡Acertaste en ${_guesses.length}/6! +$_reward monedas'
      : 'La palabra era $_answer. ¡Vamos por otra!';

  Future<void> _save() async {
    final ok = await widget.store.prefs.setString(
      'wordle.v1',
      jsonEncode({
        ..._round,
        'wins': _wins,
        'stats': _stats.toJson(),
        if (_notebook.isNotEmpty) 'notebook': _notebook.toList()..sort(),
        if (_dailyDone != null) 'dailyDone': _dailyDone,
        if (_parked != null) 'parked': _parked,
      }),
    );
    if (!ok && mounted) {
      setState(() => _message = 'No se pudo guardar la partida.');
    }
  }

  void _key(String key) {
    _focus.requestFocus();
    if (_finished || _loading || _hintBusy) return;
    // Writing goes on while the last row turns; sending first settles it.
    if (key == 'ENVIAR' && _flip.isAnimating) _flip.value = 1;
    _showRow();
    setState(() {
      if (key == '⌫') {
        _entry.delete();
      } else if (key == 'ENVIAR') {
        if (!_entry.complete) {
          _message = 'Completa las cinco letras.';
          _react('invalid');
          return;
        }
        if (!_dictionary.contains(_entry.word)) {
          _message = 'Esa palabra no está en nuestro vocabulario todavía.';
          _react('invalid');
          return;
        }
        if (_guesses.contains(_entry.word)) {
          _message = 'Esa palabra ya la probaste.';
          _react('invalid');
          return;
        }
        final marks = wordleMarks(_entry.word, _answer);
        _guesses.add(_entry.word);
        if (!MediaQuery.disableAnimationsOf(context)) _flip.forward(from: 0);
        final noted = [
          if (_chileanWords.containsKey(_entry.word) &&
              _notebook.add(_entry.word))
            _entry.word,
        ];
        _entry.clear();
        if (_won) {
          _wins++;
          widget.store.rewardWordle(_roundId, daily: _dailyDay != null);
        }
        if (_finished) {
          if (_chileanWords.containsKey(_answer) && _notebook.add(_answer)) {
            noted.add(_answer);
          }
          _stats.add(won: _won, tries: _guesses.length);
          _dailyDone = _dailyDay ?? _dailyDone;
        }
        _react(
          _won
              ? 'win'
              : marks.any((m) => m > 0)
              ? 'close'
              : 'wrong',
        );
        final note = noted.isEmpty
            ? null
            : '📖 ¡Lady anotó ${noted.join(' y ')}!';
        _message = _finished
            ? [_result, ?note].join('\n')
            : note ?? '¡Sigue las pistas de colores!';
        GameAudio.instance.play(_won ? GameSfx.reveal : GameSfx.place);
        if (_won) GameAudio.instance.play(GameSfx.kitten);
        HapticFeedback.lightImpact();
        _save();
        if (_finished) _showResult();
      } else if (!_entry.complete && RegExp(r'^[A-ZÑ]$').hasMatch(key)) {
        _entry.type(key);
      }
    });
  }

  void _newGame() {
    setState(() {
      _startFree();
      _mood = 'idle';
      _revealHints();
      _resultShown = false;
      _message = '¡Otra palabra para nuestros bigotes!';
    });
    _save();
    _focus.requestFocus();
  }

  /// On a small screen the board scrolls: it follows the row you write.
  void _showRow() =>
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToRow());

  /// True when it had to move to show the row being written.
  bool _scrollToRow() {
    if (!mounted || _finished) return false;
    final tile = _tiles[_guesses.length * 5].currentContext;
    if (tile == null) return false;
    final position = Scrollable.maybeOf(tile)?.position;
    final before = position?.pixels;
    for (final policy in [
      ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      ScrollPositionAlignmentPolicy.keepVisibleAtStart,
    ]) {
      Scrollable.ensureVisible(tile, alignmentPolicy: policy);
    }
    return position?.pixels != before;
  }

  /// Side to side while the guess is not valid.
  double get _shake => _mood == 'invalid' && _reaction.value < .3
      ? sin(_reaction.value / .3 * pi * 6) * 7 * (1 - _reaction.value / .3)
      : 0;

  void _react(String mood) {
    _mood = mood;
    if (mood == 'invalid') GameAudio.instance.play(GameSfx.error);
    if (!MediaQuery.disableAnimationsOf(context)) _reaction.forward(from: 0);
  }

  Future<void> _showResult() async {
    if (_resultShown) return;
    _resultShown = true;
    if (!MediaQuery.disableAnimationsOf(context)) {
      // The last row finishes turning before the panel covers it.
      await Future<void>.delayed(
        Duration(milliseconds: _flip.isAnimating ? 1250 : 650),
      );
    }
    if (!mounted) return;
    final next = await showGameResult(
      context,
      game: ResultTheme.wordle,
      victory: _won,
      title: _won ? '¡Palabra encontrada!' : '¡Otra palabra, michi!',
      detail: _won
          ? 'Los bigotes descifraron el misterio'
          : 'Esta vez se escondió entre las letras',
      stat: _won
          ? '${_guesses.length} de 6 intentos · +$_reward monedas'
          : 'La palabra era $_answer',
      caption: _chileanWords.containsKey(_answer)
          ? '$_answer: ${_chileanWords[_answer]}'
          : _won
          ? 'Tu recompensa está guardada. ¿Buscamos otra?'
          : 'Maru y Lady te acompañan en la próxima ronda.',
      onKeep: _won
          ? () => widget.store.keepMoment(
              '🔤 Encontramos $_answer en ${_guesses.length} de 6 intentos.',
            )
          : null,
      again: 'Otra palabra',
      word: _answer,
      objective: _CopyResult(copy: _copyResult),
    );
    if (!mounted) return;
    if (next == true) {
      _newGame();
    } else {
      Navigator.pop(context);
    }
  }

  Future<void> _hint({bool paid = false}) async {
    if (_loading || _finished || _hintBusy || (!paid && _remainingHints <= 0)) {
      return;
    }
    final candidates = List.generate(5, (i) => i)
        .where(
          (i) =>
              !_hints.contains(i) && !_guesses.any((g) => g[i] == _answer[i]),
        )
        .toList();
    if (candidates.isEmpty) {
      setState(() => _message = '¡Ya conoces todas las posiciones!');
      return;
    }
    if (paid && !await _confirmHint()) return;
    if (!mounted) return;
    setState(() => _hintBusy = true);
    final index = candidates[Random().nextInt(candidates.length)];
    if (paid && !await widget.store.buyWordleHint(_roundId, index)) {
      if (mounted) {
        setState(() {
          _hintBusy = false;
          _message = widget.store.coins < 50
              ? 'Necesitas 50 monedas para comprar una pista.'
              : 'No pudimos guardar la pista. Vuelve a intentarlo.';
        });
      }
      return;
    }
    if (!mounted) return;
    if (!paid) {
      if (_hintDay != _today) {
        _hintDay = _today;
        _hintsUsed = 0;
      }
      _hintsUsed++;
    }
    // Save the purchase and revealed position before the visual flight.
    _hints.add(index);
    await widget.store.prefs.setString('wordle.hintDay', _hintDay);
    await widget.store.prefs.setInt('wordle.hintsUsed', _hintsUsed);
    await _save();
    if (!mounted) return;
    // Lady flies to where the row ends up, not to where it was scrolled away.
    if (_scrollToRow()) await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    final stage = _stageKey.currentContext?.findRenderObject() as RenderBox?;
    final tile =
        _tiles[_guesses.length * 5 + index].currentContext?.findRenderObject()
            as RenderBox?;
    final lady = _ladyKey.currentContext?.findRenderObject() as RenderBox?;
    if (!MediaQuery.disableAnimationsOf(context) &&
        stage != null &&
        tile != null &&
        lady != null) {
      setState(() {
        _from = stage.globalToLocal(lady.localToGlobal(Offset.zero));
        _to =
            stage.globalToLocal(
              tile.localToGlobal(tile.size.center(Offset.zero)),
            ) -
            const Offset(35, 74);
        _flyingIndex = index;
      });
      GameAudio.instance.play(GameSfx.kitten);
      try {
        await _flight.forward(from: 0).orCancel;
      } on TickerCanceled {
        return;
      }
    }
    if (!mounted) return;
    setState(() {
      _entry.reveal(index, _answer[index]);
      _hintBusy = false;
      _flyingIndex = null;
      _message =
          '¡Letra fijada! Lady encontró la ${index + 1}: ${_answer[index]}.';
      _react('close');
    });
    unawaited(HapticFeedback.lightImpact());
    // The physical keyboard keeps writing after touching the button.
    _focus.requestFocus();
  }

  Future<bool> _confirmHint() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('¿Comprar una pista?'),
        content: Text(
          'Lady fija una letra por 50 monedas. Tienes ${chileanNumber(widget.store.coins)}.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('No, gracias'),
          ),
          FilledButton(
            key: const ValueKey('confirm-wordle-hint'),
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Comprar · 50'),
          ),
        ],
      ),
    );
    if (mounted) _focus.requestFocus();
    return yes == true;
  }

  Future<void> _options() async {
    if (_loading || _hintBusy) return;
    await showGameOptions(
      context,
      message: 'Tu palabra se guarda sola.',
      hint: 'Escribe con el teclado · Enter: enviar',
      onExit: () => Navigator.pop(context),
    );
    if (mounted) _focus.requestFocus();
  }

  Future<void> _showStats() async {
    await showDialog<void>(
      context: context,
      builder: (dialog) {
        final most = _stats.wonIn.reduce(max);
        return AlertDialog(
          scrollable: true,
          title: const Text('Tus palabras'),
          content: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '$_wins encontradas en total\n'
                'Racha: ${_stats.streak} · Mejor racha: ${_stats.best}',
              ),
              const SizedBox(height: 12),
              const Text(
                'En cuántos intentos',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
              for (var i = 0; i < 6; i++)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Row(
                    children: [
                      Text('${i + 1}'),
                      const SizedBox(width: 8),
                      Expanded(
                        child: LinearProgressIndicator(
                          value: most == 0 ? 0 : _stats.wonIn[i] / most,
                          minHeight: 14,
                          borderRadius: BorderRadius.circular(7),
                          color: const Color(0xff348767),
                          backgroundColor: const Color(0xffe3e8e1),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text('${_stats.wonIn[i]}'),
                    ],
                  ),
                ),
              const SizedBox(height: 14),
              OutlinedButton.icon(
                key: const ValueKey('wordle-notebook'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(48, 48),
                ),
                onPressed: () => _showNotebook(dialog),
                icon: const Icon(Icons.menu_book_rounded),
                label: Text(
                  'Cuaderno chileno de Lady · ${_notebook.length}/$chileanWordCount',
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'La racha y los intentos se cuentan desde esta versión.',
                style: Theme.of(dialog).textTheme.bodySmall,
              ),
            ],
          ),
          actions: [
            if (_finished) _CopyResult(copy: _copyResult),
            TextButton(
              onPressed: () => Navigator.pop(dialog),
              child: const Text('Cerrar'),
            ),
          ],
        );
      },
    );
    if (mounted) _focus.requestFocus();
  }

  /// The daily word, once it is no longer waiting.
  Widget _streakPill() => Container(
    key: const ValueKey('wordle-streak'),
    margin: const EdgeInsets.symmetric(vertical: 4),
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
    decoration: BoxDecoration(
      color: const Color(0xffffe3d3),
      borderRadius: BorderRadius.circular(18),
    ),
    child: Text(
      '🔥 Racha de ${_stats.streak}',
      style: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w800,
        color: Color(0xff8a3410),
      ),
    ),
  );

  Widget _dailyState() {
    final done = _dailyDone == _dayKey(widget.store.clock());
    return Container(
      key: const ValueKey('wordle-daily-state'),
      margin: const EdgeInsets.symmetric(vertical: 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: done ? const Color(0xffdcefe3) : const Color(0xfffff0cf),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Text(
        done
            ? 'Palabra del día lista · vuelve mañana'
            : 'Jugando la palabra del día',
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w800,
          color: done ? const Color(0xff1f5a43) : const Color(0xff6b4a00),
        ),
      ),
    );
  }

  Future<void> _showNotebook(BuildContext context) => showDialog<void>(
    context: context,
    builder: (dialog) {
      final words = _notebook.toList()..sort();
      return AlertDialog(
        scrollable: true,
        title: const Text('Cuaderno chileno de Lady'),
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Center(
              child: CatActor(
                cat: CatKind.lady,
                size: 92,
                showLabel: false,
                active: true,
              ),
            ),
            Text(
              words.isEmpty
                  ? 'Lady anota aquí cada chilenismo que escribas o descubras. ¡Quedan $chileanWordCount!'
                  : 'Lady lleva ${words.length} de $chileanWordCount palabras anotadas.',
              textAlign: TextAlign.center,
            ),
            for (final word in words)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text.rich(
                  TextSpan(
                    text: word,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: Color(0xff24694f),
                    ),
                    children: [
                      TextSpan(
                        text: '\n${_chileanWords[word]}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w500,
                          color: Color(0xff293f39),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            if (words.length < chileanWordCount)
              Semantics(
                label: 'Faltan ${chileanWordCount - words.length} palabras',
                excludeSemantics: true,
                child: Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (var i = words.length; i < chileanWordCount; i++)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xffeef2ea),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Text(
                            '?????',
                            style: TextStyle(
                              color: Color(0xff6f8178),
                              fontWeight: FontWeight.w800,
                              letterSpacing: 2,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Cerrar'),
          ),
        ],
      );
    },
  );

  Future<void> _copyResult() => Clipboard.setData(
    ClipboardData(text: wordleShare(_guesses, _answer, day: _dailyDay)),
  );

  Widget _hintTraveler() => IgnorePointer(
    child: AnimatedBuilder(
      animation: _flight,
      builder: (context, _) {
        final t = Curves.easeInOutCubic.transform(_flight.value);
        final arch = sin(t * pi);
        final lean = (_flyingIndex! % 3 - 1) * 16.0;
        final lift = _flyingIndex!.isEven ? 38.0 : 23.0;
        final at =
            Offset.lerp(_from!, _to!, t)! + Offset(lean * arch, -lift * arch);
        return Stack(
          children: [
            Positioned(
              left: at.dx,
              top: at.dy,
              child: SizedBox(
                width: 70,
                height: 92,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Positioned.fill(
                      child: MotionAccent(
                        progress: _flight.value,
                        motif: _flyingIndex!.isEven
                            ? MotionMotif.ribbon
                            : MotionMotif.glint,
                        color: const Color(0xff52a480),
                        origin: const Alignment(.10, .58),
                        variant: _flyingIndex!,
                      ),
                    ),
                    const CatActor(
                      cat: CatKind.lady,
                      size: 70,
                      showLabel: false,
                      active: true,
                    ),
                    Positioned(
                      bottom: 0,
                      child: Container(
                        width: 33,
                        height: 36,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: const Color(0xff348767),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.white, width: 2),
                        ),
                        child: Text(
                          _answer[_flyingIndex!],
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 25,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    ),
  );

  Widget _animatedCat(CatKind cat) => AnimatedBuilder(
    animation: _reaction,
    builder: (context, _) {
      final t = _reaction.value;
      final running =
          _reaction.isAnimating && !MediaQuery.disableAnimationsOf(context);
      final side = cat == CatKind.maru ? -1.0 : 1.0;
      final peak = running ? sin(t * pi) : 0.0;
      final wave = sin(t * pi * 4) * peak;
      final (offset, angle) = switch (_mood) {
        'win' => (
          Offset(side * 5 * peak, -16 * peak * (.65 + .35 * wave * side)),
          wave * side * .25,
        ),
        'close' => (Offset(-side * 5 * peak, -6 * peak), side * peak * .15),
        'wrong' || 'invalid' => (Offset(wave * 5, 2 * peak), wave * side * .10),
        _ => (Offset.zero, 0.0),
      };
      return Transform.translate(
        offset: offset,
        child: Transform.rotate(
          angle: angle,
          child: Stack(
            alignment: Alignment.topCenter,
            children: [
              CatActor(
                cat: cat,
                size: 58,
                action: CatAction.blocks,
                active: running && (_mood == 'win' || _mood == 'close'),
                crying: running && _mood == 'wrong',
                showLabel: false,
              ),
              if (running && (_mood == 'win' || _mood == 'close'))
                Positioned.fill(
                  child: MotionAccent(
                    progress: ((t - .18) / .82).clamp(0.0, 1.0),
                    motif: _mood == 'win' ? MotionMotif.glint : MotionMotif.paw,
                    color: const Color(0xffc68e4f),
                    origin: Alignment(.42 * side, .46),
                    variant: _guesses.length + cat.index,
                  ),
                ),
              if (running)
                Text(
                  _mood == 'win'
                      ? '✨💛'
                      : _mood == 'close'
                      ? '💡'
                      : '💭',
                  style: const TextStyle(fontSize: 16),
                ),
            ],
          ),
        ),
      );
    },
  );

  @override
  void dispose() {
    _reaction.dispose();
    _flight.dispose();
    _flip.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Wordlady'),
          actions: const [AudioSettingsButton()],
        ),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    const colors = [Color(0xff667078), Color(0xff9e6d08), Color(0xff348767)];
    final keyboard = <String, int>{};
    // Colouring the keys now would give away the squares still turning.
    for (final guess in _guesses.take(
      _guesses.length - (_flip.isAnimating ? 1 : 0),
    )) {
      final marks = wordleMarks(guess, _answer);
      for (var i = 0; i < 5; i++) {
        keyboard[guess[i]] = max(keyboard[guess[i]] ?? -1, marks[i]);
      }
    }
    return Scaffold(
      appBar: AppBar(
        title: const Text('Wordlady'),
        actions: [
          IconButton(
            key: const ValueKey('wordle-notebook-bar'),
            tooltip:
                'Cuaderno chileno: ${_notebook.length} de $chileanWordCount',
            onPressed: _loading
                ? null
                : () async {
                    await _showNotebook(context);
                    if (mounted) _focus.requestFocus();
                  },
            icon: Badge(
              isLabelVisible: _notebook.isNotEmpty,
              backgroundColor: const Color(0xff24694f),
              label: Text(
                '${_notebook.length}',
                textScaler: TextScaler.noScaling,
              ),
              child: const Icon(Icons.menu_book_rounded),
            ),
          ),
          IconButton(
            key: const ValueKey('wordle-options'),
            tooltip: 'Opciones',
            onPressed: _loading ? null : _options,
            icon: const Icon(Icons.pause_circle_outline_rounded),
          ),
          IconButton(
            key: const ValueKey('wordle-stats'),
            tooltip: 'Tus estadísticas',
            onPressed: _showStats,
            icon: const Icon(Icons.bar_chart_rounded),
          ),
          AudioSettingsButton(onClose: _focus.requestFocus),
        ],
      ),
      body: Stack(
        key: _stageKey,
        children: [
          const Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 15,
            child: IgnorePointer(
              child: ExcludeSemantics(
                child: CustomPaint(painter: ChristmasGarlandPainter(swags: 4)),
              ),
            ),
          ),
          PawBackground(
            startPalette: 2,
            child: Focus(
              focusNode: _focus,
              autofocus: true,
              onKeyEvent: (_, event) {
                if (event is KeyDownEvent &&
                    event.logicalKey == LogicalKeyboardKey.escape) {
                  _options();
                  return KeyEventResult.handled;
                }
                if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
                  return KeyEventResult.ignored;
                }
                // Copying or reloading the page is not writing a letter.
                final keys = HardwareKeyboard.instance;
                if (keys.isControlPressed ||
                    keys.isMetaPressed ||
                    keys.isAltPressed) {
                  return KeyEventResult.ignored;
                }
                if (event.logicalKey == LogicalKeyboardKey.enter ||
                    event.logicalKey == LogicalKeyboardKey.numpadEnter) {
                  _key('ENVIAR');
                } else if (event.logicalKey == LogicalKeyboardKey.backspace) {
                  _key('⌫');
                } else {
                  final letter = (event.character ?? '')
                      .toUpperCase()
                      .replaceAll('Á', 'A')
                      .replaceAll('É', 'E')
                      .replaceAll('Í', 'I')
                      .replaceAll('Ó', 'O')
                      .replaceAll('Ú', 'U')
                      .replaceAll('Ü', 'U');
                  if (!RegExp(r'^[A-ZÑ]$').hasMatch(letter)) {
                    return KeyEventResult.ignored;
                  }
                  _key(letter);
                }
                return KeyEventResult.handled;
              },
              child: SafeArea(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 520),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final tileSize = ((constraints.maxHeight - 440) / 6)
                            .clamp(32.0, 58.0);
                        return Column(
                          children: [
                            Expanded(
                              child: SingleChildScrollView(
                                padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        _animatedCat(CatKind.maru),
                                        Expanded(
                                          child: ListenableBuilder(
                                            listenable: widget.store,
                                            builder: (context, _) => CoinLabel(
                                              '${_dailyDay == null ? '5 letras · 6 intentos' : 'Palabra del día · +$_reward'}\n${_wins == 1 ? '1 victoria' : '$_wins victorias'} · ',
                                              widget.store.coins,
                                              align: TextAlign.center,
                                              style: const TextStyle(
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ),
                                        ),
                                        KeyedSubtree(
                                          key: _ladyKey,
                                          child: _animatedCat(CatKind.lady),
                                        ),
                                      ],
                                    ),
                                    const Text(
                                      'Sin tildes; la Ñ sí cuenta. Verde: posición correcta.\nAmarillo: otra posición. Gris: no aparece.',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(fontSize: 12),
                                    ),
                                    const SizedBox(height: 12),
                                    if (_dictionaryError != null) ...[
                                      Text(
                                        _dictionaryError!,
                                        textAlign: TextAlign.center,
                                      ),
                                      Center(
                                        child: TextButton.icon(
                                          key: const ValueKey(
                                            'wordle-retry-dictionary',
                                          ),
                                          style: TextButton.styleFrom(
                                            minimumSize: const Size(48, 48),
                                          ),
                                          onPressed: _dictionaryBusy
                                              ? null
                                              : _retryDictionary,
                                          icon: const Icon(
                                            Icons.refresh_rounded,
                                          ),
                                          label: const Text('Reintentar'),
                                        ),
                                      ),
                                    ],
                                    Wrap(
                                      alignment: WrapAlignment.center,
                                      spacing: 8,
                                      children: [
                                        if (_dailyPending)
                                          FilledButton.tonalIcon(
                                            key: const ValueKey('wordle-daily'),
                                            onPressed: _hintBusy
                                                ? null
                                                : _playDaily,
                                            icon: const Icon(
                                              Icons.today_rounded,
                                              size: 18,
                                            ),
                                            label: const Text(
                                              'Palabra del día · +${GameStore.wordleDailyCoins}',
                                            ),
                                          )
                                        else
                                          _dailyState(),
                                        if (_stats.streak >= 2) _streakPill(),
                                        if (_remainingHints > 0)
                                          TextButton.icon(
                                            onPressed: _finished || _hintBusy
                                                ? null
                                                : () => _hint(),
                                            icon: const Icon(
                                              Icons.lightbulb_outline,
                                              size: 18,
                                            ),
                                            label: Text(
                                              'Pista ($_remainingHints/2 hoy)',
                                            ),
                                          )
                                        else
                                          OutlinedButton.icon(
                                            key: const ValueKey(
                                              'buy-wordle-hint',
                                            ),
                                            onPressed: _finished || _hintBusy
                                                ? null
                                                : () => _hint(paid: true),
                                            icon: const Icon(
                                              Icons.pets,
                                              size: 18,
                                            ),
                                            label: const CoinLabel(
                                              'Pista · ',
                                              50,
                                            ),
                                          ),
                                      ],
                                    ),
                                    for (var row = 0; row < 6; row++)
                                      Padding(
                                        padding: const EdgeInsets.only(
                                          bottom: 6,
                                        ),
                                        child: _GuessRow(
                                          shake: row == _guesses.length
                                              ? _reaction
                                              : null,
                                          offset: () => _shake,
                                          children: [
                                            for (var col = 0; col < 5; col++)
                                              Flexible(
                                                child: AnimatedBuilder(
                                                  animation:
                                                      row ==
                                                              _guesses.length -
                                                                  1 &&
                                                          _won
                                                      ? Listenable.merge([
                                                          _flip,
                                                          _reaction,
                                                        ])
                                                      : _flip,
                                                  builder: (context, _) {
                                                    final turn = _turn(
                                                          row,
                                                          col,
                                                        ),
                                                        turned = turn >= .5;
                                                    return Semantics(
                                                      label: _tileLabel(
                                                        row,
                                                        col,
                                                        turned: turned,
                                                      ),
                                                      excludeSemantics: true,
                                                      child: Transform(
                                                        transform: _joy(
                                                          row,
                                                          col,
                                                        ),
                                                        child: _LetterPop(
                                                          letter:
                                                              row ==
                                                                  _guesses
                                                                      .length
                                                              ? _entry
                                                                    .cells[col]
                                                              : '',
                                                          child: Transform(
                                                            key: ValueKey(
                                                              'wordle-turn-$row-$col',
                                                            ),
                                                            alignment: Alignment
                                                                .center,
                                                            transform: Matrix4.identity()
                                                              ..setEntry(
                                                                3,
                                                                2,
                                                                .0015,
                                                              )
                                                              ..rotateX(
                                                                (turned
                                                                        ? turn -
                                                                              1
                                                                        : turn) *
                                                                    pi,
                                                              ),
                                                            child: AnimatedContainer(
                                                              key:
                                                                  _tiles[row *
                                                                          5 +
                                                                      col],
                                                              duration:
                                                                  row ==
                                                                          _guesses.length -
                                                                              1 ||
                                                                      MediaQuery.disableAnimationsOf(
                                                                        context,
                                                                      )
                                                                  ? Duration
                                                                        .zero
                                                                  : Duration(
                                                                      milliseconds:
                                                                          250 +
                                                                          col *
                                                                              75,
                                                                    ),
                                                              margin:
                                                                  const EdgeInsets.symmetric(
                                                                    horizontal:
                                                                        3,
                                                                  ),
                                                              constraints:
                                                                  BoxConstraints(
                                                                    maxWidth:
                                                                        tileSize,
                                                                  ),
                                                              decoration: BoxDecoration(
                                                                color:
                                                                    row <
                                                                            _guesses.length &&
                                                                        turned
                                                                    ? colors[wordleMarks(
                                                                        _guesses[row],
                                                                        _answer,
                                                                      )[col]]
                                                                    : row ==
                                                                              _guesses.length &&
                                                                          _entry.locked.contains(
                                                                            col,
                                                                          )
                                                                    ? colors[2]
                                                                    : Theme.of(
                                                                        context,
                                                                      ).colorScheme.surface,
                                                                borderRadius:
                                                                    BorderRadius.circular(
                                                                      10,
                                                                    ),
                                                                // The next letter goes here.
                                                                border:
                                                                    !_finished &&
                                                                        row ==
                                                                            _guesses.length &&
                                                                        col ==
                                                                            _entry.cells.indexOf(
                                                                              '',
                                                                            )
                                                                    ? Border.all(
                                                                        color: const Color(
                                                                          0xff348767,
                                                                        ),
                                                                        width:
                                                                            3,
                                                                      )
                                                                    : Border.all(
                                                                        color: const Color(
                                                                          0xffb5bdb6,
                                                                        ),
                                                                      ),
                                                              ),
                                                              child: AspectRatio(
                                                                aspectRatio: 1,
                                                                // Large text shrinks to its square
                                                                // instead of being cut.
                                                                child: FittedBox(
                                                                  fit: BoxFit
                                                                      .scaleDown,
                                                                  child: Text(
                                                                    row <
                                                                            _guesses.length
                                                                        ? _guesses[row][col]
                                                                        : row ==
                                                                              _guesses.length
                                                                        ? _entry
                                                                              .cells[col]
                                                                        : '',
                                                                    style: TextStyle(
                                                                      fontSize:
                                                                          24,
                                                                      fontWeight:
                                                                          FontWeight
                                                                              .w900,
                                                                      color:
                                                                          row <
                                                                                      _guesses.length &&
                                                                                  turned ||
                                                                              row ==
                                                                                      _guesses.length &&
                                                                                  _entry.locked.contains(col)
                                                                          ? Colors.white
                                                                          : null,
                                                                    ),
                                                                  ),
                                                                ),
                                                              ),
                                                            ),
                                                          ),
                                                        ),
                                                      ),
                                                    );
                                                  },
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                            // Always at hand, however large the text is.
                            Padding(
                              padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      minHeight: 44,
                                    ),
                                    child: Center(
                                      heightFactor: 1,
                                      child: Text(
                                        _message,
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ),
                                  if (_finished)
                                    FilledButton.icon(
                                      onPressed: _newGame,
                                      icon: const Icon(Icons.refresh),
                                      label: const Text('Otra palabra'),
                                    ),
                                  for (final keys in [
                                    'QWERTYUIOP'.split(''),
                                    'ASDFGHJKLÑ'.split(''),
                                    ['ENVIAR', ...'ZXCVBNM'.split(''), '⌫'],
                                  ])
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 3,
                                      ),
                                      child: Row(
                                        children: [
                                          for (final key in keys)
                                            Expanded(
                                              flex: key.length > 1 || key == '⌫'
                                                  ? 2
                                                  : 1,
                                              child: Padding(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 2,
                                                    ),
                                                child: Semantics(
                                                  button: true,
                                                  label: key == '⌫'
                                                      ? 'Borrar letra'
                                                      : key,
                                                  child: Material(
                                                    color:
                                                        keyboard.containsKey(
                                                          key,
                                                        )
                                                        ? colors[keyboard[key]!]
                                                        : const Color(
                                                            0xffe3e8e1,
                                                          ),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          7,
                                                        ),
                                                    child: InkWell(
                                                      onTap: _finished
                                                          ? null
                                                          : () => _key(key),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            7,
                                                          ),
                                                      child: SizedBox(
                                                        height: 48,
                                                        child: FittedBox(
                                                          fit: BoxFit.scaleDown,
                                                          child: Text(
                                                            key,
                                                            style: TextStyle(
                                                              fontSize:
                                                                  key.length > 1
                                                                  ? 10
                                                                  : 15,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .bold,
                                                              color:
                                                                  keyboard
                                                                      .containsKey(
                                                                        key,
                                                                      )
                                                                  ? Colors.white
                                                                  : const Color(
                                                                      0xff293f39,
                                                                    ),
                                                            ),
                                                          ),
                                                        ),
                                                      ),
                                                    ),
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
                          ],
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (_flyingIndex != null && _from != null && _to != null)
            Positioned.fill(child: _hintTraveler()),
        ],
      ),
    );
  }
}

/// Copies the squares and answers on the button itself: a notice below would
/// stay hidden behind the dialog.
class _CopyResult extends StatefulWidget {
  const _CopyResult({required this.copy});
  final Future<void> Function() copy;
  @override
  State<_CopyResult> createState() => _CopyResultState();
}

class _CopyResultState extends State<_CopyResult> {
  bool? _copied;

  Future<void> _copy() async {
    var copied = true;
    try {
      await widget.copy();
    } catch (_) {
      copied = false;
    }
    if (mounted) setState(() => _copied = copied);
  }

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: _copied != null,
    child: OutlinedButton.icon(
      key: const ValueKey('wordle-copy'),
      style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48)),
      onPressed: _copy,
      icon: Icon(
        _copied == true ? Icons.check_rounded : Icons.copy_rounded,
        size: 18,
      ),
      label: Text(switch (_copied) {
        null => 'Copiar resultado',
        true => 'Copiado, sin la palabra',
        false => 'No se pudo copiar. Reintentar',
      }, textAlign: TextAlign.center),
    ),
  );
}

/// The five squares of a guess; the current one can shake.
class _GuessRow extends StatelessWidget {
  const _GuessRow({
    required this.shake,
    required this.offset,
    required this.children,
  });
  final Animation<double>? shake;
  final double Function() offset;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final row = Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: children,
    );
    final moving = shake;
    return moving == null
        ? row
        : AnimatedBuilder(
            animation: moving,
            builder: (_, child) =>
                Transform.translate(offset: Offset(offset(), 0), child: child),
            child: row,
          );
  }
}

/// A letter that was just written.
class _LetterPop extends StatefulWidget {
  const _LetterPop({required this.letter, required this.child});
  final String letter;
  final Widget child;
  @override
  State<_LetterPop> createState() => _LetterPopState();
}

class _LetterPopState extends State<_LetterPop>
    with SingleTickerProviderStateMixin {
  late final _pop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 150),
    value: 1,
  );

  @override
  void didUpdateWidget(_LetterPop old) {
    super.didUpdateWidget(old);
    if (widget.letter != old.letter &&
        widget.letter.trim().isNotEmpty &&
        !MediaQuery.disableAnimationsOf(context)) {
      _pop.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _pop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ScaleTransition(
    scale: _pop.drive(
      TweenSequence([
        TweenSequenceItem(tween: Tween(begin: 1.0, end: 1.13), weight: 1),
        TweenSequenceItem(tween: Tween(begin: 1.13, end: 1.0), weight: 1),
      ]),
    ),
    child: widget.child,
  );
}
