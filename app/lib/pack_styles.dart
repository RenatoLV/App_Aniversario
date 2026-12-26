import 'dart:math' as math;
import 'dart:ui' show Offset;

import 'cat_care.dart' show CatKind;
import 'game_audio.dart';

export 'opening_bag.dart';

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
  shake([(.24, GameSfx.packShake), (.52, GameSfx.packPop)]),

  /// Cuts along the seal with safety scissors.
  scissors([
    (.24, GameSfx.packCrinkle),
    (.3, GameSfx.packClaw),
    (.44, GameSfx.packTear),
  ]),

  /// Blows up a balloon tied to the strip until it flies away with it.
  balloon([
    (.18, GameSfx.packWhoosh),
    (.34, GameSfx.packCrinkle),
    (.5, GameSfx.packPop),
  ]),

  /// Maru casts a rod and fishes the seal out.
  fishing([
    (.22, GameSfx.packWhoosh),
    (.34, GameSfx.packCrinkle),
    (.5, GameSfx.packPop),
  ], cat: CatKind.maru),

  /// Maru rolls by on a skateboard and takes the strip with him.
  skate([
    (.1, GameSfx.packWhoosh),
    (.36, GameSfx.packWhoosh),
    (.44, GameSfx.packTear),
  ], cat: CatKind.maru),

  /// Lady sings and the notes shake the seal loose.
  song([
    (.2, GameSfx.kitten),
    (.38, GameSfx.packShake),
    (.5, GameSfx.packPop),
  ], cat: CatKind.lady),

  /// Lady aims a beam of light at the seal with her mirror.
  mirror([
    (.24, GameSfx.packWhoosh),
    (.34, GameSfx.reveal),
    (.5, GameSfx.packPop),
  ], cat: CatKind.lady),

  /// Maru rams the wrapper twice with his head.
  headbutt([
    (.3, GameSfx.packWhoosh),
    (.36, GameSfx.packCrinkle),
    (.44, GameSfx.packWhoosh),
    (.5, GameSfx.packPop),
  ], cat: CatKind.maru),

  /// Maru bats a ball of yarn that bounces off the seal.
  yarn([
    (.3, GameSfx.packWhoosh),
    (.4, GameSfx.packCrinkle),
    (.5, GameSfx.packPop),
  ], cat: CatKind.maru),

  /// Maru ties a rope to the strip and pulls backwards.
  rope([
    (.26, GameSfx.packCrinkle),
    (.46, GameSfx.packTear),
  ], cat: CatKind.maru),

  /// Maru digs along the seal with both paws.
  dig([
    (.24, GameSfx.packCrinkle),
    (.36, GameSfx.packClaw),
    (.48, GameSfx.packTear),
  ], cat: CatKind.maru),

  /// Maru sniffs the wrapper and sneezes the seal away.
  sneeze([
    (.24, GameSfx.packCrinkle),
    (.44, GameSfx.packWhoosh),
    (.48, GameSfx.packPop),
  ], cat: CatKind.maru),

  /// Lady lifts the wrapper with a magic wand.
  wand([
    (.2, GameSfx.packWhoosh),
    (.42, GameSfx.reveal),
    (.5, GameSfx.packPop),
  ], cat: CatKind.lady),

  /// Lady blows a kiss that melts the seal.
  kiss([(.34, GameSfx.reveal), (.5, GameSfx.packPop)], cat: CatKind.lady),

  /// Lady dances across with a ribbon tied to the strip.
  ribbon([
    (.3, GameSfx.packWhoosh),
    (.48, GameSfx.packTear),
  ], cat: CatKind.lady),

  /// Lady pulls the loose end of a big bow.
  bow([
    (.28, GameSfx.packCrinkle),
    (.42, GameSfx.packWhoosh),
    (.5, GameSfx.packPop),
  ], cat: CatKind.lady),

  /// Lady floats down with a parasol and throws it at the seal.
  parasol([
    (.08, GameSfx.packWhoosh),
    (.4, GameSfx.packWhoosh),
    (.5, GameSfx.packPop),
  ], cat: CatKind.lady);

  final List<PackCue> cues;

  /// The only one who opens it this way; null when both do.
  final CatKind? cat;
  const PackStyle(this.cues, {this.cat});

  static List<PackStyle> of(CatKind cat) => [
    for (final style in values)
      if (style.cat == null || style.cat == cat) style,
  ];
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
  ]),

  /// They ride in on a toy train and jump out when it brakes.
  train([
    (.04, GameSfx.packShake),
    (.36, GameSfx.packWhoosh),
    (.48, GameSfx.packRiffle),
  ]),

  /// The cat juggles the ten at once.
  juggle([
    (.1, GameSfx.packWhoosh),
    (.28, GameSfx.packWhoosh),
    (.48, GameSfx.packRiffle),
  ]);

  final List<PackCue> cues;
  const MultiPackStyle(this.cues);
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
      case PackStyle.scissors:
        final up = backOut(part(t, .02, .18));
        final tear = smooth(part(t, .28, .64));
        final settle = smooth(part(t, .67, .86));
        final snip =
            math.sin(t * math.pi * 30) * (tear > 0 && tear < 1 ? 1 : 0);
        final base = PackPose(tear: tear, fold: tear * .5, cat: Offset.zero);
        return PackPose(
          shift: Offset(snip * .8, 0),
          tear: tear,
          fold: base.fold,
          thrown: part(t, .68, .9),
          rise: rise,
          cat: Offset(mix(mix(22, 116, tear), 62, settle), mix(118, 25, up)),
          tilt: .05 * math.sin(tear * math.pi),
          gaze: mix(.5, 1, settle),
          joy: joy,
          leftPaw: base.onPack(mix(mix(24, 124, tear), 38, settle), 5),
          rightPaw: base.onPack(
            mix(mix(62, 160, tear), 76, settle),
            mix(-8, 5, settle),
          ),
        );
      case PackStyle.balloon:
        final walk = easeOut(part(t, 0, .16));
        final cat = Offset(
          mix(-130, _floor.dx, walk),
          _floor.dy - math.sin(walk * math.pi * 3).abs() * 9,
        );
        // Four puffs; the wrapper stretches towards the balloon.
        final puff = math.sin(part(t, .2, .46) * math.pi * 4).abs();
        final pull = smooth(part(t, .34, .5)) * (1 - part(t, .5, .56));
        return PackPose(
          shift: Offset(0, -10 * pull),
          lean: math.sin(t * math.pi * 16) * .018 * pull,
          squash: 1 + .05 * pull,
          pops: true,
          tear: part(t, .5, .56),
          thrown: part(t, .5, .84),
          rise: rise,
          cat: cat + Offset(0, 4 * puff),
          tilt: -.05 * puff,
          gaze: t < .48 ? .3 : .8,
          turn: .25,
          joy: math.max(joy, part(t, .5, .6) * .5),
          front: true,
          blink: puff > .75,
          leftPaw: t > .16 && t < .5 ? cat + const Offset(46, 88) : null,
          rightPaw: t > .16 && t < .5 ? cat + const Offset(80, 86) : null,
        );
      case PackStyle.fishing:
        final walk = easeOut(part(t, 0, .16));
        final cast = math.sin(part(t, .18, .32) * math.pi);
        final fight = part(t, .34, .5) * (t < .5 ? 1 : 0);
        final yank = math.sin(part(t, .48, .64) * math.pi);
        final shiver = math.sin(t * math.pi * 24) * fight;
        final cat = Offset(
          mix(350, 220, walk) + fight * 8,
          _floor.dy - math.sin(walk * math.pi * 3).abs() * 9,
        );
        return PackPose(
          shift: Offset(-14 * walk + 6 * fight + shiver, 0),
          lean: .05 * fight,
          pops: true,
          tear: part(t, .5, .56),
          thrown: part(t, .5, .84),
          rise: rise,
          cat: cat,
          tilt: .1 * cast + .16 * fight + .2 * yank,
          gaze: -.9,
          turn: -.25,
          joy: joy,
          front: true,
          blink: fight > .5,
          leftPaw: t > .14 && t < .7
              ? cat + Offset(26 + yank * 14, 74 - cast * 18)
              : null,
          rightPaw: t > .14 && t < .7
              ? cat + Offset(50 + yank * 12, 82 - cast * 12)
              : null,
        );
      case PackStyle.skate:
        // Comes in, takes a run up from the left and crosses.
        final enter = easeOut(part(t, 0, .2));
        final ride = smooth(part(t, .3, .66));
        final back = smooth(part(t, .2, .32));
        final cat = Offset(
          mix(mix(mix(-130, -10, enter), -44, back), 224, ride),
          _floor.dy - 20 - math.sin(ride * math.pi) * 150,
        );
        final tear = smooth(part(t, .4, .62));
        final base = PackPose(tear: tear, fold: tear * .5, cat: Offset.zero);
        final holding = tear > .02 && tear < 1;
        return PackPose(
          shift: Offset(math.sin(tear * math.pi) * 5, 0),
          tear: tear,
          fold: base.fold,
          thrown: part(t, .64, .88),
          rise: rise,
          cat: cat,
          tilt: math.sin(ride * math.pi * 2) * -.2,
          gaze: t > .66 ? -.9 : .9,
          turn: t > .66 ? -.25 : .25,
          joy: math.max(joy, math.sin(ride * math.pi) * .6),
          front: true,
          leftPaw: holding ? cat + const Offset(40, 116) : null,
          rightPaw: holding ? base.onStrip(6) : null,
        );
      case PackStyle.song:
        final walk = easeOut(part(t, 0, .16));
        final sing = part(t, .2, .54);
        final voice = math.sin(sing * math.pi);
        final sway = math.sin(sing * math.pi * 6);
        final rattle = part(t, .34, .5) * (t < .52 ? 1 : 0);
        final cat = Offset(
          mix(-130, _floor.dx - 6, walk) + sway * 4 * voice,
          _floor.dy - math.sin(walk * math.pi * 3).abs() * 9,
        );
        return PackPose(
          shift: Offset(math.sin(t * math.pi * 40) * 3 * rattle, 0),
          squash: 1 + .04 * math.sin(t * math.pi * 26) * rattle,
          pops: true,
          tear: part(t, .5, .56),
          thrown: part(t, .5, .84),
          rise: rise,
          cat: cat,
          tilt: sway * .08 * voice,
          gaze: .5,
          turn: .2,
          joy: math.max(joy, voice * .5),
          front: true,
          blink: voice > .4,
          leftPaw: sing > 0 && sing < 1
              ? cat + Offset(46, 74 - voice * 8)
              : null,
          rightPaw: sing > 0 && sing < 1
              ? cat + Offset(100 + sway * 6, 66 - voice * 22)
              : null,
        );
      case PackStyle.mirror:
        final walk = easeOut(part(t, 0, .18));
        final raise = smooth(part(t, .2, .32)) * (1 - smooth(part(t, .56, .7)));
        final heat = part(t, .34, .5) * (t < .5 ? 1 : 0);
        final cat = Offset(
          mix(350, 224, walk),
          _floor.dy - math.sin(walk * math.pi * 3).abs() * 9,
        );
        return PackPose(
          shift: Offset(-14 * walk + math.sin(t * math.pi * 30) * heat, 0),
          squash: 1 + .04 * heat,
          pops: true,
          tear: part(t, .5, .56),
          thrown: part(t, .5, .86),
          rise: rise,
          cat: cat,
          tilt: -.05 * raise,
          gaze: -.8,
          turn: -.25,
          joy: math.max(joy, raise * .3),
          front: true,
          leftPaw: raise > 0
              ? cat + Offset(mix(40, 14, raise), 74 - 22 * raise)
              : null,
          rightPaw: raise > 0 ? cat + const Offset(84, 112) : null,
        );
      case PackStyle.headbutt:
        final walk = easeOut(part(t, 0, .16));
        double run(double from, double to) => smooth(part(t, from, to));
        // Back, ram, back again, ram harder, and home.
        var x = mix(-130, _floor.dx, walk);
        x = mix(x, -52, run(.18, .3));
        x = mix(x, 14, run(.3, .36));
        x = mix(x, -60, run(.37, .44));
        x = mix(x, 30, run(.44, .505));
        x = mix(x, _floor.dx, run(.54, .7));
        final first = math.sin(part(t, .35, .44) * math.pi);
        final second = math.sin(part(t, .495, .66) * math.pi);
        final charge = math.max(
          math.sin(part(t, .29, .38) * math.pi),
          math.sin(part(t, .43, .53) * math.pi),
        );
        return PackPose(
          shift: Offset(first * 6 + second * 14, 0),
          lean: first * .035 + second * .08,
          pops: true,
          tear: part(t, .5, .56),
          thrown: part(t, .5, .82),
          rise: rise,
          cat: Offset(
            x,
            _floor.dy -
                math.sin(walk * math.pi * 3).abs() * 9 * (walk < 1 ? 1 : 0),
          ),
          tilt: charge * .3 - .1 * math.sin(part(t, .18, .3) * math.pi),
          gaze: .9,
          turn: .25,
          joy: joy,
          front: true,
          blink: (t > .345 && t < .4) || (t > .495 && t < .57),
        );
      case PackStyle.yarn:
        final walk = easeOut(part(t, 0, .16));
        final cat = Offset(
          mix(-130, -24, walk),
          _floor.dy - math.sin(walk * math.pi * 3).abs() * 9,
        );
        final ball = yarnAt(t);
        final swing = part(t, .2, .36);
        final hit = math.sin(part(t, .5, .62) * math.pi);
        // The paw winds up behind and follows the ball for an instant.
        final paw = t < .3
            ? cat + Offset(mix(96, 74, smooth(part(t, .2, .28))), 78)
            : Offset.lerp(
                cat + const Offset(74, 78),
                cat + const Offset(132, 34),
                easeOut(part(t, .3, .34)),
              )!;
        return PackPose(
          shift: Offset(-hit * 4, 0),
          squash: 1 - hit * .05,
          pops: true,
          tear: part(t, .5, .56),
          thrown: part(t, .5, .82),
          rise: rise,
          cat: cat,
          tilt: math.sin(swing * math.pi) * .14,
          gaze: ((ball.dx - cat.dx - 62) / 120).clamp(-1.0, 1.0),
          turn: .25,
          joy: joy,
          front: true,
          rightPaw: swing > 0 && swing < 1 ? paw : null,
          leftPaw: swing > 0 && swing < 1 ? cat + const Offset(40, 112) : null,
        );
      case PackStyle.rope:
        final walk = easeOut(part(t, 0, .18));
        // Three pulls, each one a step back.
        final tear =
            .24 * smooth(part(t, .3, .38)) +
            .3 * smooth(part(t, .42, .5)) +
            .46 * smooth(part(t, .54, .65));
        final pull = [
          .3,
          .42,
          .54,
        ].map((s) => math.sin(part(t, s, s + .1) * math.pi)).reduce(math.max);
        final base = PackPose(
          shift: Offset(-16 * walk + pull * 4, 0),
          lean: pull * .02,
          tear: tear,
          fold: tear * .5,
          cat: Offset.zero,
        );
        final cat = Offset(
          mix(350, 214, walk) + tear * 14 + pull * 6,
          _floor.dy - (walk < 1 ? math.sin(walk * math.pi * 3).abs() * 9 : 0),
        );
        final holding = t > .2 && t < .68;
        return PackPose(
          shift: base.shift,
          lean: base.lean,
          tear: tear,
          fold: base.fold,
          thrown: part(t, .68, .9),
          rise: rise,
          cat: cat,
          tilt: pull * .24,
          gaze: -1,
          turn: -.25,
          joy: joy,
          front: true,
          blink: pull > .6,
          leftPaw: holding ? cat + Offset(22 + pull * 10, 74) : null,
          rightPaw: holding ? cat + Offset(44 + pull * 10, 80) : null,
        );
      case PackStyle.dig:
        final up = backOut(part(t, .02, .18));
        final tear = smooth(part(t, .24, .64));
        final digging = part(t, .2, .26) * (1 - part(t, .62, .68));
        final beat = math.sin(t * math.pi * 44);
        final settle = smooth(part(t, .66, .86));
        final base = PackPose(
          shift: Offset(beat * 1.6 * digging, 0),
          tear: tear,
          fold: tear * .5,
          cat: Offset.zero,
        );
        final along = mix(18, 176, tear);
        final x = mix(mix(34, 118, tear), 62, settle);
        return PackPose(
          shift: base.shift,
          tear: tear,
          fold: base.fold,
          thrown: part(t, .68, .9),
          rise: rise,
          cat: Offset(x, mix(118, 26, up) + beat.abs() * 3 * digging),
          tilt: beat * .04 * digging,
          gaze: mix(0, 1, settle),
          joy: joy,
          leftPaw: base.onPack(
            mix(mix(38, along - 16, digging), 38, settle),
            5 + math.max(0, beat) * 24 * digging,
          ),
          rightPaw: base.onPack(
            mix(mix(96, along + 18, digging), 76, settle),
            5 + math.max(0, -beat) * 24 * digging,
          ),
        );
      case PackStyle.sneeze:
        final up = backOut(part(t, .02, .18));
        // Sniff, sniff, a long breath in... and out.
        final sniff = math.sin(part(t, .2, .32) * math.pi * 4).abs();
        final breath = smooth(part(t, .32, .45)) * (1 - part(t, .455, .485));
        final blow = math.sin(part(t, .465, .62) * math.pi);
        final settle = smooth(part(t, .62, .84));
        final base = PackPose(
          shift: Offset(0, blow * 3),
          squash: 1 - blow * .06,
          cat: Offset.zero,
        );
        return PackPose(
          shift: base.shift,
          squash: base.squash,
          pops: true,
          tear: part(t, .48, .54),
          thrown: part(t, .48, .8),
          rise: rise,
          cat: Offset(
            mix(108, 62, settle),
            mix(118, 24, up) + sniff * 5 - breath * 16 + blow * 20,
          ),
          tilt: -.16 * breath + .1 * blow,
          gaze: settle,
          joy: joy,
          blink: breath > .4 || blow > .15,
          leftPaw: base.onPack(mix(62, 38, settle), 5),
          rightPaw: base.onPack(mix(138, 76, settle), 5),
        );
      case PackStyle.wand:
        final walk = easeOut(part(t, 0, .16));
        final cat = Offset(
          mix(-130, _floor.dx - 14, walk),
          _floor.dy - math.sin(walk * math.pi * 3).abs() * 9,
        );
        final lift = smooth(part(t, .22, .42)) * (1 - smooth(part(t, .54, .7)));
        final spin = part(t, .2, .42) * math.pi * 4;
        final point = smooth(part(t, .42, .48));
        final holding = t > .14 && t < .72;
        return PackPose(
          shift: Offset(math.sin(t * math.pi * 9) * 3 * lift, -18 * lift),
          lean: math.sin(t * math.pi * 7) * .035 * lift,
          pops: true,
          tear: part(t, .5, .56),
          thrown: part(t, .5, .86),
          rise: rise,
          cat: cat,
          tilt: -.06 * lift,
          gaze: .7,
          turn: .25,
          joy: joy,
          front: true,
          leftPaw: holding ? cat + const Offset(42, 112) : null,
          rightPaw: holding
              ? cat +
                    Offset(
                      98 + math.cos(spin) * 8 * (1 - point) + 14 * point,
                      50 + math.sin(spin) * 8 * (1 - point) - 10 * point,
                    )
              : null,
        );
      case PackStyle.kiss:
        final walk = easeOut(part(t, 0, .18));
        final lean = math.sin(part(t, .22, .42) * math.pi);
        final melt = math.sin(part(t, .5, .66) * math.pi);
        final cat = Offset(
          mix(350, 222, walk) - lean * 8,
          _floor.dy - math.sin(walk * math.pi * 3).abs() * 9,
        );
        return PackPose(
          shift: Offset(-14 * walk, 0),
          squash: 1 + melt * .05,
          pops: true,
          tear: part(t, .5, .56),
          thrown: part(t, .5, .86),
          rise: rise,
          cat: cat,
          tilt: -.16 * lean,
          gaze: -.8,
          turn: -.25,
          joy: math.max(joy, .4 * lean),
          front: true,
          blink: lean > .45,
          leftPaw: t > .22 && t < .44
              ? cat + Offset(mix(56, 26, part(t, .3, .38)), 72)
              : null,
        );
      case PackStyle.ribbon:
        final walk = easeOut(part(t, 0, .18));
        final dance = part(t, .28, .68);
        final tear = smooth(part(t, .36, .64));
        final base = PackPose(tear: tear, fold: tear * .5, cat: Offset.zero);
        final cat = Offset(
          mix(mix(-130, _floor.dx, walk), 222, smooth(dance)),
          _floor.dy -
              math.sin(walk * math.pi * 3).abs() * 9 -
              math.sin(dance * math.pi * 3).abs() * 38,
        );
        final holding = t > .2 && t < .7;
        return PackPose(
          tear: tear,
          fold: base.fold,
          thrown: part(t, .68, .9),
          rise: rise,
          cat: cat,
          tilt: math.sin(dance * math.pi * 3) * .12,
          gaze: t > .66 ? -.9 : .8,
          // Two full turns on her toes.
          turn: dance > 0 && dance < 1
              ? math.sin(dance * math.pi * 2).abs()
              : t > .66
              ? -.25
              : .25,
          joy: math.max(joy, .5 * math.sin(dance * math.pi)),
          front: true,
          leftPaw: holding ? cat + const Offset(26, 50) : null,
          rightPaw: holding ? cat + const Offset(100, 40) : null,
        );
      case PackStyle.bow:
        final up = backOut(part(t, .02, .2));
        final tug = smooth(part(t, .26, .34)) * .35;
        final pull = tug + smooth(part(t, .4, .5)) * .65;
        final settle = smooth(part(t, .62, .84));
        final strain = math.sin(part(t, .26, .52) * math.pi);
        final base = PackPose(
          shift: Offset(strain * 5, 0),
          lean: strain * .025,
          cat: Offset.zero,
        );
        return PackPose(
          shift: base.shift,
          lean: base.lean,
          pops: true,
          tear: part(t, .5, .56),
          thrown: part(t, .5, .84),
          rise: rise,
          cat: Offset(mix(104, 62, settle), mix(118, 24, up)),
          tilt: .12 * strain,
          gaze: mix(.3, 1, settle),
          joy: joy,
          leftPaw: base.onPack(mix(60, 38, settle), 5),
          rightPaw: Offset.lerp(
            Offset.lerp(
              base.onPack(118, 30),
              base.onPack(196, -26),
              pull * (1 - settle),
            ),
            base.onPack(76, 5),
            settle,
          ),
        );
      case PackStyle.parasol:
        final fall = part(t, 0, .36);
        final sway = math.sin(fall * math.pi * 3) * (1 - fall);
        final throwing = math.sin(part(t, .36, .5) * math.pi);
        final hit = math.sin(part(t, .5, .62) * math.pi);
        final cat = Offset(
          mix(120, _floor.dx, smooth(fall)) + sway * 34,
          mix(-140, _floor.dy, easeOut(fall)),
        );
        return PackPose(
          shift: Offset(hit * 5, 0),
          lean: hit * .03,
          pops: true,
          tear: part(t, .5, .56),
          thrown: part(t, .5, .82),
          rise: rise,
          cat: cat,
          tilt: sway * .18 - throwing * .1,
          gaze: fall < 1 ? 0 : .8,
          turn: fall < 1 ? 0 : .25,
          joy: math.max(joy, fall < 1 ? .3 : 0),
          front: true,
          leftPaw: t < .52 ? cat + const Offset(40, 100) : null,
          rightPaw: t < .52
              ? cat + Offset(94 + throwing * 16, 60 - throwing * 22)
              : null,
        );
    }
  }
}

