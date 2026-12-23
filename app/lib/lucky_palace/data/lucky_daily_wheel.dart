import 'package:sembast/sembast.dart';
import '../engine/lucky_engine.dart';
import 'local_lucky_wallet.dart';
import 'lucky_database.dart';
import 'lucky_models.dart';

class LuckyWheelSpin {
  const LuckyWheelSpin(this.segment, this.balance);
  final int segment, balance;
  int get chips => LuckyDailyWheel.chips[segment];
}

/// One free spin per local calendar day, paid in casino chips.
///
/// The eight slices have the same size and the same probability. The result,
/// the chips and the day are committed together before anything is animated.
class LuckyDailyWheel {
  LuckyDailyWheel(this.storage, {LuckyRandom? random, DateTime Function()? now})
    : random = random ?? SecureLuckyRandom(),
      now = now ?? DateTime.now;
  final LuckyDatabase storage;
  final LuckyRandom random;
  final DateTime Function() now;

  static const chips = [25, 100, 40, 75, 30, 250, 50, 60];
  static final _record = luckyRecords.record('wheel.daily.v1');

  String get _today {
    final d = now();
    return '${d.year}-${'${d.month}'.padLeft(2, '0')}-${'${d.day}'.padLeft(2, '0')}';
  }

  Future<bool> available() => storage.transaction(
    (tx) async => (await _record.get(tx))?['day'] != _today,
  );

  /// Null means that today's spin was already used.
  Future<LuckyWheelSpin?> spin() => storage.transaction((tx) async {
    final today = _today;
    final last = await _record.get(tx);
    if (last?['day'] == today) return null;
    final segment = random.nextInt(chips.length);
    final wallet = await LocalLuckyWallet.read(tx);
    final balance = luckyInt(wallet['balance']) + chips[segment];
    await LocalLuckyWallet.record.put(tx, {...wallet, 'balance': balance});
    // A single record is overwritten each day, so the save never grows.
    await _record.put(tx, {
      'day': today,
      'segment': segment,
      'chips': chips[segment],
      'spins': luckyInt(last?['spins'] ?? 0) + 1,
    });
    return LuckyWheelSpin(segment, balance);
  });
}
