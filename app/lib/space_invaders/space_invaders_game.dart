import 'dart:math' as math;

enum SpaceCat { maru, lady }

enum SpaceWeapon { normal, spread, laser, rapid }

enum SpacePowerType { duo, spread, laser, rapid, shield }

enum SpaceEnemyKind {
  yarn,
  miniYarn,
  fish,
  alienCat,
  splitter,
  diver,
  shielded,
  bomber,
  meteor,
  ufo,
  megaYarn,
  cyberFish,
  alienMothership,
  churuMech,
  emperorWhiskers,
}

enum SpaceEvent {
  shoot,
  laser,
  hit,
  enemyDown,
  power,
  duo,
  coin,
  hurt,
  waveClear,
  ufo,
  bossWarn,
  bossLand,
  bossRage,
  bossDown,
  miauReady,
  miau,
}

/// How a shot looks. Each cat, power and enemy throws something of its own.
enum SpaceShot {
  paw,
  heart,
  claw,
  feather,
  laser,
  yarn,
  bubble,
  slime,
  dust,
  snow,
  crown,
}

/// What ended the run, for the final message.
enum SpaceDefeat { shot, crash, beam, landed }

enum SpaceSpark { dot, star, paw, scrap }

class SpaceLevelDef {
  const SpaceLevelDef({
    required this.level,
    required this.name,
    required this.bossKind,
    required this.bossName,
    required this.bossHp,
    required this.skyTop,
    required this.skyMid,
    required this.skyBottom,
  });

  final int level;
  final String name;
  final SpaceEnemyKind bossKind;
  final String bossName;
  final int bossHp;
  final int skyTop, skyMid, skyBottom;
}

const spaceLevels = <SpaceLevelDef>[
  SpaceLevelDef(
    level: 1,
    name: 'Órbita del Jardín',
    bossKind: SpaceEnemyKind.megaYarn,
    bossName: 'Mega Ovillo Giratorio',
    bossHp: 38,
    skyTop: 0xff0b1130,
    skyMid: 0xff171f4d,
    skyBottom: 0xff2a1c50,
  ),
  SpaceLevelDef(
    level: 2,
    name: 'Cinturón de Croquetas',
    bossKind: SpaceEnemyKind.cyberFish,
    bossName: 'Rey Pez Acorazado',
    bossHp: 56,
    skyTop: 0xff081a2c,
    skyMid: 0xff10304a,
    skyBottom: 0xff1f2450,
  ),
  SpaceLevelDef(
    level: 3,
    name: 'Nebulosa Alien-Miau',
    bossKind: SpaceEnemyKind.alienMothership,
    bossName: 'Nodriza Alien-Miau',
    bossHp: 76,
    skyTop: 0xff0c1730,
    skyMid: 0xff123442,
    skyBottom: 0xff1f2150,
  ),
  SpaceLevelDef(
    level: 4,
    name: 'Noche Polar Estelar',
    bossKind: SpaceEnemyKind.churuMech,
    bossName: 'Trineo Mecánico Churu',
    bossHp: 98,
    skyTop: 0xff0d1536,
    skyMid: 0xff1a2b57,
    skyBottom: 0xff2b2356,
  ),
  SpaceLevelDef(
    level: 5,
    name: 'Fortaleza Galáctica',
    bossKind: SpaceEnemyKind.emperorWhiskers,
    bossName: 'Gran Emperador Bigotes',
    bossHp: 125,
    skyTop: 0xff190d30,
    skyMid: 0xff321546,
    skyBottom: 0xff251a48,
  ),
];

/// How demanding each level is. Early levels are scarce in powers because
/// their enemies are weak; later ones give more, since they need them.
typedef SpacePace = ({
  /// Chance of a power can per kill, and seconds between two of them.
  double canChance,
  double canGap,

  /// Share of enemy shots that come from whoever is closest to the player.
  double aimed,
});

const _paces = <SpacePace>[
  (canChance: .07, canGap: 9, aimed: .55),
  (canChance: .08, canGap: 8, aimed: .42),
  (canChance: .10, canGap: 7, aimed: .30),
  (canChance: .14, canGap: 5, aimed: .20),
  (canChance: .19, canGap: 3, aimed: .15),
];

class SpaceEnemy {
  SpaceEnemy({
    required this.x,
    required this.y,
    required this.kind,
    required this.hp,
    required this.maxHp,
    this.width = 30,
    this.height = 24,
    this.vx = 0,
    this.vy = 0,
    this.flash = 0,
    this.age = 0,
    this.baseX = 0,
    this.diveTimer = 0,
    this.bossFireTimer = 1.1,
    this.bossSummonTimer = 5.0,
    this.nextRewardFraction = 0.75,
  });

  double x, y, width, height, vx, vy, flash, age, baseX;
  double diveTimer, bossFireTimer, bossSummonTimer, nextRewardFraction;
  final SpaceEnemyKind kind;
  int hp;
  final int maxHp;

  bool get isBoss => switch (kind) {
    SpaceEnemyKind.megaYarn ||
    SpaceEnemyKind.cyberFish ||
    SpaceEnemyKind.alienMothership ||
    SpaceEnemyKind.churuMech ||
    SpaceEnemyKind.emperorWhiskers => true,
    _ => false,
  };

  /// Where shots land, as (left, top, right, bottom) from the centre. Each boss
  /// follows its drawing in `space_foes_art.dart`, already at the size it is
  /// painted; cannons, tails and whiskers do not count.
  late final List<(double, double, double, double)> hitBoxes = [
    for (final (l, t, r, b) in switch (kind) {
      // A ball: a cross leaves its corners free.
      SpaceEnemyKind.megaYarn => const [
        (-32.0, -19.0, 32.0, 19.0),
        (-22.0, -32.0, 22.0, 32.0),
      ],
      SpaceEnemyKind.cyberFish => const [
        (-42.0, -14.0, 48.0, 14.0),
        (-30.0, -25.0, 30.0, 25.0),
      ],
      SpaceEnemyKind.alienMothership => const [
        (-28.0, -34.0, 28.0, 8.0),
        (-48.0, 8.0, 48.0, 26.0),
      ],
      SpaceEnemyKind.churuMech => const [
        (-21.0, -36.0, 21.0, -8.0),
        (-46.0, -14.0, 46.0, 28.0),
      ],
      SpaceEnemyKind.emperorWhiskers => const [
        (-36.0, -32.0, 36.0, 22.0),
        (-46.0, 14.0, 46.0, 34.0),
      ],
      _ => const <(double, double, double, double)>[],
    })
      (l * bossScale, t * bossScale, r * bossScale, b * bossScale),
    if (!isBoss) (-width / 2, -height / 2, width / 2, height / 2),
  ];

  static const bossScale = .8;

  bool touches(double bx, double by, double rx, double ry) => hitBoxes.any(
    (box) =>
        bx + rx >= x + box.$1 &&
        bx - rx <= x + box.$3 &&
        by + ry >= y + box.$2 &&
        by - ry <= y + box.$4,
  );

  bool get isFormation =>
      !isBoss &&
      kind != SpaceEnemyKind.ufo &&
      kind != SpaceEnemyKind.meteor &&
      !diving;

  /// Divers march with the rest until [diveTimer] runs out.
  bool diving = false;

  int get points => switch (kind) {
    SpaceEnemyKind.miniYarn => 15,
    SpaceEnemyKind.yarn => 20,
    SpaceEnemyKind.meteor => 25,
    SpaceEnemyKind.fish => 35,
    SpaceEnemyKind.splitter => 40,
    SpaceEnemyKind.diver => 50,
    SpaceEnemyKind.alienCat => 60,
    SpaceEnemyKind.bomber => 70,
    SpaceEnemyKind.shielded => 80,
    SpaceEnemyKind.ufo => 150,
    _ => 350,
  };
}

/// Shared by the bullets of one shot, so it charges the paw only once.
class SpaceVolley {
  bool landed = false;
}

class SpaceBullet {
  SpaceBullet({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.fromPlayer,
    this.piercing = false,
    this.damage = 1,
    this.radius = 4.5,
    this.colorHex = 0xffffe680,
    this.style = SpaceShot.paw,
    SpaceVolley? volley,
  }) : volley = volley ?? SpaceVolley();

  /// Everything one press of the trigger sent out.
  final SpaceVolley volley;
  double x, y, vx, vy, radius, age = 0;
  final SpaceShot style;
  final bool fromPlayer;
  final bool piercing;
  final int damage;
  final int colorHex;

  /// Leaves at the end of the frame.
  bool spent = false;

  /// Only shots that go through need to remember.
  Set<SpaceEnemy>? hitEnemies;
}

