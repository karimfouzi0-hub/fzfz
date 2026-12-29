import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'db.dart';

const navy = Color(0xFF0B3C91);
const blue = Color(0xFF2586F5);
const green = Color(0xFF2E9E5B);
const categories = {'Sac': '🎒', 'Téléphone': '📱', 'Clés': '🔑', 'Documents': '📄', 'Bijoux': '💍', 'Autre': '📦'};

void main() => runApp(MaterialApp(
      title: 'Smart Lost & Found',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: navy, scaffoldBackgroundColor: const Color(0xFFF4F7FC)),
      home: const App(),
    ));

Future<void> push(BuildContext c, Widget page) => Navigator.push(c, MaterialPageRoute(builder: (_) => page));

class App extends StatefulWidget {
  const App({super.key});
  @override
  State<App> createState() => _AppState();
}

class _AppState extends State<App> {
  int tab = 0, version = 0;
  void refresh() => setState(() => version++);

  Future<void> open(Widget page) async {
    await push(context, page);
    refresh();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: KeyedSubtree(
            key: ValueKey('$tab-$version'),
            child: switch (tab) { 0 => home(), 1 => Search(open: open), _ => matches() },
          ),
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: tab,
          onDestinationSelected: (i) => setState(() => tab = i),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.home_rounded), label: 'Accueil'),
            NavigationDestination(icon: Icon(Icons.search_rounded), label: 'Recherche'),
            NavigationDestination(icon: Icon(Icons.notifications_rounded), label: 'Notifications'),
          ],
        ),
      );

  Widget action(String label, IconData icon, Color color, bool lost) => Expanded(
        child: FilledButton(
          style: FilledButton.styleFrom(
              backgroundColor: color,
              padding: const EdgeInsets.symmetric(vertical: 18),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18))),
          onPressed: () => open(Declare(lost: lost)),
          child: Column(children: [Icon(icon, size: 32), const SizedBox(height: 6), Text(label)]),
        ),
      );

  Widget home() => ListView(padding: const EdgeInsets.all(16), children: [
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [navy, blue]), borderRadius: BorderRadius.circular(24)),
          child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Smart Lost & Found', style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold)),
            Text('Trouvez, déclarez, retrouvez', style: TextStyle(color: Colors.white70)),
          ]),
        ),
        const SizedBox(height: 12),
        Row(children: [
          action('J’ai perdu', Icons.search_off_rounded, blue, true),
          const SizedBox(width: 12),
          action('J’ai trouvé', Icons.volunteer_activism_rounded, green, false),
        ]),
        const SizedBox(height: 20),
        const Text('Annonces récentes', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        FutureBuilder(
          future: Db.search(''),
          builder: (_, s) => Column(children: [
            if (s.data?.isEmpty ?? false) const Padding(padding: EdgeInsets.all(24), child: Text('Aucune annonce.')),
            for (final i in s.data ?? <Item>[]) ItemCard(i, open: open),
          ]),
        ),
      ]);

  Widget matches() => FutureBuilder(
        future: Db.matches(),
        builder: (_, s) => ListView(padding: const EdgeInsets.all(16), children: [
          if (s.data?.isEmpty ?? false) const Text('Aucune correspondance pour le moment.'),
          for (final (lost, found) in s.data ?? <(Item, Item)>[]) ...[
            Text('🔔 Correspondance : ${lost['nom']} (${lost['couleur']})', style: const TextStyle(fontWeight: FontWeight.bold)),
            ItemCard(lost, open: open),
            ItemCard(found, open: open),
            const Divider(),
          ],
        ]),
      );
}

class ItemCard extends StatelessWidget {
  final Item i;
  final Future<void> Function(Widget) open;
  const ItemCard(this.i, {super.key, required this.open});
  @override
  Widget build(BuildContext context) => Card(
        color: Colors.white,
        margin: const EdgeInsets.symmetric(vertical: 6),
        child: ListTile(
          onTap: () => open(Details(i)),
          leading: CircleAvatar(child: Text(categories[i['categorie']] ?? '📦')),
          title: Text('${i['nom']} ${i['couleur']}', style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text('${i['lieu']} • ${i['date']}'),
          trailing: Text(i.done ? 'Rendu ✅' : i.lost ? 'Perdu' : 'Trouvé',
              style: TextStyle(color: i.lost ? blue : green, fontWeight: FontWeight.bold)),
        ),
      );
}

class Details extends StatelessWidget {
  final Item i;
  const Details(this.i, {super.key});

