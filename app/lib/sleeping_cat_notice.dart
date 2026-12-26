import 'package:flutter/material.dart';
import 'cat_care.dart';
import 'cat_character.dart';

/// Shown wherever a cat with the bedroom light off cannot take part: says why
/// and lets the player wake it, instead of turning the light on in silence.
class SleepingCatNotice extends StatelessWidget {
  const SleepingCatNotice({super.key, required this.cat, required this.care});
  final CatKind cat;
  final CatCare care;

  @override
  Widget build(BuildContext context) {
    final name = cat == CatKind.maru ? 'Maru' : 'Lady';
    return Container(
      key: ValueKey('sleeping-notice-${cat.name}'),
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(14, 4, 6, 4),
      decoration: BoxDecoration(
        color: const Color(0xffe9e6f6),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        children: [
          Text(
            '$name duerme con la luz apagada.',
            style: const TextStyle(
              color: Color(0xff373252),
              fontWeight: FontWeight.w700,
            ),
          ),
          TextButton.icon(
            key: ValueKey('wake-${cat.name}'),
            style: TextButton.styleFrom(
              minimumSize: const Size(48, 48),
              foregroundColor: const Color(0xff373252),
            ),
            onPressed: () => care.decorateBedroom(
              cat,
              care.bedroom(cat).copyWith(lamp: true),
            ),
            icon: const Icon(Icons.lightbulb_outline_rounded, size: 19),
            label: Text('Despertar a $name'),
          ),
        ],
      ),
    );
  }
}
