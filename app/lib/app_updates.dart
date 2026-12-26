import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'app_theme.dart';
import 'cat_character.dart';
import 'christmas_decor.dart';
import 'christmas_season.dart';
import 'file_size.dart';

const releasePrefix =
    'https://github.com/RenatoLV/App_Aniversario/releases/download/';

/// Only files of this repository. Letters, digits and `. _ + -` after the
/// first character leave no room for `..`, `%2e` or a query.
bool isReleaseUrl(String url, String extension) =>
    url.startsWith(releasePrefix) &&
    RegExp(
      '^[A-Za-z0-9][\\w.+-]*/[A-Za-z0-9][\\w.+-]*${RegExp.escape(extension)}\$',
    ).hasMatch(url.substring(releasePrefix.length));

class AvailableUpdate {
  final String version, url, notes;
  final int code;
  final String? sha256;

  /// Tamaño del APK completo, en bytes. Es nulo en versiones antiguas.
  final int? size;

  /// Descarga con solo los cambios desde la versión instalada, si existe.
  final String? patchUrl;
  final int? patchSize;
  const AvailableUpdate(
    this.version,
    this.code,
    this.url,
    this.notes, {
    this.sha256,
    this.size,
    this.patchUrl,
    this.patchSize,
  });

  static AvailableUpdate parse(
    Map<String, dynamic> release,
    Map<String, dynamic> metadata, {
    int installedCode = 0,
  }) {
    if (release['draft'] == true || release['prerelease'] == true) {
      throw const FormatException('Versión no estable');
    }
    final assets = release['assets'] as List;
    final apk = assets.cast<Map<String, dynamic>>().firstWhere(
      (a) => a['name'] == metadata['apk'],
    );
    final url = apk['browser_download_url'] as String;
    final code = metadata['versionCode'] as int;
    final rawSha = metadata['sha256'] as String?;
    if (rawSha == null || !RegExp(r'^[0-9a-fA-F]{64}$').hasMatch(rawSha)) {
      throw const FormatException('SHA-256 inválido');
    }
    if (code < 1 || !isReleaseUrl(url, '.apk')) {
      throw const FormatException('Descarga no válida');
    }
    final patch = _patchFor(assets, metadata, installedCode);
    return AvailableUpdate(
      metadata['versionName'] as String,
      code,
      url,
      release['body'] as String? ?? '',
      sha256: rawSha.toLowerCase(),
      size: metadata['size'] as int?,
      patchUrl: patch?.$1,
      patchSize: patch?.$2,
    );
  }

  /// Un parche mal descrito se ignora: siempre queda la descarga completa.
  static (String, int)? _patchFor(
    List assets,
    Map<String, dynamic> metadata,
    int installedCode,
  ) {
    final patches = metadata['patches'];
    if (patches is! List) return null;
    for (final patch in patches) {
      if (patch is! Map || patch['from'] != installedCode) continue;
      final size = patch['size'];
      for (final asset in assets) {
        final url = asset is Map && asset['name'] == patch['file']
            ? asset['browser_download_url']
            : null;
        if (size is int && url is String && isReleaseUrl(url, '.patch')) {
          return (url, size);
        }
      }
    }
    return null;
  }
}

enum _UpdateStage {
  idle,
  connecting,
  downloading,
  building,
  verifying,
  needsPermission,
  ready,
  error,
}

/// The newer version found, if any. The menu shows a dot while there is one.
final availableUpdate = ValueNotifier<AvailableUpdate?>(null);

/// Looks for a new version when the app starts and marks [child] with a dot.
class AppUpdateDot extends StatefulWidget {
  const AppUpdateDot({
    super.key,
    required this.child,
    this.channel,
    this.client,
  });
  final Widget child;
  final MethodChannel? channel;
  final http.Client Function()? client;
  @override
  State<AppUpdateDot> createState() => _AppUpdateDotState();
}

