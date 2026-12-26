import 'package:flutter/material.dart';
import 'coin_badge.dart';

import 'cat_character.dart';
import 'motion_accents.dart';
import 'progress_sync.dart';

enum ProgressChoice { recover, keepLocal }

Future<ProgressChoice?> showProgressReview(
  BuildContext context,
  ProgressReview review, {
  Future<String?> Function(ProgressChoice)? apply,
}) => showDialog<ProgressChoice>(
  context: context,
  barrierDismissible: false,
  animationStyle: MediaQuery.disableAnimationsOf(context)
      ? AnimationStyle.noAnimation
      : const AnimationStyle(
          duration: Duration(milliseconds: 320),
          curve: Curves.easeOutCubic,
        ),
  builder: (_) => _ProgressReviewDialog(review: review, apply: apply),
);

class _ProgressReviewDialog extends StatefulWidget {
  const _ProgressReviewDialog({required this.review, required this.apply});

  final ProgressReview review;
  final Future<String?> Function(ProgressChoice)? apply;

  @override
  State<_ProgressReviewDialog> createState() => _ProgressReviewDialogState();
}

class _ProgressReviewDialogState extends State<_ProgressReviewDialog> {
  static const _ink = Color(0xff293f39);
  static const _green = Color(0xff31594c);
  bool _busy = false;
  String? _error;

