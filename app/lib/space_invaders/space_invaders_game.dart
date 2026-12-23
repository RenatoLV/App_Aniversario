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
  coin,
  hurt,
  waveClear,
  ufo,
  bossWarn,
  bossDown,
}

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
    skyTop: 0xff0d1533,
    skyMid: 0xff1b2656,
    skyBottom: 0xff281b49,
  ),
  SpaceLevelDef(
    level: 2,
    name: 'Cinturón de Croquetas',
    bossKind: SpaceEnemyKind.cyberFish,
    bossName: 'Rey Pez Acorazado',
    bossHp: 56,
    skyTop: 0xff091f2e,
    skyMid: 0xff14394d,
    skyBottom: 0xff1f284f,
  ),
  SpaceLevelDef(
    level: 3,
    name: 'Nebulosa Alien-Miau',
    bossKind: SpaceEnemyKind.alienMothership,
    bossName: 'Nodriza Alien-Miau',
    bossHp: 76,
    skyTop: 0xff0b2220,
    skyMid: 0xff153f34,
    skyBottom: 0xff1a2b4a,
  ),
  SpaceLevelDef(
    level: 4,
    name: 'Noche Polar Estelar',
    bossKind: SpaceEnemyKind.churuMech,
    bossName: 'Trineo Mecánico Churu',
    bossHp: 98,
    skyTop: 0xff10183a,
    skyMid: 0xff1c325e,
    skyBottom: 0xff2b1f4d,
  ),
  SpaceLevelDef(
    level: 5,
    name: 'Fortaleza Galáctica',
    bossKind: SpaceEnemyKind.emperorWhiskers,
    bossName: 'Gran Emperador Bigotes',
    bossHp: 125,
    skyTop: 0xff1f1030,
    skyMid: 0xff391849,
    skyBottom: 0xff1e2452,
  ),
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

  bool get isFormation =>
      !isBoss &&
      kind != SpaceEnemyKind.ufo &&
      kind != SpaceEnemyKind.meteor &&
      kind != SpaceEnemyKind.diver;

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
  });

  double x, y, vx, vy, radius;
  final bool fromPlayer;
  final bool piercing;
  final int damage;
  final int colorHex;
  final Set<SpaceEnemy> hitEnemies = {};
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
  });

  double x, y, vx, vy, life, maxLife, size;
  final int colorHex;
}

class SpacePopup {
  SpacePopup({
    required this.x,
    required this.y,
    required this.text,
    required this.colorHex,
    this.life = 1.0,
  });

  double x, y, life;
  final String text;
  final int colorHex;
}

/// Pure Dart arcade engine for Miau Invaders with 5 themed levels,
/// distinct enemies, boss fights, dual-cat team-ups and live coin drops.
class SpaceInvadersGame {
  static const double arenaWidth = 360.0;
  static const double arenaHeight = 490.0;
  static const double playerY = 446.0;
  static const double shipHalfW = 18.0;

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
  bool _guaranteedDuoDropped = false;

  double duoTimer = 0;
  double weaponTimer = 0;
  SpaceWeapon weapon = SpaceWeapon.normal;
  int weaponLevel = 1;
  double waveBannerTimer = 2.0;
  String waveBannerText = 'NIVEL 1 · OLEADA 1';

  final List<SpaceEnemy> enemies = [];
  final List<SpaceBullet> bullets = [];
  final List<SpacePowerDrop> drops = [];
  final List<SpaceCoinDrop> coinDrops = [];
  final List<SpaceBunkerBlock> bunkers = [];
  final List<SpaceParticle> particles = [];
  final List<SpacePopup> popups = [];
  final List<SpaceEvent> pendingEvents = [];

  SpaceLevelDef get levelDef {
    final index = (level - 1) % spaceLevels.length;
    return spaceLevels[index];
  }

  SpaceEnemy? get activeBoss {
    for (final e in enemies) {
      if (e.isBoss) return e;
    }
    return null;
  }

  SpaceCat get partnerCat =>
      leadCat == SpaceCat.maru ? SpaceCat.lady : SpaceCat.maru;

  bool get duoActive => duoTimer > 0;

  double get partnerX {
    final offset = playerX > arenaWidth * .62 ? -40.0 : 40.0;
    return (playerX + offset).clamp(20.0, arenaWidth - 20.0);
  }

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
    waveBannerTimer = 2.0;
    _enemyFireCooldown = math.max(0.42, 1.25 - level * 0.08);
    _meteorCooldown = math.max(1.8, 3.8 - level * 0.35);

