import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nuestro_rincon/file_size.dart';
import 'package:nuestro_rincon/uncanny_golf/ucg_screen.dart';
import 'menu_test_profiles.dart';
import 'wave_two_shots.dart';

const _bytes = 553807328;

/// Stands for the Android side of the channel.
class _Phone {
  _Phone(this.tester) {
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(_channel, (call) async {
      calls.add(call.method);
      if (fail.remove(call.method) case final error?) throw error;
      if (call.method == 'remove') {
        installed = false;
        received = 0;
      }
      return switch (call.method) {
        'status' || 'remove' => {
          'installed': installed,
          'bytes': _bytes,
          'received': received,
          'downloading': downloading,
          if (downloading) 'stage': 'downloading',
        },
        _ => null,
      };
    });
    messenger.setMockStreamHandler(
      _events,
      MockStreamHandler.inline(
        onListen: (_, sink) {
          _sink = sink;
        },
      ),
    );
    addTearDown(() {
      messenger.setMockMethodCallHandler(_channel, null);
      messenger.setMockStreamHandler(_events, null);
    });
  }
  static const _channel = MethodChannel('anivermaru/uncanny_golf');
  static const _events = EventChannel('anivermaru/uncanny_golf_progress');
  final WidgetTester tester;
  final calls = <String>[];
  final fail = <String, PlatformException>{};
  bool installed = false, downloading = false;
  int received = 0;
  MockStreamHandlerEventSink? _sink;

  Future<void> tell(String stage, int received, [String? message]) async {
    _sink!.success({'stage': stage, 'received': received, 'message': ?message});
    await tester.pump();
    await tester.pump();
  }
}

