import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../file_size.dart';
import '../game_audio.dart';
import '../open_link.dart';
import '../pc_controls.dart';
import '../store.dart';

/// Launcher for the original Godot game. It does not travel in the APK: it is
/// downloaded once, on request, and stays there when the app is updated.
class UncannyGolfScreen extends StatefulWidget {
  const UncannyGolfScreen({super.key, required this.store});
  final GameStore store;
  @override
  State<UncannyGolfScreen> createState() => _UncannyGolfScreenState();
}

class _UncannyGolfScreenState extends State<UncannyGolfScreen>
    with WidgetsBindingObserver {
  /// Our music stays quiet while the other game, in its own process, sounds.
  bool _away = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (_supported) {
      _progress = _events.receiveBroadcastStream().listen(
        _onProgress,
        onError: (Object _) {},
      );
      unawaited(_check());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    // The download goes on: whoever comes back finds it where it is.
    _progress?.cancel();
    _back();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _back();
  }

  void _back() {
    if (!_away) return;
    _away = false;
    GameAudio.instance.pauseGame(false);
  }

  static const _channel = MethodChannel('anivermaru/uncanny_golf');
  static const _events = EventChannel('anivermaru/uncanny_golf_progress');
  static const _page = 'https://slappyhappy2000.itch.io/uncanny-cat-golf';
  StreamSubscription<dynamic>? _progress;

  /// Null until Android answers. [_total] comes from the manifest of the pack.
  bool? _installed;
  int _total = 0, _received = 0;
  bool _downloading = false, _verifying = false, _busy = false;
  String? _error;
  Future<void> Function()? _retry;
  bool get _supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<void> _check() async => _call('status', _check, _read);

  /// Asks Android for [method] and shows here, with [retry], what went wrong.
  Future<bool> _call(
    String method,
    Future<void> Function() retry, [
    void Function(Map<Object?, Object?>)? read,
  ]) async {
    if (_busy) return false;
    setState(() {
      _busy = true;
      _error = null;
    });
    String? error;
    Object? answer;
    try {
      answer = await _channel.invokeMethod<Object?>(method);
      if (read != null && answer is! Map) {
        error = 'No pudimos revisar el juego en este teléfono.';
      }
    } on PlatformException catch (e) {
      error = e.message ?? 'No se pudo abrir el juego.';
      if (e.code == 'missing') {
        _installed = false;
        retry = _check;
      }
    } on MissingPluginException {
      error = 'El juego original requiere la nueva APK de Android.';
    }
    if (!mounted) return error == null;
    setState(() {
      _busy = false;
      _error = error;
      _retry = error == null ? null : retry;
      if (error == null && read != null) read(answer! as Map);
    });
    return error == null;
  }

  void _read(Map<Object?, Object?> status) {
    _installed = status['installed'] == true;
    _total = (status['bytes'] as num?)?.toInt() ?? 0;
    _received = (status['received'] as num?)?.toInt() ?? 0;
    _downloading = status['downloading'] == true;
    _verifying = _downloading && status['stage'] == 'verifying';
  }

  void _onProgress(dynamic event) {
    if (!mounted || event is! Map) return;
    final stage = event['stage'];
    setState(() {
      _received = (event['received'] as num?)?.toInt() ?? _received;
      _downloading = stage == 'downloading' || stage == 'verifying';
      _verifying = stage == 'verifying';
      switch (stage) {
        case 'ready':
          _installed = true;
          _error = null;
        case 'error':
          _error = event['message'] as String? ?? 'Se cortó la descarga.';
          _retry = _download;
      }
    });
  }

  Future<void> _download() async {
    if (_downloading || !await _call('download', _download) || !mounted) return;
    // A short download may already have told how it ended.
    if (_installed != true && _error == null) {
      setState(() => _downloading = true);
    }
  }

  Future<void> _cancel() => _call('cancelDownload', _cancel);

  Future<void> _launch() async {
    if (_busy) return;
    _away = true;
    GameAudio.instance.pauseGame(true);
    if (!await _call('launch', _launch)) _back();
  }

  Future<void> _remove() => _call('remove', _remove, _read);

  Future<void> _askRemove() async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: const Text('¿Borrar los datos de Golf?'),
        content: Text(
          'Liberas ${megabytes(_total)}. Tu avance en el juego se conserva, pero para volver a jugar tendrás que descargarlo otra vez.',
        ),
        actions: [
          TextButton(
            style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Conservar'),
          ),
          FilledButton(
            key: const Key('ucg-remove-confirm'),
            style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Borrar'),
          ),
        ],
      ),
    );
    if (sure == true && mounted) await _remove();
  }

  Future<void> _copy() async {
    final messenger = ScaffoldMessenger.of(context);
    String text;
    try {
      await Clipboard.setData(const ClipboardData(text: _page));
      text = 'Enlace copiado.';
    } catch (_) {
      text = 'No se pudo copiar. Mantén presionado el enlace para copiarlo.';
    }
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  static const _note = TextStyle(color: Color(0xffccd6ef), fontSize: 16);

  static final _quiet = TextButton.styleFrom(
    visualDensity: VisualDensity.standard,
    minimumSize: const Size(48, 48),
    foregroundColor: const Color(0xffccd6ef),
  );

  Widget _main(String key, IconData icon, String label, VoidCallback action) =>
      FilledButton.icon(
        key: Key(key),
        style: FilledButton.styleFrom(
          visualDensity: VisualDensity.standard,
          minimumSize: const Size(48, 52),
        ),
        onPressed: _busy ? null : action,
        icon: Icon(icon),
        label: Text(label, textAlign: TextAlign.center),
      );

  List<Widget> _android() {
    if (_installed == null) {
      return [
        if (_error == null) const Text('Revisando el juego…', style: _note),
      ];
    }
    if (_downloading) return _downloadProgress();
    if (_installed!) {
      return [
        _main('ucg-launch-original', Icons.play_arrow, 'Jugar', _launch),
        const SizedBox(height: 10),
        TextButton(
          key: const Key('ucg-remove'),
          style: _quiet,
          onPressed: _busy ? null : _askRemove,
          child: Text(
            'Borrar datos de Golf (${megabytes(_total)})',
            textAlign: TextAlign.center,
          ),
        ),
      ];
    }
    final started = _received > 0;
    return [
      Text(
        started
            ? 'Ya bajaste ${megabytes(_received)} de ${megabytes(_total)}. Puedes seguir desde ahí.'
            : 'Se descarga una sola vez y pesa ${megabytes(_total)}: mejor con wifi. Después queda guardado, aunque actualices Anivermaru.',
        style: _note,
      ),
      const SizedBox(height: 16),
      _main(
        'ucg-download',
        Icons.download_rounded,
        started
            ? 'Continuar descarga (faltan ${megabytes(_total - _received)})'
            : 'Descargar juego (${megabytes(_total)})',
        _download,
      ),
      if (started) ...[
        const SizedBox(height: 10),
        TextButton(
          key: const Key('ucg-discard'),
          style: _quiet,
          onPressed: _busy ? null : _remove,
          child: const Text(
            'Borrar lo descargado',
            textAlign: TextAlign.center,
          ),
        ),
      ],
    ];
  }

  List<Widget> _downloadProgress() {
    final part = _total > 0 ? (_received / _total).clamp(0.0, 1.0) : 0.0;
    // Never 100 % with bytes still on their way.
    final percent = (part * 100).floor();
    return [
      Semantics(
        container: true,
        label: _verifying ? 'Comprobando el juego' : 'Descarga de Golf',
        value: '$percent %',
        child: ExcludeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                _verifying
                    ? 'Comprobando que llegó completo · $percent %'
                    : '$percent % · ${megabytes(_received)} de ${megabytes(_total)}',
                key: const Key('ucg-progress-text'),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  key: const Key('ucg-progress'),
                  minHeight: 10,
                  value: part,
                  color: const Color(0xff70e5ee),
                  backgroundColor: const Color(0x33ffffff),
                ),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 12),
      const Text(
        'Puedes usar otras partes de Anivermaru mientras tanto, pero deja la app abierta.',
        style: _note,
      ),
      const SizedBox(height: 12),
      OutlinedButton.icon(
        key: const Key('ucg-cancel'),
        style: OutlinedButton.styleFrom(
          visualDensity: VisualDensity.standard,
          minimumSize: const Size(48, 52),
          foregroundColor: Colors.white,
        ),
        onPressed: _busy ? null : _cancel,
        icon: const Icon(Icons.close_rounded),
        label: const Text('Cancelar'),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) => EscapeToLeave(
    child: Scaffold(
      backgroundColor: const Color(0xff101521),
      appBar: AppBar(title: const Text('Uncanny Cat Golf')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const Icon(Icons.sports_golf, size: 72, color: Color(0xff70e5ee)),
            const SizedBox(height: 24),
            const Text(
              'Uncanny Cat Golf original',
              style: TextStyle(
                color: Colors.white,
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'Los mapas, personajes, modelos, sonidos y menús del juego original, ejecutados con Godot. Pantalla completa horizontal, presentación original de PC y controles transparentes para jugar desde Anivermaru.',
              style: TextStyle(color: Color(0xffccd6ef), fontSize: 16),
            ),
            const SizedBox(height: 24),
            if (_supported)
              ..._android()
            else ...[
              const Text(
                'Aquí no se puede jugar: el juego se abre solo en la app para Android. En el computador puedes bajar el original desde itch.io.',
                style: TextStyle(color: Color(0xff70e5ee), fontSize: 16),
              ),
              const SizedBox(height: 16),
              if (canOpenLinks) ...[
                FilledButton.icon(
                  key: const Key('ucg-open-page'),
                  style: FilledButton.styleFrom(
                    visualDensity: VisualDensity.standard,
                    minimumSize: const Size(48, 52),
                  ),
                  onPressed: () => openLink(_page),
                  icon: const Icon(Icons.open_in_new_rounded),
                  label: const Text('Abrir itch.io'),
                ),
                const SizedBox(height: 10),
              ],
              OutlinedButton.icon(
                key: const Key('ucg-copy-page'),
                style: OutlinedButton.styleFrom(
                  visualDensity: VisualDensity.standard,
                  minimumSize: const Size(48, 52),
                  foregroundColor: Colors.white,
                ),
                onPressed: _copy,
                icon: const Icon(Icons.copy_rounded),
                label: const Text('Copiar enlace'),
              ),
              const SizedBox(height: 10),
              TextButton.icon(
                key: const Key('ucg-back'),
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.standard,
                  minimumSize: const Size(48, 52),
                  foregroundColor: Colors.white,
                ),
                onPressed: () => Navigator.maybePop(context),
                icon: const Icon(Icons.arrow_back_rounded),
                label: const Text('Volver a los juegos'),
              ),
            ],
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        _error!,
                        style: const TextStyle(color: Colors.orangeAccent),
                      ),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      key: const Key('ucg-retry'),
                      style: OutlinedButton.styleFrom(
                        visualDensity: VisualDensity.standard,
                        minimumSize: const Size(48, 52),
                        foregroundColor: Colors.white,
                      ),
                      onPressed: _busy ? null : _retry,
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('Reintentar'),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 32),
            const SelectableText(
              'Juego original: SH2K (SlappyHappy2000) y The Canny Crew: Haze Weathers, mbx8rt, Penny Rigate, greenhead352 y bibizu.\n\nhttps://slappyhappy2000.itch.io/uncanny-cat-golf\n\nIntegración móvil no oficial en Anivermaru.',
              style: TextStyle(color: Color(0xffaabad4), height: 1.5),
            ),
          ],
        ),
      ),
    ),
  );
}