class _AppUpdateDotState extends State<AppUpdateDot> {
  @override
  void initState() {
    super.initState();
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      unawaited(
        _lookForUpdate(
          widget.channel ?? _AppUpdateButtonState._defaultChannel,
          widget.client,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: availableUpdate,
    child: widget.child,
    builder: (context, update, child) => Badge(
      key: const ValueKey('update-dot'),
      isLabelVisible: update != null,
      smallSize: 10,
      backgroundColor: const Color(0xffc93b46),
      child: child,
    ),
  );
}

Future<({String installed, AvailableUpdate? update, String status})>
_lookForUpdate(
  MethodChannel channel,
  http.Client Function()? clientFactory,
) async {
  var installed = '';
  http.Client? client;
  try {
    final local = await channel.invokeMapMethod<String, dynamic>('version');
    if (local == null) throw const FormatException('Sin versión local');
    client = clientFactory?.call() ?? http.Client();
    installed = local['name'] as String? ?? '';
    final code = local['code'] as int? ?? 0;
    final response = await client
        .get(
          Uri.parse(
            'https://api.github.com/repos/RenatoLV/App_Aniversario/releases/latest',
          ),
          headers: {'Accept': 'application/vnd.github+json'},
        )
        .timeout(const Duration(seconds: 12));
    if (response.statusCode != 200) {
      throw Exception('GitHub ${response.statusCode}');
    }
    final release = jsonDecode(response.body) as Map<String, dynamic>;
    final asset = (release['assets'] as List)
        .cast<Map<String, dynamic>>()
        .firstWhere((a) => a['name'] == 'update.json');
    final metadataUrl = asset['browser_download_url'] as String;
    if (!isReleaseUrl(metadataUrl, '.json')) throw const FormatException();
    final metadata = await client
        .get(Uri.parse(metadataUrl))
        .timeout(const Duration(seconds: 12));
    if (metadata.statusCode != 200) {
      throw Exception('Metadatos no disponibles');
    }
    final remote = AvailableUpdate.parse(
      release,
      jsonDecode(metadata.body) as Map<String, dynamic>,
      installedCode: code,
    );
    final update = remote.code > code ? remote : null;
    availableUpdate.value = update;
    return (
      installed: installed,
      update: update,
      status: update == null
          ? 'Ya tienes la última versión.'
          : 'Nueva versión ${remote.version} disponible',
    );
  } catch (_) {
    return (
      installed: installed,
      update: availableUpdate.value,
      status:
          'No pudimos consultar las versiones. Revisa tu conexión y vuelve a intentarlo.',
    );
  } finally {
    client?.close();
  }
}

class AppUpdateButton extends StatefulWidget {
  const AppUpdateButton({
    super.key,
    this.asListTile = false,
    this.channelOverride,
    this.progressStreamOverride,
    this.clientFactory,
    this.forceAndroidForTest = false,
  });

  final bool asListTile;
  final MethodChannel? channelOverride;
  final Stream<dynamic>? progressStreamOverride;
  final http.Client Function()? clientFactory;
  final bool forceAndroidForTest;

  @override
  State<AppUpdateButton> createState() => _AppUpdateButtonState();
}

class _AppUpdateButtonState extends State<AppUpdateButton> {
  static const _defaultChannel = MethodChannel('anivermaru/updates');
  static const _defaultProgress = EventChannel('anivermaru/update_progress');

  MethodChannel get _channel => widget.channelOverride ?? _defaultChannel;
  Stream<dynamic> get _progressStream =>
      widget.progressStreamOverride ??
      _defaultProgress.receiveBroadcastStream();

  bool busy = false;
  AvailableUpdate? update;
  String installed = '', status = 'Comprobar actualizaciones';

  bool get _isAndroid =>
      widget.forceAndroidForTest ||
      (!kIsWeb && defaultTargetPlatform == TargetPlatform.android);

  @override
  void initState() {
    super.initState();
    if (_isAndroid) unawaited(_check());
  }

  /// What the last look found, so that opening the menu and then the dialog
  /// does not ask GitHub again each time.
  static ({
    DateTime at,
    ({String installed, AvailableUpdate? update, String status}) found,
  })?
  _last;

  Future<void> _check({bool fresh = false}) async {
    if (busy) return;
    final last = widget.clientFactory == null ? _last : null;
    final recent =
        !fresh &&
        last != null &&
        DateTime.now().difference(last.at) < const Duration(minutes: 10);
    if (!recent) setState(() => busy = true);
    final found = recent
        ? last.found
        : await _lookForUpdate(_channel, widget.clientFactory);
    if (!found.status.startsWith('No pudimos') && !recent) {
      _last = (at: DateTime.now(), found: found);
    }
    if (!mounted) return;
    setState(() {
      busy = false;
      installed = found.installed;
      update = found.update;
      status = found.status;
    });
  }

  Future<void> _show() async {
    // What the menu shows was just looked up; the dialog can ask again.
    if (installed.isEmpty || status.startsWith('No pudimos')) await _check();
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (_) => _AppUpdateDialog(
        installed: installed,
        status: status,
        update: update,
        channel: _channel,
        progressStream: _progressStream,
        onRefresh: () async {
          await _check(fresh: true);
          return (status, update);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_isAndroid) {
      return const SizedBox.shrink();
    }
    if (widget.asListTile) {
      return ListTile(
        leading: Badge(
          isLabelVisible: update != null,
          child: const Icon(Icons.system_update),
        ),
        title: const Text('Actualizaciones'),
        subtitle: Text(status),
        enabled: !busy,
        onTap: busy ? null : _show,
      );
    }
    return IconButton(
      tooltip: update == null ? 'Actualizaciones' : status,
      onPressed: busy ? null : _show,
      icon: Badge(
        isLabelVisible: update != null,
        child: const Icon(Icons.system_update),
      ),
    );
  }
}

class _AppUpdateDialog extends StatefulWidget {
  const _AppUpdateDialog({
    required this.installed,
    required this.status,
    required this.update,
    required this.channel,
    required this.progressStream,
    required this.onRefresh,
  });

  final String installed;
  final String status;
  final AvailableUpdate? update;
  final MethodChannel channel;
  final Stream<dynamic> progressStream;
  final Future<(String, AvailableUpdate?)> Function() onRefresh;

  @override
  State<_AppUpdateDialog> createState() => _AppUpdateDialogState();
}

class _AppUpdateDialogState extends State<_AppUpdateDialog>
    with SingleTickerProviderStateMixin {
  _UpdateStage _stage = _UpdateStage.idle;
  double _progress = 0;
  bool _indeterminate = false;
  int _receivedBytes = 0;
  int _totalBytes = -1;
  String? _errorMessage;
  bool _checkingPermission = false;
  bool _patchFailed = false;

  late AvailableUpdate? _update = widget.update;
  late String _status = widget.status;
  bool _refreshing = false;

  bool get _downloading => switch (_stage) {
    _UpdateStage.connecting ||
    _UpdateStage.downloading ||
    _UpdateStage.building ||
    _UpdateStage.verifying => true,
    _ => false,
  };

  Future<void> _refresh() async {
    setState(() => _refreshing = true);
    final (status, update) = await widget.onRefresh();
    if (!mounted) return;
    setState(() {
      _refreshing = false;
      _status = status;
      _update = update;
    });
  }

  bool get _usePatch => _update?.patchUrl != null && !_patchFailed;
  StreamSubscription<dynamic>? _sub;

  late final AnimationController _catsMotion = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 4),
  );

  @override
  void initState() {
    super.initState();
    _sub = widget.progressStream.listen(_onProgressEvent, onError: (_) {});
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _catsMotion.stop();
      _catsMotion.value = 0.25;
    } else if (!_catsMotion.isAnimating) {
      _catsMotion.repeat();
    }
  }

