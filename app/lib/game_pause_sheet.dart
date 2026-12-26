import 'package:flutter/material.dart';
import 'app_theme.dart';
import 'audio_settings_panel.dart';
import 'pc_controls.dart';

/// The same exits in every game: resume, sound, restart and leave.
class GamePauseActions extends StatelessWidget {
  const GamePauseActions({
    super.key,
    required this.onResume,
    this.resumeLabel = 'Reanudar',
    this.onRestart,
    this.restartLabel = 'Reiniciar',
    required this.onExit,
    this.exitLabel = 'Salir',
    this.dark = false,
  });

  /// Null while something, such as saving, has to finish first.
  final VoidCallback? onResume, onExit;

  /// Null hides the button: not every game has something to restart.
  final VoidCallback? onRestart;
  final String resumeLabel, restartLabel, exitLabel;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final color = dark ? Colors.white : AppColors.greenDeep;
    final outlined = OutlinedButton.styleFrom(
      minimumSize: const Size(48, 48),
      foregroundColor: color,
      side: BorderSide(color: dark ? Colors.white54 : AppColors.green),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton.icon(
          key: const ValueKey('pause-resume'),
          style: FilledButton.styleFrom(
            minimumSize: const Size(48, 52),
            backgroundColor: dark ? const Color(0xffa9f4ff) : AppColors.green,
            foregroundColor: dark ? const Color(0xff141c38) : Colors.white,
          ),
          onPressed: onResume,
          icon: const Icon(Icons.play_arrow_rounded),
          label: Text(resumeLabel, textAlign: TextAlign.center),
        ),
        const SizedBox(height: 8),
        AudioSettingsButton.labelled(style: outlined),
        if (onRestart != null) ...[
          const SizedBox(height: 8),
          OutlinedButton.icon(
            key: const ValueKey('pause-restart'),
            style: outlined,
            onPressed: onRestart,
            icon: const Icon(Icons.refresh_rounded),
            label: Text(restartLabel, textAlign: TextAlign.center),
          ),
        ],
        const SizedBox(height: 8),
        TextButton.icon(
          key: const ValueKey('pause-exit'),
          style: TextButton.styleFrom(
            minimumSize: const Size(48, 48),
            foregroundColor: color,
          ),
          onPressed: onExit,
          icon: const Icon(Icons.logout_rounded),
          label: Text(exitLabel, textAlign: TextAlign.center),
        ),
      ],
    );
  }
}

/// Card shown over a paused game. It fills the space it is given, so the bar
/// above the game stays usable.
class GamePauseSheet extends StatelessWidget {
  const GamePauseSheet({
    super.key,
    required this.actions,
    this.title = 'Partida en pausa',
    this.message,
    this.hint,
    this.children = const [],
    this.scrim = true,
  });

  final GamePauseActions actions;
  final String title;
  final String? message;

  /// Keys of the game, shown only where there is a keyboard.
  final String? hint;

  /// What only one game needs, below the shared buttons.
  final List<Widget> children;
  final bool scrim;

  @override
  Widget build(BuildContext context) {
    final dark = actions.dark;
    final color = dark ? Colors.white : AppColors.ink;
    return ColoredBox(
      color: scrim ? const Color(0xb3101a33) : Colors.transparent,
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(12),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380),
            child: Material(
              color: dark ? const Color(0xff1c2859) : AppColors.cream,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadius.xl),
                side: BorderSide(
                  color: dark ? const Color(0xff67c9ff) : AppColors.border,
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(
                        title,
                        textAlign: TextAlign.center,
                        style: AppTheme.heading(22, color: color),
                      ),
                    ),
                    if (message != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        message!,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: color),
                      ),
                    ],
                    const SizedBox(height: 14),
                    actions,
                    if (hint != null) KeyboardHint(hint!, dark: dark),
                    ...children,
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The same card as a dialog, for games that wait for the player and so have
/// nothing to stop.
Future<void> showGameOptions(
  BuildContext context, {
  required VoidCallback onExit,
  VoidCallback? onRestart,
  String restartLabel = 'Reiniciar',
  String? message,
  String? hint,
  bool dark = false,
}) async {
  final action = await showDialog<VoidCallback>(
    context: context,
    builder: (dialog) => GamePauseSheet(
      title: 'Opciones',
      message: message,
      hint: hint,
      scrim: false,
      actions: GamePauseActions(
        dark: dark,
        onResume: () => Navigator.pop(dialog),
        resumeLabel: 'Seguir jugando',
        restartLabel: restartLabel,
        onRestart: onRestart == null
            ? null
            : () => Navigator.pop(dialog, onRestart),
        onExit: () => Navigator.pop(dialog, onExit),
      ),
    ),
  );
  if (context.mounted) action?.call();
}
