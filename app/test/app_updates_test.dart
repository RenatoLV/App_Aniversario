import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nuestro_rincon/app_updates.dart';
import 'package:nuestro_rincon/cat_character.dart';

void main() {
  final validSha = 'a' * 64;
  final metadata = {'versionName': '1.1.1', 'versionCode': 3, 'apk': 'app.apk'};
  Map<String, dynamic> release(String url) => {
    'assets': [
      {'name': 'app.apk', 'browser_download_url': url},
    ],
    'body': 'Cambios',
  };

  test('reads stable APK metadata, sha256 and increasing build number', () {
    final update = AvailableUpdate.parse(
      release('${releasePrefix}v1.1.1/app.apk'),
      {...metadata, 'sha256': validSha.toUpperCase()},
    );
    expect(update.code, greaterThan(2));
    expect(update.version, '1.1.1');
    expect(update.sha256, validSha);

    // Without its hash nobody can tell a complete file from a damaged one.
    expect(
      () => AvailableUpdate.parse(
        release('${releasePrefix}v1.1.1/app.apk'),
        metadata,
      ),
      throwsFormatException,
    );
  });

  test('download addresses cannot leave this repository', () {
    expect(
      isReleaseUrl('${releasePrefix}v1.14.0-build1044/a-1.apk', '.apk'),
      isTrue,
    );
    for (final path in [
      '../../../../otro/repo/releases/download/v1/app.apk',
      'v1/../../x/app.apk',
      '%2e%2e/%2e%2e/app.apk',
      'v1/app.apk?x=.apk',
      'v1/app.exe#.apk',
      '.apk',
    ]) {
      expect(
        isReleaseUrl('$releasePrefix$path', '.apk'),
        isFalse,
        reason: path,
      );
    }
  });

  test('rejects external download, prerelease and invalid sha256', () {
    expect(
      () => AvailableUpdate.parse(
        release('https://example.com/app.apk'),
        metadata,
      ),
      throwsFormatException,
    );
    expect(
      () => AvailableUpdate.parse({
        ...release('${releasePrefix}v1/app.apk'),
        'prerelease': true,
      }, metadata),
      throwsFormatException,
    );
    expect(
      () => AvailableUpdate.parse(release('${releasePrefix}v1.1.1/app.apk'), {
        ...metadata,
        'sha256': 'not-a-sha',
      }),
      throwsFormatException,
    );
  });

  group('actualización liviana', () {
    final patched = {
      ...metadata,
      'sha256': validSha,
      'size': 757147160,
      'patches': [
        {'from': 2, 'file': 'a.patch', 'size': 4600000},
      ],
    };
    Map<String, dynamic> withPatch(String url) => {
      'body': '',
      'assets': [
        {
          'name': 'app.apk',
          'browser_download_url': '${releasePrefix}v1.1.1/app.apk',
        },
        {'name': 'a.patch', 'browser_download_url': url},
      ],
    };
    const goodUrl = '${releasePrefix}v1.1.1/a.patch';

    test('solo se ofrece para la versión instalada y desde GitHub', () {
      String? patchFor(int installed, {String url = goodUrl, Map? meta}) =>
          AvailableUpdate.parse(withPatch(url), {
            ...patched,
            ...?meta,
          }, installedCode: installed).patchUrl;
      expect(patchFor(2), goodUrl);
      expect(patchFor(1), isNull);
      expect(patchFor(2, url: 'https://example.com/a.patch'), isNull);
      expect(patchFor(2, meta: {'patches': 'dañado'}), isNull);
    });

    for (final (size, scale) in [
      (const Size(320, 640), 2.0),
      (const Size(390, 844), 1.0),
    ]) {
      testWidgets('baja los cambios y ofrece la completa si falla · $size', (
        tester,
      ) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        const channel = MethodChannel('anivermaru/updates.patch');
        final progress = StreamController<dynamic>.broadcast();
        addTearDown(progress.close);
        final calls = <MethodCall>[];
        final messenger = tester.binding.defaultBinaryMessenger;
        messenger.setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          return call.method == 'version' ? {'name': '1.1.0', 'code': 2} : null;
        });
        addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
        final latest = withPatch(goodUrl);
        (latest['assets'] as List).add({
          'name': 'update.json',
          'browser_download_url': '${releasePrefix}v1.1.1/update.json',
        });
        await tester.pumpWidget(
          MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: TextScaler.linear(scale),
                disableAnimations: true,
              ),
              child: child!,
            ),
            home: Scaffold(
              body: AppUpdateButton(
                asListTile: true,
                forceAndroidForTest: true,
                channelOverride: channel,
                progressStreamOverride: progress.stream,
                clientFactory: () => MockClient(
                  (request) async => http.Response(
                    jsonEncode(
                      request.url.path.endsWith('/latest') ? latest : patched,
                    ),
                    200,
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Actualizaciones'));
        await tester.pumpAndSettle();
        expect(
          find.textContaining('solo los cambios, ~4,4 MB en vez de ~722 MB'),
          findsOne,
        );

        await tester.tap(find.byKey(const ValueKey('update-download-btn')));
        await tester.pump();
        expect(calls.last.method, 'startPatch');
        expect(calls.last.arguments, {'url': goodUrl, 'sha256': validSha});

        progress.add({'stage': 'building', 'progress': .4});
        await tester.pump();
        await tester.pump();
        expect(
          find.textContaining('armando la nueva versión · 40 %'),
          findsOne,
        );
        expect(find.text('Cancelar'), findsOne);

        progress.add({'stage': 'patchFailed'});
        await tester.pumpAndSettle();
        final full = find.text('Descargar completa');
        expect(full, findsOne);
        await tester.tap(full);
        await tester.pump();
        expect(calls.last.method, 'startDownload');
        expect(tester.takeException(), isNull);
      });
    }
  });

  testWidgets(
    'Cat-themed updater shows Maru & Lady, live download progress, install flow and fits 320x640 x2.0',
    (tester) async {
      addTearDown(() => tester.binding.setSurfaceSize(null));
      const channel = MethodChannel('anivermaru/updates.test');
      final progressController = StreamController<dynamic>.broadcast();
      addTearDown(progressController.close);

      final calls = <String>[];
      var installResponse = 'permission';
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            calls.add(call.method);
            switch (call.method) {
              case 'version':
                return {'name': '1.12.0', 'code': 1036, 'canInstall': true};
              case 'startDownload':
              case 'cancelDownload':
              case 'openInstallSettings':
              case 'openDownload':
                return null;
              case 'installApk':
                return installResponse;
            }
            return null;
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null),
      );

      http.Client mockHttp() => MockClient((request) async {
        if (request.url.path.endsWith('/releases/latest')) {
          return http.Response(
            jsonEncode({
              'draft': false,
              'prerelease': false,
              'body': '- Novedades navideñas\n- Instalador en vivo',
              'assets': [
                {
                  'name': 'update.json',
                  'browser_download_url': '${releasePrefix}v1.12.1/update.json',
                },
                {
                  'name': 'Anivermaru-1.12.1-arm64.apk',
                  'browser_download_url':
                      '${releasePrefix}v1.12.1/Anivermaru-1.12.1-arm64.apk',
                },
              ],
            }),
            200,
          );
        }
        return http.Response(
          jsonEncode({
            'versionName': '1.12.1',
            'versionCode': 1037,
            'apk': 'Anivermaru-1.12.1-arm64.apk',
            'sha256': validSha,
          }),
          200,
        );
      });

      await tester.binding.setSurfaceSize(const Size(320, 640));
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 640),
              textScaler: TextScaler.linear(2.0),
              disableAnimations: true,
            ),
            child: Scaffold(
              body: ListView(
                children: [
                  AppUpdateButton(
                    asListTile: true,
                    forceAndroidForTest: true,
                    channelOverride: channel,
                    progressStreamOverride: progressController.stream,
                    clientFactory: mockHttp,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.text('Actualizaciones'), findsOneWidget);
      await tester.tap(find.text('Actualizaciones'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.byKey(const ValueKey('update-dialog')), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (w) => w is CustomPaint && w.painter is MaruPainter,
        ),
        findsOneWidget,
      );
      expect(
        find.byWidgetPredicate(
          (w) => w is CustomPaint && w.painter is LadyPainter,
        ),
        findsOneWidget,
      );

      final downloadBtn = find.byKey(const ValueKey('update-download-btn'));
      expect(tester.getSize(downloadBtn).height, greaterThanOrEqualTo(48));
      await tester.tap(downloadBtn);
      await tester.pump();

      progressController.add({
        'stage': 'downloading',
        'received': 15 * 1024 * 1024,
        'total': 50 * 1024 * 1024,
        'progress': 0.30,
        'indeterminate': false,
      });
      await tester.pump();
      expect(find.byKey(const ValueKey('update-progress-bar')), findsOneWidget);
      expect(find.textContaining('30 %'), findsOneWidget);

      progressController.add({'stage': 'ready', 'path': '/tmp/update.apk'});
      await tester.pump();
      await tester.pump();
      expect(calls, contains('startDownload'));
      expect(calls, contains('installApk'));
      expect(
        find.byKey(const ValueKey('update-retry-install-btn')),
        findsOneWidget,
      );

      installResponse = 'started';
      await tester.tap(find.byKey(const ValueKey('update-retry-install-btn')));
      await tester.pump();

      progressController.add({
        'stage': 'error',
        'message': 'La descarga se cortó',
      });
      await tester.pump();
      expect(
        find.byKey(const ValueKey('update-retry-download-btn')),
        findsOneWidget,
      );
      expect(find.text('Abrir en navegador'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
