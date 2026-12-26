import 'package:flutter/widgets.dart';
import '../cat_care.dart';
import '../cat_character.dart';

/// What the hosts wear when there is nothing better in the wardrobe.
const casinoMaru = CatOutfit(body: 'shirt_tux', neck: 'collar_ribbon');
const casinoLady = CatOutfit(head: 'crown', neck: 'collar_pearl');

/// The clothes of the house come first. In the slots left empty go the garments
/// won in the casino, and only then the borrowed gala of each host.
CatOutfit casinoOutfit(BuildContext context, CatKind cat) {
  final care = CatCareScope.maybeOf(context);
  final gala = cat == CatKind.maru ? casinoMaru : casinoLady;
  if (care == null) return gala;
  final worn = care.outfit(cat);
  var outfit = const CatOutfit();
  for (final slot in ClothingSlot.values) {
    final won = catWardrobe.where(
      (c) => c.casinoExclusive && c.slot == slot && care.ownsClothing(c),
    );
    outfit = outfit.withItem(
      slot,
      worn.at(slot) ?? won.firstOrNull?.id ?? gala.at(slot),
    );
  }
  return outfit;
}
