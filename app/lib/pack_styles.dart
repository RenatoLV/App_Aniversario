import 'dart:math' as math;
import 'dart:ui' show Offset;

import 'game_audio.dart';

typedef PackCue = (double at, GameSfx sound);

/// How the cat opens a single wrapper.
enum PackStyle {
  /// Peeks from behind and pulls the strip off with its paw.
  peel([(.24, GameSfx.packCrinkle), (.46, GameSfx.packTear)]),

  /// Bites the strip and tugs three times.
  bite([(.26, GameSfx.packCrinkle), (.44, GameSfx.packTear)]),

  /// Leaps across and cuts the seal with its claws.
  claw([(.34, GameSfx.packWhoosh), (.45, GameSfx.packClaw)]),

  /// Drops on the wrapper until the seal pops.
  pounce([
    (.12, GameSfx.packWhoosh),
    (.34, GameSfx.packCrinkle),
    (.5, GameSfx.packPop),
  ]),

  /// Hugs the wrapper and shakes it until it bursts.
  shake([(.24, GameSfx.packShake), (.52, GameSfx.packPop)]);

  final List<PackCue> cues;
  const PackStyle(this.cues);
}

/// How ten wrappers are opened together.
enum MultiPackStyle {
  /// They rain down and the cat runs underneath opening them.
  rain([
    (.05, GameSfx.packWhoosh),
    (.3, GameSfx.packCrinkle),
    (.48, GameSfx.packRiffle),
  ]),

  /// A fan of wrappers opened in a wave.
  fan([(.12, GameSfx.packWhoosh), (.48, GameSfx.packRiffle)]),

  /// A leaning tower that one paw knocks over.
  tower([
    (.3, GameSfx.packCrinkle),
    (.4, GameSfx.packWhoosh),
    (.48, GameSfx.packRiffle),
  ]),

  /// They orbit the cat faster and faster.
  wheel([
    (.1, GameSfx.packWhoosh),
    (.3, GameSfx.packWhoosh),
    (.48, GameSfx.packRiffle),
  ]),

  /// They jump out of a gift box.
  box([
    (.14, GameSfx.packShake),
    (.36, GameSfx.packPop),
    (.5, GameSfx.packRiffle),
  ]);

  final List<PackCue> cues;
  const MultiPackStyle(this.cues);
}

/// Every option comes out once before any repeats, never twice in a row.
class OpeningBag<T> {
  OpeningBag(this.values, {math.Random? random})
    : _random = random ?? math.Random();
  final List<T> values;
  final math.Random _random;
  final _left = <T>[];
  T? _last;

  T next() {
    if (_left.isEmpty) {
      _left.addAll(values);
      _left.shuffle(_random);
      if (_left.length > 1 && _left.last == _last) {
        _left.insert(0, _left.removeLast());
      }
    }
    return _last = _left.removeLast();
  }
}

/// Progress of [t] between [from] and [to], from 0 to 1.
double part(double t, double from, double to) =>
    ((t - from) / (to - from)).clamp(0.0, 1.0);

double smooth(double t) => t * t * (3 - 2 * t);
double easeOut(double t) => 1 - math.pow(1 - t, 3).toDouble();
double easeIn(double t) => t * t * t;
double backOut(double t) {
  const s = 1.70158;
  final u = t - 1;
  return u * u * ((s + 1) * u + s) + 1;
}

double mix(double a, double b, double t) => a + (b - a) * t;
Offset hopTo(Offset a, Offset b, double t, double height) =>
    Offset.lerp(a, b, t)! + Offset(0, -math.sin(t * math.pi) * height);

/// Measures shared by the scene: 340 × 370 units.
const packLeft = 70.0, packTop = 110.0, packWidth = 200.0, packHeight = 250.0;
const sealHeight = 42.0, catSize = 124.0;

/// Everything the scene needs to draw one instant of a single opening.
class PackPose {
  /// Wrapper: displacement, lean around its base and vertical squash.
  final Offset shift;
  final double lean, squash;

  /// Strip: how much is torn (0–1), how far it folds and how far it flew.
  final double tear, fold, thrown;

  /// The seal comes off whole instead of peeling from one side.
  final bool pops;
  final double slash, rise;

