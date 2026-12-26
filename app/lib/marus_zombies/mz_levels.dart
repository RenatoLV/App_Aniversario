import 'mz_catalog.dart';

class MzSpawn {
  const MzSpawn(
    this.time,
    this.row,
    this.kind, {
    this.shiny = false,
    this.wave = 0,
  });
  final double time;
  final int row;
  final MzEnemy kind;
  final bool shiny;
  final int wave;
}

class MzLevel {
  const MzLevel(this.id, {this.mode = MzMode.campaign, this.seed = 0});
  final int id, seed;
  final MzMode mode;
  MzWorld get world =>
      id >= 50 ? MzWorld.cemetery : MzWorld.values[(id ~/ 10).clamp(0, 4)];
  int get number => id % 10 + 1;
  bool get finale => number == 10;
  bool get boss => id == 49 && mode != MzMode.survival;
  String get title => '${world.title} · $number';
  int get startingCatnip => id == 0 ? 200 : 150;
  List<int> get rows => id == 0 ? [1, 2, 3] : [0, 1, 2, 3, 4];
  String get objective => id == 0
      ? 'Conserva al menos un Lanzador.'
      : 'No pierdas más de tres defensores.';
  List<MzCat> get allowed => mode == MzMode.challenge
      ? [
          MzCat.launcher,
          MzCat.sunflower,
          MzCat.barrier,
          MzCat.ice,
          MzCat.catapult,
          // The one its world unlocks.
          switch (world) {
            MzWorld.pirates => MzCat.spring,
            MzWorld.west => MzCat.lightning,
            MzWorld.future => MzCat.laser,
            _ => MzCat.boomerang,
          },
        ]
      : mzUnlockedCats(world == MzWorld.cemetery ? 10 : id);

  /// What the player can bring: every card already won, also to the first
  /// missions. Only the daily challenge lends a closed team.
  List<MzCat> choices(int highest) =>
      mode == MzMode.challenge ? allowed : mzUnlockedCats(highest);

  /// Mummies carried in by each sandstorm of Egypt.
  int get stormSize => world != MzWorld.egypt
      ? 0
      : number >= 5
      ? 2
      : 1;

  /// Ghosts that every full moon of the cemetery wakes up.
  int get moonSize => world != MzWorld.cemetery || number < 5
      ? 0
      : number >= 8
      ? 2
      : 1;

  /// Column of the track in the West: it moves closer to the horde.
  int get rail => const [1, 1, 2, 1, 2, 1, 3, 2, 3, 2][number - 1];

