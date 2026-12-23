import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

enum FootballResult { goal, save, wide, weak }

enum FootballZone { left, center, right }

/// What the keeper remembers about on-target shots. It outlives one visit to
/// the pitch, so leaving and coming back does not make him forget.
class FootballKeeperMemory {
  static const capacity = 16, minimumShots = 3;
  final List<FootballZone> _shots = [];

  /// A bend surprises him only when the previous on-target shot was straight.
  bool lastCurved = false;

  void record(FootballZone zone, {bool curved = false}) {
    lastCurved = curved;
    _shots.add(zone);
    if (_shots.length > capacity) _shots.removeAt(0);
  }

  /// Consecutive latest shots that already went to [zone].
  int repeats(FootballZone zone) =>
      _shots.reversed.takeWhile((shot) => shot == zone).length;

  /// Finds what usually followed the last two shots, then the last one, then
  /// the favourite zone. This also learns alternating patterns.
  FootballZone? predict() {
    if (_shots.length < minimumShots) return null;
    for (final context in const [2, 1, 0]) {
      final counts = <FootballZone, int>{};
      FootballZone? best;
      for (var i = context; i < _shots.length; i++) {
        var same = true;
        for (var k = 1; k <= context; k++) {
          if (_shots[i - k] != _shots[_shots.length - k]) same = false;
        }
        if (!same) continue;
        final zone = _shots[i];
        counts[zone] = (counts[zone] ?? 0) + 1;
        // Ties favour the most recent habit.
        if (best == null || counts[zone]! >= counts[best]!) best = zone;
      }
      if (best != null) return best;
    }
    return null;
  }
}

/// Fixed court coordinates and small physics steps keep touch and collision
/// behavior identical on a small phone, a tablet and a slow frame.
class FootballGame extends ChangeNotifier {
  static const width = 400.0, height = 580.0, radius = 18.0;
  static const origin = Offset(200, 516);
  static const goalY = 140.0, leftPost = 64.0, rightPost = 336.0;
  static const keeperY = 190.0;
  static const diveTime = .24, diveSpeed = 330.0, diveReach = 80.0;
  static const maxCurve = .5;
  Offset ball = origin, velocity = Offset.zero;
  Offset? aim;
  double keeperX = 200, age = 0, rotation = 0, _resultAge = 0;
  int goals = 0, streak = 0, attempts = 0;
  bool flying = false, touchedPost = false;
  FootballResult? result;
  final void Function(FootballResult, int, int)? onResult;
  FootballGame({
    this.onResult,
    FootballKeeperMemory? memory,
    math.Random? random,
  }) : memory = memory ?? FootballKeeperMemory(),
       _random = random ?? math.Random();

  final FootballKeeperMemory memory;
  final math.Random _random;

  /// Bend of the current aim or shot, in radians. Positive bulges right.
  double aimCurve = 0, curve = 0;
  double _turnLeft = 0, _turnPerUnit = 0;
  FootballZone _zone = FootballZone.center;
  FootballZone? _guess;

  /// The bend froze the keeper: he does not dive on a guess this time.
  bool surprised = false;

  /// True when the keeper dived to the corner this shot was aimed at.
  bool get anticipated => _guess != null && _guess == _zone;

  /// Side the keeper is throwing himself to: -1, 0 or 1.
  int get diveSide => switch (_guess) {
    FootballZone.left => -1,
    FootballZone.right => 1,
    _ => 0,
  };

  /// Coins for the current shot if it scores; repeating a zone pays less.
  int goalCoins = goalPay.first;
  static const goalPay = [40, 20, 10];

  /// Even a keeper who knows the pattern hesitates sometimes.
  double get readChance => (.6 + goals * .015).clamp(.6, .85);

  /// Bend of a finger path relative to its straight chord. Small wobbles are
  /// ignored so a normal swipe still travels straight.
  static double curveOf(List<Offset> path) {
    if (path.length < 3) return 0;
    final chord = path.last - path.first;
    final length = chord.distance;
    if (length < 40) return 0;
    var bend = 0.0;
    for (final point in path) {
      final d = point - path.first;
      final side = (chord.dx * d.dy - chord.dy * d.dx) / (length * length);
      if (side.abs() > bend.abs()) bend = side;
    }
    final amount = ((bend.abs() - .05) * 4).clamp(0.0, maxCurve);
    return amount * bend.sign;
  }

