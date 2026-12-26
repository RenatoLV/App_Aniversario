import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nuestro_rincon/cat_character.dart';
import 'package:nuestro_rincon/celestial_reveal.dart';
import 'package:nuestro_rincon/celestial_scenes.dart';
import 'package:nuestro_rincon/game_audio.dart';
import 'package:nuestro_rincon/home.dart';
import 'package:nuestro_rincon/pack_opening.dart';
import 'package:nuestro_rincon/pack_styles.dart';
import 'package:nuestro_rincon/store.dart';
import 'package:nuestro_rincon/ten_pack_table.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'wave_two_shots.dart';

const _shots = String.fromEnvironment('PACK_SHOTS');

Future<void> _capture(WidgetTester t, Enum style, int step) async {
  if (_shots.isEmpty || step.isOdd) return;
  final layer = t.binding.renderViews.first.debugLayer! as OffsetLayer;
  final box = t.getRect(find.byKey(const ValueKey('pack-stage')));
  await t.runAsync(() async {
    final image = await layer.toImage(box, pixelRatio: .6);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    final name = '${style.name}-${step.toString().padLeft(2, '0')}';
    File('$_shots/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
    image.dispose();
  });
}

void _phone(WidgetTester t, Size size, double text) {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  t.platformDispatcher.textScaleFactorTestValue = text;
  addTearDown(t.view.reset);
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('There are five or more openings of each kind', () {
    expect(PackStyle.values.length, greaterThanOrEqualTo(5));
    expect(MultiPackStyle.values.length, greaterThanOrEqualTo(5));
    expect(CelestialScene.values.length, greaterThanOrEqualTo(5));
  });

  test(
    'Each opening is seen once before any repeats, never twice in a row',
    () {
      for (var seed = 0; seed < 40; seed++) {
        final bag = OpeningBag([1, 2, 3, 4, 5], random: Random(seed));
        final seen = [for (var i = 0; i < 20; i++) bag.next()];
        for (var round = 0; round < 4; round++) {
          expect(seen.skip(round * 5).take(5).toSet().length, 5);
        }
        for (var i = 1; i < seen.length; i++) {
          expect(seen[i], isNot(seen[i - 1]));
        }
      }
    },
  );

  test('Each cat has seven openings of its own besides the shared ones', () {
    for (final cat in CatKind.values) {
      final styles = PackStyle.of(cat);
      expect(styles.where((s) => s.cat == null).length, 7);
      expect(styles.where((s) => s.cat == cat).length, 7);
      expect(styles.length, 14);
    }
  });

  test('The round of openings goes on after closing the app', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    OpeningBag<PackStyle> open() =>
        OpeningBag(PackStyle.of(CatKind.maru), prefs: prefs, key: 'k');
    // One opening per session: fourteen sessions show them all.
    final seen = [for (var i = 0; i < 14; i++) open().next()];
    expect(seen.toSet().length, 14);
    expect(open().next(), isNot(seen.last));
    // A saved name that no longer exists is ignored.
    await prefs.setStringList('k', ['gone', 'gone too']);
    expect(PackStyle.of(CatKind.maru), contains(open().next()));
  });

  test('The cat never jumps: its movement is continuous in every opening', () {
    for (final style in PackStyle.values) {
      var last = PackPose.at(style, 0);
      for (var frame = 1; frame <= 186; frame++) {
        final pose = PackPose.at(style, frame / 186);
        expect(
          (pose.cat - last.cat).distance,
          lessThan(26),
          reason: '$style at frame $frame',
        );
        expect((pose.lean - last.lean).abs(), lessThan(.09), reason: '$style');
        last = pose;
      }
      expect(last.rise, greaterThan(.99));
    }
  });

  test('Every sound of an opening is bundled and follows its order', () {
    for (final cues in [
      for (final s in PackStyle.values) s.cues,
      for (final s in MultiPackStyle.values) s.cues,
    ]) {
      expect(cues, isNotEmpty);
      for (var i = 0; i < cues.length; i++) {
        expect(File('assets/audio/${cues[i].$2.file}').existsSync(), isTrue);
        if (i > 0) expect(cues[i].$1, greaterThan(cues[i - 1].$1));
      }
    }
    for (final sound in [
      GameSfx.packOmen,
      GameSfx.celestialRise,
      for (final s in CelestialScene.values) s.sound,
    ]) {
      expect(File('assets/audio/${sound.file}').existsSync(), isTrue);
    }
    expect(CelestialScene.values.map((s) => s.sound).toSet().length, 5);
    expect(CelestialScene.values.map((s) => s.omen).toSet().length, 7);
  });

  testWidgets('Every single and multiple opening paints from start to end', (
    t,
  ) async {
    _phone(t, const Size(390, 844), 1);
    for (var i = 0; i < PackStyle.values.length; i++) {
      final style = PackStyle.values[i];
      for (final multi in [
        null,
        if (i < MultiPackStyle.values.length) MultiPackStyle.values[i],
      ]) {
        for (var step = 0; step <= 20; step++) {
          await t.pumpWidget(
            MaterialApp(
              builder: (context, child) =>
                  ColoredBox(color: const Color(0xfffff6e8), child: child),
              home: PackOpeningStage(
                animation: AlwaysStoppedAnimation(step / 20),
                volume: i % 2,
                opening: true,
                style: style,
                multi: multi,
                cat: style.cat ?? CatKind.values[i % 2],
              ),
            ),
          );
          expect(t.takeException(), isNull, reason: '$i $multi $step');
          await _capture(t, multi ?? style, step);
        }
        expect(
          find.byKey(const ValueKey('multi-pack-opening')),
          multi == null ? findsNothing : findsOneWidget,
        );
      }
    }
  });

  testWidgets('Two purchases in a row open in different ways', (t) async {
    SharedPreferences.setMockInitialValues({});
    final store = GameStore(await SharedPreferences.getInstance())
      ..coins = 9000;
    await t.pumpWidget(RinconApp(store: store));
    await t.tap(find.text('Sobres'));
    await t.pump();
    final styles = <PackStyle>[];
    for (var i = 0; i < 2; i++) {
      final buy = find.textContaining('Abrir sobre ·');
      await Scrollable.ensureVisible(t.element(buy), alignment: .5);
      await t.pump();
      await t.tap(buy);
      await t.pump(const Duration(milliseconds: 100));
      styles.add(
        t.widget<PackOpeningStage>(find.byType(PackOpeningStage)).style,
      );
      final skip = find.byKey(const ValueKey('skip-wrapper'));
      await t.ensureVisible(skip);
      await t.tap(skip);
      await t.pump();
      await t.pump(const Duration(seconds: 1));
      Navigator.of(t.element(find.byType(CardRevealDialog))).pop();
      await t.pump();
      await t.pump(const Duration(seconds: 1));
    }
    expect(styles.first, isNot(styles.last));
    await t.pumpWidget(const SizedBox());
    await store.save();
    store.dispose();
  });

  for (final (size, text) in [
    (const Size(320, 640), 2.0),
    (const Size(390, 844), 1.0),
  ]) {
    testWidgets('Every celestial arrival fits $size at $text', (t) async {
      _phone(t, size, text);
      for (final scene in CelestialScene.values) {
        await t.pumpWidget(
          MaterialApp(
            key: ValueKey(scene),
            home: CelestialRevealDialog(
              scene: scene,
              cardId: celestialCatalog.first.id,
              copies: 1,
              queuePosition: 3,
              queueCount: 10,
              collectionId: anniversaryCollectionId,
            ),
          ),
        );
        await t.pump();
        expect(find.byKey(const ValueKey('celestial-mystery')), findsOneWidget);
        expect(find.text(scene.omen), findsOneWidget);
        for (var i = 0; i < 26; i++) {
          await t.pump(const Duration(milliseconds: 200));
          expect(t.takeException(), isNull, reason: '$scene $i');
          if (_shots.isNotEmpty && text == 1 && i.isEven && i < 22) {
            await waveShot(t, '${scene.name}-${'$i'.padLeft(2, '0')}');
          }
        }
        expect(find.text('¡CELESTIAL!'), findsOneWidget);
        final next = find.byKey(const ValueKey('celestial-continue'));
        await t.ensureVisible(next);
        await t.pump();
        expect(next.hitTestable(), findsOneWidget);
        expect(t.getSize(next).height, greaterThanOrEqualTo(48));
      }
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('A celestial among ten takes over the table $size', (t) async {
      _phone(t, size, text);
      for (final special in [0, 1, 10]) {
        await t.pumpWidget(
          MaterialApp(key: ValueKey(special), home: const Text('inicio')),
        );
        unawaited(
          showDialog<void>(
            context: t.element(find.text('inicio')),
            useSafeArea: false,
            builder: (_) => TenPackTable(
              volume: 0,
              colorOf: rarityColor,
              rarities: [
                for (var i = 0; i < 10; i++)
                  i < special ? CardRarity.celestial : CardRarity.values[i % 6],
              ],
            ),
          ),
        );
        await t.pump();
        await t.pump(const Duration(milliseconds: 1000));
        expect(find.textContaining('entre ellas'), findsNothing);
        await t.pump(const Duration(milliseconds: 800));
        expect(
          find.textContaining('entre ellas'),
          special == 0 ? findsNothing : findsOneWidget,
        );
        expect(t.takeException(), isNull);
        // It closes by itself: earlier when there is nothing special.
        await t.pump(const Duration(milliseconds: 600));
        await t.pump(const Duration(milliseconds: 600));
        expect(
          find.byType(TenPackTable),
          special == 0 ? findsNothing : findsOneWidget,
        );
        await t.pump(const Duration(milliseconds: 1700));
        await t.pump(const Duration(milliseconds: 600));
        expect(find.byType(TenPackTable), findsNothing);
        expect(find.text('inicio'), findsOneWidget);
      }
    });
  }
}