    if (subWave == 3) {
      _spawnBoss(levelDef);
    } else {
      _spawnFormation(targetLevel, subWave);
      waveBannerText = subWave == 1
          ? 'NIVEL $level · ${levelDef.name.toUpperCase()}'
          : 'OLEADA $level-$subWave';
    }

    for (final b in bunkers) {
      if (b.hp > 0 && b.hp < 3) b.hp = math.min(3, b.hp + 1);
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
            diveTimer: 2.2 + c * 0.7 + r * 0.5,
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
        y: 84,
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
    waveBannerText = '¡JEFE! ${def.bossName.toUpperCase()}';
    pendingEvents.add(SpaceEvent.bossWarn);
  }

  void moveBy(double deltaX) {
    if (over) return;
    playerX = (playerX + deltaX).clamp(shipHalfW + 4, arenaWidth - shipHalfW - 4);
  }

  void moveTo(double x) {
    if (over) return;
    playerX = x.clamp(shipHalfW + 4, arenaWidth - shipHalfW - 4);
  }

  bool tryFire() {
    if (over || _fireCooldown > 0) return false;
    final currentWeapon = weaponTimer > 0 ? weapon : SpaceWeapon.normal;
    final overdrive = weaponTimer > 0 && weaponLevel >= 2;
    _fireCooldown = switch (currentWeapon) {
      SpaceWeapon.rapid => overdrive ? 0.11 : 0.14,
      SpaceWeapon.laser => overdrive ? 0.20 : 0.24,
      SpaceWeapon.spread => overdrive ? 0.26 : 0.30,
      SpaceWeapon.normal => 0.28,
    };

    final origins = [
      (x: playerX, main: true),
      if (duoActive) (x: partnerX, main: false),
    ];

    for (final origin in origins) {
      final shotColor = origin.main
          ? (leadCat == SpaceCat.maru ? 0xffffe67d : 0xffffa6da)
          : (partnerCat == SpaceCat.maru ? 0xffffe67d : 0xffffa6da);
      switch (currentWeapon) {
        case SpaceWeapon.normal:
          bullets.add(
            SpaceBullet(
              x: origin.x,
              y: playerY - 18,
              vx: 0,
              vy: -385,
              fromPlayer: true,
              colorHex: shotColor,
            ),
          );
        case SpaceWeapon.rapid:
          final offsets = overdrive ? [-8.0, 0.0, 8.0] : [-6.0, 6.0];
          for (final dx in offsets) {
            bullets.add(
              SpaceBullet(
                x: origin.x + dx,
                y: playerY - 16,
                vx: 0,
                vy: -435,
                fromPlayer: true,
                colorHex: 0xff8df7ff,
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
                vx: vx,
                vy: -375,
                fromPlayer: true,
                colorHex: 0xffffcf70,
              ),
            );
          }
        case SpaceWeapon.laser:
          bullets.add(
            SpaceBullet(
              x: origin.x,
              y: playerY - 22,
              vx: 0,
              vy: -555,
              fromPlayer: true,
              piercing: true,
              damage: overdrive ? 3 : 2,
              colorHex: 0xff70ffcf,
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
    switch (type) {
      case SpacePowerType.duo:
        duoTimer = math.min(20.0, math.max(duoTimer, 0) + 12.0);
        popups.add(
          SpacePopup(
            x: playerX,
            y: playerY - 32,
            text: '¡Dúo ${partnerCat == SpaceCat.maru ? 'Maru' : 'Lady'}!',
            colorHex: 0xffffc0ea,
          ),
        );
      case SpacePowerType.spread:
        weaponLevel = (weapon == SpaceWeapon.spread && weaponTimer > 0) ? 2 : 1;
        weapon = SpaceWeapon.spread;
        weaponTimer = 11.5;
        popups.add(
          SpacePopup(
            x: playerX,
            y: playerY - 32,
            text: weaponLevel == 2 ? '¡Quíntuple!' : '¡Disparo triple!',
            colorHex: 0xffffd878,
          ),
        );
      case SpacePowerType.laser:
        weaponLevel = (weapon == SpaceWeapon.laser && weaponTimer > 0) ? 2 : 1;
        weapon = SpaceWeapon.laser;
        weaponTimer = 10.5;
        popups.add(
          SpacePopup(
            x: playerX,
            y: playerY - 32,
            text: weaponLevel == 2 ? '¡Súper Láser!' : '¡Láser perforante!',
            colorHex: 0xff7dffdb,
          ),
        );
      case SpacePowerType.rapid:
        weaponLevel = (weapon == SpaceWeapon.rapid && weaponTimer > 0) ? 2 : 1;
        weapon = SpaceWeapon.rapid;
        weaponTimer = 10.5;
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

  void step(
    double dt, {
    double moveInput = 0,
    bool firing = false,
  }) {
    if (over || victory) return;
    final clampedDt = dt.clamp(0.0, 0.05);
    time += clampedDt;
    if (_fireCooldown > 0) _fireCooldown = math.max(0, _fireCooldown - clampedDt);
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

    _updateEnemies(clampedDt);
    _updateBullets(clampedDt);
    _updateDrops(clampedDt);
    _updateCoinDrops(clampedDt);
    _updateEffects(clampedDt);

    final mainThreatAlive = enemies.any(
      (e) => e.kind != SpaceEnemyKind.ufo && e.kind != SpaceEnemyKind.meteor,
    );
    if (celebrationTimer > 0) {
      _updateCelebration(clampedDt);
    } else if (!mainThreatAlive && !over) {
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
    bullets.removeWhere((b) => !b.fromPlayer);
    waveBannerText = '¡GALAXIA A SALVO!';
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
      var hitEdge = false;
      for (final e in formation) {
        e.age += dt;
        e.x += _marchDir * speed * dt;
        if (e.flash > 0) e.flash = math.max(0, e.flash - dt);
        if ((_marchDir > 0 && e.x >= arenaWidth - 22) ||
            (_marchDir < 0 && e.x <= 22)) {
          hitEdge = true;
        }
      }
      if (hitEdge) {
        _marchDir = -_marchDir;
        for (final e in formation) {
          e.y += 13.0;
          if (e.y >= playerY - 24) {
            lives = 0;
            over = true;
            pendingEvents.add(SpaceEvent.hurt);
          }
        }
      }
    }

    // Divers (Galaga-inspired sine dive) + meteors + UFO + Bosses.
    for (final e in enemies.toList()) {
      e.age += dt;
      if (e.flash > 0) e.flash = math.max(0, e.flash - dt);

      if (e.kind == SpaceEnemyKind.diver) {
        e.y += (58 + level * 6) * dt;
        e.x = (e.x + math.sin(e.age * 4.5) * 95 * dt).clamp(18.0, arenaWidth - 18.0);
        if (_invulnerable <= 0 &&
            (e.x - playerX).abs() <= 20 &&
            (e.y - playerY).abs() <= 18) {
          enemies.remove(e);
          _damagePlayer();
          continue;
        }
        if (e.y > arenaHeight + 20) {
          e.y = 44;
          e.x = (e.baseX > 20 ? e.baseX : _rng.nextDouble() * (arenaWidth - 60) + 30);
        }
      } else if (e.kind == SpaceEnemyKind.meteor) {
        e.x += e.vx * dt;
        e.y += e.vy * dt;
        if (_invulnerable <= 0 &&
            (e.x - playerX).abs() <= 20 &&
            (e.y - playerY).abs() <= 18) {
          enemies.remove(e);
          _damagePlayer();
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
        .where((e) => e.kind != SpaceEnemyKind.ufo && e.kind != SpaceEnemyKind.meteor && !e.isBoss)
        .toList();
    if (shooters.isNotEmpty) {
      _enemyFireCooldown -= dt;
      if (_enemyFireCooldown <= 0 && !over) {
        final shooter = shooters[_rng.nextInt(shooters.length)];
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
                colorHex: 0xffa6d8ff,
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
              colorHex: shooter.kind == SpaceEnemyKind.alienCat ||
                      shooter.kind == SpaceEnemyKind.shielded
                  ? 0xff8df77a
                  : 0xffff7a9a,
            ),
          );
        }
        _enemyFireCooldown = math.max(0.36, 1.18 - level * 0.08) + _rng.nextDouble() * 0.42;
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

  void _updateBoss(SpaceEnemy boss, double dt) {
    final enraged = boss.hp <= boss.maxHp * 0.5;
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
              ),
            );
          }
          boss.bossFireTimer = enraged ? 0.85 : 1.15;
        case SpaceEnemyKind.alienMothership:
          for (final vx in enraged ? [-110.0, -45.0, 45.0, 110.0] : [-65.0, 0.0, 65.0]) {
            bullets.add(
              SpaceBullet(
                x: boss.x,
                y: boss.y + 26,
                vx: vx,
                vy: 195,
                fromPlayer: false,
                radius: 5.5,
                colorHex: 0xff8df77a,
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
                colorHex: 0xff8fe6ff,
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
                colorHex: 0xffff79d1,
              ),
            );
          }
          boss.bossFireTimer = enraged ? 0.78 : 1.08;
      }
    }

    // Boss periodically calls 2 escorts if few helpers remain.
    boss.bossSummonTimer -= dt;
    final helperCount = enemies.where((e) => !e.isBoss && e.kind != SpaceEnemyKind.ufo).length;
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

  void _updateBullets(double dt) {
    final removedBullets = <SpaceBullet>{};
    for (final b in bullets) {
      b.x += b.vx * dt;
      b.y += b.vy * dt;
      if (b.y < -16 || b.y > arenaHeight + 16 || b.x < -16 || b.x > arenaWidth + 16) {
        removedBullets.add(b);
        continue;
      }

      // The bunkers belong to the player: only enemy fire wears them down.
      var hitBunker = false;
      for (final block in bunkers) {
        if (b.fromPlayer) break;
        if (block.hp <= 0) continue;
        if ((b.x - block.x).abs() <= block.width / 2 + b.radius &&
            (b.y - block.y).abs() <= block.height / 2 + b.radius) {
          block.hp--;
          _spawnSparks(b.x, b.y, 0xffd7c19e, count: 4);
          hitBunker = true;
          break;
        }
      }
      if (hitBunker) {
        removedBullets.add(b);
        continue;
      }

      if (b.fromPlayer) {
        for (final e in enemies.toList()) {
          if (b.hitEnemies.contains(e)) continue;
          if ((b.x - e.x).abs() <= e.width / 2 + b.radius &&
              (b.y - e.y).abs() <= e.height / 2 + b.radius) {
            b.hitEnemies.add(e);
            e.hp -= b.damage;
            e.flash = 0.14;
            if (!b.piercing) removedBullets.add(b);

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
            }

            if (e.hp <= 0) {
              _defeatEnemy(e);
            } else {
              _spawnSparks(b.x, b.y, 0xffffffff, count: 4);
              pendingEvents.add(SpaceEvent.hit);
            }
            if (!b.piercing) break;
          }
        }
      } else if (_invulnerable <= 0) {
        final hitMain =
            (b.x - playerX).abs() <= 14 + b.radius * 0.5 &&
            (b.y - playerY).abs() <= 14;
        if (hitMain) {
          removedBullets.add(b);
          _damagePlayer();
        }
      }
    }
    bullets.removeWhere(removedBullets.contains);
  }

  void _defeatEnemy(SpaceEnemy e) {
    enemies.remove(e);
    _kills++;
    score += e.points;
    pendingEvents.add(e.isBoss ? SpaceEvent.bossDown : SpaceEvent.enemyDown);

    _spawnSparks(
      e.x,
      e.y,
      e.isBoss
          ? 0xffffe580
          : e.kind == SpaceEnemyKind.ufo
          ? 0xffffdf76
          : e.kind == SpaceEnemyKind.alienCat
          ? 0xff9ef77b
          : 0xffff91c8,
      count: e.isBoss ? 26 : (e.kind == SpaceEnemyKind.ufo ? 14 : 8),
    );
    popups.add(
      SpacePopup(
        x: e.x,
        y: e.y - 6,
        text: '+${e.points}',
        colorHex: e.isBoss || e.kind == SpaceEnemyKind.ufo ? 0xffffef96 : 0xffffffff,
        life: 0.85,
      ),
    );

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

    if (!_guaranteedDuoDropped && _kills >= 3) {
      _guaranteedDuoDropped = true;
      drops.add(SpacePowerDrop(x: e.x, y: e.y, type: SpacePowerType.duo));
      return;
    }

    final dropChance = e.kind == SpaceEnemyKind.ufo ? 1.0 : 0.22;
    if (_rng.nextDouble() <= dropChance) {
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
            value: e.kind == SpaceEnemyKind.shielded || e.kind == SpaceEnemyKind.ufo
                ? 5
                : 3,
          ),
        );
      }
    }
  }

  void _damagePlayer() {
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
    _invulnerable = 1.5;
    _spawnSparks(playerX, playerY, 0xffff788a, count: 12);
    pendingEvents.add(SpaceEvent.hurt);
    if (lives == 0) {
      over = true;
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
          (d.x - partnerX).abs() <= 22 &&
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
          (c.x - partnerX).abs() <= 22 &&
          (c.y - playerY).abs() <= 20;
      if (caughtMain || caughtPartner) {
        coinsCollected += c.value;
        popups.add(
          SpacePopup(
            x: c.x,
            y: c.y - 14,
            text: '+${c.value}🪙',
            colorHex: 0xffffe566,
            life: 0.7,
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
    for (final pop in popups) {
      pop.y -= 24 * dt;
      pop.life -= dt;
    }
    popups.removeWhere((p) => p.life <= 0);
  }

  void _spawnSparks(double x, double y, int colorHex, {int count = 6}) {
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