void main() {
  test('Tamaños con coma', () {
    expect(megabytes(4600000), '4,4 MB');
    expect(megabytes(_bytes), '528 MB');
    expect(megabytes(0), '0,0 MB');
    expect(megabytes(104857599), '100 MB');
  });

  for (final (size, scale) in menuProfiles) {
    final tag = '${size.width.toInt()}';

    Future<_Phone> open(
      WidgetTester t, {
      void Function(_Phone)? given,
      _Phone? phone,
    }) async {
      phone ??= _Phone(t);
      given?.call(phone);
      final store = await prepareMenu(t, size, scale);
      await t.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          home: UncannyGolfScreen(store: store),
        ),
      );
      await t.pump();
      await t.pump();
      return phone;
    }

    /// Looks for [target] from the top: the list only builds what is near.
    Future<Finder> see(WidgetTester t, Finder target) async {
      final list = find.byType(Scrollable).first;
      t.state<ScrollableState>(list).position.jumpTo(0);
      await t.pump();
      await t.scrollUntilVisible(target, 150, scrollable: list);
      await t.ensureVisible(target);
      await t.pump();
      return target;
    }

    Future<Finder> reach(WidgetTester t, String key) =>
        see(t, find.byKey(Key(key)));

    Future<void> press(WidgetTester t, String key) async {
      final button = await reach(t, key);
      expect(t.getSize(button).height, greaterThanOrEqualTo(48), reason: key);
      expect(t.getSize(button).width, greaterThanOrEqualTo(48), reason: key);
      await t.tap(button);
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
    }

    void golf(String name, Future<void> Function(WidgetTester) body) =>
        testWidgets('Golf $name en $size x$scale', (t) async {
          debugDefaultTargetPlatformOverride = TargetPlatform.android;
          try {
            await body(t);
            expect(t.takeException(), isNull);
            await t.pumpWidget(const SizedBox());
          } finally {
            debugDefaultTargetPlatformOverride = null;
          }
        });

    golf('se descarga, se cancela y se retoma', (t) async {
      final phone = await open(t);
      expect(find.byKey(const Key('ucg-launch-original')), findsNothing);
      await see(t, find.textContaining('una sola vez y pesa 528 MB'));
      await reach(t, 'ucg-download');
      expect(find.text('Descargar juego (528 MB)'), findsOne);
      await waveShot(t, 'golf-falta-$tag');
      await press(t, 'ucg-download');
      expect(phone.calls, ['status', 'download']);

      await phone.tell('downloading', _bytes ~/ 4);
      await reach(t, 'ucg-progress');
      await see(t, find.text('25 % · 132 MB de 528 MB'));
      final handle = t.ensureSemantics();
      expect(
        t.getSemantics(find.bySemanticsLabel('Descarga de Golf')).value,
        '25 %',
      );
      handle.dispose();
      await reach(t, 'ucg-cancel');
      await waveShot(t, 'golf-bajando-$tag');
      await press(t, 'ucg-cancel');
      expect(phone.calls.last, 'cancelDownload');
      await phone.tell('cancelled', _bytes ~/ 4);
      await reach(t, 'ucg-discard');
      await see(t, find.text('Continuar descarga (faltan 396 MB)'));
      await waveShot(t, 'golf-parte-$tag');

      await press(t, 'ucg-download');
      await phone.tell('verifying', _bytes ~/ 2);
      await see(t, find.textContaining('Comprobando que llegó completo'));
      await phone.tell('ready', 0);
      await reach(t, 'ucg-launch-original');
      expect(find.text('Jugar'), findsOne);
    });

    golf('muestra el error y reintenta', (t) async {
      final phone = await open(t);
      await press(t, 'ucg-download');
      const message =
          'Se cortó la descarga. Revisa tu conexión: lo que ya bajó queda guardado.';
      await phone.tell('error', _bytes ~/ 2, message);
      await reach(t, 'ucg-retry');
      await see(t, find.text(message));
      await waveShot(t, 'golf-error-$tag');
      await press(t, 'ucg-retry');
      expect(phone.calls.last, 'download');
      expect(find.text(message), findsNothing);
      await reach(t, 'ucg-progress');
    });

    golf('instalado se juega y se puede borrar', (t) async {
      final phone = await open(t, given: (p) => p.installed = true);
      await reach(t, 'ucg-remove');
      await waveShot(t, 'golf-listo-$tag');
      await press(t, 'ucg-launch-original');
      expect(phone.calls.last, 'launch');
      await press(t, 'ucg-remove');
      expect(
        find.textContaining('Tu avance en el juego se conserva'),
        findsOne,
      );
      await waveShot(t, 'golf-borrar-$tag');
      await t.tap(find.text('Conservar'));
      await t.pumpAndSettle();
      expect(phone.calls, isNot(contains('remove')));
      await press(t, 'ucg-remove');
      await t.ensureVisible(find.byKey(const Key('ucg-remove-confirm')));
      await t.tap(find.byKey(const Key('ucg-remove-confirm')));
      await t.pumpAndSettle();
      expect(phone.calls.last, 'remove');
      await reach(t, 'ucg-download');
      expect(find.text('Descargar juego (528 MB)'), findsOne);
    });

    golf('no abre un juego que ya no está completo', (t) async {
      final phone = await open(t, given: (p) => p.installed = true);
      phone.fail['launch'] = PlatformException(
        code: 'missing',
        message: 'Falta descargar el juego o quedó incompleto.',
      );
      await press(t, 'ucg-launch-original');
      await see(t, find.textContaining('quedó incompleto'));
      phone.installed = false;
      await press(t, 'ucg-retry');
      await reach(t, 'ucg-download');
      expect(find.byKey(const Key('ucg-launch-original')), findsNothing);
    });

    golf('sigue bajando al volver a entrar', (t) async {
      final phone = await open(t);
      await press(t, 'ucg-download');
      await t.pumpWidget(const SizedBox());
      expect(phone.calls, isNot(contains('cancelDownload')));
      await open(
        t,
        phone: phone,
        given: (p) => p
          ..downloading = true
          ..received = _bytes ~/ 2,
      );
      await reach(t, 'ucg-cancel');
      await see(t, find.text('50 % · 264 MB de 528 MB'));
    });
  }
}
