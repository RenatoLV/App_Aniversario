import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nuestro_rincon/lucky_palace/data/local_lucky_repository.dart';
import 'package:nuestro_rincon/lucky_palace/data/lucky_daily_wheel.dart';
import 'package:nuestro_rincon/lucky_palace/data/lucky_database.dart';
import 'package:nuestro_rincon/lucky_palace/lucky_palace_screen.dart';
import 'package:nuestro_rincon/lucky_palace/lucky_prize_screen.dart';
import 'package:nuestro_rincon/lucky_palace/scratch/scratch_catalog.dart';
import 'package:nuestro_rincon/lucky_palace/scratch/scratch_local_repository.dart';
import 'package:nuestro_rincon/lucky_palace/scratch/scratch_mask.dart';
import 'package:nuestro_rincon/lucky_palace/scratch/scratch_screen.dart';
import 'package:nuestro_rincon/lucky_palace/scratch/scratch_surface.dart';
import 'package:nuestro_rincon/uncanny_golf/ucg_screen.dart';
import 'package:sembast/sembast_memory.dart' show databaseFactoryMemory;

import 'lucky_prizes_test.dart' show playTickets, ready;
import 'lucky_repository_test.dart' show FixedStops;
import 'menu_test_profiles.dart';
import 'wave_two_shots.dart';

Future<LuckyDatabase> _storage(WidgetTester t, String name) async =>
    LuckyDatabase(
      (await t.runAsync(() => databaseFactoryMemory.openDatabase(name)))!,
    );

Widget _app(Widget home) =>
    MaterialApp(debugShowCheckedModeBanner: false, home: home);

Future<int> _spins(WidgetTester t, LocalLuckyRoundRepository repo) async =>
    (await t.runAsync(repo.history))!.length;

Finder _key(String name) => find.byKey(ValueKey(name));

