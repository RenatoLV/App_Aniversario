import 'package:sembast/sembast.dart';
import 'lucky_database.dart';

/// Read-only summary rebuilt from the confirmed receipts of both games.
class LuckyStats {
  const LuckyStats({
    this.spins = 0,
    this.freeSpins = 0,
    this.tickets = 0,
    this.wins = 0,
    this.spent = 0,
    this.won = 0,
    this.best = 0,
  });
  final int spins, freeSpins, tickets, wins, spent, won, best;
  int get plays => spins + freeSpins + tickets;
  int get net => won - spent;

  static Future<LuckyStats> load(LuckyDatabase storage) =>
      storage.transaction((tx) async {
        var spins = 0, free = 0, tickets = 0, wins = 0;
        var spent = 0, won = 0, best = 0;
        final rows = await luckyRecords.find(tx);
        // A sealed ticket must not spoil its prize here.
        final revealed = {
          for (final row in rows)
            if (row.key.startsWith('scratch.visual.') &&
                row.value['revealed'] == true)
              row.key.substring('scratch.visual.'.length),
        };
        for (final row in rows) {
          final slot = row.key.startsWith('local.receipt.');
          final ticket =
              row.key.startsWith('scratch.receipt.') &&
              revealed.contains(row.key.substring('scratch.receipt.'.length));
          if (!slot && !ticket) continue;
          final cost = row.value['cost'], gross = row.value['gross'];
          if (cost is! int || gross is! int) continue;
          if (ticket) {
            tickets++;
          } else if (cost > 0) {
            spins++;
          } else {
            free++;
          }
          if (gross > cost) wins++;
          if (gross > best) best = gross;
          spent += cost;
          won += gross;
        }
        return LuckyStats(
          spins: spins,
          freeSpins: free,
          tickets: tickets,
          wins: wins,
          spent: spent,
          won: won,
          best: best,
        );
      });
}