  static Offset _rotate(Offset v, double angle) => Offset(
    v.dx * math.cos(angle) - v.dy * math.sin(angle),
    v.dx * math.sin(angle) + v.dy * math.cos(angle),
  );

  /// Web bitwise shifts are 32-bit; `1 << 32` becomes zero in JavaScript.
  static String newSessionId({math.Random? random, DateTime? now}) {
    final rng = random ?? math.Random();
    return '${(now ?? DateTime.now()).microsecondsSinceEpoch}:'
        '${rng.nextInt(1 << 30)}:${rng.nextInt(1 << 30)}';
  }

  double get aimPower =>
      aim == null ? 0 : ((aim! - ball).distance / 300).clamp(0.0, 1.0);
  double get keeperSpeed => (100 + goals * 5).clamp(100, 170).toDouble();
  double get reactionDelay => (.24 - goals * .012).clamp(.12, .24);
  Rect get keeper =>
      Rect.fromCenter(center: Offset(keeperX, keeperY), width: 68, height: 60);
  bool get ready => !flying && result == null;
  double get resultAge => _resultAge;

  void point(Offset? end, {double curve = 0}) {
    if (!ready) return;
    aim = end;
    aimCurve = curve;
    notifyListeners();
  }

  bool shoot(Offset start, Offset end, double seconds, {double curve = 0}) {
    aim = null;
    aimCurve = 0;
    final swipe = end - start;
    if (!ready ||
        !swipe.dx.isFinite ||
        !swipe.dy.isFinite ||
        !seconds.isFinite ||
        !curve.isFinite ||
        seconds < 0 ||
        swipe.dy >= -8 ||
        swipe.distance < 12) {
      notifyListeners();
      return false;
    }
    // Long deliberate drags remain useful without requiring a fast flick.
    // Short, slow gestures still produce weak shots; direction is unchanged.
    final speed = math
        .max(
          swipe.distance / seconds.clamp(.06, 5) * 1.25,
          swipe.distance * 3.2,
        )
        .clamp(0.0, 1250.0);
    final impulse = swipe / swipe.distance * speed;
    // A curved shot leaves towards its bulge and comes back to the straight
    // line exactly at the goal, so the finger's end point stays the target.
    this.curve = curve.clamp(-maxCurve, maxCurve);
    final travel = (ball.dy - goalY) / (-swipe.dy / swipe.distance);
    velocity = _rotate(impulse, this.curve);
    _turnLeft = this.curve.abs() * 2;
    _turnPerUnit = _turnLeft / (travel * _arcStretch(this.curve));
    final crossing = ball.dx + swipe.dx / -swipe.dy * (ball.dy - goalY);
    _zone = crossing < width / 2 - 35
        ? FootballZone.left
        : crossing > width / 2 + 35
        ? FootballZone.right
        : FootballZone.center;
    goalCoins = goalPay[math.min(memory.repeats(_zone), goalPay.length - 1)];
    // Decided before he can see the shot: only earlier shots count.
    final predicted = memory.predict();
    surprised = this.curve != 0 && !memory.lastCurved;
    _guess = !surprised && _random.nextDouble() < readChance ? predicted : null;
    flying = true;
    attempts++;
    age = 0;
    touchedPost = false;
    notifyListeners();
    return true;
  }

  /// Length of an arc compared with its chord.
  static double _arcStretch(double angle) =>
      angle.abs() < .0001 ? 1 : angle.abs() / math.sin(angle.abs());

  void tick(double dt) {
    if (!flying || !dt.isFinite || dt <= 0) return;
    var remaining = math.min(dt, .1);
    while (remaining > .000001) {
      final step = math.min(remaining, 1 / 120);
      remaining -= step;
      _step(step);
      if (!flying) break;
    }
    notifyListeners();
  }

