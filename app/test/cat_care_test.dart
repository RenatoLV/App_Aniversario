import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:nuestro_rincon/cat_care.dart';
import 'package:nuestro_rincon/store.dart';

void main() {
  test('Bedrooms stay independent across local and cloud restores', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final store = GameStore(prefs);
    final maru = store.catCare.bedroom(CatKind.maru);
    await store.catCare.decorateBedroom(
      CatKind.lady,
      store.catCare
          .bedroom(CatKind.lady)
          .copyWith(
            palette: 'lavender',
            bed: 'star',
            rug: 'paw',
            decoration: 'books',
            poster: 6,
            lamp: false,
          ),
    );
    expect(store.catCare.bedroom(CatKind.maru).toJson(), maru.toJson());
    final restored = GameStore(prefs);
    expect(restored.catCare.bedroom(CatKind.lady).toJson(), {
      'palette': 'lavender',
      'bed': 'star',
      'rug': 'paw',
      'decoration': 'books',
      'poster': 6,
      'lamp': false,
    });
    final cloud = jsonDecode(jsonDecode(store.cloud.snapshot())['rincon.v1']);
    final cloudCare = CatCare()..restore(cloud['catCare']);
    expect(
      cloudCare.bedroom(CatKind.lady).toJson(),
      restored.catCare.bedroom(CatKind.lady).toJson(),
    );
    await restored.catCare.decorateBedroom(
      CatKind.lady,
      restored.catCare.bedroom(CatKind.lady).copyWith(clearPoster: true),
    );
    expect(GameStore(prefs).catCare.bedroom(CatKind.lady).poster, isNull);
  });

  test(
    'Older saves and invalid room settings preserve sensible cat defaults',
    () {
      final care = CatCare()
        ..restore({
          'maru': {'food': 55},
          'lady': {
            'bedroom': {
              'palette': 'missing',
              'bed': 7,
              'rug': null,
              'decoration': [],
              'poster': -6,
              'lamp': 'yes',
            },
          },
        });
      expect(
        care.bedroom(CatKind.maru).toJson(),
        CatBedroom.defaults().toJson(),
      );
      expect(
        care.bedroom(CatKind.lady).toJson(),
        CatBedroom.defaults(lady: true).toJson(),
      );
      expect(care.needs(CatKind.maru).food, 55);
    },
  );
  test(
    'Food purchases deduct coins, consume stock and survive cloud snapshots',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final store = GameStore(prefs);
      store.coins = 100;
      expect(await store.buyCatFood(CatFood.salmon), isTrue);
      expect(store.coins, 60);
      expect(store.catCare.stock(CatFood.salmon), 2);
      expect(await store.catCare.takeFood(CatFood.salmon), isTrue);
      final restored = GameStore(prefs);
      expect(restored.coins, 60);
      expect(restored.catCare.stock(CatFood.salmon), 1);
      final core = jsonDecode(jsonDecode(store.cloud.snapshot())['rincon.v1']);
      expect(core['catCare']['foodInventory']['salmon'], 1);
      store.coins = 0;
      expect(await store.buyCatFood(CatFood.salmon), isFalse);
      expect(store.catCare.stock(CatFood.salmon), 1);
      expect(await store.catCare.takeFood(CatFood.salmon), isTrue);
      expect(await store.catCare.takeFood(CatFood.salmon), isFalse);
      expect(GameStore(prefs).catCare.stock(CatFood.salmon), 0);
    },
  );
  test('Wardrobe keeps sixty shop garments, six casino exclusives and two Santa gifts', () {
    expect(catWardrobe.length, 68);
    expect(catWardrobe.map((item) => item.id).toSet().length, 68);
    expect(catWardrobe.where((item) => item.casinoExclusive).length, 6);
    expect(catWardrobe.where((item) => item.christmasGift).length, 2);
    for (final slot in ClothingSlot.values) {
      expect(
        catWardrobe
            .where(
              (item) =>
                  item.slot == slot &&
                  !item.casinoExclusive &&
                  !item.christmasGift,
            )
            .length,
        15,
      );
    }
    expect(CatFood.values.length, 10);
  });
  test(
    'Care is independent, gently decays offline and remains recoverable',
    () async {
      var clock = DateTime.utc(2026, 10, 2);
      final care = CatCare(clock: () => clock);
      expect(care.needs(CatKind.maru).food, 75);
      clock = clock.add(const Duration(hours: 12));
      expect(care.needs(CatKind.maru).food, 39);
      final lady = care.needs(CatKind.lady);
      await care.feed(CatKind.maru, CatFood.fish);
      expect(care.needs(CatKind.maru).food, 77);
      expect(care.needs(CatKind.lady).food, lady.food);
      await care.bathe(CatKind.maru);
      expect(care.needs(CatKind.maru).clean, 100);
      clock = clock.add(const Duration(days: 100));
      expect(care.needs(CatKind.maru).food, greaterThanOrEqualTo(15));
      expect(care.needs(CatKind.maru).happy, greaterThanOrEqualTo(20));
    },
  );
  test(
    'Equipment combines slots, toggles and never leaks between cats',
    () async {
      final care = CatCare();
      for (final id in ['collar_heart', 'beanie', 'glasses', 'shirt_star']) {
        await care.unlockClothing(clothingById(id)!);
        await care.equip(CatKind.maru, clothingById(id)!);
      }
      final outfit = care.outfit(CatKind.maru);
      expect(outfit.neck, 'collar_heart');
      expect(outfit.head, 'beanie');
      expect(outfit.eyes, 'glasses');
      expect(outfit.body, 'shirt_star');
      expect(care.outfit(CatKind.lady), const CatOutfit());
      await care.equip(CatKind.maru, clothingById('beanie')!);
      expect(care.outfit(CatKind.maru).head, isNull);
      expect(care.outfit(CatKind.maru).body, 'shirt_star');
      expect(
        CatOutfit.fromJson({'head': 'shirt_star', 'neck': 'missing'}),
        const CatOutfit(),
      );
      await care.undress(CatKind.maru);
      expect(care.outfit(CatKind.maru), const CatOutfit());
    },
  );
  test(
    'Clothes and needs survive reload and are included in cloud snapshots',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance(),
          store = GameStore(await SharedPreferences.getInstance());
      store.coins = 987;
      await store.catCare.unlockClothing(clothingById('explorer')!);
      await store.catCare.equip(CatKind.lady, clothingById('explorer')!);
      await store.catCare.feed(CatKind.lady, CatFood.kibble);
      final restored = GameStore(prefs);
      expect(restored.coins, 987);
      expect(restored.catCare.outfit(CatKind.lady).head, 'explorer');
      expect(restored.catCare.needs(CatKind.lady).food, 100);
      final cloud = jsonDecode(store.cloud.snapshot()) as Map<String, dynamic>;
      expect(
        jsonDecode(cloud['rincon.v1'])['catCare']['lady']['outfit']['head'],
        'explorer',
      );
      final legacy =
          jsonDecode(prefs.getString('rincon.v1')!) as Map<String, dynamic>;
      legacy.remove('catCare');
      await prefs.setString('rincon.v1', jsonEncode(legacy));
      final migrated = GameStore(prefs);
      expect(migrated.coins, 987);
      expect(migrated.catCare.outfit(CatKind.lady), const CatOutfit());
      expect(migrated.saveError, isNull);
    },
  );
}
