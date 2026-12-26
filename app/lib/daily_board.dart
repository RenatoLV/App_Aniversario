import 'package:flutter/material.dart';
import 'coin_badge.dart';

import 'achievements.dart';
import 'app_theme.dart';
import 'daily_goals.dart';
import 'home_catalog.dart';
import 'store.dart';

IconData _iconOf(DailyGoal goal) => switch (goal) {
  DailyGoal.lines => Icons.grid_view_rounded,
  DailyGoal.goals => Icons.sports_soccer_rounded,
  DailyGoal.pets => Icons.pets_rounded,
  DailyGoal.words => Icons.abc_rounded,
  DailyGoal.waves => Icons.rocket_launch_rounded,
  DailyGoal.packs => Icons.card_giftcard_rounded,
  DailyGoal.blasts => Icons.cake_rounded,
  DailyGoal.zombies => Icons.local_florist_rounded,
  DailyGoal.climb => Icons.terrain_rounded,
  DailyGoal.arena => Icons.local_fire_department_rounded,
};

/// What there is to do today, on Inicio.
class DailyBoard extends StatelessWidget {
  const DailyBoard({
    super.key,
    required this.store,
    required this.onGoal,
    required this.onAchievements,
    this.extras = const [],
  });
  final GameStore store;
  final ValueChanged<DailyGoal> onGoal;
  final VoidCallback onAchievements;

  /// Other daily things still available: label, icon and where they are.
  final List<(String, IconData, VoidCallback)> extras;

  @override
  Widget build(BuildContext context) {
    final daily = store.daily, goals = DailyGoal.of(daily.day);
    final unlocked = GameStore.achievementRewards.keys
        .where(store.achievementUnlocked)
        .length;
    return Card(
      key: const ValueKey('daily-board'),
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Misiones de hoy', style: AppTheme.heading(20)),
            const SizedBox(height: 2),
            Text(
              daily.allPaid
                  ? '¡Listas las tres! Mañana hay otras.'
                  : '+${DailyGoal.coins} monedas por cada una y +${DailyGoal.allCoins} al completar las tres.',
              style: const TextStyle(fontSize: 13, color: AppColors.inkMuted),
            ),
            const SizedBox(height: AppSpace.sm),
            for (final goal in goals)
              _GoalRow(
                goal: goal,
                done: daily.done(goal),
                onTap: () => onGoal(goal),
              ),
            const Divider(height: AppSpace.xl),
            Wrap(
              spacing: AppSpace.sm,
              runSpacing: AppSpace.xs,
              children: [
                for (final (label, icon, open) in extras)
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(48, 48),
                    ),
                    onPressed: open,
                    icon: Icon(icon, size: 18),
                    label: Text(label),
                  ),
                TextButton.icon(
                  key: const ValueKey('home-achievements'),
                  style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                  onPressed: onAchievements,
                  icon: const Icon(Icons.emoji_events_rounded, size: 18),
                  label: Text(
                    'Logros $unlocked/${GameStore.achievementRewards.length}',
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _GoalRow extends StatelessWidget {
  const _GoalRow({required this.goal, required this.done, required this.onTap});
  final DailyGoal goal;
  final int done;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final complete = done >= goal.target;
    return Semantics(
      button: true,
      label:
          '${goal.title}, ${complete ? 'completada' : '$done de ${goal.target}'}',
      excludeSemantics: true,
      child: InkWell(
        key: ValueKey('daily-${goal.name}'),
        borderRadius: BorderRadius.circular(AppRadius.sm),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: complete
                      ? AppColors.green
                      : AppColors.surfaceTint,
                  child: Icon(
                    complete ? Icons.check_rounded : _iconOf(goal),
                    size: 20,
                    color: complete ? Colors.white : AppColors.green,
                  ),
                ),
                const SizedBox(width: AppSpace.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        goal.title,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppColors.ink,
                        ),
                      ),
                      const SizedBox(height: 4),
                      _Bar(done / goal.target),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpace.sm),
                Text(
                  complete ? '¡Lista!' : '$done/${goal.target}',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: AppColors.green,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar(this.value);
  final double value;
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(6),
    child: LinearProgressIndicator(
      value: value.clamp(0, 1),
      minHeight: 7,
      color: AppColors.green,
      backgroundColor: AppColors.border,
    ),
  );
}

/// Every prize with its distance, grouped by game.
class AchievementsScreen extends StatelessWidget {
  const AchievementsScreen({super.key, required this.store});
  final GameStore store;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: store,
    builder: (context, _) {
      final records = Achievement.recordsOf(store);
      final groups = <String, List<Achievement>>{};
      for (final goal in Achievement.all) {
        (groups[goal.place] ??= []).add(goal);
      }
      return Scaffold(
        appBar: AppBar(title: const Text('Logros')),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: ListView(
                padding: const EdgeInsets.all(AppSpace.lg),
                children: [
                  const Text(
                    'Cada logro paga una sola vez y se suma solo a tus monedas.',
                    style: TextStyle(color: AppColors.inkMuted),
                  ),
                  for (final group in groups.entries) ...[
                    const SizedBox(height: AppSpace.lg),
                    Text(group.key, style: AppTheme.heading(18)),
                    for (final goal in group.value) _tile(goal, records),
                  ],
                ],
              ),
            ),
          ),
        ),
      );
    },
  );

  Widget _tile(Achievement goal, Map<String, int> records) {
    final won = store.achievementUnlocked(goal.id);
    final done = goal.progress(store, records).clamp(0, goal.target);
    return Padding(
      padding: const EdgeInsets.only(top: AppSpace.sm),
      child: Row(
        children: [
          Icon(
            won ? Icons.check_circle : Icons.emoji_events_outlined,
            color: won ? AppColors.green : AppColors.inkMuted,
          ),
          const SizedBox(width: AppSpace.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  goal.title,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                Text(
                  won
                      ? 'Conseguido · +${coinsText(goal.coins)}'
                      : '+${coinsText(goal.coins)} · ${chileanNumber(done)} de ${chileanNumber(goal.target)}',
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.inkMuted,
                  ),
                ),
                const SizedBox(height: 4),
                _Bar(won ? 1 : done / goal.target),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The game of the menu a goal belongs to; null for the casita and the packs.
HomeGameEntry? gameOfGoal(DailyGoal goal) => homeGameById(goal.place);