  void _step(double dt) {
    age += dt;
    if (result != null) {
      _resultAge += dt;
      if (_resultAge >= 1.25) {
        _reset();
        return;
      }
    }
    if (result == null && diveSide != 0 && age < diveTime) {
      final target = width / 2 + diveSide * diveReach;
      keeperX += (target - keeperX).clamp(-diveSpeed * dt, diveSpeed * dt);
    } else if (result == null && age >= reactionDelay && velocity.dy < -20) {
      final travel = ((keeperY - ball.dy) / velocity.dy).clamp(0.0, 1.0);
      final target = (ball.dx + velocity.dx * travel * .7).clamp(100.0, 300.0);
      keeperX += (target - keeperX).clamp(-keeperSpeed * dt, keeperSpeed * dt);
    }
    if (_turnLeft > 0 && result == null) {
      final turn = math.min(_turnLeft, velocity.distance * dt * _turnPerUnit);
      _turnLeft -= turn;
      velocity = _rotate(velocity, -curve.sign * turn);
    }
    final old = ball;
    ball += velocity * dt;
    rotation += velocity.dx * dt / radius;
    velocity *= math.exp(-.48 * dt);
    for (final x in [leftPost, rightPost]) {
      final delta = ball - Offset(x, goalY), distance = delta.distance;
      if (distance < radius + 7) {
        final normal = distance > .0001 ? delta / distance : const Offset(0, 1);
        ball = Offset(x, goalY) + normal * (radius + 7);
        final dot = velocity.dx * normal.dx + velocity.dy * normal.dy;
        if (dot < 0) velocity -= normal * (1.8 * dot);
        touchedPost = true;
        _turnLeft = 0; // The rebound follows the post, not the spin.
      }
    }
    if (result == null &&
        velocity.dy < 0 &&
        (ball -
                    Offset(
                      ball.dx.clamp(keeper.left, keeper.right),
                      ball.dy.clamp(keeper.top, keeper.bottom),
                    ))
                .distance <=
            radius) {
      ball = Offset(ball.dx, keeper.bottom + radius);
      velocity = Offset(
        velocity.dx + (ball.dx - keeperX) * 3,
        velocity.dy.abs() * .65,
      );
      _finish(FootballResult.save);
    }
    if (result == null && old.dy > goalY && ball.dy <= goalY) {
      // Interpolate the line crossing instead of scoring from a later frame.
      final t = (old.dy - goalY) / (old.dy - ball.dy);
      final crossingX = old.dx + (ball.dx - old.dx) * t;
      if (crossingX > leftPost + radius + 7 &&
          crossingX < rightPost - radius - 7) {
        ball = Offset(crossingX, goalY - 14);
        velocity = Offset.zero;
        _finish(FootballResult.goal);
      }
    }
    if (ball.dx < radius || ball.dx > width - radius) {
      ball = Offset(ball.dx.clamp(radius, width - radius), ball.dy);
      velocity = Offset(-velocity.dx * .6, velocity.dy);
    }
    if (result == null &&
        (ball.dy < goalY - 70 ||
            ball.dy > height + radius ||
            age > 4.5 ||
            velocity.distance < 35)) {
      _finish(
        velocity.distance < 35 ? FootballResult.weak : FootballResult.wide,
      );
    }
  }

  void _finish(FootballResult outcome) {
    if (result != null) return;
    result = outcome;
    _resultAge = 0;
    if (outcome == FootballResult.goal || outcome == FootballResult.save) {
      memory.record(_zone, curved: curve != 0);
    }
    if (outcome == FootballResult.goal) {
      goals++;
      streak++;
    } else {
      streak = 0;
    }
    onResult?.call(outcome, streak, attempts);
  }

  void _reset() {
    ball = origin;
    velocity = Offset.zero;
    flying = false;
    result = null;
    aim = null;
    curve = 0;
    _turnLeft = 0;
    _guess = null;
    surprised = false;
    age = 0;
    keeperX = 200;
  }

  void cancelAim() {
    aim = null;
    aimCurve = 0;
    notifyListeners();
  }
}
