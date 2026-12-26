import 'dart:convert';
import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'backend.dart';
import 'bloc_people.dart';
import 'card_media.dart';
import 'paw_background.dart';
import 'store.dart';
import 'text_search.dart';

class CardTrades {
  static Future<Map<String, dynamic>> call(Map<String, dynamic> body) async {
    if (Backend.uid == null) throw StateError('Inicia sesión con Google.');
    final token = await Backend.auth.currentUser!.getIdToken();
    final response = await http
        .post(
          Backend.functionUrl('cardTrades'),
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 35));
    Map<String, dynamic> data;
    try {
      data = jsonDecode(response.body) as Map<String, dynamic>;
    } catch (_) {
      throw StateError('El servicio de intercambios no está disponible.');
    }
    if (response.statusCode != 200) {
      throw StateError(
        data['error'] as String? ?? 'No se pudo completar el intercambio.',
      );
    }
    return data;
  }

  static String newId() {
    final random = Random.secure();
    return List.generate(
      16,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
  }
}

class CardTradeScreen extends StatefulWidget {
  final GameStore store;
  const CardTradeScreen({super.key, required this.store});
  @override
  State<CardTradeScreen> createState() => _CardTradeScreenState();
}

class _CardTradeScreenState extends State<CardTradeScreen> {
  String search = '';
  final _requestLimit = {true: 25, false: 25};
  bool busy = false;

