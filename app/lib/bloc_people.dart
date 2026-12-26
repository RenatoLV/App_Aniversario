import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'backend.dart';

class BlocPeople {
  static CollectionReference<Map<String, dynamic>> get directory =>
      Backend.db.collection('user_directory');
  static CollectionReference<Map<String, dynamic>> get requests =>
      Backend.db.collection('bloc_requests');
  static Future<QuerySnapshot<Map<String, dynamic>>> people(String prefix) {
    var query = directory.orderBy('nameKey');
    final key = prefix.toLowerCase().trim();
    if (key.isNotEmpty) query = query.startAt([key]).endAt(['$key\uf8ff']);
    return query.limit(30).get();
  }

  static Future<void> request(String target) async {
    if (target == Backend.uid || Backend.uid == null) return;
    const online = GetOptions(source: Source.server);
    final member = await Backend.membership(options: online);
    if (member == null) throw AccessFailure.denied;
    final id = '${target}_${Backend.uid}';
    final previous = await requests
        .where('fromUid', isEqualTo: Backend.uid)
        .where(FieldPath.documentId, isEqualTo: id)
        .limit(1)
        .get(online);
    final existing = previous.docs.where((d) => d.id == id);
    if (existing.isNotEmpty) {
      if (existing.first.data()['status'] != 'rejected') return;
      await requests.doc(id).update({
        'status': 'pending',
        'spaceId': null,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      return;
    }
    await requests.doc(id).set({
      'fromUid': Backend.uid,
      'toUid': target,
      'name': member['nickname'] ?? 'Jugador',
      'status': 'pending',
      'spaceId': null,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  static Stream<QuerySnapshot<Map<String, dynamic>>> history({
    required bool incoming,
    required int limit,
  }) => requests
      .where(incoming ? 'toUid' : 'fromUid', isEqualTo: Backend.uid)
      .orderBy('updatedAt', descending: true)
      .limit(limit)
      .snapshots();

  static Future<void> respond(String id, bool accept) async {
    String? room;
    if (accept) {
      room = Backend.space;
      if (room == null ||
          (await Backend.db
                      .collection('spaces')
                      .doc(room)
                      .get(const GetOptions(source: Source.server)))
                  .data()?['owner'] !=
              Backend.uid) {
        throw StateError(
          'Solo el dueño puede aceptar solicitudes para este bloc.',
        );
      }
    }
    await requests.doc(id).update({
      'status': accept ? 'accepted' : 'rejected',
      'spaceId': room,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }
}

/// Busca jugadores una vez por texto, tras una pausa al escribir. Conserva la
/// lista anterior mientras llega la nueva y no repite la consulta al redibujar.
class PeopleSearch extends StatefulWidget {
  const PeopleSearch({
    super.key,
    required this.query,
    required this.builder,
    this.search = BlocPeople.people,
  });
  final String query;
  final Future<QuerySnapshot<Map<String, dynamic>>> Function(String) search;
  final AsyncWidgetBuilder<QuerySnapshot<Map<String, dynamic>>> builder;

  @override
  State<PeopleSearch> createState() => _PeopleSearchState();
}

class _PeopleSearchState extends State<PeopleSearch> {
  Timer? _pause, _limit;
  int _request = 0;
  AsyncSnapshot<QuerySnapshot<Map<String, dynamic>>> _result =
      const AsyncSnapshot.waiting();

  static String _key(String text) => text.toLowerCase().trim();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(PeopleSearch old) {
    super.didUpdateWidget(old);
    if (_key(old.query) == _key(widget.query)) return;
    _pause?.cancel();
    _pause = Timer(const Duration(milliseconds: 300), _load);
  }

  Future<void> _load() async {
    final request = ++_request;
    void show(AsyncSnapshot<QuerySnapshot<Map<String, dynamic>>> next) {
      if (!mounted || request != _request) return;
      _limit?.cancel();
      setState(() => _result = next);
    }

    _limit?.cancel();
    _limit = Timer(
      const Duration(seconds: 12),
      () => show(
        AsyncSnapshot.withError(
          ConnectionState.done,
          TimeoutException('Búsqueda sin respuesta'),
        ),
      ),
    );
    try {
      final people = await widget.search(widget.query);
      show(AsyncSnapshot.withData(ConnectionState.done, people));
    } catch (error) {
      show(AsyncSnapshot.withError(ConnectionState.done, error));
    }
  }

  @override
  void dispose() {
    _pause?.cancel();
    _limit?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _result);
}

class BlocPeopleSheet extends StatefulWidget {
  final Future<void> Function() onCode;
  const BlocPeopleSheet({super.key, required this.onCode});
  @override
  State<BlocPeopleSheet> createState() => _BlocPeopleSheetState();
}

class _BlocPeopleSheetState extends State<BlocPeopleSheet> {
  String search = '', message = '';
  static const _pageSize = 30;
  final _limits = {true: _pageSize, false: _pageSize};
  late final _history = {
    for (final incoming in [true, false])
      incoming: BlocPeople.history(incoming: incoming, limit: _pageSize + 1),
  };
  final _profiles = <String, Stream<DocumentSnapshot<Map<String, dynamic>>>>{};
  void _loadOlder(bool incoming) {
    setState(() {
      final limit = _limits[incoming]! + _pageSize;
      _limits[incoming] = limit;
      _history[incoming] = BlocPeople.history(
        incoming: incoming,
        limit: limit + 1,
      );
    });
  }

  int _attempt = 0;

  Widget _failed(String text, VoidCallback retry) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Text(text, textAlign: TextAlign.center),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48)),
            onPressed: retry,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Reintentar'),
          ),
        ],
      ),
    ),
  );

