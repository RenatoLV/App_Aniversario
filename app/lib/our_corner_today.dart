import 'package:flutter/material.dart';
import 'app_theme.dart';
import 'bloc_stickers.dart';
import 'maruversary.dart';
import 'store.dart';

/// What the couple shares today: the last thing on the bloc and how long
/// until the next 21st.
class OurCornerToday extends StatelessWidget {
  const OurCornerToday({
    super.key,
    required this.store,
    required this.onOpen,
    required this.onWrite,
    this.authorOf,
  });
  final GameStore store;
  final ValueChanged<PocketNote> onOpen;
  final VoidCallback onWrite;

  /// Name of who changed a note last, if it is known.
  final String? Function(PocketNote note)? authorOf;

  /// The most recent change; notes without a date only when none has one.
  static PocketNote? latest(GameStore store) {
    PocketNote? last;
    for (final note in store.notes) {
      if (note.deleted) continue;
      if (last == null || (note.updatedAt ?? 0) >= (last.updatedAt ?? 0)) {
        last = note;
      }
    }
    return last;
  }

  @override
  Widget build(BuildContext context) {
    final now = store.clock(), note = latest(store);
    final days = daysToMaruversary(now);
    final label = togetherLabel(monthsTogether(nextMaruversary(now)));
    return Card(
      key: const ValueKey('our-corner-today'),
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Nuestro rincón hoy', style: AppTheme.heading(20)),
            const SizedBox(height: AppSpace.sm),
            Row(
              children: [
                const Icon(Icons.favorite_rounded, color: Color(0xffc2566a)),
                const SizedBox(width: AppSpace.md),
                Expanded(
                  child: Text(
                    days == 0
                        ? '¡Hoy cumplimos $label!'
                        : '${days == 1 ? 'Falta 1 día' : 'Faltan $days días'} para cumplir $label.',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppColors.ink,
                    ),
                  ),
                ),
              ],
            ),
            const Divider(height: AppSpace.xl),
            if (note == null)
              const Text(
                'Todavía no hay nada en Nuestro bloc. Deja la primera notita.',
                style: TextStyle(color: AppColors.inkMuted),
              )
            else
              _preview(note),
            const SizedBox(height: AppSpace.sm),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                key: const ValueKey('corner-write'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(48, 48),
                ),
                onPressed: onWrite,
                icon: const Icon(Icons.edit_note_rounded),
                label: Text(note == null ? 'Escribir una notita' : 'Responder'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _preview(PocketNote note) {
    final author = authorOf?.call(note);
    final image = note.imageBytes, sticker = note.sticker;
    final Widget picture = sticker != null
        ? CardSticker(cardId: sticker.id, finish: sticker.finish)
        : image != null
        ? ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.sm),
            child: Image.memory(
              image,
              fit: BoxFit.cover,
              cacheWidth: 200,
              gaplessPlayback: true,
              excludeFromSemantics: true,
              errorBuilder: (_, _, _) => const Icon(Icons.photo_outlined),
            ),
          )
        : const Icon(
            Icons.sticky_note_2_outlined,
            size: 32,
            color: AppColors.green,
          );
    return InkWell(
      key: const ValueKey('corner-note'),
      borderRadius: BorderRadius.circular(AppRadius.sm),
      onTap: () => onOpen(note),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Row(
          children: [
            SizedBox(width: 52, height: 60, child: picture),
            const SizedBox(width: AppSpace.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    note.text.isEmpty ? 'Un recuerdo' : note.text,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: AppColors.ink),
                  ),
                  Text(
                    author == null
                        ? 'Lo último en Nuestro bloc'
                        : 'Último cambio: $author',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.inkMuted,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right),
          ],
        ),
      ),
    );
  }
}