void main() {
  test('A finger move reads its rows, not the 24.576 cells', () {
    final mask = ScratchMask(), holes = ScratchHoles();
    holes.update(mask);
    expect(holes.scanned, ScratchMask.columns * ScratchMask.rows);
    for (final (ax, ay, bx, by) in [
      (60.0, 60.0, 180.0, 70.0),
      (180.0, 70.0, 300.0, 200.0),
      (40.0, 300.0, 420.0, 300.0),
    ]) {
      mask.segment(ax, ay, bx, by, ScratchSurface.brush);
      holes.update(mask, top: mask.touchedTop, bottom: mask.touchedBottom);
      expect(holes.scanned, lessThan(24576 * .7));
    }
    // The same drawing as reading everything again.
    final whole = ScratchHoles()..update(mask);
    for (var i = 0; i < ScratchMask.columns * ScratchMask.rows; i += 7) {
      final at = Offset(
        (i % ScratchMask.columns + .5) *
            ScratchMask.width /
            ScratchMask.columns,
        (i ~/ ScratchMask.columns + .5) * ScratchMask.height / ScratchMask.rows,
      );
      expect(holes.path.contains(at), mask.isSet(i));
      expect(whole.path.contains(at), mask.isSet(i));
    }
  });

  testWidgets('The same stroke opens the same part of any ticket', (t) async {
    final foil = (await t.runAsync(
      () => createTestImage(width: 8, height: 8),
    ))!;
    final cover = <double>[];
    for (final width in [170.0, 340.0, 680.0]) {
      final mask = ScratchMask();
      await t.pumpWidget(
        _app(
          Center(
            child: SizedBox(
              width: width,
              height: width * ScratchMask.height / ScratchMask.width,
              child: ScratchSurface(
                foil: foil,
                revealed: false,
                mask: mask,
                enabled: true,
                onChanged: () {},
                onStart: () {},
                onGestureEnd: () {},
              ),
            ),
          ),
        ),
      );
      final box = t.getRect(find.byType(ScratchSurface));
      final finger = await t.startGesture(
        box.topLeft + Offset(box.width * .2, box.height * .5),
      );
      await finger.moveTo(
        box.topLeft + Offset(box.width * .8, box.height * .5),
      );
      await finger.up();
      cover.add(mask.coverage);
    }
    expect(cover[1], closeTo(cover[0], .01));
    expect(cover[2], closeTo(cover[0], .01));
  });

  for (final (size, scale) in menuProfiles) {
    final tag = size.width.toInt();
    testWidgets('Lucky 777: Turbo, price and space bar $tag', (t) async {
      final store = await prepareMenu(t, size, scale);
      final storage = await _storage(t, 'wave-777-$tag');
      final repo = LocalLuckyRoundRepository(
        storage,
        random: FixedStops([14, 6, 3, 9, 10]),
      );
      await t.pumpWidget(
        _app(LuckyPalaceScreen(store: store, localRepository: repo)),
      );
      await ready(t);
      expect(find.text('Girar · 25'), findsOneWidget);
      final turbo = _key('lucky-turbo');
      expect(t.getSize(turbo).shortestSide, greaterThanOrEqualTo(48));
      expect(t.takeException(), isNull);
      await t.tap(turbo);
      await t.pump(const Duration(milliseconds: 300));
      await waveShot(t, 'lucky-turbo-$tag');
      await t.sendKeyEvent(LogicalKeyboardKey.space);
      await ready(t);
      expect(await _spins(t, repo), 1);
      // About a second and a half later it is ready again.
      await t.pump(const Duration(milliseconds: 1000));
      await t.pump(const Duration(milliseconds: 700));
      await ready(t);
      // These reels grant free spins.
      expect(find.text('Girar gratis'), findsOneWidget);
      await t.sendKeyEvent(LogicalKeyboardKey.space);
      await ready(t);
      expect(await _spins(t, repo), 2);
      expect(store.prefs.getBool('lucky.turbo'), isTrue);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      store.dispose();
    });

    testWidgets('Scratch: names, progress, wheel and one more $tag', (t) async {
      final store = await prepareMenu(t, size, scale);
      final storage = await _storage(t, 'wave-scratch-$tag');
      final repo = ScratchLocalRepository(storage, random: FixedStops([5]));
      await t.pumpWidget(_app(ScratchScreen(repository: repo, store: store)));
      await ready(t);
      for (final theme in ScratchTheme.all) {
        expect(
          find.descendant(
            of: _key('scratch-theme-${theme.id}'),
            matching: find.byType(Text),
          ),
          findsOneWidget,
        );
      }
      bool dot() => t
          .widget<Badge>(
            find.descendant(
              of: _key('scratch-prizes'),
              matching: find.byType(Badge),
            ),
          )
          .isLabelVisible;
      expect(dot(), isTrue);
      await waveShot(t, 'raspe-catalogo-$tag');
      await t.tap(_key('scratch-primary'));
      await ready(t);
      expect(find.text('Rasca · 0% / 60%'), findsOneWidget);
      await t.tap(_key('scratch-primary'));
      await ready(t);
      await t.pump(const Duration(milliseconds: 1500));
      expect(find.text('OTRO IGUAL · 10'), findsOneWidget);
      for (final key in ['scratch-primary', 'scratch-other']) {
        final box = t.getRect(_key(key));
        expect(box.shortestSide, greaterThanOrEqualTo(48));
        expect(box.bottom, lessThanOrEqualTo(size.height));
      }
      await waveShot(t, 'raspe-otro-$tag');
      await t.tap(_key('scratch-primary'));
      await ready(t);
      expect((await t.runAsync(repo.history))!.length, 2);
      expect(find.text('Rasca · 0% / 60%'), findsOneWidget);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      store.dispose();
    });

    testWidgets('Prizes: turn controls and the redeemed group $tag', (t) async {
      final store = await prepareMenu(t, size, scale);
      final storage = await _storage(t, 'wave-prizes-$tag');
      await t.runAsync(() => playTickets(storage, 5));
      final handle = t.ensureSemantics();
      await t.pumpWidget(
        _app(
          LuckyPrizeScreen(
            storage: storage,
            store: store,
            wheel: LuckyDailyWheel(storage, random: FixedStops([5])),
          ),
        ),
      );
      await ready(t);
      for (final label in [
        'Girar a la izquierda',
        'Ver de frente',
        'Ver de perfil',
        'Ver de espalda',
        'Girar a la derecha',
      ]) {
        final control = find.bySemanticsLabel(label);
        expect(control, findsOneWidget, reason: label);
        expect(
          t.getSize(control).shortestSide,
          greaterThanOrEqualTo(48),
          reason: label,
        );
      }
      expect(t.takeException(), isNull);
      await waveShot(t, 'premios-$tag');
      final gift = _key('prize-welcome');
      await t.scrollUntilVisible(gift, 200);
      await Scrollable.ensureVisible(t.element(gift), alignment: .5);
      await t.pump();
      await t.tap(gift);
      await ready(t);
      await ready(t);
      expect(gift, findsNothing);
      // The ceremony closes first.
      Navigator.pop(t.element(_key('lucky-prize-reveal')));
      await t.pump();
      await t.pump(const Duration(seconds: 1));
      final group = find.text('Ya son tuyos · 1', skipOffstage: false);
      await t.scrollUntilVisible(
        group,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(group, findsOneWidget);
      await Scrollable.ensureVisible(t.element(group), alignment: .2);
      await t.pump();
      await t.tap(group);
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      expect(gift, findsOneWidget);
      await waveShot(t, 'premios-listos-$tag');
      expect(t.takeException(), isNull);
      handle.dispose();
      await t.pumpWidget(const SizedBox());
      store.dispose();
    });

    testWidgets('Golf always offers a way out $tag', (t) async {
      final store = await prepareMenu(t, size, scale);
      var copied = '', calls = 0;
      final messenger = t.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      });
      const channel = MethodChannel('anivermaru/uncanny_golf');
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'status') {
          return {'installed': true, 'bytes': 553807328, 'received': 0};
        }
        if (++calls == 1) {
          throw PlatformException(code: 'x', message: 'No se pudo abrir.');
        }
        return null;
      });
      addTearDown(() {
        messenger.setMockMethodCallHandler(SystemChannels.platform, null);
        messenger.setMockMethodCallHandler(channel, null);
      });
      Future<void> press(String key) async {
        final button = find.byKey(Key(key));
        await t.scrollUntilVisible(
          button,
          150,
          scrollable: find.byType(Scrollable).first,
        );
        await t.ensureVisible(button);
        await t.pump();
        expect(t.getSize(button).height, greaterThanOrEqualTo(48));
        await t.tap(button);
        await t.pump(const Duration(milliseconds: 400));
      }

      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      await t.pumpWidget(_app(UncannyGolfScreen(store: store)));
      await t.pump();
      await press('ucg-copy-page');
      expect(copied, 'https://slappyhappy2000.itch.io/uncanny-cat-golf');
      await waveShot(t, 'golf-$tag');
      expect(find.byKey(const Key('ucg-back')), findsOneWidget);
      await t.pumpWidget(const SizedBox());

      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      await t.pumpWidget(_app(UncannyGolfScreen(store: store)));
      await t.pump();
      await press('ucg-launch-original');
      await press('ucg-retry');
      expect(calls, 2);
      expect(find.byKey(const Key('ucg-retry')), findsNothing);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      debugDefaultTargetPlatformOverride = null;
      store.dispose();
    });
  }
}
