// Redraws the celestial 10036 («Ducha inesperada») with our own Maru.
// flutter test tool/shower_card_art.dart --dart-define=OUT=<folder>
// leaves one PNG per frame, which Pillow joins (60 ms each).
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nuestro_rincon/cat_character.dart';

const frames = 48, side = 400.0;

void main() => testWidgets('shower card', (t) async {
  const out = String.fromEnvironment('OUT');
  if (out.isEmpty) return;
  await t.runAsync(() async {
    for (var i = 0; i < frames; i++) {
      final recorder = ui.PictureRecorder();
      _scene(Canvas(recorder), i / frames);
      final image = await recorder.endRecording().toImage(400, 400);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      File(
        '$out/f${i.toString().padLeft(2, '0')}.png',
      ).writeAsBytesSync(png!.buffer.asUint8List());
    }
  });
});

/// Calm, then the water comes out of nowhere, a jump, and the shake.
void _scene(Canvas c, double t) {
  Paint fill(Color color) => Paint()..color = color;
  c.clipRect(const Rect.fromLTWH(0, 0, side, side));
  c.drawRect(
    const Rect.fromLTWH(0, 0, side, side),
    Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xffbfe9ee), Color(0xff7fc6d3)],
      ).createShader(const Rect.fromLTWH(0, 0, side, side)),
  );
  final grout = Paint()
    ..color = const Color(0x66ffffff)
    ..strokeWidth = 3;
  for (var k = 0; k <= 8; k++) {
    c.drawLine(Offset(k * 50, 0), Offset(k * 50, 320), grout);
    c.drawLine(Offset(0, k * 40), Offset(side, k * 40), grout);
  }
  c.drawRect(
    const Rect.fromLTWH(0, 318, side, 82),
    fill(const Color(0xff4f8fa3)),
  );
  c.drawOval(
    const Rect.fromLTWH(60, 318, 280, 62),
    fill(const Color(0xff9adbe6)),
  );
  c.drawOval(
    const Rect.fromLTWH(76, 324, 248, 46),
    fill(const Color(0xffc9f1f5)),
  );

  final water =
      ((t - .28) / .05).clamp(0.0, 1.0) *
      (1 - ((t - .74) / .06).clamp(0.0, 1.0));
  final jump = math.sin(((t - .31) / .22).clamp(0.0, 1.0) * math.pi);
  final shake =
      ((t - .8) / .04).clamp(0.0, 1.0) *
      (1 - ((t - .94) / .05).clamp(0.0, 1.0));

  // The pipe and its rose, just above his head.
  final pipe = Paint()
    ..color = const Color(0xffd9a441)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 12
    ..strokeCap = StrokeCap.round;
  c.drawPath(
    Path()
      ..moveTo(330, -10)
      ..lineTo(330, 26)
      ..quadraticBezierTo(330, 34, 300, 34)
      ..lineTo(200, 34),
    pipe,
  );
  final rattle = water > 0 ? math.sin(t * 260) * 1.6 : 0.0;
  c.drawPath(
    Path()
      ..moveTo(186 + rattle, 36)
      ..lineTo(214 + rattle, 36)
      ..lineTo(250 + rattle, 62)
      ..lineTo(150 + rattle, 62)
      ..close(),
    fill(const Color(0xfff0c566)),
  );
  c.drawOval(
    Rect.fromCenter(center: Offset(200 + rattle, 62), width: 102, height: 14),
    fill(const Color(0xffa8782a)),
  );

  void rain(int from, int to, double alpha) {
    if (water <= 0) return;
    final p = Paint()
      ..color = Color.fromRGBO(255, 255, 255, alpha * water)
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    for (var i = from; i < to; i++) {
      final lane = (i * 37 % 100) / 100 - .5;
      final fall = (t * 12 + i * .173) % 1;
      final y = 66 + fall * 270;
      final x = 200 + lane * (90 + fall * 130);
      c.drawLine(Offset(x, y), Offset(x + lane * 5, y + 20), p);
    }
  }

  rain(0, 26, .55);
  const size = 236.0;
  c.save();
  c.translate(200, 352 - jump * 34);
  c.rotate(math.sin(t * 190) * .07 * shake);
  c.scale(1 + jump * -.05, 1 + jump * .07);
  c.translate(-size / 2, -size);
  MaruPainter(
    phase: (t * 2) % 1,
    blink: t > .38 && t < .5 || t > .82 && t < .92 ? 1 : 0,
    joy: t > .94 ? .4 : 0,
    showWorkingPaw: false,
  ).paint(c, const Size(size, size));
  c.restore();
  rain(26, 44, .8);

  // Foam on his head from the first splash, thrown off by the shake.
  final foam = ((t - .4) / .15).clamp(0.0, 1.0);
  final off = ((t - .82) / .13).clamp(0.0, 1.0);
  for (var i = 0; i < 12; i++) {
    final a = i * 2.399;
    final r = (12 + i % 4 * 5) * foam;
    final at = Offset(
      200 + math.cos(a) * (18 + i * 4) * (1 + off * 4),
      138 - jump * 34 + math.sin(a) * 13 - off * 60 + off * off * 150,
    );
    final alpha = foam * (1 - off);
    c.drawCircle(at, r, fill(Color.fromRGBO(255, 255, 255, .92 * alpha)));
    c.drawCircle(
      at - Offset(r * .3, r * .3),
      r * .3,
      fill(Color.fromRGBO(190, 235, 250, .9 * alpha)),
    );
  }
  // Drops leaving with the shake.
  for (var i = 0; i < 16; i++) {
    final p = ((t - .82 - (i % 4) * .015) / .12).clamp(0.0, 1.0);
    if (p == 0 || p == 1) continue;
    final a = -math.pi * (i + .5) / 16;
    c.drawCircle(
      Offset(
        200 + math.cos(a) * (70 + p * 130),
        230 + math.sin(a) * (70 + p * 120),
      ),
      6 * (1 - p) + 2,
      fill(const Color(0xffeafcff)),
    );
  }
  // «!» of surprise.
  if (jump > .1) {
    c.save();
    c.translate(318, 118);
    c.rotate(.16);
    c.scale(jump.clamp(.3, 1.0));
    c.drawRRect(
      RRect.fromLTRBR(-9, -44, 9, 8, const Radius.circular(9)),
      fill(const Color(0xffe4573d)),
    );
    c.drawCircle(const Offset(0, 24), 10, fill(const Color(0xffe4573d)));
    c.restore();
  }
}