class SpacePowerDrop {
  SpacePowerDrop({
    required this.x,
    required this.y,
    required this.type,
    this.vy = 86,
  });

  double x, y, vy;
  final SpacePowerType type;
}

class SpaceCoinDrop {
  SpaceCoinDrop({
    required this.x,
    required this.y,
    this.vx = 0,
    this.vy = 94,
    this.value = 5,
  });

  double x, y, vx, vy;
  final int value;
}

class SpaceBunkerBlock {
  SpaceBunkerBlock({
    required this.x,
    required this.y,
    required this.width,
    required this.height,
    this.hp = 3,
  });

  final double x, y, width, height;
  int hp;

  /// Seconds left of the glow after a hit.
  double flash = 0;
}

class SpaceParticle {
  SpaceParticle({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.life,
    required this.maxLife,
    required this.colorHex,
    this.size = 3.2,
    this.shape = SpaceSpark.dot,
    this.spin = 0,
  });

  final SpaceSpark shape;
  final double spin;
  double x, y, vx, vy, life, maxLife, size;
  final int colorHex;
}

/// A shock wave that grows and fades.
class SpaceRing {
  SpaceRing({
    required this.x,
    required this.y,
    required this.reach,
    required this.colorHex,
    this.maxLife = .5,
  }) : life = maxLife;

  final double x, y, reach, maxLife;
  final int colorHex;
  double life;
}

/// A beaten boss keeps tumbling and exploding for a moment.
class SpaceBossFall {
  SpaceBossFall({required this.kind, required this.x, required this.y});
  static const seconds = 1.7;
  final SpaceEnemyKind kind;
  final double x;
  double y, timer = seconds;
  double _nextBlast = 0;
}

class SpacePopup {
  SpacePopup({
    required this.x,
    required this.y,
    required this.text,
    required this.colorHex,
    this.life = 1.0,
    this.size = 12,
  });

  double x, y, life;
  final double size;
  final String text;
  final int colorHex;
}

/// Pure Dart arcade engine for Miau Invaders with 5 themed levels,
/// distinct enemies, boss fights, dual-cat team-ups and live coin drops.
class SpaceInvadersGame {
  static const double arenaWidth = 360.0;
  static const double arenaHeight = 490.0;
  static const double playerY = 446.0;

  /// Tall screens show sky above the arena; shots shrink and end here.
  /// Where shots vanish: just past the top of the visible space, which is
  /// taller on long phones. The painter keeps it up to date.
  double fadeOutY = -60.0;

  /// Half of what the ship takes up on screen, fins and lean included. The
  /// player is hit in a smaller area, see [_updateBullets].
  static const double shipHalfW = 32.0;
  static const double _playerMargin = shipHalfW + 2;

  /// Gap between both cats, so their ships never overlap.
  static const double partnerGap = 57.0;

  /// Both cats together pick up things over the same width as always.
  static const double _partnerReach = 19.0;

  SpaceInvadersGame({
    this.leadCat = SpaceCat.maru,
    int startingLevel = 1,
    int seed = 4242,
  }) : _rng = math.Random(seed) {
    _buildBunkers();
    startLevel(startingLevel);
  }

  final math.Random _rng;
  SpaceCat leadCat;

  double playerX = arenaWidth / 2;
  int lives = 3;
  bool shield = false;
  int score = 0;
  int coinsCollected = 0;
  int level = 1;
  int waveInLevel = 1; // 1, 2, 3 (3 = boss)
  int wave = 1;
  bool over = false;
  bool campaignCompleted = false;

  /// Seconds left of the fly-past after the last boss, before [victory].
  double celebrationTimer = 0;
  static const celebrationSeconds = 2.8;

  /// The campaign ended and the player has to choose what to do next.
  bool victory = false;
  double _fireworkCooldown = 0;
  double time = 0;

  double _fireCooldown = 0;
  double _enemyFireCooldown = 1.2;
  double _ufoCooldown = 8.5;
  double _meteorCooldown = 3.2;
  double _invulnerable = 0;
  double _marchDir = 1;
  int _kills = 0;
  int get kills => _kills;
  int bestCombo = 0;

  /// Set when the run ends in defeat.
  SpaceDefeat? defeat;

  double _lastCan = -9;

  /// Distance walked since the formation last came down.
  double _marched = 0;
  bool _landingWarned = false;
  bool _guaranteedDuoDropped = false;

  /// Seconds left of the boss entrance: alarm, arrival and name card. Nobody
  /// shoots meanwhile and the boss cannot be hurt.
  double bossIntro = 0;
  static const bossIntroSeconds = 3.8;
  static const _bossArrives = .32, _bossLands = .68;
  bool _bossLanded = false;
  double get bossIntroProgress => 1 - bossIntro / bossIntroSeconds;

  /// 0 while the alarm sounds, 1 once the boss is in place.
  double get bossArrival =>
      ((bossIntroProgress - _bossArrives) / (_bossLands - _bossArrives)).clamp(
        0.0,
        1.0,
      );

  /// The formation is still flying into place.
  double enterTimer = 0;
  static const enterSeconds = 1.0;

  /// The boss lost half its life and is throwing a tantrum.
  double bossRage = 0;
  static const bossRageSeconds = 1.3;
  double _bossSpecialTimer = 5;
  SpaceBossFall? bossFall;

  /// The mothership's beam: first a warning, then it hurts.
  double beamX = 0, beamWarn = 0, beamOn = 0;

  /// Fills with kills and boss hits; full, it allows one [tryMiau].
  static const pawShots = 15;

  /// Rapid fire fills the paw at the rhythm of the other weapons: against a
  /// boss, where nothing misses, it used to allow two in four seconds.
  static const pawShotGap = .19;
  double _lastPawHit = -1;
  int _pawHits = 0;
  double get miauCharge => _pawHits / pawShots;
  set miauCharge(double value) => _pawHits = (value * pawShots).round();
  bool get miauReady => _pawHits >= pawShots;
  double pawTimer = 0;
  static const pawSeconds = .75;

  int combo = 0;
  double _comboTimer = 0;

  /// Seconds left of the red edge after losing a life.
  double hurtFlash = 0;
  static const hurtSeconds = .45;

  /// 0 to 1 while an angry boss prepares its special attack.
  double get bossSpecialCharge {
    final boss = activeBoss;
    if (boss == null || bossIntro > 0 || bossRage > 0) return 0;
    if (beamWarn > 0 || beamOn > 0 || boss.hp > boss.maxHp * .5) return 0;
    return (1 - _bossSpecialTimer / .8).clamp(0.0, 1.0);
  }

  /// 0 to 1; the screen turns it into movement.
  double shake = 0;
  double muzzle = 0;

  /// -1 to 1, how much the ship leans while it moves.
  double lean = 0;
  double _lastX = arenaWidth / 2;
  double joy = 0;
  bool get blinking => _invulnerable > 0;

  double duoTimer = 0;
  double weaponTimer = 0;
  SpaceWeapon weapon = SpaceWeapon.normal;
  int weaponLevel = 1;

  /// Weapon used in this level; finding it again evolves it. It lasts less
  /// than the wait between two cans, so asking for both at once was a dream.
  SpaceWeapon? _tamed;

  /// The weapon one can away from its second level.
  SpaceWeapon? get readyToEvolve => _tamed;

  void _equip(SpaceWeapon next, double seconds) {
    final evolves =
        _tamed == next ||
        (weapon == next && weaponTimer > 0 && weaponLevel == 2);
    weaponLevel = evolves ? 2 : 1;
    _tamed = evolves ? null : next;
    weapon = next;
    weaponTimer = seconds;
  }

  double waveBannerTimer = 2.0;
  String waveBannerText = '';

  final List<SpaceEnemy> enemies = [];
  final List<SpaceBullet> bullets = [];
  final List<SpacePowerDrop> drops = [];
  final List<SpaceCoinDrop> coinDrops = [];
  final List<SpaceBunkerBlock> bunkers = [];
  final List<SpaceParticle> particles = [];
  final List<SpacePopup> popups = [];
  final List<SpaceRing> rings = [];
  final List<SpaceEvent> pendingEvents = [];

  SpaceLevelDef get levelDef {
    final index = (level - 1) % spaceLevels.length;
    return spaceLevels[index];
  }

  SpacePace get pace => _paces[math.min(level, _paces.length) - 1];

  SpaceEnemy? get activeBoss {
    for (final e in enemies) {
      if (e.isBoss) return e;
    }
    return null;
  }

  SpaceCat get partnerCat =>
      leadCat == SpaceCat.maru ? SpaceCat.lady : SpaceCat.maru;

  bool get duoActive => duoTimer > 0;

  double get partnerX => playerX + _partnerOffset;
  double _partnerOffset = partnerGap;