  Future<void> launch(BuildContext context, Uri uri) async {
    final messenger = ScaffoldMessenger.of(context);
    var ok = false;
    try {
      ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
    if (!ok) messenger.showSnackBar(const SnackBar(content: Text('Aucune application disponible')));
  }

  @override
  Widget build(BuildContext context) {
    const labels = {'categorie': 'Catégorie', 'couleur': 'Couleur', 'lieu': 'Lieu', 'date': 'Date', 'personne': 'Contact', 'tel': 'Téléphone', 'details': 'Description'};
    final phone = i['tel'].replaceAll(RegExp(r'[^0-9+]'), '');
    var intl = phone.replaceAll('+', '');
    if (phone.startsWith('0')) intl = '213${phone.substring(1)}';
    final message = 'Bonjour, je vous contacte à propos de l’objet : ${i['nom']} ${i['couleur']}.';
    final text = Uri.encodeComponent(message);
    return Scaffold(
      appBar: AppBar(title: Text(i['nom']), actions: [
        IconButton(
          icon: const Icon(Icons.delete_outline),
          onPressed: () async {
            final yes = await showDialog<bool>(
              context: context,
              builder: (c) => AlertDialog(title: const Text('Supprimer cette annonce ?'), actions: [
                TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Non')),
                TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Oui')),
              ]),
            );
            if (yes != true) return;
            await Db.delete(i.id);
            if (context.mounted) Navigator.pop(context);
          },
        ),
      ]),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Text(categories[i['categorie']] ?? '📦', textAlign: TextAlign.center, style: const TextStyle(fontSize: 64)),
        for (final e in labels.entries)
          if (i[e.key].isNotEmpty) ListTile(title: Text(e.value), subtitle: Text(i[e.key], style: const TextStyle(fontSize: 17))),
        FilledButton.icon(
            onPressed: () => launch(context, Uri.parse('https://wa.me/$intl?text=$text')),
            style: FilledButton.styleFrom(backgroundColor: green),
            icon: const Icon(Icons.chat), label: const Text('WhatsApp')),
        FilledButton.tonalIcon(
            onPressed: () => launch(context, Uri.parse('sms:$phone${Theme.of(context).platform == TargetPlatform.iOS ? '&' : '?'}body=$text')),
            icon: const Icon(Icons.sms), label: const Text('SMS')),
        OutlinedButton.icon(
            onPressed: () => launch(context, Uri.parse('tel:$phone')),
            icon: const Icon(Icons.call), label: const Text('Appeler')),
        OutlinedButton.icon(
            onPressed: () => launch(context, Uri.parse('${Theme.of(context).platform == TargetPlatform.iOS ? 'https://maps.apple.com/?q=' : 'geo:0,0?q='}${Uri.encodeComponent(i['lieu'])}')),
            icon: const Icon(Icons.map), label: const Text('Voir sur la carte')),
        if (!i.done)
          TextButton(
              onPressed: () async {
                await Db.markDone(i.id);
                if (context.mounted) Navigator.pop(context);
              },
              child: const Text('Marquer comme rendu ✅')),
      ]),
    );
  }
}

class Declare extends StatefulWidget {
  final bool lost;
  const Declare({super.key, required this.lost});
  @override
  State<Declare> createState() => _DeclareState();
}

class _DeclareState extends State<Declare> {
  static const labels = {'nom': 'Objet (ex : sac)', 'couleur': 'Couleur (ex : noir)', 'lieu': 'Lieu', 'date': 'Date', 'personne': 'Votre nom', 'tel': 'Téléphone', 'details': 'Description (facultatif)'};
  final form = GlobalKey<FormState>();
  final fields = {for (final k in labels.keys) k: TextEditingController()};
  String category = 'Sac';
  bool saving = false;

  Future<void> pickDate() async {
    final d = await showDatePicker(context: context, initialDate: DateTime.now(), firstDate: DateTime(2020), lastDate: DateTime.now());
    if (d != null) fields['date']!.text = '${d.day}/${d.month}/${d.year}';
  }

  Future<void> publish() async {
    if (saving || !form.currentState!.validate()) return;
    saving = true;
    await Db.add({for (final e in fields.entries) e.key: e.value.text.trim(), 'categorie': category}, widget.lost);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(widget.lost ? 'Objet perdu' : 'Objet trouvé')),
        body: Form(
          key: form,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(children: [
              Wrap(spacing: 8, children: [
                for (final c in categories.entries)
                  ChoiceChip(label: Text('${c.value} ${c.key}'), selected: category == c.key, onSelected: (_) => setState(() => category = c.key)),
              ]),
              for (final e in labels.entries)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: TextFormField(
                    controller: fields[e.key],
                    readOnly: e.key == 'date',
                    onTap: e.key == 'date' ? pickDate : null,
                    keyboardType: e.key == 'tel' ? TextInputType.phone : null,
                    maxLines: e.key == 'details' ? 3 : 1,
                    decoration: InputDecoration(labelText: e.value, filled: true, fillColor: Colors.white, border: OutlineInputBorder(borderRadius: BorderRadius.circular(14))),
                    validator: (v) => e.key != 'details' && (v ?? '').trim().isEmpty ? 'Champ obligatoire' : null,
                  ),
                ),
              const SizedBox(height: 16),
              SizedBox(width: double.infinity, child: FilledButton(onPressed: publish, child: const Text('Publier l’annonce'))),
            ]),
          ),
        ),
      );
}

class Search extends StatefulWidget {
  final Future<void> Function(Widget) open;
  const Search({super.key, required this.open});
  @override
  State<Search> createState() => _SearchState();
}

class _SearchState extends State<Search> {
  String q = '';
  bool? lost;

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(16), children: [
        SearchBar(hintText: 'Ex : sac noir', leading: const Icon(Icons.search), onChanged: (v) => setState(() => q = v)),
        const SizedBox(height: 8),
        Wrap(spacing: 8, children: [
          for (final (label, value) in [('Tous', null), ('Perdus', true), ('Trouvés', false)])
            ChoiceChip(label: Text(label), selected: lost == value, onSelected: (_) => setState(() => lost = value)),
        ]),
        FutureBuilder(
          future: Db.search(q, lost: lost),
          builder: (_, s) => Column(children: [
            if (s.data?.isEmpty ?? false) const Padding(padding: EdgeInsets.all(24), child: Text('Aucun objet trouvé.')),
            for (final i in s.data ?? <Item>[]) ItemCard(i, open: widget.open),
          ]),
        ),
      ]);
}
