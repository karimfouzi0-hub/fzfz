import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'db.dart';

const navy = Color(0xFF0B3C91);
const blue = Color(0xFF2586F5);
const green = Color(0xFF43A047);
const purple = Color(0xFF7E57C2);
const orange = Color(0xFFF57C00);

void main() => runApp(MaterialApp(
      title: 'Smart Lost & Found',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: navy, scaffoldBackgroundColor: const Color(0xFFF2F7FF)),
      home: const App(),
    ));

class App extends StatefulWidget {
  const App({super.key});
  @override
  State<App> createState() => _AppState();
}

class _AppState extends State<App> {
  String screen = 'home';
  void go(String s) => setState(() => screen = s);

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: screen == 'home',
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) go('home');
      },
      child: Scaffold(
        body: SafeArea(
          child: switch (screen) {
            'home' => Home(go: go),
            'lost' || 'found' => Declare(key: ValueKey(screen), lost: screen == 'lost', done: () => go('home')),
            'search' => const Search(key: ValueKey('search'), map: false),
            'map' => const Search(key: ValueKey('map'), map: true),
            _ => const Notifications(),
          },
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: screen == 'notifs' ? 1 : 0,
          onDestinationSelected: (i) => go(i == 0 ? 'home' : 'notifs'),
          destinations: const [
            NavigationDestination(icon: Text('🏠', style: TextStyle(fontSize: 20)), label: 'Accueil'),
            NavigationDestination(icon: Text('🔔', style: TextStyle(fontSize: 20)), label: 'Notifications'),
          ],
        ),
      ),
    );
  }
}

class Home extends StatelessWidget {
  final void Function(String) go;
  const Home({super.key, required this.go});

  Widget tile(String icon, String label, Color color, String target) => Expanded(
        child: SizedBox(
          height: 120,
          child: Card(
            color: color,
            child: InkWell(
              onTap: () => go(target),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Text(icon, style: const TextStyle(fontSize: 34)),
                Text(label, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
              ]),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    const white = TextStyle(color: Colors.white);
    return ListView(children: [
      Container(
        padding: const EdgeInsets.all(28),
        decoration: const BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [navy, blue]),
          borderRadius: BorderRadius.vertical(bottom: Radius.circular(32)),
        ),
        child: const Column(children: [
          Text('🔍', style: TextStyle(fontSize: 44)),
          Text('Smart Lost & Found', style: TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.bold)),
          Text('Trouvez, déclarez, retrouvez', style: white),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.all(12),
        child: Column(children: [
          Row(children: [
            tile('😟', 'Déclarer un objet perdu', blue, 'lost'),
            tile('🎁', 'Déclarer un objet trouvé', green, 'found'),
          ]),
          Row(children: [
            tile('🔎', 'Rechercher un objet', purple, 'search'),
            tile('📍', 'Voir sur la carte', orange, 'map'),
          ]),
        ]),
      ),
      const Padding(
        padding: EdgeInsets.symmetric(horizontal: 16),
        child: Text('Mes annonces', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
      ),
      FutureBuilder(
        future: Db.search(''),
        builder: (context, snap) {
          final items = snap.data;
          if (items == null) return const SizedBox();
          if (items.isEmpty) {
            return const Padding(padding: EdgeInsets.all(16), child: Text('Aucune annonce. Déclarez un objet pour commencer.'));
          }
          return Column(children: [for (final i in items) ItemCard(i)]);
        },
      ),
    ]);
  }
}

class ItemCard extends StatelessWidget {
  final Item i;
  final bool map;
  const ItemCard(this.i, {super.key, this.map = false});

  Future<void> openMap(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    var ok = false;
    try {
      ok = await launchUrl(Uri.parse('geo:0,0?q=${Uri.encodeComponent(i.place)}'), mode: LaunchMode.externalApplication);
    } catch (_) {}
    if (!ok) messenger.showSnackBar(const SnackBar(content: Text('Aucune application de cartes')));
  }

  @override
  Widget build(BuildContext context) => Card(
        color: Colors.white,
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: ListTile(
          title: Text('${i.name} (${i.color})'),
          subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(i.lost ? 'Perdu' : 'Trouvé', style: TextStyle(color: i.lost ? blue : green, fontWeight: FontWeight.bold)),
            Text('${i.place}, ${i.date}'),
            if (map) TextButton(onPressed: () => openMap(context), child: const Text('Ouvrir dans Maps')),
          ]),
        ),
      );
}

class Declare extends StatefulWidget {
  final bool lost;
  final VoidCallback done;
  const Declare({super.key, required this.lost, required this.done});
  @override
  State<Declare> createState() => _DeclareState();
}

class _DeclareState extends State<Declare> {
  static const labels = ['Objet (ex : sac à dos)', 'Couleur', 'Lieu', 'Date (JJ/MM/AAAA)'];
  final fields = List.generate(4, (_) => TextEditingController());
  bool saving = false;

  @override
  void dispose() {
    for (final f in fields) {
      f.dispose();
    }
    super.dispose();
  }

  Future<void> publish() async {
    setState(() => saving = true);
    final v = [for (final f in fields) f.text.trim()];
    await Db.add(Item(v[0], v[1], v[2], v[3], widget.lost));
    if (mounted) widget.done();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.lost ? blue : green;
    final ready = !saving && fields.every((f) => f.text.trim().isNotEmpty);
    return ListView(padding: const EdgeInsets.all(16), children: [
      Text(widget.lost ? 'Objet perdu' : 'Objet trouvé', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: color)),
      for (var n = 0; n < labels.length; n++)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: TextField(
            controller: fields[n],
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(labelText: labels[n], border: const OutlineInputBorder()),
          ),
        ),
      const SizedBox(height: 16),
      FilledButton(
        style: FilledButton.styleFrom(backgroundColor: color),
        onPressed: ready ? publish : null,
        child: const Text('Publier l’annonce'),
      ),
    ]);
  }
}

class Search extends StatefulWidget {
  final bool map;
  const Search({super.key, required this.map});
  @override
  State<Search> createState() => _SearchState();
}

class _SearchState extends State<Search> {
  Future<List<Item>> results = Db.search('');

  @override
  Widget build(BuildContext context) => Column(children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: TextField(
            onChanged: (q) => setState(() {
              results = Db.search(q);
            }),
            decoration: const InputDecoration(labelText: 'Nom, couleur, lieu ou date', border: OutlineInputBorder()),
          ),
        ),
        Expanded(
          child: FutureBuilder(
            future: results,
            builder: (context, snap) {
              final list = snap.data;
              if (list == null) return const SizedBox();
              if (list.isEmpty) return const Text('Aucun objet trouvé.');
              return ListView(children: [for (final i in list) ItemCard(i, map: widget.map)]);
            },
          ),
        ),
      ]);
}

class Notifications extends StatelessWidget {
  const Notifications({super.key});

  @override
  Widget build(BuildContext context) => FutureBuilder(
        future: Db.notifications(),
        builder: (context, snap) {
          final list = snap.data;
          if (list == null) return const SizedBox();
          if (list.isEmpty) return const Center(child: Text('Aucune correspondance pour le moment.'));
          return ListView(padding: const EdgeInsets.all(16), children: [
            for (final m in list) Card(child: ListTile(title: Text('🔔 $m'))),
          ]);
        },
      );
}