  /// Cat, by the top-left corner of its box.
  final Offset cat;
  final double tilt, gaze, joy, turn;
  final bool front, blink;
  final Offset? leftPaw, rightPaw;
  const PackPose({
    this.shift = Offset.zero,
    this.lean = 0,
    this.squash = 1,
    this.tear = 0,
    this.fold = 0,
    this.thrown = 0,
    this.pops = false,
    this.slash = 0,
    this.rise = 0,
    required this.cat,
    this.tilt = 0,
    this.gaze = 0,
    this.joy = 0,
    this.turn = 0,
    this.front = false,
    this.blink = false,
    this.leftPaw,
    this.rightPaw,
  });

  /// A point of the wrapper (from its top-left corner) on the scene.
  Offset onPack(double x, double y) {
    final base = const Offset(packLeft + packWidth / 2, packTop + packHeight);
    final dx = x - packWidth / 2, dy = (y - packHeight) * squash;
    return base +
        shift +
        Offset(
          dx * math.cos(lean) - dy * math.sin(lean),
          dx * math.sin(lean) + dy * math.cos(lean),
        );
  }

  /// A point of the loose strip, [fromEnd] units away from its free end.
  Offset onStrip(double fromEnd) {
    final torn = tear * packWidth;
    final reach = math.max(0.0, torn - fromEnd);
    if (torn <= fromEnd) return onPack(fromEnd, 12);
    return onPack(torn, 12) +
        Offset(-reach * math.cos(fold), -reach * math.sin(fold));
  }

  static const _floor = Offset(-6, 236);