/// The ball of yarn: waits by the paw, flies over the wrapper, falls on the
/// seal and rolls away.
Offset yarnAt(double t) {
  const rest = Offset(112, 338),
      high = Offset(292, 56),
      seal = Offset(172, 104);
  if (t < .3) {
    return Offset(mix(-20, rest.dx, easeOut(part(t, 0, .18))), rest.dy);
  }
  if (t < .4) return Offset.lerp(rest, high, easeOut(part(t, .3, .4)))!;
  if (t < .5) return Offset.lerp(high, seal, easeIn(part(t, .4, .5)))!;
  final k = part(t, .5, .74);
  return Offset(
    mix(seal.dx, 312, k),
    mix(seal.dy, 340, k * k) - 70 * math.sin(k * math.pi),
  );
}

/// Where wrapper [i] sits on the train: five cars, two in each.
Offset trainSeat(int i, double t) => Offset(
  trainAt(t) - 74 - (i ~/ 2) * 62 + (i.isEven ? -13 : 13),
  294 + math.sin(t * math.pi * 34 + i ~/ 2) * 1.6 * (1 - part(t, .32, .4)),
);

/// Front of the engine. It enters, brakes in the middle and leaves empty.
double trainAt(double t) =>
    mix(-40, 306, easeOut(part(t, 0, .36))) + 420 * easeIn(part(t, .62, .84));