  void _buildBunkers() {
    bunkers.clear();
    const blockW = 16.0;
    const blockH = 12.0;
    for (final center in [76.0, 180.0, 284.0]) {
      for (var row = 0; row < 2; row++) {
        for (var col = -1; col <= 1; col++) {
          if (row == 1 && col == 0) continue;
          bunkers.add(
            SpaceBunkerBlock(
              x: center + col * blockW,
              y: 392.0 + row * blockH,
              width: blockW - 1.5,
              height: blockH - 1.5,
              hp: 3,
            ),
          );
        }
      }
    }
  }

  void startLevel(int targetLevel) {
    level = math.max(1, targetLevel);
    _tamed = null;
    wave = (level - 1) * 3 + 1;
    spawnStage(level, 1);
  }

  void spawnStage(int targetLevel, int subWave) {
    level = targetLevel;
    waveInLevel = subWave;
    wave = (level - 1) * 3 + subWave;
    enemies.clear();
    bullets.removeWhere((b) => !b.fromPlayer);
    _marchDir = 1;
    _marched = 0;
    _landingWarned = false;
    waveBannerTimer = 2.0;
    bossIntro = bossRage = beamWarn = beamOn = 0;
    bossFall = null;
    enterTimer = subWave == 3 ? 0 : enterSeconds;
    _enemyFireCooldown = math.max(0.42, 1.25 - level * 0.08);
    _meteorCooldown = math.max(1.8, 3.8 - level * 0.35);

    if (subWave == 3) {
      _spawnBoss(levelDef);
    } else {
      _spawnFormation(targetLevel, subWave);
      waveBannerText = subWave == 1
          ? 'Nivel $level\n${levelDef.name}'
          : '¡Segunda oleada!';
    }

    // Repaired only between levels: within one, cover has to be looked after.
    if (subWave == 1) {
      for (final b in bunkers) {
        if (b.hp > 0 && b.hp < 3) b.hp++;
      }
    }
  }

