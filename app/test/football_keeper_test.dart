import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:nuestro_rincon/football_game.dart';

const left = Offset(124, 250), right = Offset(276, 250);

({int goals, int coins}) play(
  Offset Function(int) target, {
  int shots = 400,
  int seed = 7,
  double Function(int)? curve,
}) {
  var coins = 0;
  late final FootballGame game;
  game = FootballGame(
    random: Random(seed),
    onResult: (r, _, _) {
      if (r == FootballResult.goal) coins += game.goalCoins;
    },
  );
  for (var n = 0; n < shots; n++) {
    game.shoot(FootballGame.origin, target(n), .12, curve: curve?.call(n) ?? 0);
    while (!game.ready) {
      game.tick(1 / 60);
    }
  }
  final goals = game.goals;
  game.dispose();
  return (goals: goals, coins: coins);
}

void main() {
  test('Repeating the same corner stops being a guaranteed goal', () {
    final same = play((_) => left);
    expect(same.goals, lessThan(200)); // It was 400 of 400.
    expect(same.coins, lessThan(400 * 40 * .2));
  });

  test('Alternating corners is a pattern the keeper also learns', () {
    expect(play((n) => n.isEven ? left : right).goals, lessThan(200));
  });

  test('Mixing corners beats any fixed pattern', () {
    final rng = Random(3);
    final sides = List.generate(400, (_) => rng.nextBool() ? left : right);
    final mixed = play((n) => sides[n]);
    expect(mixed.goals, inInclusiveRange(200, 300));
    expect(mixed.coins, greaterThan(play((_) => left).coins * 2));
  });

  test('A curved shot leaves wide and still arrives where it was aimed', () {
    double crossing(double curve, {double frame = 1 / 60}) {
      final game = FootballGame()..keeperX = -500;
      game.shoot(FootballGame.origin, left, .12, curve: curve);
      while (game.result == null) {
        game.tick(frame);
      }
      expect(game.result, FootballResult.goal);
      final x = game.ball.dx;
      game.dispose();
      return x;
    }

    final straight = crossing(0);
    for (final curve in [-.3, .3, .5]) {
      expect(crossing(curve), closeTo(straight, 6));
      expect(crossing(curve, frame: .05), closeTo(straight, 6));
    }
    final bent = FootballGame();
    bent.shoot(FootballGame.origin, left, .12, curve: .5);
    bent.tick(.05);
    expect(bent.ball.dx, greaterThan(200)); // Starts to the other side.
    bent.dispose();
  });

  test('Curving always the same way does not restore the perfect shot', () {
    for (final curve in [-.5, .5]) {
      expect(play((_) => left, curve: (_) => curve).goals, lessThan(200));
    }
  });

  test(
    'A bend beats a keeper who had read the corner, but only as a surprise',
    () {
      final straight = play((_) => left);
      final rng = Random(5);
      final bends = List.generate(400, (_) => rng.nextInt(4) == 0);
      final sometimes = play((_) => left, curve: (n) => bends[n] ? -.4 : 0);
      final always = play((_) => left, curve: (_) => -.4);
      expect(sometimes.goals, greaterThan(straight.goals + 25));
      expect(always.goals, lessThan(200));
      // Even the best rhythm stays far from the old 40 coins on every shot.
      expect(sometimes.coins, lessThan(400 * 12));
    },
  );

  test('Finger wobble is straight; a clear arc bends to its side', () {
    List<Offset> arc(double bulge) => [
      for (var i = 0; i <= 10; i++)
        Offset(200 + bulge * sin(pi * i / 10), 516 - 26.0 * i),
    ];
    expect(FootballGame.curveOf(arc(0)), 0);
    expect(FootballGame.curveOf(arc(9)), 0);
    expect(FootballGame.curveOf(arc(40)), greaterThan(.2));
    expect(FootballGame.curveOf(arc(-40)), lessThan(-.2));
    expect(FootballGame.curveOf(arc(400)), FootballGame.maxCurve);
    expect(FootballGame.curveOf(const [Offset.zero]), 0);
  });

  test('Repeated zones pay less and the memory survives a new visit', () {
    final memory = FootballKeeperMemory();
    int pay(Offset end) {
      final game = FootballGame(memory: memory);
      game.shoot(FootballGame.origin, end, .12);
      while (!game.ready) {
        game.tick(1 / 60);
      }
      final coins = game.goalCoins;
      game.dispose();
      return coins;
    }

    expect([pay(left), pay(left), pay(left), pay(left)], [40, 20, 10, 10]);
    expect(memory.predict(), FootballZone.left);
    expect(pay(right), 40);
  });
}