  /// The giant that closes each of the first five worlds is a small boss.
  bool get chief => finale && id != 49 && mode != MzMode.survival;
  String get chiefName =>
      'Gatantúar ${switch (world) {
        MzWorld.patio => 'del Patio',
        MzWorld.cemetery => 'Sepulturero',
        MzWorld.egypt => 'Faraón',
        MzWorld.pirates => 'Capitán',
        _ => 'Forajido',
      }}';
  static const chiefHealth = 3900.0;
  List<MzEnemy> get enemies => [
    MzEnemy.common,
    if (id >= 2) MzEnemy.cone,
    if (id >= 6) MzEnemy.bucket,
    if (id >= 8) MzEnemy.flag,
    ...switch (world) {
      MzWorld.patio => <MzEnemy>[],
      MzWorld.cemetery => [if (number >= 5) MzEnemy.ghost],
      MzWorld.egypt => [
        MzEnemy.mummy,
        if (number >= 3) MzEnemy.pharaoh,
        if (number >= 5) MzEnemy.thief,
      ],
      MzWorld.pirates => [
        MzEnemy.corsair,
        if (number >= 3) MzEnemy.parrot,
        if (number >= 5) MzEnemy.cannon,
      ],
      MzWorld.west => [MzEnemy.pianist, if (number >= 3) MzEnemy.miner],
      MzWorld.future => [MzEnemy.mecha, if (number >= 3) MzEnemy.shield],
    },
    if (id >= 4) MzEnemy.paper,
    if (hasGiant) ...[MzEnemy.giant, MzEnemy.imp],
    if (boss) MzEnemy.boss,
  ];

  /// The giant closes each world: from its seventh mission, and at the end of
  /// the first one.
  bool get hasGiant => id == 9 || (world != MzWorld.patio && number >= 7);

  /// 1 to 60, in the order they are played.
  int get step => mzWorldOrder.indexOf(world) * 10 + number;

  int get waveCount =>
      id == 0 ? 4 : 5 + (number ~/ 2) + (mzWorldOrder.indexOf(world) + 1) ~/ 2;

  /// Waves led by a flag: always the last one, and also the middle one when
  /// the mission is long.
  bool hugeWave(int wave) =>
      id > 0 &&
      (wave == waveCount || (waveCount >= 8 && wave == waveCount ~/ 2));

  static const firstWave = 16.0, waveGap = 21.0;

  /// The invasion in waves, each with a budget that grows. The times are the
  /// latest possible: clearing the garden brings the next wave sooner.
  /// It is always the same for a level and seed.
  List<MzSpawn> get spawns {
    final result = <MzSpawn>[];
    var rng = (seed * 31 + id * 7919 + 97) & 0x7fffffff;
    int random(int max) {
      rng = (rng * 1664525 + 1013904223) & 0x7fffffff;
      return (rng >> 8) % max;
    }

    final choices = enemies
        .where(
          (e) => ![
            MzEnemy.boss,
            MzEnemy.flag,
            MzEnemy.giant,
            MzEnemy.imp,
          ].contains(e),
        )
        .toList();
    // Every enemy of the mission appears at least once, the new ones first.
    final debut = choices.reversed.where((e) => e != MzEnemy.common).toList();
    final bag = <int>[];
    int nextRow() {
      if (bag.isEmpty) {
        bag.addAll(rows);
        for (var i = bag.length - 1; i > 0; i--) {
          final j = random(i + 1), row = bag[i];
          bag[i] = bag[j];
          bag[j] = row;
        }
      }
      return bag.removeLast();
    }

    var miners = 0;
    for (var wave = 1; wave <= waveCount; wave++) {
      final huge = hugeWave(wave);
      final at = firstWave + (wave - 1) * (id == 0 ? 19.0 : waveGap);
      var budget = id == 0
          ? wave
          : (1 + wave * (.39 + step * .013) * (huge ? 1.6 : 1)).round();
      var delay = 0.0;
      final counts = <MzEnemy, int>{};
      void add(MzEnemy kind) {
        counts.update(kind, (n) => n + 1, ifAbsent: () => 1);
        result.add(
          MzSpawn(
            at + delay,
            nextRow(),
            kind,
            wave: wave,
            shiny: id >= 4 && result.length % 10 == 6,
          ),
        );
        delay += huge ? .8 : 1.7;
      }

      if (huge) {
        add(id >= 8 ? MzEnemy.flag : MzEnemy.common);
        if (hasGiant && wave == waveCount) {
          add(MzEnemy.giant);
          budget -= MzEnemy.giant.threat ~/ 2;
        }
      }
      while (budget > 0) {
        final open = choices
            .where(
              (e) =>
                  e.threat <= budget &&
                  (wave > 2 || e == MzEnemy.common) &&
                  // They appear behind the defense: only a few per mission.
                  (e != MzEnemy.miner || miners < 3) &&
                  (![
                        MzEnemy.cannon,
                        MzEnemy.pianist,
                        MzEnemy.parrot,
                        MzEnemy.corsair,
                      ].contains(e) ||
                      (counts[e] ?? 0) < 2),
            )
            .toList();
        final first = debut.where(open.contains).firstOrNull;
        final kind = first ?? open[random(open.length)];
        debut.remove(kind);
        if (kind == MzEnemy.miner) miners++;
        budget -= kind.threat;
        add(kind);
      }
    }
    if (boss) {
      result.add(
        MzSpawn(result.last.time + 12, 2, MzEnemy.boss, wave: waveCount + 1),
      );
    }
    return result;
  }
}

// IDs 0..49 are unchanged; cemetery IDs 50..59 are inserted chronologically.
final mzCampaign = [
  ...List.generate(10, MzLevel.new),
  ...List.generate(10, (i) => MzLevel(50 + i)),
  ...List.generate(40, (i) => MzLevel(10 + i)),
];

List<MzLevel> mzLevelsForWorld(MzWorld world) =>
    mzCampaign.where((l) => l.world == world).toList();
MzLevel? mzNextLevel(MzLevel level) {
  final index = mzCampaign.indexWhere((l) => l.id == level.id);
  return index < 0 || index == mzCampaign.length - 1
      ? null
      : mzCampaign[index + 1];
}

int mzCampaignNumber(int id) => mzCampaign.indexWhere((l) => l.id == id) + 1;
