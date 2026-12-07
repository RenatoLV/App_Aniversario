import 'package:flutter/material.dart';

bool canExpandBoard(BuildContext context) =>
    MediaQuery.sizeOf(context).shortestSide >= 600;

class TabletBoardToggle extends StatelessWidget {
  const TabletBoardToggle({
    super.key,
    required this.expanded,
    required this.onToggle,
  });

  final bool expanded;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: expanded ? 'Vista compacta' : 'Ampliar juego',
    isSelected: expanded,
    constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
    visualDensity: VisualDensity.standard,
    icon: const Icon(Icons.fullscreen),
    selectedIcon: const Icon(Icons.fullscreen_exit),
    onPressed: onToggle,
  );
}

class TabletBoardLayout extends StatelessWidget {
  const TabletBoardLayout({
    super.key,
    required this.split,
    required this.padding,
    required this.header,
    required this.board,
    required this.controls,
    this.physics,
  });

  static const panelWidth = 320.0;
  static const gap = 20.0;
  static const minimumSplitWidth = 900.0;

  final bool split;
  final EdgeInsets padding;
  final List<Widget> header, controls;
  final Widget board;
  final ScrollPhysics? physics;

  @override
  Widget build(BuildContext context) => ListView(
    padding: padding,
    physics: physics,
    children: split
        ? [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: board),
                const SizedBox(width: gap),
                SizedBox(
                  width: panelWidth,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [...header, ...controls],
                  ),
                ),
              ],
            ),
          ]
        : [...header, board, ...controls],
  );
}