  Future<void> _choose(ProgressChoice choice) async {
    if (_busy) return;
    final apply = widget.apply;
    if (apply != null) {
      setState(() {
        _busy = true;
        _error = null;
      });
      final error = await apply(choice);
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = error;
      });
      if (error != null) return;
    }
    if (mounted) Navigator.pop(context, choice);
  }

  Future<void> _confirmLocal() async {
    final keep = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('¿Usar el guardado de este dispositivo?'),
        content: const Text(
          'Pasará a ser el guardado de tu cuenta. Conservaremos una copia del anterior.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Volver'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Usar este guardado'),
          ),
        ],
      ),
    );
    if (keep == true && mounted) await _choose(ProgressChoice.keepLocal);
  }

  @override
  Widget build(BuildContext context) {
    final review = widget.review;
    final remoteAhead = review.remote.advancesBeyond(review.local);
    final localAhead = review.local.advancesBeyond(review.remote);
    final reduced = MediaQuery.disableAnimationsOf(context);
    final summary = remoteAhead
        ? 'Encontramos un guardado más avanzado en tu cuenta.'
        : localAhead
        ? 'En este dispositivo llevas más avance en lo que comparamos.'
        : 'Tus dos guardados tienen avances distintos. Compáralos antes de elegir.';
    final dialog = Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
      constraints: const BoxConstraints(maxWidth: 660),
      backgroundColor: const Color(0xfffffaf2),
      clipBehavior: Clip.antiAlias,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DecoratedBox(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xffdceee4), Color(0xfff1e3f8)],
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 18, 18, 20),
                child: Column(
                  children: [
                    ExcludeSemantics(
                      child: IgnorePointer(
                        child: SizedBox(
                          height: 90,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              if (!reduced)
                                const MotionPulse(
                                  event: 'progress-dialog',
                                  motif: MotionMotif.glint,
                                  color: Color(0xffab7658),
                                  origin: Alignment(0, -.35),
                                ),
                              TweenAnimationBuilder<double>(
                                tween: Tween(begin: reduced ? 1 : 0, end: 1),
                                duration: reduced
                                    ? Duration.zero
                                    : const Duration(milliseconds: 550),
                                curve: Curves.easeOutCubic,
                                builder: (_, value, child) => Opacity(
                                  opacity: value,
                                  child: Transform.translate(
                                    offset: Offset(0, 14 * (1 - value)),
                                    child: child,
                                  ),
                                ),
                                child: const Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    CatActor(
                                      cat: CatKind.maru,
                                      size: 76,
                                      focus: .45,
                                      showLabel: false,
                                    ),
                                    Padding(
                                      padding: EdgeInsets.symmetric(
                                        horizontal: 8,
                                      ),
                                      child: Icon(
                                        Icons.cloud_done_rounded,
                                        color: _green,
                                        size: 34,
                                      ),
                                    ),
                                    CatActor(
                                      cat: CatKind.lady,
                                      size: 76,
                                      focus: -.45,
                                      showLabel: false,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    Semantics(
                      header: true,
                      child: Text(
                        'Maru y Lady encontraron tu guardado',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: _ink,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      summary,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: _ink),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  LayoutBuilder(
                    builder: (context, bounds) {
                      final column = bounds.maxWidth >= 470;
                      final width = column
                          ? (bounds.maxWidth - 12) / 2
                          : bounds.maxWidth;
                      final updated = review.updatedAt?.toLocal();
                      return Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        children: [
                          SizedBox(
                            width: width,
                            child: _SaveCard(
                              summary: review.local,
                              title: 'Este dispositivo',
                              icon: Icons.devices_outlined,
                              favored: localAhead,
                            ),
                          ),
                          SizedBox(
                            width: width,
                            child: _SaveCard(
                              summary: review.remote,
                              title: 'En tu cuenta',
                              icon: Icons.cloud_outlined,
                              favored: remoteAhead,
                              date: updated == null
                                  ? null
                                  : MaterialLocalizations.of(
                                      context,
                                    ).formatCompactDate(updated),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Antes de recuperar, guardaremos una copia de tu avance actual.',
                    style: TextStyle(color: _ink),
                  ),
                  const SizedBox(height: 12),
                  // The filled button always keeps the most advanced save.
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: _green,
                      minimumSize: const Size(48, 48),
                    ),
                    onPressed: _busy
                        ? null
                        : localAhead
                        ? _confirmLocal
                        : () => _choose(ProgressChoice.recover),
                    icon: _busy
                        ? const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Icon(
                            localAhead
                                ? Icons.cloud_upload_outlined
                                : Icons.cloud_download_outlined,
                          ),
                    label: Text(
                      _busy
                          ? 'Guardando y verificando…'
                          : localAhead
                          ? 'Conservar este avance'
                          : 'Recuperar guardado',
                      textAlign: TextAlign.center,
                    ),
                  ),
                  const SizedBox(height: 6),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(48, 48),
                    ),
                    onPressed: _busy ? null : () => Navigator.pop(context),
                    child: const Text('Ahora no'),
                  ),
                  TextButton(
                    style: TextButton.styleFrom(
                      minimumSize: const Size(48, 48),
                    ),
                    onPressed: _busy
                        ? null
                        : localAhead
                        ? () => _choose(ProgressChoice.recover)
                        : _confirmLocal,
                    child: Text(
                      localAhead
                          ? 'Recuperar el guardado de la cuenta'
                          : 'Usar esta copia en mi cuenta',
                      textAlign: TextAlign.center,
                    ),
                  ),
                  if (_error != null)
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        _error!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    return PopScope(canPop: !_busy, child: dialog);
  }
}

class _SaveCard extends StatelessWidget {
  const _SaveCard({
    required this.summary,
    required this.title,
    required this.icon,
    required this.favored,
    this.date,
  });

  final ProgressSummary summary;
  final String title;
  final IconData icon;
  final bool favored;
  final String? date;

  @override
  Widget build(BuildContext context) {
    const ink = _ProgressReviewDialogState._ink;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: favored ? const Color(0xffe2f1e8) : Colors.white,
        border: Border.all(
          color: favored ? const Color(0xff779e89) : const Color(0xffdcd7cc),
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: _ProgressReviewDialogState._green, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      color: ink,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            if (date != null) ...[
              const SizedBox(height: 4),
              Text(
                'Actualizado el $date',
                style: const TextStyle(color: ink, fontSize: 12),
              ),
            ],
            const SizedBox(height: 8),
            Text(
              'Cartas distintas · ${summary.cards}\n'
              'Candy · nivel ${summary.candyLevel}\n'
              'Zombies · niveles completados ${summary.zombieLevels}\n'
              'Wordlady · victorias ${summary.wordladyWins}\n'
              'Block Blaster · récord ${chileanNumber(summary.blockRecord)}\n'
              'Miau Invaders · récord ${chileanNumber(summary.spaceRecord)}\n'
              'Bomber Miau · victorias ${summary.bomberWins}\n'
              'Ascenso · récord ${chileanNumber(summary.leapRecord)}\n'
              'Fútbol · goles ${chileanNumber(summary.footballGoals)}\n'
              'Ropa · ${summary.clothes} prendas\n'
              'Monedas · ${chileanNumber(summary.coins)}',
              style: const TextStyle(color: ink, height: 1.5),
            ),
          ],
        ),
      ),
    );
  }
}