/// Where one of the ten wrappers is, and how open it is.
class MiniPack {
  final Offset at;
  final double angle, scale, open;

  /// How far its card has travelled to the deck, from 0 to 1.
  final double gather;
  const MiniPack(this.at, this.angle, this.scale, this.open, this.gather);

  /// Where the ten cards end up, one over the other.
  static const deck = Offset(170, 128);

  static double openAt(MultiPackStyle style, int i) => switch (style) {
    MultiPackStyle.rain => .47 + (i % 5) * .055 + (i ~/ 5) * .02,
    MultiPackStyle.tower => .56 + (9 - i) * .022,
    _ => .48 + i * .028,
  };

  static MiniPack pose(MultiPackStyle style, int i, double t) {
    final start = openAt(style, i);
    final open = easeOut(part(t, start, start + .09));
    final pop = math.sin(part(t, start, start + .12) * math.pi);
    // In the end every card leaves its wrapper and joins the deck.
    final gather = smooth(part(t, .85 + i * .005, .94 + i * .005));
    late Offset at;
    var angle = 0.0, scale = 1.0;
    switch (style) {
      case MultiPackStyle.rain:
        final fall = part(t, .02 + i * .018, .2 + i * .018);
        final home = Offset(38 + (i % 5) * 66.0, 78 + (i ~/ 5) * 108.0);
        final bounce = fall < 1
            ? 0.0
            : math.sin(part(t, .2 + i * .018, .32 + i * .018) * math.pi) * 12;
        at = Offset(home.dx, mix(-70, home.dy, easeIn(fall)) - bounce);
        angle = (1 - fall) * (i.isEven ? .9 : -.9);
      case MultiPackStyle.fan:
        final spread = backOut(part(t, .08, .34));
        angle =
            mix(0, (i - 4.5) * .132, spread) +
            math.sin(t * math.pi * 4 + i * .5) * .02;
        at =
            const Offset(170, 322) +
            Offset(math.sin(angle), -math.cos(angle)) * mix(60, 158, spread);
        scale = 1.08;
      case MultiPackStyle.tower:
        final stack = easeOut(part(t, i * .018, .1 + i * .018));
        final sway = math.sin(t * math.pi * 7) * i * .9 * part(t, .16, .4);
        final fall = part(t, .4 + (9 - i) * .008, .64 + (9 - i) * .008);
        final base = Offset(136 + sway, mix(-60, 330 - i * 27, stack));
        final home = Offset(38 + (i % 5) * 66.0, 78 + (i ~/ 5) * 108.0);
        at = hopTo(base, home, smooth(fall), 34);
        angle =
            mix(math.pi / 2, (i % 3 - 1) * .05, smooth(fall)) +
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
            ? Offset(38 + i * 66.0, 58)
            : Offset(38 + (i - 5) * 66.0, 150);
        at = hopTo(const Offset(170, 292), home, easeOut(fly), 46);
        angle = (1 - fly) * (i - 4.5) * .8;
        scale = fly == 0 ? 0 : mix(.35, 1, fly);
      case MultiPackStyle.train:
        final fly = part(t, .38 + i * .01, .56 + i * .01);
        final home = Offset(38 + (i % 5) * 66.0, 60 + (i ~/ 5) * 96.0);
        at = hopTo(trainSeat(i, t), home, smooth(fly), 40);
        angle = math.sin(fly * math.pi) * (i.isEven ? 1.6 : -1.6);
        scale = mix(.62, 1, fly);
      case MultiPackStyle.juggle:
        final enter = smooth(part(t, .02 + i * .012, .18 + i * .012));
        // A figure of eight that goes from one paw to the other.
        final turn = i * math.pi / 5 + t * 5 + easeIn(part(t, .1, .8)) * 7;
        at = Offset.lerp(
          Offset(i.isEven ? -50 : 390, 60),
          Offset(
            170 + math.sin(turn) * 122,
            132 + math.sin(turn * 2) * 62 - 20,
          ),
          enter,
        )!;
        angle = math.sin(turn) * .5;
        scale = .8;
    }
    return MiniPack(at, angle, scale * (1 + pop * .16), open, gather);
  }
}