  void _spawnFormation(int targetLevel, int subWave) {
    final tier = (targetLevel - 1) % 5 + 1;
    final cycleBonus = (targetLevel - 1) ~/ 5;
    final cols = tier >= 3 || subWave == 2 ? 7 : 6;
    const rows = 4;
    final spacingX = cols == 7 ? 42.0 : 48.0;
    final startX = (arenaWidth - (cols - 1) * spacingX) / 2;

    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        // Level-distinct enemy rows & silhouettes.
        final kind = switch (tier) {
          1 => switch (r) {
            0 => SpaceEnemyKind.alienCat,
            1 => SpaceEnemyKind.fish,
            _ => SpaceEnemyKind.yarn,
          },
          2 => switch (r) {
            0 => SpaceEnemyKind.alienCat,
            1 => c.isEven ? SpaceEnemyKind.splitter : SpaceEnemyKind.fish,
            _ => SpaceEnemyKind.yarn,
          },
          3 => switch (r) {
            0 => SpaceEnemyKind.shielded,
            1 => c.isOdd ? SpaceEnemyKind.diver : SpaceEnemyKind.alienCat,
            2 => SpaceEnemyKind.splitter,
            _ => SpaceEnemyKind.fish,
          },
          4 => switch (r) {
            0 => c.isEven ? SpaceEnemyKind.bomber : SpaceEnemyKind.shielded,
            1 => SpaceEnemyKind.diver,
            2 => SpaceEnemyKind.alienCat,
            _ => SpaceEnemyKind.splitter,
          },
          _ => switch (r) {
            0 => SpaceEnemyKind.shielded,
            1 => c.isEven ? SpaceEnemyKind.bomber : SpaceEnemyKind.diver,
            2 => c.isOdd ? SpaceEnemyKind.splitter : SpaceEnemyKind.alienCat,
            _ => SpaceEnemyKind.fish,
          },
        };

        final baseHp = switch (kind) {
          SpaceEnemyKind.shielded => 3,
          SpaceEnemyKind.bomber => 2,
          SpaceEnemyKind.alienCat => 2,
          SpaceEnemyKind.splitter => 2,
          SpaceEnemyKind.diver => 2,
          SpaceEnemyKind.fish => subWave == 2 || tier >= 2 ? 2 : 1,
          _ => 1,
        };
        final hp = baseHp + cycleBonus;
        final x = startX + c * spacingX;
        // Slight V-shape on wave 2 for visual & tactical variety.
        final yOffset = subWave == 2 ? (c - (cols - 1) / 2).abs() * 5.0 : 0.0;
        enemies.add(
          SpaceEnemy(
            x: x,
            y: 68.0 + r * 36.0 + yOffset,
            baseX: x,
            kind: kind,
            hp: hp,
            maxHp: hp,
            diveTimer: 1.6 + c * 0.9,
          ),
        );
      }
    }
  }

  void _spawnBoss(SpaceLevelDef def) {
    final cycleBonus = ((level - 1) ~/ 5) * 30;
    final totalHp = def.bossHp + cycleBonus;
    enemies.add(
      SpaceEnemy(
        x: arenaWidth / 2,
        y: -90,
        baseX: arenaWidth / 2,
        kind: def.bossKind,
        hp: totalHp,
        maxHp: totalHp,
        width: 78,
        height: 46,
        vx: 58 + level * 6.0,
        bossFireTimer: 1.0,
        bossSummonTimer: 4.5,
      ),
    );
    waveBannerText = '';
    waveBannerTimer = 0;
    bossIntro = bossIntroSeconds;
    _bossLanded = false;
    _bossSpecialTimer = 5;
    drops.removeWhere((d) => d.y < 0);
    pendingEvents.add(SpaceEvent.bossWarn);
  }

  /// Leaves the entrances behind, for tests and simulations.
  void skipEntrances() {
    enterTimer = 0;
    if (bossIntro > 0) {
      bossIntro = 0;
      _placeBoss();
    }
  }

  void _placeBoss() {
    final boss = activeBoss;
    if (boss == null) return;
    boss
      ..x = arenaWidth / 2
      ..y = 82
      ..age = 0;
  }

  /// Each boss arrives its own way; [t] goes from 0 to 1.
  void _updateBossIntro(double dt) {
    bossIntro = math.max(0, bossIntro - dt);
    final boss = activeBoss;
    if (boss == null) return;
    final t = bossArrival;
    final ease = 1 - math.pow(1 - t, 3).toDouble();
    const cx = arenaWidth / 2;
    switch (boss.kind) {
      case SpaceEnemyKind.megaYarn: // Rolls in, bouncing.
        boss.x = -60 + (cx + 60) * ease;
        boss.y = 82 - (math.sin(t * math.pi * 3)).abs() * 46 * (1 - t);
      case SpaceEnemyKind.cyberFish: // Swims across.
        boss.x = arenaWidth + 70 - (cx + 70) * ease;
        boss.y = 82 + math.sin(t * math.pi * 3) * 34 * (1 - t);
      case SpaceEnemyKind.alienMothership: // Grows out of the distance.
        boss.x = cx + math.sin(t * math.pi * 4) * 40 * (1 - t);
        boss.y = 30 + 52 * ease;
      case SpaceEnemyKind.churuMech: // Slides down on its skis.
        boss.x = arenaWidth + 70 - (cx + 70) * ease;
        boss.y = -110 + 192 * ease;
      default: // The emperor takes his time.
        boss.x = cx;
        boss.y = -240 + 322 * t * t * (3 - 2 * t);
    }
    if (t >= 1 && !_bossLanded) {
      _bossLanded = true;
      shake = 1;
      _ring(boss.x, boss.y, 210, 0xffffe28a, life: .8);
      _burst(boss.x, boss.y + 20, 0xffffe28a, 18, SpaceSpark.star);
      pendingEvents.add(SpaceEvent.bossLand);
    }
    if (bossIntro == 0) {
      _placeBoss();
      // Supplies for the fight; the rest is earned by angering the boss.
      drops.add(
        SpacePowerDrop(x: arenaWidth / 2, y: 120, type: SpacePowerType.shield),
      );
    }
  }

  /// The cosmic paw: wipes enemy fire and hits everything on screen.
  bool tryMiau() {
    // With nobody to hit, the paw waits for the next wave.
    if (over ||
        victory ||
        !miauReady ||
        bossIntro > 0 ||
        enterTimer > 0 ||
        bossFall != null ||
        celebrationTimer > 0) {
      return false;
    }
    pawTimer = pawSeconds;
    shake = 1;
    joy = 1.6;
    for (final b in bullets.where((b) => !b.fromPlayer)) {
      _burst(b.x, b.y, b.colorHex, 2, SpaceSpark.star);
    }
    bullets.removeWhere((b) => !b.fromPlayer);
    beamWarn = beamOn = 0;
    for (final e in enemies.toList()) {
      _hurtEnemy(e, e.isBoss ? 16 : 5);
    }
    _pawHits = 0; // What the paw knocks down does not recharge it.
    pendingEvents.add(SpaceEvent.miau);
    return true;
  }

  /// Only shots that reach an enemy charge the paw, once each.
  void _chargePaw(SpaceVolley volley) {
    if (volley.landed || miauReady) return;
    volley.landed = true;
    if (time - _lastPawHit < pawShotGap) return;
    _lastPawHit = time;
    _pawHits++;
    if (!miauReady) return;
    pendingEvents.add(SpaceEvent.miauReady);
    popups.add(
      SpacePopup(
        x: playerX,
        y: playerY - 44,
        text: '¡Zarpazo listo!',
        colorHex: 0xffffe28a,
        life: 1.4,
        size: 14,
      ),
    );
  }

  void moveBy(double deltaX) {
    if (over) return;
    playerX = (playerX + deltaX).clamp(
      _playerMargin,
      arenaWidth - _playerMargin,
    );
  }

  void moveTo(double x) {
    if (over) return;
    playerX = x.clamp(_playerMargin, arenaWidth - _playerMargin);
  }

  bool tryFire() {
    if (over || victory || _fireCooldown > 0 || bossIntro > 0) return false;
    muzzle = .09;
    final currentWeapon = weaponTimer > 0 ? weapon : SpaceWeapon.normal;
    final overdrive = weaponTimer > 0 && weaponLevel >= 2;
    _fireCooldown = switch (currentWeapon) {
      SpaceWeapon.rapid => overdrive ? 0.11 : 0.14,
      SpaceWeapon.laser => overdrive ? 0.20 : 0.24,
      SpaceWeapon.spread => overdrive ? 0.26 : 0.30,
      SpaceWeapon.normal => 0.28,
    };

    final volley = SpaceVolley();
    final origins = [
      (x: playerX, main: true),
      if (duoActive) (x: partnerX, main: false),
    ];

    for (final origin in origins) {
      // The partner aims slightly inwards: at the height of the formation her
      // shots land as close to the lead's as before the ships were spaced out.
      final aim = origin.main ? 0.0 : -_partnerOffset.sign * .085;
      final shotColor = origin.main
          ? (leadCat == SpaceCat.maru ? 0xff7deaff : 0xffff8fd2)
          : (partnerCat == SpaceCat.maru ? 0xff7deaff : 0xffff8fd2);
      switch (currentWeapon) {
        case SpaceWeapon.normal:
          bullets.add(
            SpaceBullet(
              x: origin.x,
              y: playerY - 18,
              vx: aim * 385,
              vy: -385,
              fromPlayer: true,
              volley: volley,
              colorHex: shotColor,
              style: (origin.main ? leadCat : partnerCat) == SpaceCat.maru
                  ? SpaceShot.paw
                  : SpaceShot.heart,
            ),
          );
        case SpaceWeapon.rapid:
          final offsets = overdrive ? [-8.0, 0.0, 8.0] : [-6.0, 6.0];
          for (final dx in offsets) {
            bullets.add(
              SpaceBullet(
                x: origin.x + dx,
                y: playerY - 16,
                vx: aim * 435,
                vy: -435,
                fromPlayer: true,
                volley: volley,
                colorHex: 0xff8df7ff,
                style: SpaceShot.claw,
              ),
            );
          }
        case SpaceWeapon.spread:
          final angles = overdrive
              ? [-135.0, -68.0, 0.0, 68.0, 135.0]
              : [-85.0, 0.0, 85.0];
          for (final vx in angles) {
            bullets.add(
              SpaceBullet(
                x: origin.x,
                y: playerY - 18,
                vx: vx + aim * 375,
                vy: -375,
                fromPlayer: true,
                volley: volley,
                colorHex: 0xffffcf70,
                style: SpaceShot.feather,
              ),
            );
          }
        case SpaceWeapon.laser:
          bullets.add(
            SpaceBullet(
              x: origin.x,
              y: playerY - 22,
              vx: aim * 555,
              vy: -555,
              fromPlayer: true,
              volley: volley,
              piercing: true,
              damage: overdrive ? 3 : 2,
              colorHex: 0xffff5a6e,
              style: SpaceShot.laser,
            ),
          );
      }
    }
    pendingEvents.add(
      currentWeapon == SpaceWeapon.laser ? SpaceEvent.laser : SpaceEvent.shoot,
    );
    return true;
  }

  void applyPower(SpacePowerType type) {
    joy = 1.6;
    switch (type) {
      case SpacePowerType.duo:
        duoTimer = math.min(10.0, math.max(duoTimer, 0) + 5.0);
        pendingEvents.add(SpaceEvent.duo);
        popups.add(
          SpacePopup(
            x: playerX,
            y: playerY - 32,
            text: '¡Dúo ${partnerCat == SpaceCat.maru ? 'Maru' : 'Lady'}!',
            colorHex: 0xffffc0ea,
          ),
        );
      case SpacePowerType.spread:
        _equip(SpaceWeapon.spread, 4.75);
        popups.add(
          SpacePopup(
            x: playerX,
            y: playerY - 32,
            text: weaponLevel == 2 ? '¡Quíntuple!' : '¡Disparo triple!',
            colorHex: 0xffffd878,
          ),
        );
      case SpacePowerType.laser:
        _equip(SpaceWeapon.laser, 4.5);
        popups.add(
          SpacePopup(
            x: playerX,
            y: playerY - 32,
            text: weaponLevel == 2 ? '¡Súper Láser!' : '¡Láser perforante!',
            colorHex: 0xff7dffdb,
          ),
        );
      case SpacePowerType.rapid:
        _equip(SpaceWeapon.rapid, 4.5);
        popups.add(
          SpacePopup(
            x: playerX,
            y: playerY - 32,
            text: weaponLevel == 2 ? '¡Turbo Bigotes!' : '¡Fuego rápido!',
            colorHex: 0xff8df7ff,
          ),
        );
      case SpacePowerType.shield:
        if (lives < 3) {
          lives++;
          popups.add(
            SpacePopup(
              x: playerX,
              y: playerY - 32,
              text: '+1 corazón',
              colorHex: 0xffff91ad,
            ),
          );
        } else {
          shield = true;
          popups.add(
            SpacePopup(
              x: playerX,
              y: playerY - 32,
              text: '¡Escudo estelar!',
              colorHex: 0xffa7ecff,
            ),
          );
        }
    }
    pendingEvents.add(SpaceEvent.power);
  }

  void step(double dt, {double moveInput = 0, bool firing = false}) {
    if (over || victory) return;
    final clampedDt = dt.clamp(0.0, 0.05);
    time += clampedDt;
    _fireCooldown = math.max(0, _fireCooldown - clampedDt);
    if (_invulnerable > 0) {
      _invulnerable = math.max(0, _invulnerable - clampedDt);
    }
    if (duoTimer > 0) duoTimer = math.max(0, duoTimer - clampedDt);
    if (weaponTimer > 0) {
      weaponTimer = math.max(0, weaponTimer - clampedDt);
      if (weaponTimer == 0) {
        weapon = SpaceWeapon.normal;
        weaponLevel = 1;
      }
    }
    if (waveBannerTimer > 0) {
      waveBannerTimer = math.max(0, waveBannerTimer - clampedDt);
    }

    if (moveInput != 0) {
      moveBy(moveInput * 230 * clampedDt);
    }
    if (firing) {
      tryFire();
    }

    // The partner crosses over to the side with room, instead of jumping.
    final side = playerX > arenaWidth * .62 ? -partnerGap : partnerGap;
    _partnerOffset +=
        (side - _partnerOffset) * math.min(1, clampedDt * 12).toDouble();

    lean +=
        ((playerX - _lastX) / (clampedDt * 230 + .001) - lean).clamp(-1, 1) *
        math.min(1, clampedDt * 10);
    lean = lean.clamp(-1.0, 1.0);
    _lastX = playerX;
    muzzle = math.max(0, muzzle - clampedDt);
    joy = math.max(0, joy - clampedDt);
    hurtFlash = math.max(0, hurtFlash - clampedDt);
    for (final block in bunkers) {
      block.flash = math.max(0, block.flash - clampedDt);
    }
    shake = math.max(0, shake - clampedDt * 2.4);
    pawTimer = math.max(0, pawTimer - clampedDt);
    if (_comboTimer > 0) {
      _comboTimer = math.max(0, _comboTimer - clampedDt);
      if (_comboTimer == 0) combo = 0;
    }
    if (bossIntro > 0) {
      _updateBossIntro(clampedDt);
    } else if (enterTimer > 0) {
      enterTimer = math.max(0, enterTimer - clampedDt);
    } else {
      _updateEnemies(clampedDt);
    }
    _updateBeam(clampedDt);
    _updateBossFall(clampedDt);
    _updateBullets(clampedDt);
    _updateDrops(clampedDt);
    _updateCoinDrops(clampedDt);
    _updateEffects(clampedDt);

    final mainThreatAlive = enemies.any(
      (e) => e.kind != SpaceEnemyKind.ufo && e.kind != SpaceEnemyKind.meteor,
    );
    if (celebrationTimer > 0) {
      _updateCelebration(clampedDt);
    } else if (!mainThreatAlive && !over && bossFall == null) {
      if (waveInLevel < 3) {
        score += 100 * level;
        pendingEvents.add(SpaceEvent.waveClear);
        spawnStage(level, waveInLevel + 1);
      } else {
        // Boss cleared -> advance to next level!
        score += 250 * level;
        pendingEvents.add(SpaceEvent.waveClear);
        if (level == spaceLevels.length) {
          _beginCelebration();
        } else {
          startLevel(level + 1);
        }
      }
    }
  }

  void _beginCelebration() {
    campaignCompleted = true;
    celebrationTimer = celebrationSeconds;
    wave++; // The last boss counts as a cleared wave even if the run ends here.
    enemies.clear();
    bossIntro = beamWarn = beamOn = 0;
    bullets.removeWhere((b) => !b.fromPlayer);
    waveBannerText = '¡Galaxia a salvo!';
    waveBannerTimer = celebrationSeconds;
  }

  void _updateCelebration(double dt) {
    celebrationTimer = math.max(0, celebrationTimer - dt);
    _fireworkCooldown -= dt;
    if (_fireworkCooldown <= 0) {
      _fireworkCooldown = .22;
      _spawnSparks(
        40 + _rng.nextDouble() * (arenaWidth - 80),
        60 + _rng.nextDouble() * 200,
        const [0xffffe580, 0xffff84c6, 0xff70ffcf, 0xff8df7ff][_rng.nextInt(4)],
        count: 14,
      );
    }
    if (celebrationTimer > 0) return;
    // Nothing the last boss dropped is lost to the final screen.
    for (final coin in coinDrops) {
      coinsCollected += coin.value;
    }
    coinDrops.clear();
    drops.clear();
    bullets.clear();
    victory = true;
  }

  /// Leaves the ending behind and keeps the same run going, now harder.
  void continueAfterVictory() {
    if (!victory) return;
    victory = false;
    startLevel(level + 1);
  }

  void _updateEnemies(double dt) {
    final formation = enemies.where((e) => e.isFormation).toList();
    if (formation.isNotEmpty) {
      final ratio = 1.0 + (1.0 - math.min(1.0, formation.length / 24.0)) * 1.3;
      final speed = (22.0 + level * 4.5 + waveInLevel * 4.0) * ratio;
      _marched += speed * dt;
      var hitEdge = false;
      for (final e in formation) {
        e.x += _marchDir * speed * dt;
        if ((_marchDir > 0 && e.x >= arenaWidth - 22) ||
            (_marchDir < 0 && e.x <= 22)) {
          hitEdge = true;
        }
      }
      if (hitEdge) {
        _marchDir = -_marchDir;
        // Comes down according to what it walked: a wide formation touches the
        // edges all the time and used to land in seconds.
        final fall = (4 + _marched * .05).clamp(5.0, 13.0);
        _marched = 0;
        var lowest = 0.0;
        for (final e in formation) {
          e.y += fall;
          lowest = math.max(lowest, e.y);
        }
        if (lowest >= playerY - 24) {
          lives = 0;
          over = true;
          defeat = SpaceDefeat.landed;
          pendingEvents.add(SpaceEvent.hurt);
        } else if (lowest >= playerY - 90 && !_landingWarned) {
          _landingWarned = true;
          popups.add(
            SpacePopup(
              x: arenaWidth / 2,
              y: 230,
              text: '¡Van a aterrizar!',
              colorHex: 0xffff8fa3,
              life: 1.8,
              size: 18,
            ),
          );
        }
      }
    }

    // Divers (Galaga-inspired sine dive) + meteors + UFO + Bosses.
    for (final e in enemies.toList()) {
      e.age += dt;
      if (e.flash > 0) e.flash = math.max(0, e.flash - dt);

      if (e.kind == SpaceEnemyKind.diver && !e.diving) {
        e.diveTimer -= dt;
        if (e.diveTimer > 0) continue;
        e
          ..diving = true
          ..age = 0;
      }
      if (e.kind == SpaceEnemyKind.diver) {
        e.y += (58 + level * 6) * dt;
        // Swings around its own column, mirrored with its neighbor. It used to
        // swing only to the right and piled everyone up on that side.
        final swing = (e.baseX ~/ 42).isEven ? 95 : -95;
        e.x = (e.x + math.cos(e.age * 4.5) * swing * dt).clamp(
          18.0,
          arenaWidth - 18.0,
        );
        if (_invulnerable <= 0 &&
            (e.x - playerX).abs() <= 20 &&
            (e.y - playerY).abs() <= 18) {
          enemies.remove(e);
          _damagePlayer(SpaceDefeat.crash);
          continue;
        }
        if (e.y > arenaHeight + 20) {
          e.y = 44;
          e.x = (e.baseX > 20
              ? e.baseX
              : _rng.nextDouble() * (arenaWidth - 60) + 30);
        }
      } else if (e.kind == SpaceEnemyKind.meteor) {
        e.x += e.vx * dt;
        e.y += e.vy * dt;
        if (_invulnerable <= 0 &&
            (e.x - playerX).abs() <= 20 &&
            (e.y - playerY).abs() <= 18) {
          enemies.remove(e);
          _damagePlayer(SpaceDefeat.crash);
          continue;
        }
        if (e.y > arenaHeight + 22) {
          enemies.remove(e);
          continue;
        }
      } else if (e.isBoss) {
        _updateBoss(e, dt);
      }
    }

    // Standard enemy & bomber firing.
    final shooters = enemies
        .where(
          (e) =>
              e.kind != SpaceEnemyKind.ufo &&
              e.kind != SpaceEnemyKind.meteor &&
              !e.isBoss,
        )
        .toList();
    if (shooters.isNotEmpty) {
      _enemyFireCooldown -= dt;
      if (_enemyFireCooldown <= 0 && !over) {
        var shooter = shooters[_rng.nextInt(shooters.length)];
        if (_rng.nextDouble() < pace.aimed) shooter = _closestTo(shooters);
        if (shooter.kind == SpaceEnemyKind.bomber) {
          for (final vx in [-42.0, 42.0]) {
            bullets.add(
              SpaceBullet(
                x: shooter.x,
                y: shooter.y + 14,
                vx: vx,
                vy: 155.0 + level * 10.0,
                fromPlayer: false,
                radius: 5.5,
                colorHex: 0xffd9c7e8,
                style: SpaceShot.dust,
              ),
            );
          }
        } else {
          bullets.add(
            SpaceBullet(
              x: shooter.x,
              y: shooter.y + 14,
              vx: 0,
              vy: 165.0 + level * 12.0,
              fromPlayer: false,
              style: switch (shooter.kind) {
                SpaceEnemyKind.alienCat ||
                SpaceEnemyKind.shielded => SpaceShot.slime,
                SpaceEnemyKind.fish => SpaceShot.bubble,
                _ => SpaceShot.yarn,
              },
              colorHex:
                  shooter.kind == SpaceEnemyKind.alienCat ||
                      shooter.kind == SpaceEnemyKind.shielded
                  ? 0xff8df77a
                  : 0xffff7a9a,
            ),
          );
        }
        _enemyFireCooldown =
            math.max(0.4, 1.02 - level * 0.04) + _rng.nextDouble() * 0.4;
      }
    }

    // Meteor hazard on level 2+ during regular waves.
    if (level >= 2 && waveInLevel < 3) {
      _meteorCooldown -= dt;
      if (_meteorCooldown <= 0) {
        enemies.add(
          SpaceEnemy(
            x: 28 + _rng.nextDouble() * (arenaWidth - 56),
            y: -14,
            kind: SpaceEnemyKind.meteor,
            hp: 2,
            maxHp: 2,
            width: 26,
            height: 24,
            vx: (_rng.nextDouble() - 0.5) * 48,
            vy: 96.0 + level * 8,
          ),
        );
        _meteorCooldown = math.max(2.0, 4.2 - level * 0.35);
      }
    }

    // Bonus UFO spawns periodically.
    _ufoCooldown -= dt;
    if (_ufoCooldown <= 0 &&
        celebrationTimer <= 0 &&
        !enemies.any((e) => e.kind == SpaceEnemyKind.ufo)) {
      final fromLeft = _rng.nextBool();
      enemies.add(
        SpaceEnemy(
          x: fromLeft ? -20 : arenaWidth + 20,
          y: 34,
          kind: SpaceEnemyKind.ufo,
          hp: 2,
          maxHp: 2,
          width: 38,
          height: 22,
          vx: fromLeft ? 78 : -78,
        ),
      );
      pendingEvents.add(SpaceEvent.ufo);
      _ufoCooldown = 14.0 + _rng.nextDouble() * 5.0;
    }

    enemies.removeWhere((e) {
      if (e.kind != SpaceEnemyKind.ufo) return false;
      e.x += e.vx * dt;
      return e.x < -36 || e.x > arenaWidth + 36;
    });
  }

  /// The one right above the player, and the lowest of its column.
  SpaceEnemy _closestTo(List<SpaceEnemy> shooters) {
    double gap(SpaceEnemy e) => (e.x - playerX).abs();
    return shooters.reduce((a, b) {
      final difference = gap(a) - gap(b);
      if (difference.abs() <= 1) return a.y >= b.y ? a : b;
      return difference < 0 ? a : b;
    });
  }

  void _updateBoss(SpaceEnemy boss, double dt) {
    if (bossRage > 0) {
      bossRage = math.max(0, bossRage - dt);
      shake = math.max(shake, .35);
      return;
    }
    if (beamWarn > 0 || beamOn > 0) return; // Holds still while it aims.
    final enraged = boss.hp <= boss.maxHp * 0.5;
    if (enraged) {
      _bossSpecialTimer -= dt;
      if (_bossSpecialTimer <= 0 && !over) {
        _bossSpecialTimer = 6.5;
        boss.bossFireTimer = math.max(boss.bossFireTimer, 1.2);
        _bossSpecial(boss);
      }
    }
    final speedMul = enraged ? 1.45 : 1.0;
    boss.x += boss.vx * speedMul * dt;
    if (boss.x <= 48) {
      boss.x = 48;
      boss.vx = boss.vx.abs();
    } else if (boss.x >= arenaWidth - 48) {
      boss.x = arenaWidth - 48;
      boss.vx = -boss.vx.abs();
    }
    boss.y = 82 + math.sin(boss.age * 2.2) * 10;

    boss.bossFireTimer -= dt;
    if (boss.bossFireTimer <= 0 && !over) {
      switch (boss.kind) {
        case SpaceEnemyKind.megaYarn:
          for (final vx in [-75.0, 0.0, 75.0]) {
            bullets.add(
              SpaceBullet(
                x: boss.x,
                y: boss.y + 24,
                vx: vx,
                vy: 175,
                fromPlayer: false,
                radius: 5.5,
                colorHex: 0xffff9fe5,
                style: SpaceShot.yarn,
              ),
            );
          }
          boss.bossFireTimer = enraged ? 0.95 : 1.3;
        case SpaceEnemyKind.cyberFish:
          final dx = (playerX - boss.x).clamp(-160.0, 160.0) * 0.85;
          for (final off in [-14.0, 14.0]) {
            bullets.add(
              SpaceBullet(
                x: boss.x + off,
                y: boss.y + 24,
                vx: dx,
                vy: 205,
                fromPlayer: false,
                radius: 5.2,
                colorHex: 0xffffa95c,
                style: SpaceShot.bubble,
              ),
            );
          }
          boss.bossFireTimer = enraged ? 0.85 : 1.15;
        case SpaceEnemyKind.alienMothership:
          for (final vx
              in enraged ? [-110.0, -45.0, 45.0, 110.0] : [-65.0, 0.0, 65.0]) {
            bullets.add(
              SpaceBullet(
                x: boss.x,
                y: boss.y + 26,
                vx: vx,
                vy: 195,
                fromPlayer: false,
                radius: 5.5,
                colorHex: 0xff8df77a,
                style: SpaceShot.slime,
              ),
            );
          }
          boss.bossFireTimer = enraged ? 0.85 : 1.15;
        case SpaceEnemyKind.churuMech:
          for (final vx in [-125.0, -62.0, 0.0, 62.0, 125.0]) {
            bullets.add(
              SpaceBullet(
                x: boss.x,
                y: boss.y + 24,
                vx: vx,
                vy: 185,
                fromPlayer: false,
                radius: 5.4,
                colorHex: 0xffe3dcff,
                style: SpaceShot.snow,
              ),
            );
          }
          boss.bossFireTimer = enraged ? 0.9 : 1.25;
        case SpaceEnemyKind.emperorWhiskers:
        default:
          final dx = (playerX - boss.x).clamp(-150.0, 150.0) * 0.9;
          for (final vx in [-115.0, -45.0, dx, 45.0, 115.0]) {
            bullets.add(
              SpaceBullet(
                x: boss.x,
                y: boss.y + 26,
                vx: vx,
                vy: 205,
                fromPlayer: false,
                radius: 5.6,
                colorHex: 0xffd65bff,
                style: SpaceShot.crown,
              ),
            );
          }
          boss.bossFireTimer = enraged ? 0.78 : 1.08;
      }
    }

    // Boss periodically calls 2 escorts if few helpers remain.
    boss.bossSummonTimer -= dt;
    final helperCount = enemies
        .where((e) => !e.isBoss && e.kind != SpaceEnemyKind.ufo)
        .length;
    if (boss.bossSummonTimer <= 0 && helperCount < 3) {
      final minionKind = switch (boss.kind) {
        SpaceEnemyKind.megaYarn => SpaceEnemyKind.miniYarn,
        SpaceEnemyKind.cyberFish => SpaceEnemyKind.fish,
        SpaceEnemyKind.alienMothership => SpaceEnemyKind.diver,
        SpaceEnemyKind.churuMech => SpaceEnemyKind.bomber,
        _ => SpaceEnemyKind.diver,
      };
      for (final off in [-46.0, 46.0]) {
        enemies.add(
          SpaceEnemy(
            x: (boss.x + off).clamp(24.0, arenaWidth - 24.0),
            y: boss.y + 32,
            baseX: (boss.x + off).clamp(24.0, arenaWidth - 24.0),
            kind: minionKind,
            hp: 1,
            maxHp: 1,
            width: 24,
            height: 20,
          ),
        );
      }
      boss.bossSummonTimer = enraged ? 4.2 : 5.8;
    }
  }

  /// Only an angry boss uses these, and each one leaves a way out.
  void _bossSpecial(SpaceEnemy boss) {
    void shoot(
      double x,
      double y,
      double vx,
      double vy,
      SpaceShot style,
      int c,
    ) {
      bullets.add(
        SpaceBullet(
          x: x,
          y: y,
          vx: vx,
          vy: vy,
          fromPlayer: false,
          radius: 5.5,
          colorHex: c,
          style: style,
        ),
      );
    }

    switch (boss.kind) {
      case SpaceEnemyKind.megaYarn: // A fan of loose yarn.
        for (var i = 0; i < 9; i++) {
          final a = math.pi * (.14 + .72 * i / 8);
          shoot(
            boss.x,
            boss.y + 10,
            math.cos(a) * 150,
            math.sin(a) * 150,
            SpaceShot.yarn,
            0xffff9fe5,
          );
        }
      case SpaceEnemyKind.cyberFish: // Three bubbles, one after another.
        for (var i = 0; i < 3; i++) {
          shoot(
            boss.x - 24 + i * 24,
            boss.y + 20 - i * 34,
            (playerX - boss.x) * .5,
            170,
            SpaceShot.bubble,
            0xffffa95c,
          );
        }
      case SpaceEnemyKind.alienMothership:
        beamX = playerX;
        beamWarn = 1.1;
      case SpaceEnemyKind.churuMech: // Snow over the arena, with gaps.
        final gap = _rng.nextInt(5);
        for (var i = 0; i < 6; i++) {
          if (i == gap || i == gap + 1) continue;
          shoot(
            30 + i * 60,
            -8 - (i.isEven ? 0 : 40),
            0,
            135,
            SpaceShot.snow,
            0xffe3dcff,
          );
        }
      default: // A royal wall with a door.
        final gap = 1 + _rng.nextInt(6);
        for (var i = 0; i < 9; i++) {
          if ((i - gap).abs() <= 1) continue;
          shoot(20 + i * 40, boss.y, 0, 150, SpaceShot.crown, 0xffd65bff);
        }
    }
    _ring(boss.x, boss.y, 70, 0xffff638b);
  }

  void _updateBeam(double dt) {
    if (beamWarn > 0) {
      beamWarn = math.max(0, beamWarn - dt);
      if (beamWarn == 0) beamOn = .8;
    } else if (beamOn > 0) {
      beamOn = math.max(0, beamOn - dt);
      final boss = activeBoss;
      // The beam opens from the ship to the ground: at the height of the
      // player it has not yet reached where it points, nor its full width.
      final top = (boss?.y ?? 0) + 18;
      final way = ((playerY - top) / (arenaHeight - top)).clamp(0.0, 1.0);
      final center = boss == null ? beamX : boss.x + (beamX - boss.x) * way;
      final half = 8 + 16 * way;
      if (_invulnerable <= 0 && (playerX - center).abs() < half) {
        _damagePlayer(SpaceDefeat.beam);
      }
    }
  }

  void _updateBossFall(double dt) {
    final fall = bossFall;
    if (fall == null) return;
    // Its little helpers go with it: none keeps shooting at the winner.
    for (final e in enemies) {
      _burst(e.x, e.y, 0xffffe28a, 6, SpaceSpark.star);
    }
    enemies.clear();
    fall
      ..timer -= dt
      ..y += 26 * dt
      .._nextBlast -= dt;
    shake = math.max(shake, .3);
    if (fall._nextBlast <= 0) {
      fall._nextBlast = .16;
      final x = fall.x + (_rng.nextDouble() - .5) * 76;
      final y = fall.y + (_rng.nextDouble() - .5) * 50;
      const colors = [0xffffe28a, 0xffff9de2, 0xff8df7ff];
      _ring(x, y, 34, colors[_rng.nextInt(3)]);
      _burst(x, y, colors[_rng.nextInt(3)], 7, SpaceSpark.star);
    }
    if (fall.timer <= 0) {
      _ring(fall.x, fall.y, 260, 0xffffffff, life: .7);
      _burst(fall.x, fall.y, 0xffffe28a, 26, SpaceSpark.paw);
      shake = 1;
      bossFall = null;
    }
  }

  void _ring(double x, double y, double reach, int color, {double life = .5}) =>
      rings.add(
        SpaceRing(x: x, y: y, reach: reach, colorHex: color, maxLife: life),
      );

  void _updateBullets(double dt) {
    for (final b in bullets) {
      b.age += dt;
      b.x += b.vx * dt;
      b.y += b.vy * dt;
      if (b.y < fadeOutY ||
          b.y > arenaHeight + 16 ||
          b.x < -16 ||
          b.x > arenaWidth + 16) {
        b.spent = true;
        continue;
      }

      // The bunkers belong to the player: only enemy fire wears them down.
      var hitBunker = false;
      for (final block in bunkers) {
        if (b.fromPlayer) break;
        if (block.hp <= 0) continue;
        if ((b.x - block.x).abs() <= block.width / 2 + b.radius &&
            (b.y - block.y).abs() <= block.height / 2 + b.radius) {
          block
            ..hp -= 1
            ..flash = .18;
          _spawnSparks(b.x, b.y, 0xff7deaff, count: 3);
          if (block.hp == 0) {
            _burst(block.x, block.y, 0xff7deaff, 5, SpaceSpark.scrap);
          }
          hitBunker = true;
          break;
        }
      }
      if (hitBunker) {
        b.spent = true;
        continue;
      }

      if (b.fromPlayer) {
        if (bossIntro > 0 || enterTimer > 0) continue;
        // A hit adds and removes enemies, but only a shot that goes through
        // keeps looking after it: the copy is made then, not for every shot.
        var targets = enemies;
        for (var i = 0; i < targets.length; i++) {
          final e = targets[i];
          // Everything it flew over in this step counts, or a fast shot
          // would jump past a thin enemy on a slow frame.
          if (e.touches(
            b.x,
            b.y - b.vy * dt / 2,
            b.radius,
            b.radius + (b.vy * dt / 2).abs(),
          )) {
            if (b.piercing) {
              if (!(b.hitEnemies ??= {}).add(e)) continue;
              if (identical(targets, enemies)) targets = enemies.toList();
            } else {
              b.spent = true;
            }
            _hurtEnemy(e, b.damage, hitX: b.x, hitY: b.y);
            _chargePaw(b.volley);
            if (!b.piercing) break;
          }
        }
      } else if (_invulnerable <= 0) {
        final hitMain =
            (b.x - playerX).abs() <= 14 + b.radius * 0.5 &&
            (b.y - playerY).abs() <= 14;
        if (hitMain) {
          b.spent = true;
          _damagePlayer(SpaceDefeat.shot);
        }
      }
    }
    // A beaten boss takes its shots along.
    bullets.removeWhere((b) => b.spent || (bossFall != null && !b.fromPlayer));
  }

  void _hurtEnemy(SpaceEnemy e, int damage, {double? hitX, double? hitY}) {
    if (!enemies.contains(e)) return;
    final before = e.hp;
    e.hp -= damage;
    e.flash = 0.14;
    if (e.isBoss && e.hp > 0) {
      while (e.nextRewardFraction > 0 &&
          e.hp / e.maxHp <= e.nextRewardFraction) {
        e.nextRewardFraction -= 0.25;
        coinDrops.add(
          SpaceCoinDrop(
            x: e.x + (_rng.nextDouble() - 0.5) * 40,
            y: e.y + 18,
            vx: (_rng.nextDouble() - 0.5) * 35,
            value: 5,
          ),
        );
      }
      final half = e.maxHp * .5;
      if (before > half && e.hp <= half) {
        bossRage = bossRageSeconds;
        _bossSpecialTimer = 1.6;
        _ring(e.x, e.y, 190, 0xffff5874, life: .8);
        pendingEvents.add(SpaceEvent.bossRage);
        const weapons = [
          SpacePowerType.spread,
          SpacePowerType.laser,
          SpacePowerType.rapid,
        ];
        drops.add(
          SpacePowerDrop(
            x: e.x,
            y: e.y + 20,
            type: switch (_tamed) {
              SpaceWeapon.spread => SpacePowerType.spread,
              SpaceWeapon.laser => SpacePowerType.laser,
              SpaceWeapon.rapid => SpacePowerType.rapid,
              _ => weapons[_rng.nextInt(3)],
            },
          ),
        );
      }
    }
    if (e.hp <= 0) {
      _defeatEnemy(e);
    } else {
      _burst(hitX ?? e.x, hitY ?? e.y, 0xffffffff, 3, SpaceSpark.star);
      pendingEvents.add(SpaceEvent.hit);
    }
  }

  /// Points never pile up: each one looks for a free spot above the others and
  /// the oldest leave when there are too many.
  void _pointsPopup(double x, double y, String text, bool special) {
    final small = popups.where((p) => p.size == 11).toList();
    if (small.length >= 5) popups.remove(small.first);
    var at = y;
    for (var tries = 0; tries < 4; tries++) {
      final clash = popups.any(
        (p) => (p.x - x).abs() < 28 && (p.y - at).abs() < 13,
      );
      if (!clash) break;
      at -= 13;
    }
    popups.add(
      SpacePopup(
        x: x,
        y: at,
        text: text,
        colorHex: special ? 0xffffef96 : 0xffffffff,
        life: .6,
        size: special ? 16 : 11,
      ),
    );
  }

  /// What is left behind matches what was hit: yarn bits, crumbs, leaves...
  static int _scrapColor(SpaceEnemyKind kind) => switch (kind) {
    SpaceEnemyKind.yarn || SpaceEnemyKind.megaYarn => 0xffc79bff,
    SpaceEnemyKind.miniYarn => 0xffffa8dd,
    SpaceEnemyKind.fish || SpaceEnemyKind.cyberFish => 0xffffa364,
    SpaceEnemyKind.alienCat || SpaceEnemyKind.alienMothership => 0xff9ef77b,
    SpaceEnemyKind.splitter => 0xffffd766,
    SpaceEnemyKind.diver => 0xffff7f94,
    SpaceEnemyKind.shielded => 0xff8fdc6a,
    SpaceEnemyKind.bomber => 0xffd9b3ff,
    SpaceEnemyKind.meteor => 0xffdba56a,
    _ => 0xffffe28a,
  };

  void _countCombo(SpaceEnemy e) {
    combo++;
    bestCombo = math.max(bestCombo, combo);
    _comboTimer = 1.7;
    final cheer = switch (combo) {
      5 => '¡Purrfecto!',
      10 => '¡Miauravilloso!',
      20 => '¡Gatástrofe!',
      _ => combo > 20 && combo % 10 == 0 ? '¡Leyenda felina!' : null,
    };
    if (cheer == null) return;
    joy = 1.6;
    // One cheer at a time: a paw strike can reach several at once.
    popups.removeWhere((p) => p.size == 20);
    popups.add(
      SpacePopup(
        x: arenaWidth / 2,
        y: 44,
        text: '$cheer ×$combo',
        colorHex: 0xffffe28a,
        life: 1.3,
        size: 20,
      ),
    );
  }

  void _defeatEnemy(SpaceEnemy e) {
    enemies.remove(e);
    _kills++;
    _countCombo(e);
    _ring(e.x, e.y, e.isBoss ? 120 : 24, _scrapColor(e.kind), life: .35);
    score += e.points;
    pendingEvents.add(e.isBoss ? SpaceEvent.bossDown : SpaceEvent.enemyDown);

    final scrap = _scrapColor(e.kind);
    _burst(e.x, e.y, scrap, e.isBoss ? 20 : 6, SpaceSpark.scrap);
    _burst(e.x, e.y, scrap, e.isBoss ? 10 : 3, SpaceSpark.star);
    final special = e.isBoss || e.kind == SpaceEnemyKind.ufo;
    _pointsPopup(e.x, e.y - 6, '+${e.points}', special);

    if (e.kind == SpaceEnemyKind.splitter) {
      for (final off in [-16.0, 16.0]) {
        enemies.add(
          SpaceEnemy(
            x: (e.x + off).clamp(20.0, arenaWidth - 20.0),
            y: e.y + 4,
            kind: SpaceEnemyKind.miniYarn,
            hp: 1,
            maxHp: 1,
            width: 20,
            height: 18,
          ),
        );
      }
    }

    if (e.isBoss) {
      bossFall = SpaceBossFall(kind: e.kind, x: e.x, y: e.y);
      bossRage = beamWarn = beamOn = 0;
      // The prize is earned here; the explosion must not put it at risk.
      if (level == spaceLevels.length) campaignCompleted = true;
      for (var i = 0; i < 8; i++) {
        coinDrops.add(
          SpaceCoinDrop(
            x: (e.x + (i - 3.5) * 14).clamp(24.0, arenaWidth - 24.0),
            y: e.y + (_rng.nextDouble() - 0.5) * 20,
            vx: (i - 3.5) * 18,
            vy: 82 + _rng.nextDouble() * 34,
            value: 5,
          ),
        );
      }
      drops.add(SpacePowerDrop(x: e.x, y: e.y, type: SpacePowerType.duo));
      return;
    }

    if (!_guaranteedDuoDropped && _kills >= 6) {
      _guaranteedDuoDropped = true;
      drops.add(SpacePowerDrop(x: e.x, y: e.y, type: SpacePowerType.duo));
      return;
    }

    final dropChance = e.kind == SpaceEnemyKind.ufo
        ? .4
        : time - _lastCan < pace.canGap
        ? 0.0
        : pace.canChance;
    if (_rng.nextDouble() < dropChance) {
      _lastCan = time;
      const types = SpacePowerType.values;
      final type = types[_rng.nextInt(types.length)];
      drops.add(SpacePowerDrop(x: e.x, y: e.y, type: type));
    }

    final coinChance = e.kind == SpaceEnemyKind.ufo ? 1.0 : 0.36;
    if (_rng.nextDouble() <= coinChance) {
      final count = e.kind == SpaceEnemyKind.ufo ? 3 : 1;
      for (var i = 0; i < count; i++) {
        coinDrops.add(
          SpaceCoinDrop(
            x: e.x + (i - (count - 1) / 2) * 14,
            y: e.y + 4,
            vx: (_rng.nextDouble() - 0.5) * 24,
            value:
                e.kind == SpaceEnemyKind.shielded ||
                    e.kind == SpaceEnemyKind.ufo
                ? 5
                : 3,
          ),
        );
      }
    }
  }

  void _damagePlayer(SpaceDefeat cause) {
    if (shield) {
      shield = false;
      _invulnerable = 1.0;
      _spawnSparks(playerX, playerY, 0xffa7ecff, count: 12);
      popups.add(
        SpacePopup(
          x: playerX,
          y: playerY - 26,
          text: '¡Escudo roto!',
          colorHex: 0xffa7ecff,
        ),
      );
      pendingEvents.add(SpaceEvent.hit);
      return;
    }
    lives = math.max(0, lives - 1);
    shake = 1;
    hurtFlash = hurtSeconds;
    combo = 0;
    _ring(playerX, playerY, 60, 0xffff788a);
    _invulnerable = 1.5;
    _spawnSparks(playerX, playerY, 0xffff788a, count: 12);
    pendingEvents.add(SpaceEvent.hurt);
    if (lives == 0) {
      over = true;
      defeat = cause;
    }
  }

  void _updateDrops(double dt) {
    drops.removeWhere((d) {
      d.y += d.vy * dt;
      if (d.y > arenaHeight + 18) return true;
      final caughtMain =
          (d.x - playerX).abs() <= 24 && (d.y - playerY).abs() <= 20;
      final caughtPartner =
          duoActive &&
          (d.x - partnerX).abs() <= _partnerReach &&
          (d.y - playerY).abs() <= 20;
      if (caughtMain || caughtPartner) {
        applyPower(d.type);
        _spawnSparks(d.x, d.y, 0xffffef9a, count: 10);
        return true;
      }
      return false;
    });
  }

  void _updateCoinDrops(double dt) {
    coinDrops.removeWhere((c) {
      final dxMain = playerX - c.x;
      final dyMain = playerY - c.y;
      final distMain = math.sqrt(dxMain * dxMain + dyMain * dyMain);
      if (distMain < 60 && distMain > 1) {
        c.vx += (dxMain / distMain) * 260 * dt;
        c.vy += (dyMain / distMain) * 180 * dt;
      } else if (duoActive) {
        final dxP = partnerX - c.x;
        final dyP = playerY - c.y;
        final distP = math.sqrt(dxP * dxP + dyP * dyP);
        if (distP < 56 && distP > 1) {
          c.vx += (dxP / distP) * 260 * dt;
          c.vy += (dyP / distP) * 180 * dt;
        }
      }
      c.x = (c.x + c.vx * dt).clamp(12.0, arenaWidth - 12.0);
      c.y += c.vy * dt;
      if (c.y > arenaHeight + 18) return true;

      final caughtMain =
          (c.x - playerX).abs() <= 24 && (c.y - playerY).abs() <= 20;
      final caughtPartner =
          duoActive &&
          (c.x - partnerX).abs() <= _partnerReach &&
          (c.y - playerY).abs() <= 20;
      if (caughtMain || caughtPartner) {
        coinsCollected += c.value;
        popups.add(
          SpacePopup(
            x: c.x,
            y: c.y - 14,
            text: '+${c.value}',
            colorHex: 0xffffd34d,
            life: 0.6,
          ),
        );
        _spawnSparks(c.x, c.y, 0xffffe566, count: 6);
        pendingEvents.add(SpaceEvent.coin);
        return true;
      }
      return false;
    });
  }

  void _updateEffects(double dt) {
    for (final p in particles) {
      p.x += p.vx * dt;
      p.y += p.vy * dt;
      p.life -= dt;
    }
    particles.removeWhere((p) => p.life <= 0);
    for (final ring in rings) {
      ring.life -= dt;
    }
    rings.removeWhere((ring) => ring.life <= 0);
    for (final pop in popups) {
      pop.y -= 24 * dt;
      pop.life -= dt;
    }
    popups.removeWhere((p) => p.life <= 0);
  }

  void _burst(double x, double y, int color, int count, SpaceSpark shape) {
    // Many things may burst at once; old bits give way to new ones.
    if (particles.length > 160) particles.removeRange(0, 40);
    for (var i = 0; i < count; i++) {
      final angle = _rng.nextDouble() * math.pi * 2;
      final speed = 50 + _rng.nextDouble() * 120;
      final life = .45 + _rng.nextDouble() * .35;
      particles.add(
        SpaceParticle(
          x: x,
          y: y,
          vx: math.cos(angle) * speed,
          vy: math.sin(angle) * speed,
          life: life,
          maxLife: life,
          colorHex: color,
          size: 3 + _rng.nextDouble() * 3,
          shape: shape,
          spin: (_rng.nextDouble() - .5) * 14,
        ),
      );
    }
  }

  void _spawnSparks(double x, double y, int colorHex, {int count = 6}) {
    if (particles.length >= 160) return;
    for (var i = 0; i < count; i++) {
      final angle = _rng.nextDouble() * math.pi * 2;
      final speed = 40 + _rng.nextDouble() * 90;
      particles.add(
        SpaceParticle(
          x: x,
          y: y,
          vx: math.cos(angle) * speed,
          vy: math.sin(angle) * speed,
          life: 0.45,
          maxLife: 0.45,
          colorHex: colorHex,
        ),
      );
    }
  }
}