  @override
  void dispose() {
    // Nobody would see it finish, and it would keep using mobile data.
    if (_downloading) {
      unawaited(
        widget.channel
            .invokeMethod<void>('cancelDownload')
            .catchError((Object _) {}),
      );
    }
    _sub?.cancel();
    _catsMotion.dispose();
    super.dispose();
  }

  void _onProgressEvent(dynamic raw) {
    if (!mounted || raw is! Map) return;
    final stage = raw['stage'] as String?;
    setState(() {
      switch (stage) {
        case 'connecting':
          _stage = _UpdateStage.connecting;
          _progress = 0;
          _indeterminate = true;
          _errorMessage = null;
        case 'downloading':
          _stage = _UpdateStage.downloading;
          _receivedBytes = (raw['received'] as num?)?.toInt() ?? 0;
          _totalBytes = (raw['total'] as num?)?.toInt() ?? -1;
          _progress = ((raw['progress'] as num?)?.toDouble() ?? 0.0).clamp(
            0.0,
            1.0,
          );
          _indeterminate = raw['indeterminate'] == true || _totalBytes <= 0;
          _errorMessage = null;
        case 'building':
          _stage = _UpdateStage.building;
          _progress = ((raw['progress'] as num?)?.toDouble() ?? 0.0).clamp(
            0.0,
            1.0,
          );
          _indeterminate = false;
        case 'patchFailed':
          _patchFailed = true;
          _stage = _UpdateStage.error;
          _errorMessage =
              'No pudimos armar la actualización liviana. Puedes descargar la app completa${_update?.size == null ? '' : ' (~${megabytes(_update!.size!)})'}.';
        case 'verifying':
          _stage = _UpdateStage.verifying;
          _progress = 1.0;
          _indeterminate = false;
        case 'ready':
          _stage = _UpdateStage.ready;
          _progress = 1.0;
          _indeterminate = false;
          unawaited(_triggerInstall());
        case 'cancelled':
          _stage = _UpdateStage.idle;
          _progress = 0;
          _indeterminate = false;
          _errorMessage = null;
        case 'error':
          _stage = _UpdateStage.error;
          _errorMessage =
              raw['message'] as String? ?? 'No se pudo descargar la APK.';
      }
    });
  }

