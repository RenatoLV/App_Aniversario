import 'package:flutter/material.dart';
import 'app_theme.dart';
import 'cat_character.dart';

/// Chooses between Maru and Lady, dressed as they are in the casita.
class CatSelector extends StatelessWidget {
  const CatSelector({
    super.key,
    required this.selected,
    required this.onSelected,
    this.keyPrefix = 'cat-',
    this.dark = false,
    this.big = false,
    this.portrait,
    this.detail,
  });

  final CatKind selected;

  /// Null while the choice is locked.
  final ValueChanged<CatKind>? onSelected;

  /// Each option answers to `ValueKey('$keyPrefix${cat.name}')`.
  final String keyPrefix;
  final bool dark;

  /// Portrait above the name, for a menu, instead of a compact row.
  final bool big;

  /// Replaces the standing cat, for example with the cat in its ship.
  final CustomPainter Function(CatKind cat, CatOutfit outfit)? portrait;
  final String Function(CatKind cat)? detail;

  static String nameOf(CatKind cat) => cat == CatKind.maru ? 'Maru' : 'Lady';

  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.center,
    spacing: 8,
    runSpacing: 8,
    children: [for (final cat in CatKind.values) _option(context, cat)],
  );

  Widget _option(BuildContext context, CatKind cat) {
    final chosen = cat == selected;
    final accent = dark
        ? (cat == CatKind.maru
              ? const Color(0xff67c9ff)
              : const Color(0xfff584ca))
        : const Color(0xff2f7d6c);
    final outfit = CatCareScope.outfitOf(context, cat);
    final clean = CatCareScope.cleanlinessOf(context, cat);
    final picture = ExcludeSemantics(
      child: CustomPaint(
        size: big ? const Size(84, 84) : const Size(32, 32),
        painter:
            portrait?.call(cat, outfit) ??
            (cat == CatKind.maru
                ? MaruPainter(outfit: outfit, cleanliness: clean)
                : LadyPainter(outfit: outfit, cleanliness: clean)),
      ),
    );
    final name = Text(
      nameOf(cat),
      style: TextStyle(
        fontSize: big ? 15 : 14,
        fontWeight: chosen ? FontWeight.w900 : FontWeight.w700,
        color: dark ? Colors.white : AppColors.ink,
      ),
    );
    return MergeSemantics(
      key: ValueKey('$keyPrefix${cat.name}'),
      child: Semantics(
        button: true,
        selected: chosen,
        child: Opacity(
          opacity: onSelected == null ? .55 : 1,
          child: Material(
            color: dark
                ? (chosen ? const Color(0xff34478f) : const Color(0xff222f66))
                : (chosen ? const Color(0xffd9efe6) : Colors.white),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(big ? 16 : 24),
              side: BorderSide(
                color: chosen
                    ? accent
                    : dark
                    ? const Color(0xff3d4c8c)
                    : AppColors.border,
                width: chosen ? 2.5 : 1,
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onSelected == null ? null : () => onSelected!(cat),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minWidth: big ? 112 : 88,
                  minHeight: 48,
                ),
                child: Padding(
                  padding: big
                      ? const EdgeInsets.all(8)
                      : const EdgeInsets.fromLTRB(8, 6, 14, 6),
                  child: big
                      ? Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            picture,
                            name,
                            if (detail != null)
                              Text(
                                detail!(cat),
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: dark
                                      ? const Color(0xffd7e6ff)
                                      : AppColors.inkMuted,
                                ),
                              ),
                          ],
                        )
                      : Row(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            picture,
                            const SizedBox(width: 6),
                            Flexible(child: name),
                          ],
                        ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
