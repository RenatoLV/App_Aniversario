import 'package:sembast/sembast.dart';
import 'lucky_database.dart';

/// All local games share the wallet. A scratch ticket counts at its first
/// reveal, and a slot round counts when its paid receipt is committed.
class LuckyPrizeGames {
  static final _counter = luckyRecords.record('prizes.games.v1');

  static Future<int> read(Transaction tx) async {
    final count = (await _counter.get(tx))?['count'];
    if (count is int && count >= 0) return count;

    final rows = await luckyRecords.find(tx);
    final revealed = {
      for (final row in rows)
        if (row.key.startsWith('scratch.visual.') &&
            row.value['revealed'] == true)
          row.key.substring('scratch.visual.'.length),
    };
    var total = 0;
    for (final row in rows) {
      if (row.key.startsWith('local.receipt.')) {
        if (row.value['cost'] case num cost when cost > 0) total++;
      } else if (row.key.startsWith('scratch.receipt.') &&
          revealed.contains(row.key.substring('scratch.receipt.'.length))) {
        total++;
      }
    }
    await _counter.put(tx, {'count': total});
    return total;
  }

  static Future<void> recordPlay(Transaction tx) async {
    final count = (await _counter.get(tx))?['count'];
    // Prior to the first visit the receipts themselves are the migration source.
    if (count is int && count >= 0) {
      await _counter.put(tx, {'count': count + 1});
    }
  }
}