  Future<void> _startDownload() async {
    final target = _update;
    if (target == null) return;
    setState(() {
      _stage = _UpdateStage.connecting;
      _indeterminate = true;
      _progress = 0;
      _errorMessage = null;
    });
    try {
      if (_usePatch) {
        await widget.channel.invokeMethod<void>('startPatch', {
          'url': target.patchUrl,
          'sha256': target.sha256,
        });
      } else {
        await widget.channel.invokeMethod<void>('startDownload', {
          'url': target.url,
          'sha256': target.sha256 ?? '',
          'apkName': 'Anivermaru-${target.version}.apk',
        });
      }
    } on MissingPluginException {
      await _openFallbackBrowser();
    } catch (_) {
      if (mounted) {
        setState(() {
          _stage = _UpdateStage.error;
          _errorMessage = 'No se pudo iniciar la descarga directa.';
        });
      }
    }
  }

  Future<void> _cancelDownload() async {
    try {
      await widget.channel.invokeMethod<void>('cancelDownload');
    } catch (_) {}
    if (mounted) {
      setState(() {
        _stage = _UpdateStage.idle;
        _progress = 0;
      });
    }
  }

  Future<void> _triggerInstall() async {
    if (_checkingPermission) return;
    _checkingPermission = true;
    try {
      final result = await widget.channel.invokeMethod<String>('installApk');
      if (!mounted) return;
      if (result == 'permission') {
        setState(() {
          _stage = _UpdateStage.needsPermission;
          _errorMessage = null;
        });
      } else if (result == 'missing') {
        setState(() {
          _stage = _UpdateStage.error;
          _errorMessage =
              'El archivo descargado no se encontró. Intenta de nuevo.';
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _stage = _UpdateStage.error;
          _errorMessage =
              'No pudimos abrir el instalador. Puedes descargarlo desde el navegador.';
        });
      }
    } finally {
      _checkingPermission = false;
    }
  }

  Future<void> _openInstallSettings() async {
    try {
      await widget.channel.invokeMethod<void>('openInstallSettings');
    } catch (_) {
      if (mounted) {
        setState(() {
          _stage = _UpdateStage.error;
          _errorMessage = 'No pudimos abrir los ajustes de Android.';
        });
      }
    }
  }

