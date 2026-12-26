import 'package:flutter/material.dart';
import 'card_foil.dart';
import 'card_media.dart';
import 'store.dart';

/// A card of the collection stuck on the bloc, with its foil.
class CardSticker extends StatelessWidget {
  const CardSticker({super.key, required this.cardId, required this.finish});
  final int cardId;
  final CardFinish finish;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      CardMedia(cardId: cardId, thumbnail: true, framed: true),
      if (finish != CardFinish.normal)
        IgnorePointer(
          child: RepaintBoundary(
            child: CustomPaint(
              // Still: on the bloc many can be in sight at once.
              painter: FoilPainter(finish, const AlwaysStoppedAnimation(.35)),
            ),
          ),
        ),
    ],
  );
}

/// The best finish owned of a card.
CardFinish bestFinish(GameStore store, int cardId) => store.cardVariants.entries
    .where((e) => e.value > 0 && e.key.startsWith('$cardId:'))
    .map(
      (e) => CardFinish.values
          .where((f) => f.name == e.key.split(':').last)
          .firstOrNull,
    )
    .nonNulls
    .fold(CardFinish.normal, (best, f) => f.index > best.index ? f : best);

/// Lets the player choose one of their cards; null when closed.
Future<int?> pickStickerCard(BuildContext context, GameStore store) {
  final owned = store.cards.entries
      .where((e) => e.value > 0)
      .map((e) => e.key)
      .toList();
  return showModalBottomSheet<int>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (context) => FractionallySizedBox(
      heightFactor: .8,
      child: Column(
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 0, 20, 10),
            child: Text(
              'Pega una carta en el bloc',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
          ),
          Expanded(
            child: owned.isEmpty
                ? const Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'Todavía no tienes cartas. Abre un sobre en la tienda y vuelve por tu primer sticker.',
                      textAlign: TextAlign.center,
                    ),
                  )
                : GridView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    gridDelegate:
                        const SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: 112,
                          childAspectRatio: .8,
                          mainAxisSpacing: 10,
                          crossAxisSpacing: 10,
                        ),
                    itemCount: owned.length,
                    itemBuilder: (context, i) => Semantics(
                      button: true,
                      label: 'Pegar ${cardName(owned[i])}',
                      excludeSemantics: true,
                      child: InkWell(
                        key: ValueKey('sticker-${owned[i]}'),
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => Navigator.pop(context, owned[i]),
                        child: CardSticker(
                          cardId: owned[i],
                          finish: bestFinish(store, owned[i]),
                        ),
                      ),
                    ),
                  ),
          ),
        ],
      ),
    ),
  );
}

/// Saves a moment on the bloc from outside it and says it's done.
class KeepMemoryButton extends StatefulWidget {
  const KeepMemoryButton({super.key, required this.onKeep, this.dark = false});
  final Future<void> Function() onKeep;
  final bool dark;
  @override
  State<KeepMemoryButton> createState() => _KeepMemoryButtonState();
}

class _KeepMemoryButtonState extends State<KeepMemoryButton> {
  bool _busy = false, _kept = false, _failed = false;

  Future<void> _keep() async {
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      await widget.onKeep();
      _kept = true;
    } catch (_) {
      _failed = true;
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.dark ? Colors.white : const Color(0xff2f7d6c);
    return Semantics(
      liveRegion: _kept || _failed,
      child: TextButton.icon(
        key: const ValueKey('keep-memory'),
        style: TextButton.styleFrom(
          minimumSize: const Size(48, 48),
          foregroundColor: color,
          disabledForegroundColor: color,
          backgroundColor: widget.dark ? const Color(0xb81a1630) : null,
        ),
        onPressed: _busy || _kept ? null : _keep,
        icon: Icon(
          _kept ? Icons.check_circle_rounded : Icons.push_pin_outlined,
        ),
        label: Text(
          _kept
              ? 'Guardado en Nuestro bloc'
              : _failed
              ? 'No se pudo guardar · Reintentar'
              : 'Guardar recuerdo en Nuestro bloc',
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}
