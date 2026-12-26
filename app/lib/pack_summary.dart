import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'app_theme.dart';
import 'card_media.dart';
import 'store.dart';

/// How close the guaranteed legendary is.
class PackGuarantee extends StatelessWidget {
  const PackGuarantee({super.key, required this.opened});
  static const every = 25;
  final int opened;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Legendaria asegurada en ${every - opened} sobres como máximo',
    excludeSemantics: true,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Legendaria asegurada · $opened/$every',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 4),
        LinearProgressIndicator(
          value: (opened / every).clamp(0, 1),
          minHeight: 8,
          borderRadius: BorderRadius.circular(8),
          color: const Color(0xffc98a12),
          backgroundColor: AppColors.border,
        ),
      ],
    ),
  );
}

/// The ten cards of a batch at a glance.
class TenPackSummary extends StatelessWidget {
  const TenPackSummary({
    super.key,
    required this.results,
    required this.copies,
    this.fresh,
    required this.colorOf,
    required this.nextPrice,
    required this.canRepeat,
    required this.onCard,
    required this.onAlbum,
    required this.onRepeat,
  });
  final List<PackResult> results;
  final List<int> copies;

  /// Which ones are the first of their rarity and foil.
  final List<bool>? fresh;
  bool _isNew(int i) => fresh?[i] ?? copies[i] == 1;
  final Color Function(CardRarity) colorOf;
  final int nextPrice;
  final bool canRepeat;
  final ValueChanged<int> onCard;
  final VoidCallback onAlbum, onRepeat;

  @override
  Widget build(BuildContext context) {
    final news = [
      for (var i = 0; i < results.length; i++)
        if (_isNew(i)) i,
    ].length;
    final repeated = results.length - news;
    final scale = MediaQuery.textScalerOf(context).scale(12) / 12;
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * .86,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          children: [
            Text(
              '¡Tus 10 cartas!',
              textAlign: TextAlign.center,
              style: AppTheme.heading(24),
            ),
            Text(
              '$news ${news == 1 ? 'nueva' : 'nuevas'} · $repeated ${repeated == 1 ? 'repetida' : 'repetidas'}',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (context, bounds) {
                const gap = 10.0;
                final columns = math.max(
                  2,
                  ((bounds.maxWidth + gap) / (105 * scale.clamp(1, 1.4) + gap))
                      .floor()
                      .clamp(2, 5),
                );
                final width = (bounds.maxWidth - gap * (columns - 1)) / columns;
                return Wrap(
                  spacing: gap,
                  runSpacing: gap,
                  alignment: WrapAlignment.center,
                  children: [
                    for (var i = 0; i < results.length; i++)
                      SizedBox(width: width, child: _card(i, width)),
                  ],
                );
              },
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              key: const ValueKey('open-ten-again'),
              style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
              onPressed: canRepeat ? onRepeat : null,
              icon: const Icon(Icons.style_rounded),
              label: Text(
                canRepeat
                    ? 'Abrir otros 10 · $nextPrice'
                    : 'Otros 10 cuestan $nextPrice',
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 4,
              children: [
                TextButton(
                  style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Listo'),
                ),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(48, 48),
                  ),
                  onPressed: onAlbum,
                  child: const Text('Ver en el álbum'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _card(int i, double width) {
    final result = results[i], fresh = _isNew(i);
    final color = colorOf(result.rarity);
    return Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.sm),
        side: BorderSide(color: color, width: fresh ? 3 : 1.5),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: ValueKey('ten-result-$i'),
        onTap: () => onCard(i),
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Column(
            children: [
              SizedBox(
                height: width * .95,
                width: double.infinity,
                child: CardMedia(cardId: result.cardId, thumbnail: true),
              ),
              const SizedBox(height: 4),
              Text(
                cardName(result.cardId),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                '${fresh ? '¡Nueva! · ' : ''}${result.rarity.label}'
                '${result.finish == CardFinish.normal ? '' : ' · ${result.finish.label}'}',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12, color: AppColors.inkMuted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