  Future<void> _openFallbackBrowser() async {
    final target = _update;
    if (target == null) return;
    try {
      await widget.channel.invokeMethod<void>('openDownload', {
        'url': target.url,
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _stage = _UpdateStage.error;
          _errorMessage = 'No se pudo abrir la descarga en el navegador.';
        });
      }
    }
  }

  /// The patch or the whole app: whoever is on mobile data must know before.
  String _downloadHint(AvailableUpdate target) {
    final patch = target.patchSize, full = target.size;
    if (_usePatch && patch != null) {
      return 'Actualización liviana: descargas solo los cambios, ~${megabytes(patch)}${full == null ? '' : ' en vez de ~${megabytes(full)}'}.';
    }
    if (full != null) {
      return 'Esta vez toca descargar la app completa: ~${megabytes(full)}. Conviene usar wifi.';
    }
    return 'Toca descargar para actualizar sin salir al navegador.';
  }

  String get _catDialogue {
    final target = _update;
    return switch (_stage) {
      _UpdateStage.connecting => 'Maru y Lady están conectando con GitHub...',
      _UpdateStage.downloading =>
        _indeterminate
            ? 'Descargando paquete (${megabytes(_receivedBytes)})...'
            : 'Trayendo la versión ${target?.version ?? ''} · ${(_progress * 100).round()} % (${megabytes(_receivedBytes)} / ${megabytes(_totalBytes)})',
      _UpdateStage.building =>
        'Maru y Lady están armando la nueva versión · ${(_progress * 100).round()} %',
      _UpdateStage.verifying =>
        'Verificando firma SHA-256 para que todo venga sanito...',
      _UpdateStage.needsPermission =>
        'Activa "Permitir de esta fuente" para que Anivermaru instale la actualización.',
      _UpdateStage.ready =>
        '¡Lista para instalar! Tus cartas, monedas y gatitos se conservan.',
      _UpdateStage.error =>
        _errorMessage ?? 'Ocurrió un problema con la descarga.',
      _UpdateStage.idle =>
        target != null
            ? '¡Llegó la v${target.version}! ${_downloadHint(target)}'
            : _refreshing
            ? 'Buscando una versión nueva…'
            : _status,
    };
  }

  @override
  Widget build(BuildContext context) {
    final target = _update;
    final care = CatCareScope.maybeOf(context);
    final maruOutfit = care?.outfit(CatKind.maru) ?? const CatOutfit();
    final ladyOutfit = care?.outfit(CatKind.lady) ?? const CatOutfit();
    final downloading = _downloading;

    final dialog = AlertDialog(
      key: const ValueKey('update-dialog'),
      contentPadding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Festive Maru & Lady updater stage.
              Container(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      const Color(0xff1e4d39),
                      const Color(0xff295f49),
                      isChristmasSeason
                          ? const Color(0xff741c2c)
                          : const Color(0xff2f6f78),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: isChristmasSeason
                        ? ChristmasPalette.gold.withValues(alpha: 0.7)
                        : const Color(0x55ffffff),
                  ),
                ),
                child: Column(
                  children: [
                    if (isChristmasSeason)
                      const SizedBox(
                        height: 14,
                        width: double.infinity,
                        child: CustomPaint(
                          painter: ChristmasGarlandPainter(swags: 3),
                        ),
                      ),
                    const SizedBox(height: 4),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _UpdaterCatAvatar(
                          cat: CatKind.maru,
                          outfit: maruOutfit,
                          animation: _catsMotion,
                          excited: downloading || _stage == _UpdateStage.ready,
                        ),
                        const SizedBox(width: 8),
                        _UpdaterCatAvatar(
                          cat: CatKind.lady,
                          outfit: ladyOutfit,
                          animation: _catsMotion,
                          excited: downloading || _stage == _UpdateStage.ready,
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Actualizaciones de Anivermaru',
                      textAlign: TextAlign.center,
                      style: AppTheme.heading(18, color: Colors.white),
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        _VersionPill(
                          label: widget.installed.isEmpty
                              ? 'Instalada'
                              : 'Actual v${widget.installed}',
                        ),
                        if (target != null)
                          _VersionPill(
                            label: 'Nueva v${target.version}',
                            highlight: true,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: _stage == _UpdateStage.error
                      ? const Color(0xfffdecea)
                      : AppColors.surfaceWarm,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: _stage == _UpdateStage.error
                        ? const Color(0xffd64545)
                        : AppColors.green.withValues(alpha: 0.25),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      _catDialogue,
                      key: const ValueKey('update-dialogue'),
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: _stage == _UpdateStage.error
                            ? const Color(0xff8e2323)
                            : AppColors.ink,
                        height: 1.35,
                      ),
                    ),
                    if (downloading) ...[
                      const SizedBox(height: 10),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: LinearProgressIndicator(
                          key: const ValueKey('update-progress-bar'),
                          minHeight: 8,
                          value: _indeterminate ? null : _progress,
                          color: AppColors.green,
                          backgroundColor: AppColors.green.withValues(
                            alpha: 0.16,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (target != null && target.notes.isNotEmpty) ...[
                const SizedBox(height: 10),
                const Text(
                  'Novedades',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: AppColors.green,
                  ),
                ),
                const SizedBox(height: 4),
                Container(
                  constraints: const BoxConstraints(maxHeight: 150),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xffe0d6c2)),
                  ),
                  child: SingleChildScrollView(
                    child: Text(
                      target.notes,
                      style: const TextStyle(fontSize: 12.5, height: 1.4),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actionsAlignment: MainAxisAlignment.spaceBetween,
      actionsOverflowButtonSpacing: 8,
      actions: [
        TextButton(
          style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
          onPressed: downloading
              ? _cancelDownload
              : () => Navigator.pop(context),
          child: Text(downloading ? 'Cancelar' : 'Cerrar'),
        ),
        if (target == null)
          FilledButton.tonalIcon(
            style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
            onPressed: _refreshing ? null : _refresh,
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text('Buscar'),
          )
        else if (_stage == _UpdateStage.ready)
          FilledButton.icon(
            key: const ValueKey('update-install-btn'),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.green,
              minimumSize: const Size(48, 48),
            ),
            onPressed: _triggerInstall,
            icon: const Icon(Icons.install_mobile_rounded),
            label: const Text('Instalar ahora'),
          )
        else if (_stage == _UpdateStage.needsPermission) ...[
          OutlinedButton(
            style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48)),
            onPressed: _openInstallSettings,
            child: const Text('Abrir ajustes'),
          ),
          FilledButton(
            key: const ValueKey('update-retry-install-btn'),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.green,
              minimumSize: const Size(48, 48),
            ),
            onPressed: _triggerInstall,
            child: const Text('Ya lo activé, instalar'),
          ),
        ] else if (_stage == _UpdateStage.error) ...[
          TextButton(
            style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
            onPressed: _openFallbackBrowser,
            child: const Text('Abrir en navegador'),
          ),
          FilledButton.icon(
            key: const ValueKey('update-retry-download-btn'),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.green,
              minimumSize: const Size(48, 48),
            ),
            onPressed: _startDownload,
            icon: const Icon(Icons.refresh_rounded),
            label: Text(_patchFailed ? 'Descargar completa' : 'Reintentar'),
          ),
        ] else if (!downloading)
          FilledButton.icon(
            key: const ValueKey('update-download-btn'),
            style: FilledButton.styleFrom(
              backgroundColor: isChristmasSeason
                  ? ChristmasPalette.gold
                  : AppColors.green,
              foregroundColor: isChristmasSeason
                  ? ChristmasPalette.forestInk
                  : Colors.white,
              minimumSize: const Size(48, 48),
            ),
            onPressed: _startDownload,
            icon: const Icon(Icons.download_rounded),
            label: const Text(
              'Descargar e instalar',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
      ],
    );
    // A touch outside must not drop a download of several minutes.
    return PopScope(canPop: !downloading, child: dialog);
  }
}

class _UpdaterCatAvatar extends StatelessWidget {
  const _UpdaterCatAvatar({
    required this.cat,
    required this.outfit,
    required this.animation,
    required this.excited,
  });

  final CatKind cat;
  final CatOutfit outfit;
  final Animation<double> animation;
  final bool excited;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: animation,
    builder: (context, _) {
      final phase = animation.value;
      final joy = excited ? 0.85 : 0.35;
      return SizedBox(
        width: 78,
        height: 78,
        child: CustomPaint(
          painter: cat == CatKind.maru
              ? MaruPainter(outfit: outfit, phase: phase, joy: joy)
              : LadyPainter(outfit: outfit, phase: phase, joy: joy),
        ),
      );
    },
  );
}

class _VersionPill extends StatelessWidget {
  const _VersionPill({required this.label, this.highlight = false});

  final String label;
  final bool highlight;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
    decoration: BoxDecoration(
      color: highlight
          ? ChristmasPalette.gold
          : Colors.black.withValues(alpha: 0.25),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      label,
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w800,
        color: highlight ? ChristmasPalette.forestInk : ChristmasPalette.cream,
      ),
    ),
  );
}
