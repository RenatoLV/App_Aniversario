import 'engine/lucky_engine.dart';
import 'lucky_demo.dart';

/// Maps the wall clock of one presentation onto the fixed art timeline.
///
/// The round is already confirmed: tempo never changes a result or its odds.
/// It slows down the reels that can still complete a real Scatter bonus, gives
/// big prizes more room and shortens the wait after a round without prize.
class LuckyTempo {
  LuckyTempo._(this._wall, this._art, this.tensionFrom);

  /// Plain one-to-one timeline, used by the fixed art demonstrations.
  LuckyTempo.steady()
    : this._(
        const [0, LuckyDemoFrame.duration],
        const [0, LuckyDemoFrame.duration],
        null,
      );

  /// [turbo] keeps the same drawing in about a second and a half, without
  /// suspense; only a big prize stays a little longer.
  factory LuckyTempo.forRound(LuckyRound? round, {bool turbo = false}) {
    if (round == null) return LuckyTempo.steady();
    if (turbo) {
      final big = round.evaluation.total >= round.rules.wager * 20;
      return LuckyTempo._(
        [0, .9, big ? 2.7 : 1.5],
        const [0, settle, LuckyDemoFrame.duration],
        null,
      );
    }
    final from = tensionColumn(round);
    final wall = <double>[0], art = <double>[0];
    void reach(double artSecond, double wallSeconds) {
      wall.add(wall.last + wallSeconds);
      art.add(artSecond);
    }

    if (from == null) {
      reach(settle, settle);
    } else {
      final start = landing(from), end = landing(4);
      reach(start, start);
      reach(end, end - start + .7 * (4 - from));
      reach(settle, settle - end);
    }
    const rest = LuckyDemoFrame.duration - settle;
    final total = round.evaluation.total;
    final empty = total == 0 && round.grantedSpins == 0;
    final big = total >= round.rules.wager * 20;
    reach(
      LuckyDemoFrame.duration,
      empty
          ? .6
          : big
          ? rest + 1
          : rest,
    );
    return LuckyTempo._(wall, art, from);
  }

  static const settle = 3.35;
  static double landing(int column) => 2 + column * .22;

  final List<double> _wall, _art;

  /// Last landed reel when the suspense starts, or null without suspense.
  final int? tensionFrom;

  double get seconds => _wall.last;
  Duration get duration => Duration(milliseconds: (seconds * 1000).round());

  /// Art second for an animation progress between 0 and 1.
  double at(double progress) {
    if (progress >= 1) return _art.last;
    if (progress <= 0) return 0;
    final now = progress * seconds;
    for (var i = 1; i < _wall.length; i++) {
      if (now <= _wall[i]) {
        final span = _wall[i] - _wall[i - 1];
        return _art[i - 1] +
            (_art[i] - _art[i - 1]) * ((now - _wall[i - 1]) / span);
      }
    }
    return _art.last;
  }

  /// Two Scatters are already visible and a spinning reel can bring the third.
  static int? tensionColumn(LuckyRound round) {
    final seen = round.evaluation.scatterColumns;
    if (seen.length < 2) return null;
    final from = seen[1];
    if (from >= 4) return null;
    final open = round.rules.reels
        .skip(from + 1)
        .any((reel) => reel.contains(LuckySymbol.scatter));
    return open ? from : null;
  }
}