  /// [task] returns what to announce, or null if the person backed out.
  Future<void> act(Future<String?> Function() task) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final success = await task();
      if (mounted && success != null) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(success)));
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error.toString().replaceFirst('Bad state: ', '')),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> view(String uid) => act(() async {
    final data = await CardTrades.call({'action': 'view', 'target': uid});
    if (!mounted) return null;
    final variants = Map<String, dynamic>.from(data['variants'] ?? {})
      ..removeWhere((_, copies) => (copies as int) <= 0);
    final wanted = await showDialog<String>(
      context: context,
      builder: (context) => TradeCardPicker(
        title: 'Colección de ${data['name']}',
        variants: variants,
        receiverCards: widget.store.cards.keys.toSet(),
      ),
    );
    if (wanted == null || !mounted) return null;
    await widget.store.cloud.flushForTrade();
    if (!mounted) return null;
    final own = Map<String, dynamic>.from(widget.store.cardVariants)
      ..removeWhere((key, copies) => copies <= 0 || key == wanted);
    if (own.isEmpty) {
      throw StateError('Necesitas otra carta para ofrecer a cambio.');
    }
    final offer = await showDialog<String>(
      context: context,
      builder: (context) => TradeCardPicker(
        title: '¿Qué carta ofreces?',
        variants: own,
        mine: true,
        receiverCards: {
          for (final v in variants.keys) int.tryParse(v.split(':').first) ?? -1,
        },
      ),
    );
    if (offer == null || !mounted) return null;
    final confirmed = await confirm(
      offer,
      wanted,
      'Enviar propuesta',
      'Ofreces una copia de tu carta por una de su colección. La otra persona debe aceptar.',
    );
    if (!confirmed) return null;
    final prefs = widget.store.prefs;
    final key = 'trade.proposal.${Backend.uid}.$uid.$offer.$wanted';
    final id = prefs.getString(key) ?? CardTrades.newId();
    if (!await prefs.setString(key, id)) {
      throw StateError('No se pudo guardar la propuesta.');
    }
    await CardTrades.call({
      'action': 'propose',
      'target': uid,
      'give': offer,
      'receive': wanted,
      'id': id,
    });
    await prefs.remove(key);
    return 'Propuesta enviada';
  });

  Future<bool> confirm(
    String give,
    String receive,
    String title,
    String detail,
  ) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(detail),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: _TradeCard(variant: give, label: 'Entregas'),
                    ),
                    const Padding(
                      padding: EdgeInsets.all(6),
                      child: Icon(Icons.swap_horiz),
                    ),
                    Expanded(
                      child: _TradeCard(variant: receive, label: 'Recibes'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(title),
            ),
          ],
        ),
      ) ??
      false;

  Future<void> respond(
    String id,
    Map<String, dynamic> request,
    String choice,
  ) => act(() async {
    if (choice == 'accept') {
      if (!await confirm(
        request['receive'],
        request['give'],
        'Aceptar intercambio',
        'Se intercambia una copia de cada carta, con la variante que ves aquí.',
      )) {
        return null;
      }
      await widget.store.cloud.flushForTrade();
    }
    await CardTrades.call({'action': 'respond', 'id': id, 'choice': choice});
    if (choice != 'accept') return 'Solicitud actualizada';
    return await widget.store.cloud.pullAfterTrade()
        ? '¡Intercambio completado!'
        : '¡Intercambio completado! Vuelve a Inicio para traer tu carta nueva.';
  });

  final _names = <String, Future<String?>>{};

  /// The proposal only keeps the account, so the name comes from the public
  /// directory. Without it the card says «Tu propuesta», as before.
  Future<String?> _receiver(Map<String, dynamic> trade) {
    if (trade['toName'] case final String name when name.isNotEmpty) {
      return Future.value(name);
    }
    final uid = trade['toUid'];
    if (uid is! String) return Future.value();
    return _names[uid] ??= () async {
      try {
        final found = await BlocPeople.directory.doc(uid).get();
        return found.data()?['name'] as String?;
      } catch (_) {
        return null;
      }
    }();
  }

  late final _requests = {
    for (final incoming in [true, false]) incoming: _watch(incoming),
  };

  /// Kept outside build: a new query there would read everything again on
  /// every redraw.
  Stream<QuerySnapshot<Map<String, dynamic>>> _watch(bool incoming) => Backend
      .db
      .collection('card_trades')
      .where(incoming ? 'toUid' : 'fromUid', isEqualTo: Backend.uid)
      .orderBy('updatedAt', descending: true)
      .limit(_requestLimit[incoming]!)
      .snapshots();

  Widget requests(
    bool incoming,
  ) => StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
    stream: _requests[incoming],
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return const Center(
          child: Text('No se pudieron cargar las solicitudes.'),
        );
      }
      if (!snapshot.hasData) {
        return const Center(child: CircularProgressIndicator());
      }
      final docs = snapshot.data!.docs.toList()
        ..sort(
          (a, b) =>
              ((b.data()['updatedAt'] as Timestamp?)?.millisecondsSinceEpoch ??
                      0)
                  .compareTo(
                    (a.data()['updatedAt'] as Timestamp?)
                            ?.millisecondsSinceEpoch ??
                        0,
                  ),
        );
      if (docs.isEmpty) {
        return const Center(child: Text('Todavía no hay propuestas 🐾'));
      }
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          for (final doc in docs)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  children: [
                    if (incoming)
                      Text(
                        '${doc.data()['name']} te propone',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      )
                    else
                      FutureBuilder(
                        future: _receiver(doc.data()),
                        builder: (context, name) => Text(
                          name.data == null
                              ? 'Tu propuesta'
                              : 'Tu propuesta para ${name.data}',
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: _TradeCard(
                            variant: doc.data()[incoming ? 'receive' : 'give'],
                            label: 'Entregas',
                          ),
                        ),
                        const Icon(Icons.swap_horiz),
                        Expanded(
                          child: _TradeCard(
                            variant: doc.data()[incoming ? 'give' : 'receive'],
                            label: 'Recibes',
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    if (doc.data()['status'] == 'pending')
                      Wrap(
                        spacing: 8,
                        children: [
                          if (incoming)
                            FilledButton.icon(
                              onPressed: busy
                                  ? null
                                  : () => respond(doc.id, doc.data(), 'accept'),
                              icon: const Icon(Icons.check),
                              label: const Text('Aceptar'),
                            ),
                          TextButton(
                            onPressed: busy
                                ? null
                                : () => respond(
                                    doc.id,
                                    doc.data(),
                                    incoming ? 'reject' : 'cancel',
                                  ),
                            child: Text(
                              incoming ? 'Rechazar' : 'Cancelar propuesta',
                            ),
                          ),
                        ],
                      )
                    else
                      Text(switch (doc.data()['status']) {
                        'accepted' => 'Intercambio completado ✓',
                        'rejected' => 'Rechazada',
                        'cancelled' => 'Cancelada',
                        _ => 'Pendiente',
                      }),
                  ],
                ),
              ),
            ),
          if (docs.length == _requestLimit[incoming])
            TextButton(
              onPressed: () => setState(() {
                _requestLimit[incoming] = docs.length + 25;
                _requests[incoming] = _watch(incoming);
              }),
              child: const Text('Ver más propuestas'),
            ),
        ],
      );
    },
  );

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 3,
    child: Scaffold(
      appBar: AppBar(
        title: const Text('Intercambiar cartas'),
        bottom: const TabBar(
          isScrollable: true,
          tabAlignment: TabAlignment.center,
          tabs: [
            Tab(text: 'Jugadores'),
            Tab(text: 'Recibidas'),
            Tab(text: 'Enviadas'),
          ],
        ),
      ),
      body: PawBackground(
        startPalette: 3,
        child: SafeArea(
          top: false,
          child: Column(
            children: [
              if (busy) const LinearProgressIndicator(),
              Expanded(
                child: TabBarView(
                  children: [
                    // The header leaves with the list: with large text or the
                    // keyboard open there was no room for the players.
                    NestedScrollView(
                      headerSliverBuilder: (_, _) => [
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              children: [
                                const Text(
                                  'Compartes las cartas que tienes hoy. Vuelve a compartir para actualizar la lista.',
                                  textAlign: TextAlign.center,
                                ),
                                const SizedBox(height: 8),
                                FilledButton.icon(
                                  onPressed: busy
                                      ? null
                                      : () => act(() async {
                                          await widget.store.cloud
                                              .flushForTrade();
                                          await CardTrades.call({
                                            'action': 'publish',
                                          });
                                          return 'Tu colección está disponible para intercambios';
                                        }),
                                  icon: const Icon(Icons.style),
                                  label: const Text('Compartir mi colección'),
                                ),
                                TextButton(
                                  onPressed: busy
                                      ? null
                                      : () => act(() async {
                                          await CardTrades.call({
                                            'action': 'unpublish',
                                          });
                                          return 'Colección retirada de los intercambios';
                                        }),
                                  child: const Text('Dejar de compartir'),
                                ),
                                TextField(
                                  onChanged: (value) =>
                                      setState(() => search = value),
                                  decoration: const InputDecoration(
                                    prefixIcon: Icon(Icons.search),
                                    hintText: 'Buscar por nombre en la app',
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                      body: PeopleSearch(
                        query: search,
                        builder: (context, snapshot) {
                          if (snapshot.hasError) {
                            return const Center(
                              child: Text(
                                'No se pudieron cargar los jugadores.',
                              ),
                            );
                          }
                          if (!snapshot.hasData) {
                            return const Center(
                              child: CircularProgressIndicator(),
                            );
                          }
                          final docs = snapshot.data!.docs
                              .where((d) => d.id != Backend.uid)
                              .toList();
                          if (docs.isEmpty) {
                            return const Center(
                              child: Text('No encontramos otros jugadores.'),
                            );
                          }
                          return ListView(
                            children: [
                              for (final doc in docs)
                                ListTile(
                                  leading: const CircleAvatar(
                                    child: Icon(Icons.pets),
                                  ),
                                  title: Text(doc.data()['name'] ?? 'Jugador'),
                                  subtitle: const Text(
                                    'Ver colección y proponer intercambio',
                                  ),
                                  trailing: const Icon(Icons.chevron_right),
                                  onTap: busy ? null : () => view(doc.id),
                                ),
                            ],
                          );
                        },
                      ),
                    ),
                    requests(true),
                    requests(false),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Chooses one variant, with a search and the two filters that matter: spare
/// copies and cards the receiver does not have.
class TradeCardPicker extends StatefulWidget {
  const TradeCardPicker({
    super.key,
    required this.title,
    required this.variants,
    required this.receiverCards,
    this.mine = false,
  });
  final String title;
  final Map<String, dynamic> variants;

  /// Card ids that whoever receives it already has.
  final Set<int> receiverCards;

  /// True when picking from my own collection.
  final bool mine;

  @override
  State<TradeCardPicker> createState() => _TradeCardPickerState();
}

class _TradeCardPickerState extends State<TradeCardPicker> {
  String _query = '';
  bool _spare = false, _missing = false;

  static int _id(String variant) =>
      int.tryParse(variant.split(':').first) ?? -1;
  @override
  Widget build(BuildContext context) {
    final query = plainText(_query);
    final shown = [
      for (final e in widget.variants.entries)
        if ((!_spare || (e.value as int) > 1) &&
            (!_missing || !widget.receiverCards.contains(_id(e.key))) &&
            (query.isEmpty ||
                cardNames.containsKey(_id(e.key)) &&
                    plainText(cardName(_id(e.key))).contains(query)))
          e,
    ];
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: SizedBox(
        width: 480,
        height: MediaQuery.sizeOf(context).height * .85,
        // The search leaves with the list: large text needs the height.
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 6, 0),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        widget.title,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Cerrar',
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 4, 18, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      key: const ValueKey('trade-search'),
                      onChanged: (text) => setState(() => _query = text),
                      decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.search),
                        hintText: 'Buscar carta',
                      ),
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 8,
                      children: [
                        FilterChip(
                          key: const ValueKey('trade-spare'),
                          materialTapTargetSize: MaterialTapTargetSize.padded,
                          label: Text(
                            widget.mine ? 'Mis repetidas' : 'Sus repetidas',
                          ),
                          selected: _spare,
                          onSelected: (on) => setState(() => _spare = on),
                        ),
                        FilterChip(
                          key: const ValueKey('trade-missing'),
                          materialTapTargetSize: MaterialTapTargetSize.padded,
                          label: Text(
                            widget.mine ? 'Que le faltan' : 'Que me faltan',
                          ),
                          selected: _missing,
                          onSelected: (on) => setState(() => _missing = on),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            if (shown.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Center(
                    child: Text(
                      widget.variants.isEmpty
                          ? 'Colección vacía'
                          : 'Ninguna carta calza. Prueba quitando un filtro.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.all(12),
                sliver: SliverGrid.builder(
                  gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 180,
                    mainAxisExtent:
                        200 +
                        76 * MediaQuery.textScalerOf(context).scale(12) / 12,
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                  ),
                  itemCount: shown.length,
                  itemBuilder: (context, i) => InkWell(
                    onTap: () => Navigator.pop(context, shown[i].key),
                    child: _TradeCard(
                      variant: shown[i].key,
                      label:
                          '${shown[i].value} ${shown[i].value == 1 ? 'copia' : 'copias'}',
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _TradeCard extends StatelessWidget {
  final String variant, label;
  const _TradeCard({required this.variant, required this.label});
  @override
  Widget build(BuildContext context) {
    final parts = variant.split(':');
    final id = int.tryParse(parts.first) ?? -1;
    if (parts.length != 3 || !cardNames.containsKey(id)) {
      return const Text('Carta desconocida');
    }
    if (!CardRarity.values.any((v) => v.name == parts[1]) ||
        !CardFinish.values.any((v) => v.name == parts[2])) {
      return const Text('Variante desconocida');
    }
    final rarity = CardRarity.values.byName(parts[1]),
        finish = CardFinish.values.byName(parts[2]);
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: const Color(0xfffffaf2),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          width: 2,
          color: finish == CardFinish.gold
              ? const Color(0xffd7ab49)
              : finish == CardFinish.silver
              ? const Color(0xff9c93c3)
              : const Color(0xffd9dece),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 12, color: Color(0xff31594c)),
          ),
          const SizedBox(height: 6),
          Flexible(
            child: AspectRatio(
              aspectRatio: 1,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: CardMedia(cardId: id, thumbnail: true),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            cardName(id),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
          ),
          Text(
            '${rarity.label} · ${finish.label}',
            maxLines: 2,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12),
          ),
        ],
      ),
    );
  }
}

/// Proposals waiting for this account. Null when it cannot be known now.
Future<int?> pendingTrades() async {
  if (Backend.uid == null) return null;
  try {
    final found = await Backend.db
        .collection('card_trades')
        .where('toUid', isEqualTo: Backend.uid)
        .orderBy('updatedAt', descending: true)
        .limit(20)
        .get()
        .timeout(const Duration(seconds: 12));
    return found.docs.where((d) => d.data()['status'] == 'pending').length;
  } catch (_) {
    return null;
  }
}
