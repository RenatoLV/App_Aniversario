import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Whether this device normally has a keyboard. Browsers also report the
/// system they run on, so a phone's browser answers false.
bool get hasKeyboard => const {
  TargetPlatform.windows,
  TargetPlatform.macOS,
  TargetPlatform.linux,
}.contains(defaultTargetPlatform);

/// A short line with the keys of a screen. Phones never see it.
class KeyboardHint extends StatelessWidget {
  const KeyboardHint(this.text, {super.key, this.dark = false});
  final String text;
  final bool dark;

  @override
  Widget build(BuildContext context) => hasKeyboard
      ? Padding(
          padding: const EdgeInsets.fromLTRB(12, 2, 12, 4),
          child: Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: dark ? Colors.white70 : const Color(0xff56645d),
              fontSize: 12,
            ),
          ),
        )
      : const SizedBox.shrink();
}

/// Runs [onEscape] with Esc while nothing, such as a dialog, is on top.
class EscapeShortcut extends StatelessWidget {
  const EscapeShortcut({
    super.key,
    required this.onEscape,
    required this.child,
  });
  final VoidCallback onEscape;
  final Widget child;

  @override
  Widget build(BuildContext context) => CallbackShortcuts(
    bindings: {
      const SingleActivator(LogicalKeyboardKey.escape, includeRepeats: false):
          onEscape,
    },
    child: Focus(autofocus: true, skipTraversal: true, child: child),
  );
}

/// Escape leaves the screen as the back button does, for the screens without
/// a pause of their own.
class EscapeToLeave extends StatelessWidget {
  const EscapeToLeave({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      EscapeShortcut(onEscape: () => Navigator.maybePop(context), child: child);
}