  static PackPose at(PackStyle style, double t) {
    final rise = easeOut(part(t, .66, .98));
    final joy = part(t, .74, 1);
    switch (style) {
      case PackStyle.peel:
        final up = backOut(part(t, .02, .2));
        final tear = smooth(part(t, .42, .66));
        // Two short tugs before the strip gives way.
        final tug =
            math.sin(part(t, .28, .42) * math.pi * 4) * (t < .42 ? 3 : 0);
        final fold = tear * .5 + (t > .28 && t < .42 ? tug.abs() * .004 : 0);
        final shift = Offset(24 * easeOut(part(t, 0, .2)) + tug, 0);
        final settle = smooth(part(t, .66, .86));
        final base = PackPose(
          shift: shift,
          tear: tear,
          fold: fold,
          cat: Offset.zero,
        );
        final x = mix(mix(92, 78, tear), 62, settle) + tug;
        return PackPose(
          shift: shift,
          tear: tear,
          fold: fold,
          thrown: part(t, .68, .9),
          rise: rise,
          cat: Offset(x, mix(118, 26, up) - 8 * tear * (1 - settle)),
          tilt: -.12 * tear + .12 * settle + tug * .012,
          gaze: mix(-.8, 1, settle),
          joy: joy,
          blink: t > .4 && t < .46,
          leftPaw: Offset.lerp(
            base.onPack(38, 4),
            base.onStrip(9),
            smooth(part(t, .2, .28)) * (1 - smooth(part(t, .7, .8))),
          ),
          rightPaw: base.onPack(mix(96, 74, settle), 5),
        );
      case PackStyle.bite:
        final up = backOut(part(t, .02, .18));
        // Three bites, each tearing a little more.
        final tear =
            .22 * smooth(part(t, .3, .37)) +
            .28 * smooth(part(t, .41, .48)) +
            .5 * smooth(part(t, .53, .65));
        final yank = [
          .3,
          .41,
          .53,
        ].map((s) => math.sin(part(t, s, s + .09) * math.pi)).reduce(math.max);
        final fold = tear * .5 + yank * .1;
        final shift = Offset(24 * easeOut(part(t, 0, .2)) - yank * 4, 0);
        final lean = yank * .02;
        final base = PackPose(
          shift: shift,
          lean: lean,
          tear: tear,
          fold: fold,
          cat: Offset.zero,
        );
        final mouth = base.onStrip(56) - const Offset(62, 71);
        final grab = smooth(part(t, .18, .28));
        final settle = smooth(part(t, .68, .86));
        final waiting = Offset(88, mix(118, 24, up));
        return PackPose(
          shift: shift,
          lean: lean,
          tear: tear,
          fold: fold,
          thrown: part(t, .7, .92),
          rise: rise,
          cat: Offset.lerp(
            Offset.lerp(waiting, mouth, grab)!,
            const Offset(62, 26),
            settle,
          )!,
          tilt: grab * (1 - settle) * (.1 - yank * .3),
          gaze: mix(-.3, 1, settle),
          joy: joy,
          blink: yank > .5,
          leftPaw: base.onPack(28, 5),
          rightPaw: base.onPack(mix(104, 76, settle), 5),
        );
      case PackStyle.claw:
        const right = Offset(222, 236);
        final walk = easeOut(part(t, 0, .18));
        // Crouch, leap across the wrapper and land on the other side.
        final crouch = math.sin(part(t, .2, .36) * math.pi) * (t < .36 ? 1 : 0);
        final leap = part(t, .36, .6);
        final hit = part(t, .43, .53);
        final kick = math.sin(part(t, .45, .62) * math.pi);
        final start =
            Offset(mix(-130, _floor.dx, walk), _floor.dy) +
            Offset(0, -math.sin(walk * math.pi * 3).abs() * 9);
        final cat = leap > 0 ? hopTo(_floor, right, smooth(leap), 178) : start;
        return PackPose(
          shift: Offset(kick * 5, 0),
          lean: kick * .05,
          slash: hit,
          tear: part(t, .5, .64),
          thrown: part(t, .52, .8),
          pops: true,
          rise: rise,
          cat: cat + Offset(-6 * crouch, 9 * crouch),
          tilt: -.1 * crouch + math.sin(leap * math.pi) * .34,
          gaze: t > .6 ? -1 : .9,
          turn: t > .6 ? -.25 : .25,
          joy: joy,
          front: true,
          leftPaw: leap > 0 && leap < 1 ? cat + const Offset(34, 98) : null,
          rightPaw: leap > 0 && leap < 1
              ? cat + Offset(mix(84, 122, hit), mix(20, 98, hit))
              : null,
        );
      case PackStyle.pounce:
        final fall = easeIn(part(t, .1, .3));
        final land = part(t, .3, .5);
        final wobble = math.exp(-land * 3.4) * math.sin(land * math.pi * 3);
        final jump = part(t, .5, .68);
        // Kneading: the cat presses with one paw and then the other.
        final knead = part(t, .36, .5);
        final press = math.sin(knead * math.pi * 6);
        final squash = t < .3
            ? 1.0
            : t < .5
            ? 1 - .15 * wobble.abs() - .05 * knead
            : 1 + .07 * math.sin(part(t, .5, .66) * math.pi);
        final shift = Offset(24 * smooth(part(t, .5, .68)), 0);
        final base = PackPose(shift: shift, squash: squash, cat: Offset.zero);
        final edge = base.onPack(packWidth / 2, 0).dy - catSize * .93;
        final cat = t < .3
            ? Offset(108, mix(-150, edge, fall))
            : jump > 0
            ? hopTo(Offset(108, edge), _floor, smooth(jump), 26)
            : Offset(108, edge);
        return PackPose(
          shift: shift,
          squash: squash,
          pops: true,
          tear: part(t, .5, .56),
          thrown: part(t, .5, .82),
          rise: rise,
          cat: cat,
          tilt: t < .3
              ? .12
              : jump > 0 && jump < 1
              ? -.3 * math.sin(jump * math.pi)
              : press * .035,
          gaze: t > .62 ? .9 : 0,
          turn: t > .68 ? .25 : 0,
          joy: joy,
          front: true,
          blink: t > .3 && t < .35,
          leftPaw: t >= .3 && jump == 0
              ? cat + Offset(44, 114 - math.max(0, press) * 9)
              : null,
          rightPaw: t >= .3 && jump == 0
              ? cat + Offset(80, 114 - math.max(0, -press) * 9)
              : null,
        );
      case PackStyle.shake:
        final up = backOut(part(t, .02, .2));
        final power = part(t, .24, .52);
        final swing = t < .54
            ? math.sin(power * math.pi * 11) * (.03 + power * .075)
            : 0.0;
        final burst = math.sin(part(t, .52, .66) * math.pi);
        final settle = smooth(part(t, .64, .84));
        final shift = Offset(
          24 * smooth(part(t, .54, .7)),
          -power * 8 + 8 * part(t, .54, .62),
        );
        final base = PackPose(
          shift: shift,
          lean: swing,
          squash: 1 + burst * .06,
          cat: Offset.zero,
        );
        final grip = smooth(part(t, .16, .24)) * (1 - settle);
        final top = base.onPack(packWidth / 2, 0);
        return PackPose(
          shift: shift,
          lean: swing,
          squash: 1 + burst * .06,
          pops: true,
          tear: part(t, .52, .58),
          thrown: part(t, .52, .84),
          rise: rise,
          cat: Offset(
            mix(top.dx - catSize / 2, 62, settle),
            top.dy - mix(-8, 84, up) - burst * 12,
          ),
          tilt: swing * 1.5,
          gaze: settle,
          joy: joy,
          blink: power > .35 && power < 1,
          leftPaw: base.onPack(
            mix(mix(66, 38, settle), 34, grip),
            mix(5, 58, grip),
          ),
          rightPaw: base.onPack(
            mix(mix(134, 76, settle), 166, grip),
            mix(5, 58, grip),
          ),
        );
    }
  }
}

