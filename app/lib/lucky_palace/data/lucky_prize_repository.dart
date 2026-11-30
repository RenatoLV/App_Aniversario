import 'dart:math';
import '../../store.dart';
import 'package:sembast/sembast.dart';
import '../lucky_prizes.dart';
import 'lucky_database.dart';
import 'lucky_prize_games.dart';
import 'local_lucky_wallet.dart';

class LuckyPrizeProgress {
  const LuckyPrizeProgress(this.balance, this.games, this.claimed);
  final int balance, games;
  final Set<String> claimed;
}

/// Debit and permanent entitlement share a transaction; delivery is retryable.
class LuckyPrizeRepository {
  LuckyPrizeRepository(this.storage, this.owner);
  final LuckyDatabase storage;
  final String owner;
  String get _prefix => 'prize.claim.${Uri.encodeComponent(owner)}.';

  Future<LuckyPrizeProgress> _progress(Transaction tx) async {
    final wallet = await LocalLuckyWallet.read(tx);
    final games = await LuckyPrizeGames.read(tx);
    final claimed = <String>{};
    for (final prize in luckyPrizes) {
      if (await luckyRecords.record('$_prefix${prize.id}').exists(tx)) {
        claimed.add(prize.id);
      }
    }
    return LuckyPrizeProgress(wallet['balance'] as int, games, claimed);
  }

  Future<LuckyPrizeProgress> progress() => storage.transaction(_progress);

  String get _purchaseKey => 'chips.purchase.${Uri.encodeComponent(owner)}';

  Future<void> buyChips(GameStore store, LuckyChipPack pack) async {
    if (store.casinoPrizeOwner != owner || store.coins < pack.coinCost) {
      throw StateError('Saldo o cuenta cambiaron.');
    }
    final id =
        '${DateTime.now().microsecondsSinceEpoch}-${Random.secure().nextInt(1 << 30)}';
    await storage.transaction((tx) async {
      if (await luckyRecords.record(_purchaseKey).exists(tx)) {
        throw StateError('Hay una compra pendiente de confirmar.');
      }
      if (await luckyRecords.record('local.intent').exists(tx) ||
          await luckyRecords.record('scratch.intent').exists(tx)) {
        throw StateError(
          'Recupera la partida pendiente antes de comprar fichas.',
        );
      }
      await luckyRecords.record(_purchaseKey).put(tx, {
        'id': id,
        'pack': pack.id,
        'owner': owner,
      });
    });
    if (!await recoverPurchase(store)) {
      throw StateError('El saldo cambió antes de confirmar la compra.');
    }
  }

  Future<bool> recoverPurchase(GameStore store) async {
    final intent = await storage.transaction(
      (tx) => luckyRecords.record(_purchaseKey).get(tx),
    );
    if (intent == null) return false;
    if (store.casinoPrizeOwner != owner || intent['owner'] != owner) {
      throw StateError('La compra pertenece a otra cuenta.');
    }
    final pack = luckyChipPacks.firstWhere((p) => p.id == intent['pack']);
    final receipt = 'chips:$owner:${intent['id']}';
    if (!store.hasDebit(receipt) && store.coins < pack.coinCost) {
      await storage.transaction((tx) async {
        final record = luckyRecords.record(_purchaseKey);
        if ((await record.get(tx))?['id'] == intent['id']) {
          await record.delete(tx);
        }
      });
      return false;
    }
    if (!await store.debitOnce(receipt, pack.coinCost)) {
      throw StateError('No se confirmó el débito de la compra.');
    }
    await storage.transaction((tx) async {
      final current = await luckyRecords.record(_purchaseKey).get(tx);
      if (current?['id'] != intent['id']) return;
      final wallet = await LocalLuckyWallet.read(tx);
      await LocalLuckyWallet.record.put(tx, {
        ...wallet,
        'balance': (wallet['balance'] as int) + pack.chips,
      });
      await luckyRecords.record(_purchaseKey).delete(tx);
    });
    return true;
  }

  Future<void> redeem(String prizeId) => storage.transaction((tx) async {
    final prize = luckyPrize(prizeId);
    final receipt = luckyRecords.record('$_prefix$prizeId');
    if (await receipt.exists(tx)) return;
    final progress = await _progress(tx);
    if (progress.games < prize.games) {
      throw StateError('Faltan partidas para este premio.');
    }
    if (progress.balance < prize.cost) {
      throw StateError('No tienes suficientes fichas.');
    }
    if (await luckyRecords.record('local.intent').exists(tx) ||
        await luckyRecords.record('scratch.intent').exists(tx)) {
      throw StateError('Recupera la partida pendiente antes de canjear.');
    }
    final wallet = await LocalLuckyWallet.read(tx);
    await LocalLuckyWallet.record.put(tx, {
      ...wallet,
      'balance': progress.balance - prize.cost,
    });
    await receipt.put(tx, {
      'prize': prize.id,
      'owner': owner,
      'cost': prize.cost,
      'createdAt': DateTime.now().toUtc().toIso8601String(),
    });
  });
}
