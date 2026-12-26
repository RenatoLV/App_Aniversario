import 'dart:async';

import 'package:flutter/material.dart';
import 'package:sembast/sembast.dart';
import 'data/lucky_database.dart';
import 'data/local_lucky_wallet.dart';
import 'data/lucky_mirror.dart';

/// Watches the same committed wallet used by slots, scratch tickets and prizes.
/// The database factory owns the shared handle; this widget only owns its watch.
class CasinoBalanceBadge extends StatefulWidget {
  const CasinoBalanceBadge({super.key, this.database});
  final Database? database;

  @override
  State<CasinoBalanceBadge> createState() => _CasinoBalanceBadgeState();
}

class _CasinoBalanceBadgeState extends State<CasinoBalanceBadge> {
  Stream<RecordSnapshot<String, Map<String, Object?>>?>? watch;

  @override
  void initState() {
    super.initState();
    if (widget.database case final db?) {
      watch = LocalLuckyWallet.record.onSnapshot(db);
    } else if (LuckyMirror.changes.value == null) {
      // The first time there is no copy yet; opening it leaves one.
      unawaited(openLuckyDatabase().then((_) {}, onError: (_) {}));
    }
  }

  @override
  Widget build(BuildContext context) => watch == null
      ? ValueListenableBuilder(
          valueListenable: LuckyMirror.changes,
          builder: (context, menu, _) =>
              _badge(menu == null ? '—' : '${menu.chips}'),
        )
      : StreamBuilder(
          stream: watch,
          builder: (context, snapshot) => _badge(
            snapshot.hasError ||
                    snapshot.connectionState != ConnectionState.active
                ? '—'
                : '${snapshot.data?.value['balance'] ?? 500}',
          ),
        );

  Widget _badge(String balance) => Tooltip(
    message: 'Fichas del casino: $balance',
    child: Semantics(
      label: 'Fichas del casino: $balance',
      excludeSemantics: true,
      child: Row(
        key: const ValueKey('casino-balance-badge'),
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 19,
            height: 19,
            decoration: BoxDecoration(
              color: const Color(0xff813c5b),
              shape: BoxShape.circle,
              border: Border.all(color: const Color(0xffe8bd74), width: 2),
            ),
            child: const Icon(Icons.pets, color: Color(0xffffe9b7), size: 11),
          ),
          const SizedBox(width: 5),
          Text(
            balance,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
          ),
        ],
      ),
    ),
  );
}