/// Where one of the ten wrappers is, and how open it is.
class MiniPack {
  final Offset at;
  final double angle, scale, open;
  const MiniPack(this.at, this.angle, this.scale, this.open);

  static double openAt(MultiPackStyle style, int i) => switch (style) {
    MultiPackStyle.rain => .47 + (i % 5) * .055 + (i ~/ 5) * .02,
    MultiPackStyle.tower => .5 + (9 - i) * .026,
    _ => .48 + i * .028,
  };

  static MiniPack pose(MultiPackStyle style, int i, double t) {
    final start = openAt(style, i);
    final open = easeOut(part(t, start, start + .09));
    final pop = math.sin(part(t, start, start + .12) * math.pi);
    // In the end every card gathers in one light.
    final gather = easeIn(part(t, .88, 1));
    late Offset at;
    var angle = 0.0, scale = 1.0;
    switch (style) {
      case MultiPackStyle.rain:
        final fall = part(t, .02 + i * .018, .2 + i * .018);
        final home = Offset(38 + (i % 5) * 66.0, 86 + (i ~/ 5) * 94.0);
        final bounce = fall < 1
            ? 0.0
            : math.sin(part(t, .2 + i * .018, .32 + i * .018) * math.pi) * 12;
        at = Offset(home.dx, mix(-70, home.dy, easeIn(fall)) - bounce);
        angle = (1 - fall) * (i.isEven ? .9 : -.9);
      case MultiPackStyle.fan:
        final spread = backOut(part(t, .08, .34));
        angle =
            mix(0, (i - 4.5) * .172, spread) +
            math.sin(t * math.pi * 4 + i * .5) * .02;
        at =
            const Offset(170, 318) +
            Offset(math.sin(angle), -math.cos(angle)) *
                mix(60, 196 + (i.isEven ? 14 : 0), spread);
        scale = .92;
      case MultiPackStyle.tower:
        final stack = easeOut(part(t, i * .018, .1 + i * .018));
        final sway = math.sin(t * math.pi * 7) * i * .9 * part(t, .16, .4);
        final fall = part(t, .4 + (9 - i) * .008, .64 + (9 - i) * .008);
        final base = Offset(136 + sway, mix(-60, 330 - i * 27, stack));
        final home = Offset(100 + (i % 4) * 66.0, 82 + (i ~/ 4) * 98.0);
        at = hopTo(base, home, smooth(fall), 34);
        angle =
            mix(math.pi / 2, (i % 3 - 1) * .1, smooth(fall)) +
            math.sin(fall * math.pi) * 2;
        scale = mix(.86, 1, fall);
      case MultiPackStyle.wheel:
        final enter = backOut(part(t, i * .012, .16 + i * .012));
        final turn = i * math.pi / 5 + t * 2 + easeIn(part(t, .1, .78)) * 11;
        at =
            const Offset(170, 184) +
            Offset(math.cos(turn) * 124, math.sin(turn) * 132) * enter;
        angle = math.cos(turn) * .3;
        scale = .82 * enter;
      case MultiPackStyle.box:
        final fly = part(t, .36 + i * .012, .56 + i * .012);
        final home = i < 5
            ? Offset(38 + i * 66.0, 82)
            : Offset(38 + (i - 5) * 66.0, 172);
        at = hopTo(const Offset(170, 292), home, easeOut(fly), 46);
        angle = (1 - fly) * (i - 4.5) * .8;
        scale = fly == 0 ? 0 : mix(.35, 1, fly);
    }
    return MiniPack(
      Offset.lerp(at, const Offset(170, 176), gather)!,
      angle * (1 - gather),
      scale * (1 + pop * .16) * (1 - gather * .8),
      open,
    );
  }
}
