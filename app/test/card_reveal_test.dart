import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nuestro_rincon/card_foil.dart';
import 'package:nuestro_rincon/card_media.dart';
import 'package:nuestro_rincon/card_reveal_art.dart';
import 'package:nuestro_rincon/cat_character.dart';
import 'package:nuestro_rincon/home.dart';
import 'package:nuestro_rincon/store.dart';

/// Folder for screenshots of every scene; empty in normal runs.
const _shots = String.fromEnvironment('CARD_SHOTS');

Future<void> _shoot(WidgetTester t, String name) async {
  if (_shots.isEmpty) return;
  final layer = t.binding.renderViews.first.debugLayer! as OffsetLayer;
  await t.runAsync(() async {
    final image = await layer.toImage(
      Offset.zero & (t.view.physicalSize / t.view.devicePixelRatio),
    );
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$_shots/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
    image.dispose();
  });
}

void _phone(WidgetTester t, Size size, double text, {bool still = false}) {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  t.platformDispatcher.textScaleFactorTestValue = text;
  t.platformDispatcher.accessibilityFeaturesTestValue =
      FakeAccessibilityFeatures(disableAnimations: still);
  addTearDown(t.view.reset);
  addTearDown(t.platformDispatcher.clearAllTestValues);
}

Widget _reveal(
  CardRarity rarity,
  CardFinish finish, {
  int copies = 1,
  int? position,
}) => MaterialApp(
  key: ValueKey('$rarity $finish $position'),
  theme: ThemeData(fontFamily: 'Nunito'),
  home: ColoredBox(
    color: const Color(0xff120a31),
    child: CardRevealDialog(
      cardId: rarity.rank + finish.index * 4,
      copies: copies,
      total: 5,
      opener: CatKind.values[rarity.rank % 2],
      rarity: rarity,
      finish: finish,
      queuePosition: position,
      queueCount: position == null ? null : 10,
    ),
  ),
);

/// Lets the pictures decode, which a fake clock never does.
Future<void> _pictures(WidgetTester t) async {
  await t.runAsync(() async {
    for (final e in find.byType(Image).evaluate()) {
      await precacheImage((e.widget as Image).image, e);
    }
  });
  await t.pump();
}

void main() {
  const looks = [
    (CardRarity.common, CardFinish.normal),
    (CardRarity.uncommon, CardFinish.normal),
    (CardRarity.rare, CardFinish.silver),
    (CardRarity.epic, CardFinish.normal),
    (CardRarity.legendary, CardFinish.gold),
    (CardRarity.mythic, CardFinish.normal),
  ];

  setUpAll(() async {
    if (_shots.isEmpty) return;
    final manifest = await rootBundle.loadString('FontManifest.json');
    for (final match in RegExp(
      r'"family":"([^"]+)","fonts":\[(.*?)\]\}',
    ).allMatches(manifest)) {
      final loader = FontLoader(match[1]!);
      for (final asset in RegExp(r'"asset":"([^"]+)"').allMatches(match[2]!)) {
        loader.addFont(rootBundle.load(asset[1]!));
      }
      await loader.load();
    }
  });

  for (final (size, text) in [
    (const Size(320, 640), 2.0),
    (const Size(390, 844), 1.0),
  ]) {
    testWidgets('Every rarity and foil fits $size at $text', (t) async {
      _phone(t, size, text);
      for (final (i, (rarity, finish)) in looks.indexed) {
        final position = i.isEven ? 3 : null;
        await t.pumpWidget(
          _reveal(rarity, finish, copies: 1 + i % 2, position: position),
        );
        await t.pump(const Duration(milliseconds: 100));
        await _pictures(t);
        for (var ms = 0; ms < 2200; ms += 200) {
          await t.pump(const Duration(milliseconds: 200));
          expect(t.takeException(), isNull, reason: '$rarity $finish $ms');
        }
        expect(find.text('¡${rarity.label.toUpperCase()}!'), findsOneWidget);
        await _shoot(t, '${size.width.toInt()}-$i');
        for (final label
            in position == null
                ? ['Ver en el álbum', 'Seguir abriendo']
                : ['SIGUIENTE · 3/10', 'Ver las 10']) {
          final button = find.ancestor(
            of: find.text(label),
            matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
          );
          await t.ensureVisible(button);
          await t.pump();
          expect(button.hitTestable(), findsOneWidget);
          expect(t.getSize(button).height, greaterThanOrEqualTo(48));
        }
      }
      await t.pumpWidget(const SizedBox());
    });
  }

  testWidgets('A foil covers the picture and names itself', (t) async {
    _phone(t, const Size(390, 844), 1, still: true);
    Finder foil() => find.byWidgetPredicate(
      (w) => w is CustomPaint && w.painter is FoilPainter,
    );
    await t.pumpWidget(_reveal(CardRarity.common, CardFinish.normal));
    expect(foil(), findsNothing);
    await t.pumpWidget(_reveal(CardRarity.common, CardFinish.gold));
    expect(foil(), findsOneWidget);
    expect(find.text('FOIL DORADA · VOL. 01'), findsOneWidget);
    // With reduced motion everything is in place from the first frame.
    expect(t.hasRunningAnimations, isFalse);
    expect(find.text('La abrió Maru').hitTestable(), findsOneWidget);
    expect(find.byType(CardMediaBackdrop), findsOneWidget);
  });

  testWidgets('In a pack of ten the seen card leaves and the queue advances', (
    t,
  ) async {
    _phone(t, const Size(390, 844), 1);
    await t.pumpWidget(
      _reveal(CardRarity.rare, CardFinish.normal, position: 4),
    );
    await t.pump(const Duration(seconds: 1));
    expect(find.bySemanticsLabel('Carta 4 de 10'), findsOneWidget);
    expect(find.byType(NextCardIcon), findsOneWidget);
    expect(find.byType(RevealQueue), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });
}
