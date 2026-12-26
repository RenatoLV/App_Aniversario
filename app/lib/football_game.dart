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

  final List<bool> _bends = [];
  FootballZone? _lastGoal;
  int _sameGoals = 0;

  void record(FootballZone zone, {bool curved = false, bool goal = true}) {
    _shots.add(zone);
    _bends.add(curved);
    if (_shots.length > capacity) {
      _shots.removeAt(0);
      _bends.removeAt(0);
    }
    if (!goal) return;
    _sameGoals = zone == _lastGoal ? _sameGoals + 1 : 1;
    _lastGoal = zone;
  }

  /// Latest goals in a row that went to [zone]; saved shots do not count.
  int repeats(FootballZone zone) => zone == _lastGoal ? _sameGoals : 0;

  /// Finds what usually followed the last two shots, then the last one, then
  /// the favourite zone. This also learns alternating patterns.
  FootballZone? predict() => _habit(_shots, 2);

  /// Whether he already waits for a bend, so that a fixed rhythm of straight
  /// and curved shots stops surprising him.
  bool get expectsBend => _habit(_bends, 3) ?? false;

  static T? _habit<T extends Object>(List<T> past, int longest) {
    if (past.length < minimumShots) return null;
    for (var context = longest; context >= 0; context--) {
      final counts = <T, int>{};
      T? best;
      for (var i = context; i < past.length; i++) {
        var same = true;
        for (var k = 1; k <= context; k++) {
          if (past[i - k] != past[past.length - k]) same = false;
        }
        if (!same) continue;
        final value = past[i];
        counts[value] = (counts[value] ?? 0) + 1;
        // Ties favour the most recent habit.
        if (best == null || counts[value]! >= counts[best]!) best = value;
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
  double _sincePost = 0;
  int goals = 0, streak = 0, attempts = 0;
  bool flying = false, touchedPost = false;
  FootballResult? result;
  final void Function(FootballResult, int, int)? onResult;

  /// First touch of a post in a shot.
  final VoidCallback? onPost;
  FootballGame({
    this.onResult,
    this.onPost,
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
  static const goalPay = [25, 12, 6];

  /// A golden ring waits near a post on one of every four shots.
  static const targetCoins = 15, targetReach = 24.0;

  /// [attempts] never goes back: the payment of each goal carries its number.
  int _countFrom = 0;

  /// A shoot-out counts its own goals, and its golden ring always waits for the
  /// fourth shot. It also takes back a ball still in the air.
  void restartCount() {
    _reset();
    goals = 0;
    _countFrom = attempts;
    notifyListeners();
  }

  double? get target {
    final shot = (ready ? attempts : attempts - 1) - _countFrom;
    if (shot % 4 != 3) return null;
    return shot ~/ 4 % 2 == 0 ? 110 : 290;
  }

  /// The last goal went through the ring.
  bool hitTarget = false;
  int get reward => goalCoins + (hitTarget ? targetCoins : 0);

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

  /// The whole cat as it is drawn, ears included: before, a curved ball could
  /// go in through its head.
  static const keeperTop = 114.0, keeperFeet = 224.0;
  Rect get keeper =>
      Rect.fromLTRB(keeperX - 34, keeperTop, keeperX + 34, keeperFeet);

  /// How far the ball has gone, from the penalty spot (0) to the net (1).
  double get depth =>
      ((origin.dy - ball.dy) / (origin.dy - goalY + 14)).clamp(0.0, 1.0);

  /// Only for the eye: a ball looks smaller far away and flies off the grass.
  double get ballScale => 1 - depth * .26;
  double get ballLift => flying ? math.sin(depth * math.pi) * 20 : 0;
  bool get ready => !flying && result == null;

  /// The next ball can be taken this soon, without waiting for the party.
  static const rearmTime = .35, drag = .48;
  bool get canRearm => result != null && _resultAge >= rearmTime;

  /// Puts the next ball in place. Returns whether it is possible to aim.
  bool rearm() {
    if (canRearm) {
      _reset();
      notifyListeners();
    }
    return ready;
  }

  /// How far the preview goes: up to the goal line, or as far as a push that
  /// weak would roll.
  double get aimLength {
    if (aim == null) return 0;
    final delta = aim! - ball;
    if (delta.distance < 1) return 0;
    final roll = delta.distance * 3.2 / drag;
    if (delta.dy >= -8) return math.min(delta.distance, 40);
    return math.min(roll, (ball.dy - goalY) / (-delta.dy / delta.distance));
  }

  /// Where the keeper looks while the player aims: -1 to 1.
  double get glance => aim == null
      ? 0
      : ((aim! - ball).dx / math.max(40, (aim! - ball).distance) * 1.8).clamp(
          -1.0,
          1.0,
        );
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
    surprised = this.curve != 0 && !memory.expectsBend;
    _guess = !surprised && _random.nextDouble() < readChance ? predicted : null;
    flying = true;
    hitTarget = false;
    attempts++;
    age = 0;
    touchedPost = false;
    _sincePost = 0;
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
    velocity *= math.exp(-drag * dt);
    if (touchedPost) _sincePost += dt;
    for (final x in [leftPost, rightPost]) {
      final delta = ball - Offset(x, goalY), distance = delta.distance;
      if (distance < radius + 7) {
        final normal = distance > .0001 ? delta / distance : const Offset(0, 1);
        ball = Offset(x, goalY) + normal * (radius + 7);
        final dot = velocity.dx * normal.dx + velocity.dy * normal.dy;
        if (dot < 0) velocity -= normal * (1.8 * dot);
        if (!touchedPost) onPost?.call();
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
      if (ball.dy > keeper.bottom - radius) {
        ball = Offset(ball.dx, keeper.bottom + radius);
        velocity = Offset(
          velocity.dx + (ball.dx - keeperX) * 3,
          velocity.dy.abs() * .65,
        );
      } else {
        // Coming in from one side, it goes back out that way.
        final out = ball.dx < keeperX ? -1.0 : 1.0;
        ball = Offset(keeperX + out * (keeper.width / 2 + radius), ball.dy);
        velocity = Offset(
          out * math.max(80, velocity.dx.abs() * .6),
          velocity.dy.abs() * .5,
        );
      }
      _finish(FootballResult.save);
    }
    if (result == null && old.dy > goalY && ball.dy <= goalY) {
      // Interpolate the line crossing instead of scoring from a later frame.
      final t = (old.dy - goalY) / (old.dy - ball.dy);
      final crossingX = old.dx + (ball.dx - old.dx) * t;
      // Its middle passes between the posts, also after kissing one inside.
      if (crossingX > leftPost + 7 && crossingX < rightPost - 7) {
        ball = Offset(crossingX, goalY - 14);
        velocity = Offset.zero;
        final ring = target;
        hitTarget = ring != null && (crossingX - ring).abs() <= targetReach;
        _finish(FootballResult.goal);
      }
    }
    if (ball.dx < radius || ball.dx > width - radius) {
      ball = Offset(ball.dx.clamp(radius, width - radius), ball.dy);
      velocity = Offset(-velocity.dx * .6, velocity.dy);
      _turnLeft = 0;
    }
    if (result == null &&
        (ball.dy < goalY - 40 || (touchedPost && _hopeless))) {
      _finish(FootballResult.wide);
    }
    // Nobody waits for a ball that no longer gets there.
    if (result == null && ((age > .6 && _short) || age > 2.4)) {
      _finish(touchedPost ? FootballResult.wide : FootballResult.weak);
    }
  }

  /// Off the post and going back, or too slow to come in.
  bool get _hopeless =>
      _sincePost > .3 && (velocity.dy >= 0 || velocity.distance < 90);

  /// The drag stops the ball before the line.
  bool get _short =>
      ball.dy + math.min(0.0, velocity.dy) / drag > goalY - radius;

  void _finish(FootballResult outcome) {
    if (result != null) return;
    result = outcome;
    _resultAge = 0;
    if (outcome == FootballResult.goal || outcome == FootballResult.save) {
      memory.record(
        _zone,
        curved: curve != 0,
        goal: outcome == FootballResult.goal,
      );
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
