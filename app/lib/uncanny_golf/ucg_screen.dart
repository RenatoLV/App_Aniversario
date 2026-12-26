import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../pc_controls.dart';
import '../game_audio.dart';
import '../open_link.dart';
import '../store.dart';

/// Launcher for the original Godot game, bundled separately from Flutter UI.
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
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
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
  static const _page = 'https://slappyhappy2000.itch.io/uncanny-cat-golf';
  bool _opening = false;
  String? _error;
  bool get _supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<void> _launch() async {
    if (_opening) return;
    setState(() {
      _opening = true;
      _error = null;
    });
    _away = true;
    GameAudio.instance.pauseGame(true);
    try {
      await _channel.invokeMethod<void>('launch');
    } on PlatformException catch (e) {
      _back();
      if (mounted) {
        setState(() => _error = e.message ?? 'No se pudo abrir el juego.');
      }
    } on MissingPluginException {
      _back();
      if (mounted) {
        setState(
          () => _error = 'El juego original requiere la nueva APK de Android.',
        );
      }
    } finally {
      if (mounted) setState(() => _opening = false);
    }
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
              FilledButton.icon(
                key: const Key('ucg-launch-original'),
                style: FilledButton.styleFrom(
                  visualDensity: VisualDensity.standard,
                  minimumSize: const Size(48, 52),
                ),
                onPressed: _opening ? null : _launch,
                icon: const Icon(Icons.play_arrow),
                label: Text(_opening ? 'Abriendo…' : 'Jugar'),
              )
            else ...[
              const Text(
                'Aquí no se puede jugar: el juego viene dentro de la app para Android. En el computador puedes bajar el original desde itch.io.',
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
                      onPressed: _opening ? null : _launch,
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
