import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sembast/sembast_memory.dart';
import 'package:shared_preferences/shared_preferences.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';
import 'package:nuestro_rincon/home.dart';
import 'package:nuestro_rincon/store.dart';
import 'package:nuestro_rincon/highscore_outbox.dart';
import 'package:nuestro_rincon/lucky_palace/data/lucky_database.dart';
import 'package:nuestro_rincon/lucky_palace/data/lucky_prize_repository.dart';
import 'package:nuestro_rincon/lucky_palace/lucky_prizes.dart';
import 'package:nuestro_rincon/progress_sync.dart';
import 'package:nuestro_rincon/trade_merge.dart';
import 'package:nuestro_rincon/marus_zombies/mz_levels.dart';
import 'package:nuestro_rincon/marus_zombies/mz_simulation.dart';
import 'package:nuestro_rincon/marus_zombies/mz_progress.dart';
import 'note_sync_test.dart' show FakeNotes;
import 'lucky_readiness_audit_test.dart' show AuditFailingStore;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test(
    'A remote spend or gain wins over its unchanged base, and divergent progress is preserved',
    () {
      for (final remote in [
        '450 coins and a receipt',
        '30 coins and a receipt',
      ]) {
        expect(
          compareProgress('100 coins', '100 coins', remote),
          ProgressDecision.restore,
        );
        expect(
          compareProgress('120 coins', '100 coins', remote),
          ProgressDecision.conflict,
        );
      }
      expect(
        compareProgress('120 coins', '100 coins', '100 coins'),
        ProgressDecision.upload,
      );
      String wrap(Map core) => jsonEncode({'rincon.v1': jsonEncode(core)});
      final legacy = wrap({
        'cards': {'6': 2},
        'rarities': {'6': 1},
      });
      final receipt = wrap({
        'tradeReceipts': {
          'one': {'outgoing': '6:epic:normal', 'incoming': '7:rare:gold'},
        },
      });
      final merged = mergeTradeReceipts(legacy, receipt);
      expect(jsonDecode(jsonDecode(merged)['rincon.v1'])['cardVariants'], {
        '6:epic:normal': 1,
        '7:rare:gold': 1,
      });
      expect(mergeTradeReceipts(merged, receipt), merged);
    },
  );

  test(
    'Legacy board damage preserves gift, card variants and offline media through two restarts',
    () async {
      final prefs = await SharedPreferences.getInstance();
      final raw = jsonEncode({
        'coins': 1230,
        'gameRewards': [GameStore.maruversaryGiftId],
        'cards': {'6': 1},
        'game': {
          'board': [1],
        },
        'notes': [PocketNote('foto', .2, .3, imageBase64: 'dGVzdA==').toJson()],
      });
      await prefs.setString('rincon.v1', raw);
      var store = GameStore(prefs);
      for (var i = 0; i < 2; i++) {
        expect(store.coins, 1230);
        expect(store.maruversaryGiftClaimed, isTrue);
        expect(store.cards[6], 1);
        expect(store.cardVariants['6:common:normal'], 1);
        expect(store.notes.single.imageBase64, 'dGVzdA==');
        await store.save();
        store.dispose();
        store = GameStore(prefs);
      }
      expect(prefs.getString('rincon.recovery'), raw);
      final manifest = prefs.getString(GameStore.muralKey);
      await store.collectLeapCoins(1);
      expect(prefs.getString(GameStore.muralKey), manifest);
      expect(prefs.getString('rincon.v1'), isNot(contains('dGVzdA==')));
      store.dispose();
    },
  );

  test(
    'Confirmed note save awaits the previous upload, then sends its own revision',
    () async {
      final transport = FakeNotes()..account = 'A';
      final store = GameStore(
        await SharedPreferences.getInstance(),
        noteCloud: transport,
      );
      await store.connectCloud('test');
      await Future<void>.delayed(Duration.zero);
      final first = PocketNote('primera', 0, 0),
          next = PocketNote('segunda', .5, .5);
      final gate = Completer<void>();
      transport.heldWrite = gate;
      store.notes.add(first);
      await store.saveNote(first, waitForSync: false);
      store.notes.add(next);
      bool complete = false;
      final confirmation = store.saveNote(next).then((_) => complete = true);
      await Future<void>.delayed(Duration.zero);
      expect(complete, isFalse);
      gate.complete();
      await confirmation;
      expect(transport.sent.length, 2);
      expect(store.pendingNoteCount, 0);
      await store.save();
      store.dispose();
      await transport.rows.close();
    },
  );

  test(
    'A damaged Wordlady save leaves the other three records acknowledged',
    () async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('rincon.v1', '{"best":42}');
      await prefs.setString('wordle.v1', '{');
      await prefs.setInt('leap.best', 40);
      await prefs.setInt('sweet.best', 30);
      final sent = <String>[];
      Future<void> flush() => HighscoreOutbox(prefs).flush(
        'A',
        (id, score) async => sent.add(id),
        isCurrentAccount: () => true,
      );
      await expectLater(flush(), throwsFormatException);
      await expectLater(flush(), throwsFormatException);
      expect(sent, ['blocks-v1', 'candy-churu-cat', 'ascenso-maruzon']);
    },
  );

  test(
    'Paid letter survives restart and a failed debit exposes no letter',
    () async {
      final original = SharedPreferencesStorePlatform.instance;
      final disk = AuditFailingStore();
      SharedPreferencesStorePlatform.instance = disk;
      addTearDown(() => SharedPreferencesStorePlatform.instance = original);
      final prefs = await SharedPreferences.getInstance();
      var store = GameStore(prefs)..coins = 100;
      await store.save();
      disk.fail = true;
      expect(await store.buyWordleHint('a', 0), isFalse);
      expect(store.coins, 100);
      expect(store.hasDebit('wordle.hint:a:0'), isFalse);
      disk.fail = false;
      expect(await store.buyWordleHint('a', 1), isTrue);
      store.dispose();
      store = GameStore(prefs);
      expect(await store.buyWordleHint('a', 1), isTrue);
      expect(store.coins, 50);
      store.dispose();
    },
  );

  test(
    'An unpaid chip reservation releases when the balance changed offline',
    () async {
      final db = await databaseFactoryMemory.openDatabase('chip-unpaid');
      final store = GameStore(await SharedPreferences.getInstance())
        ..coins = 30;
      final storage = LuckyDatabase(db);
      final repo = LuckyPrizeRepository(storage, 'guest');
      await storage.transaction(
        (tx) => luckyRecords.record('chips.purchase.guest').put(tx, {
          'id': 'before-restart',
          'owner': 'guest',
          'pack': luckyChipPacks.first.id,
        }),
      );
      expect(await repo.recoverPurchase(store), isFalse);
      expect(store.coins, 30);
      expect((await repo.progress()).balance, 500);
      store.coins = 230;
      await repo.buyChips(store, luckyChipPacks.first);
      expect(store.coins, 30);
      expect((await repo.progress()).balance, 550);
      store.dispose();
      await db.close();
    },
  );

  for (final cut in [1, 2, 3, 4]) {
    test(
      'Chip purchase recovers at transaction boundary $cut only once',
      () async {
        final db = await databaseFactoryMemory.openDatabase('chip-cut-$cut');
        final prefs = await SharedPreferences.getInstance();
        var store = GameStore(prefs)..coins = 500;
        await store.save();
        var commits = 0;
        final repo = LuckyPrizeRepository(
          LuckyDatabase(
            db,
            beforeCommit: () async {
              if (++commits == cut) throw StateError('interrupción');
            },
          ),
          'guest',
        );
        try {
          await repo.buyChips(store, luckyChipPacks.first);
        } on StateError catch (_) {}
        store.dispose();
        final restored = GameStore(prefs);
        final reopened = LuckyPrizeRepository(LuckyDatabase(db), 'guest');
        await reopened.recoverPurchase(restored);
        await reopened.recoverPurchase(restored);
        final purchased = cut > 1;
        expect(restored.coins, purchased ? 300 : 500);
        expect((await reopened.progress()).balance, purchased ? 550 : 500);
        restored.dispose();
        await db.close();
      },
    );
  }

  test(
    'Campaign repairs isolated fields and checkpoints kills at the requested instant',
    () async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(MzProgress.key, '{"cookies":"x","stars":{"0":3}}');
      final progress = MzProgress(prefs);
      expect(progress.cookies, 0);
      expect(progress.highest, 1);
      expect(progress.recovery, isNotNull);
      final sim = MzSimulation(const MzLevel(1))..kills = 1;
      final written = progress.checkpoint(sim);
      sim.kills = 3;
      await written;
      expect(progress.resume()!.kills, 1);
      expect(progress.coinsEarned, 2);
    },
  );

  testWidgets(
    'Search keeps card positions across play cycles in every album sort',
    (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(1000, 2000);
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final store = GameStore(await SharedPreferences.getInstance())
        ..cards = {7: 3, 8: 1}
        ..rarities = {7: CardRarity.common, 8: CardRarity.legendary};
      await t.pumpWidget(RinconApp(store: store));
      await t.tap(find.text('Colección'));
      await t.pump();
      await t.tap(find.text('Filtrar cartas'));
      await t.pump();
      await t.tap(find.text('Descubiertas'));
      await t.enterText(find.byType(TextField), 'a');
      await t.pump();
      var selected = 'Orden: calidad';
      for (final (sort, first) in [
        ('Orden: calidad', 8),
        ('Orden: nombre', 7),
        ('Orden: copias', 7),
      ]) {
        if (sort != selected) {
          await t.tap(find.text(selected).hitTestable());
          await t.pump(const Duration(milliseconds: 300));
          await t.tap(find.text(sort).last);
          await t.pump();
          await t.pump(const Duration(milliseconds: 300));
          selected = sort;
        }
        final firstCard = find.byKey(ValueKey('cat-card-$first'));
        final secondCard = find.byKey(
          ValueKey('cat-card-${first == 7 ? 8 : 7}'),
        );
        final firstPosition = t.getTopLeft(firstCard),
            secondPosition = t.getTopLeft(secondCard);
        expect(
          firstPosition.dy < secondPosition.dy ||
              (firstPosition.dy == secondPosition.dy &&
                  firstPosition.dx < secondPosition.dx),
          isTrue,
        );
        for (final elapsed in [28, 32]) {
          await t.pump(Duration(seconds: elapsed));
          expect(
            t.getTopLeft(secondCard) - t.getTopLeft(firstCard),
            secondPosition - firstPosition,
            reason: 'The two cards must stay in their original grid cells.',
          );
        }
      }
      await t.pumpWidget(const SizedBox());
      store.dispose();
    },
  );

  for (final size in [
    const Size(320, 640),
    const Size(390, 844),
    const Size(844, 390),
    const Size(1440, 900),
  ]) {
    testWidgets(
      'The pack action and volume fit $size and the landscape board is usable',
      (t) async {
        t.view.devicePixelRatio = 1;
        t.view.physicalSize = size;
        addTearDown(t.view.resetPhysicalSize);
        addTearDown(t.view.resetDevicePixelRatio);
        final store = GameStore(await SharedPreferences.getInstance());
        await t.pumpWidget(RinconApp(store: store));
        await t.tap(find.text('Sobres'));
        await t.pump();
        final action = find.text('Abrir sobre · 20 monedas');
        expect(action.hitTestable(), findsOneWidget);
        expect(find.text('MOMAZOS VOL. 1').hitTestable(), findsOneWidget);
        await t.tap(find.text('Nuestro bloc').last);
        await t.pump();
        if (size.height < 500) {
          expect(
            t.getSize(find.byKey(const ValueKey('bloc-viewer'))).height,
            greaterThanOrEqualTo(size.height / 2),
          );
        }
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
        store.dispose();
      },
    );
  }
}