  bool busy = false;
  Future<void> act(
    String operation,
    Future<void> Function() task,
    String success,
  ) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await task();
      if (mounted) setState(() => message = success);
    } catch (e) {
      final failure = Backend.loginErrorMessage(e, operation: operation);
      if (mounted) setState(() => message = failure);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SizedBox(
      height: MediaQuery.sizeOf(context).height * .83,
      child: Padding(
        // The keyboard must not cover the list that is being searched.
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: DefaultTabController(
          length: 3,
          child: LayoutBuilder(
            builder: (context, bounds) => Column(
              children: [
                ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: bounds.maxHeight / 3),
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Padding(
                          padding: EdgeInsets.all(16),
                          child: Text(
                            'Compartir nuestro bloc',
                            style: TextStyle(
                              fontSize: 23,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 20),
                          child: Text(
                            'Busca por nombre. Envía una solicitud y entra cuando el dueño la acepte.',
                            textAlign: TextAlign.center,
                          ),
                        ),
                        if (message.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.all(10),
                            child: Text(message),
                          ),
                      ],
                    ),
                  ),
                ),
                TabBar(
                  isScrollable:
                      bounds.maxWidth /
                          MediaQuery.textScalerOf(context).scale(1) <
                      300,
                  tabs: const [
                    Tab(text: 'Personas'),
                    Tab(text: 'Recibidas'),
                    Tab(text: 'Enviadas'),
                  ],
                ),
                Expanded(
                  child: TabBarView(
                    children: [
                      Column(
                        children: [
                          Padding(
                            padding: const EdgeInsets.all(12),
                            child: TextField(
                              decoration: const InputDecoration(
                                prefixIcon: Icon(Icons.search),
                                hintText: 'Nombre en la app',
                                border: OutlineInputBorder(),
                              ),
                              onChanged: (s) => setState(() => search = s),
                            ),
                          ),
                          Expanded(
                            child: PeopleSearch(
                              key: ValueKey(_attempt),
                              query: search,
                              builder: (context, s) {
                                if (s.hasError) {
                                  return _failed(
                                    'No se pudo buscar. Revisa tu conexión.',
                                    () => setState(() => _attempt++),
                                  );
                                }
                                if (!s.hasData) {
                                  return const Center(
                                    child: CircularProgressIndicator(),
                                  );
                                }
                                final rows = s.data!.docs
                                    .where((d) => d.id != Backend.uid)
                                    .toList();
                                if (rows.isEmpty) {
                                  return const Center(
                                    child: Text(
                                      'No encontramos usuarios con ese nombre.',
                                    ),
                                  );
                                }
                                return ListView(
                                  children: [
                                    for (final d in rows)
                                      ListTile(
                                        leading: const CircleAvatar(
                                          child: Icon(Icons.person_outline),
                                        ),
                                        title: Text(d.data()['name'] as String),
                                        subtitle: Text(
                                          '#${d.id.substring(0, 6)} · Usuario de la app',
                                        ),
                                        trailing: TextButton(
                                          onPressed: busy
                                              ? null
                                              : () => act(
                                                  'solicitar-acceso',
                                                  () =>
                                                      BlocPeople.request(d.id),
                                                  'Solicitud enviada',
                                                ),
                                          child: const Text('Solicitar'),
                                        ),
                                      ),
                                  ],
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                      _requests(incoming: true),
                      _requests(incoming: false),
                    ],
                  ),
                ),
                TextButton.icon(
                  onPressed: busy ? null : widget.onCode,
                  icon: const Icon(Icons.key_outlined),
                  label: const Text(
                    'También puedes usar un código de invitación',
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
  Widget _requests({
    required bool incoming,
  }) => StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
    stream: _history[incoming],
    builder: (context, s) {
      if (s.hasError) {
        return _failed(
          'No se pudieron cargar las solicitudes.',
          () => setState(
            () => _history[incoming] = BlocPeople.history(
              incoming: incoming,
              limit: _limits[incoming]! + 1,
            ),
          ),
        );
      }
      if (!s.hasData) return const Center(child: CircularProgressIndicator());
      final rows = s.data!.docs;
      if (rows.isEmpty) {
        return const Center(child: Text('Todavía no hay solicitudes'));
      }
      return ListView(
        children: [
          for (final d in rows.take(_limits[incoming]!))
            Builder(
              builder: (context) {
                final data = d.data(), status = data['status'];
                return Card(
                  margin: const EdgeInsets.all(10),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (incoming)
                          Text('${data['name']} quiere unirse a tu bloc')
                        else
                          StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                            stream: _profiles.putIfAbsent(
                              data['toUid'] as String,
                              () => BlocPeople.directory
                                  .doc(data['toUid'] as String)
                                  .snapshots(),
                            ),
                            builder: (context, profile) => Text(
                              'Solicitud a ${profile.data?.data()?['name'] ?? 'otro usuario'}',
                            ),
                          ),
                        Text(
                          status == 'pending'
                              ? 'Pendiente'
                              : status == 'accepted'
                              ? 'Aceptada'
                              : 'Rechazada',
                          style: const TextStyle(fontSize: 12),
                        ),
                        if (incoming && status == 'pending')
                          Row(
                            children: [
                              TextButton(
                                onPressed: busy
                                    ? null
                                    : () => act(
                                        'rechazar-solicitud',
                                        () => BlocPeople.respond(d.id, false),
                                        'Solicitud rechazada',
                                      ),
                                child: const Text('Rechazar'),
                              ),
                              FilledButton(
                                onPressed: busy
                                    ? null
                                    : () => act(
                                        'aceptar-solicitud',
                                        () => BlocPeople.respond(d.id, true),
                                        'Acceso concedido',
                                      ),
                                child: const Text('Aceptar'),
                              ),
                            ],
                          ),
                        if (!incoming && status == 'accepted')
                          FilledButton.icon(
                            icon: const Icon(Icons.login),
                            label: const Text('Entrar a su bloc'),
                            onPressed: busy
                                ? null
                                : () async {
                                    await act(
                                      'unirse-al-bloc',
                                      () => Backend.joinSpace(
                                        data['spaceId'] as String,
                                      ),
                                      '',
                                    );
                                    // The card is rebuilt while joining: its
                                    // own context may be gone by now.
                                    if (mounted && message.isEmpty) {
                                      Navigator.pop(this.context, true);
                                    }
                                  },
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
          if (rows.length > _limits[incoming]!)
            TextButton(
              onPressed: () => _loadOlder(incoming),
              child: const Text('Ver solicitudes anteriores'),
            ),
        ],
      );
    },
  );
}
