import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nuestro_rincon/achievements.dart';
import 'package:nuestro_rincon/app_updates.dart';
import 'package:nuestro_rincon/bloc_board.dart';
import 'package:nuestro_rincon/cat_character.dart';
import 'package:nuestro_rincon/daily_goals.dart';
import 'package:nuestro_rincon/home.dart';
import 'package:nuestro_rincon/leap.dart';
import 'package:nuestro_rincon/leap_screen.dart';
import 'package:nuestro_rincon/lucky_palace/casino_outfit.dart';
import 'package:nuestro_rincon/maruversary.dart';
import 'package:nuestro_rincon/space_invaders/space_invaders_game.dart';
import 'package:nuestro_rincon/store.dart';
import 'menu_test_profiles.dart';

void main() {
  test('months together and days to the next 21st', () {
    expect(monthsTogether(DateTime(2026, 10, 20)), 11);
    expect(monthsTogether(DateTime(2026, 10, 21)), 12);
    expect(monthsTogether(DateTime(2026, 12, 26)), 14);
    expect(monthsTogether(DateTime(2020)), 0);
    expect(togetherLabel(1), '1 mes');
    expect(togetherLabel(12), '1 año');
    expect(togetherLabel(14), '1 año y 2 meses');
    expect(togetherLabel(25), '2 años y 1 mes');
    expect(daysToMaruversary(DateTime(2026, 12, 21, 23)), 0);
    expect(daysToMaruversary(DateTime(2026, 12, 26)), 26);
    expect(nextMaruversary(DateTime(2026, 12, 26)), DateTime(2027, 1, 21));
  });

  test('the Candy campaign counts finished levels', () {
    final goal = Achievement.all.firstWhere((a) => a.id == 'sweet:20');
    expect(goal.target, 20);
  });

  for (final (size, scale) in [...menuProfiles, (const Size(1024, 768), 1.0)]) {
    testWidgets('Inicio shows the couple today at $size x$scale', (t) async {
      final s = await prepareMenu(t, size, scale);
      s.clock = () => DateTime(2026, 12, 26, 12);
      await s.pinNote(s.newNote('Te dejé la once lista'));
      s.cards[0] = 1;
      await t.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(
              size: size,
              textScaler: TextScaler.linear(scale),
              disableAnimations: true,
            ),
            child: RinconHome(store: s),
          ),
        ),
      );
      await t.pump(const Duration(milliseconds: 300));
      await t.scrollUntilVisible(
        find.text('Regar la hierba gatera'),
        150,
        scrollable: find
            .descendant(
              of: find.byType(ListView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      final corner = find.byKey(const ValueKey('our-corner-today'));
      await t.scrollUntilVisible(
        corner,
        250,
        scrollable: find
            .descendant(
              of: find.byType(ListView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await t.pump();
      expect(
        find.text('Faltan 26 días para cumplir 1 año y 3 meses.'),
        findsOneWidget,
      );
      expect(find.text('Una sorpresa para ti'), findsNothing);
      expect(find.text('LO QUE VIENE'), findsNothing);
      final note = find.byKey(const ValueKey('corner-note'));
      await t.ensureVisible(note);
      await t.pump();
      expect(t.getSize(note).height, greaterThanOrEqualTo(48));
      await t.tap(note);
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      expect(find.byType(BlocBoard), findsOneWidget);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 1));
    });
  }

  testWidgets('petting the cats on Inicio tells the mission at once', (
    t,
  ) async {
    GameStore.dailyGoalsEnabled = true;
    addTearDown(() => GameStore.dailyGoalsEnabled = false);
    final s = await prepareMenu(t, const Size(390, 844), 1);
    var day = DateTime(2026, 12, 1, 12);
    while (!DailyGoal.of(DailyGoal.dayOf(day)).contains(DailyGoal.pets)) {
      day = day.add(const Duration(days: 1));
    }
    s.clock = () => day;
    await t.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(390, 844),
            disableAnimations: true,
          ),
          child: RinconHome(store: s),
        ),
      ),
    );
    await t.pump();
    for (var i = 0; i < DailyGoal.pets.target; i++) {
      await s.catCare.pet(CatKind.maru);
      await t.pump(const Duration(milliseconds: 50));
    }
    await t.pump();
    expect(find.textContaining('Misión: ${DailyGoal.pets.title}'), findsOne);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 6));
  });

  testWidgets('a dot marks the menu while there is a newer version', (t) async {
    addTearDown(() => availableUpdate.value = null);
    await t.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: AppUpdateDot(child: Icon(Icons.more_vert))),
      ),
    );
    Badge dot() => t.widget(find.byKey(const ValueKey('update-dot')));
    expect(dot().isLabelVisible, isFalse);
    availableUpdate.value = const AvailableUpdate('9.9.9', 9999, '', '');
    await t.pump();
    expect(dot().isLabelVisible, isTrue);
  });

  testWidgets('the casino hosts wear the house clothes over the gala', (
    t,
  ) async {
    final s = await prepareMenu(t, const Size(390, 844), 1);
    late BuildContext inside;
    await t.pumpWidget(
      CatCareScope(
        care: s.catCare,
        child: Builder(
          builder: (context) {
            inside = context;
            return const SizedBox();
          },
        ),
      ),
    );
    expect(casinoOutfit(inside, CatKind.maru).body, 'shirt_tux');
    expect(casinoOutfit(inside, CatKind.lady).head, 'crown');
  });

  test('shots land on what each boss shows, not on a common box', () {
    for (final kind in SpaceEnemyKind.values) {
      final e = SpaceEnemy(x: 100, y: 80, kind: kind, hp: 1, maxHp: 1);
      if (!e.isBoss) {
        expect(e.hitBoxes, [(-15.0, -12.0, 15.0, 12.0)]);
        continue;
      }
      expect(e.touches(100, 80, 1, 1), isTrue, reason: kind.name);
      expect(e.touches(100 + 60, 80, 2, 2), isFalse, reason: kind.name);
    }
    SpaceEnemy boss(SpaceEnemyKind kind) =>
        SpaceEnemy(x: 0, y: 0, kind: kind, hp: 1, maxHp: 1);
    // The old box was 78 wide: beside the ball there was only air.
    expect(boss(SpaceEnemyKind.megaYarn).touches(34, 0, 2, 2), isFalse);
    // And the saucer of the mothership was never hit below its middle.
    expect(boss(SpaceEnemyKind.alienMothership).touches(36, 18, 1, 1), isTrue);
    expect(
      boss(SpaceEnemyKind.alienMothership).touches(36, -20, 1, 1),
      isFalse,
    );
  });

  test('Ascenso draws the cat on both sides only while it crosses', () {
    expect(leapCatSpots(180, 30), [180]);
    expect(leapCatSpots(10, 30), [10, 10 + LeapGame.width]);
    expect(leapCatSpots(LeapGame.width - 5, 30), [LeapGame.width - 5, -5]);
  });

  for (final size in const [Size(320, 640), Size(360, 740)]) {
    testWidgets('Lady leaves the patio door free at $size', (t) async {
      final s = await prepareMenu(t, size, 1);
      s.clock = () => DateTime(2026, 11, 10, 12);
      await t.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(size: size, disableAnimations: true),
            child: RinconHome(store: s),
          ),
        ),
      );
      await t.pump();
      final door = t.getRect(find.byKey(const ValueKey('home-patio-door')));
      final lady = t.getRect(find.byKey(const ValueKey(CatKind.lady)));
      expect(door.width, greaterThanOrEqualTo(48));
      if (size.width == 320) {
        expect(door.overlaps(lady.deflate(6)), isFalse);
      }
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 1));
    });
  }
}
