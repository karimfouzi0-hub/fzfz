import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

const fieldsSql = ['nom', 'couleur', 'categorie', 'lieu', 'date', 'personne', 'tel', 'details'];

class Item {
  final int id;
  final Map<String, String> data;
  final bool lost, done;
  Item(this.id, this.data, this.lost, [this.done = false]);
  String operator [](String k) => data[k] ?? '';
  factory Item.from(Map<String, Object?> r) => Item(r['id'] as int,
      {for (final f in fieldsSql) f: r[f] as String}, r['perdu'] == 1, r['rendu'] == 1);
}

class Db {
  static Future<Database>? _db;
  static Future<Database> get _open => _db ??= () async {
        return openDatabase(join(await getDatabasesPath(), 'lostfound2.db'), version: 1, onCreate: (db, _) async {
          await db.execute('CREATE TABLE objets(id INTEGER PRIMARY KEY AUTOINCREMENT, ${fieldsSql.map((f) => '$f TEXT NOT NULL').join(', ')}, perdu INTEGER NOT NULL, rendu INTEGER NOT NULL DEFAULT 0)');
          await db.execute('CREATE TABLE notifications(id INTEGER PRIMARY KEY AUTOINCREMENT, perdu_id INTEGER, trouve_id INTEGER)');
          await db.execute('''CREATE VIEW correspondances AS SELECT p.id AS perdu_id, t.id AS trouve_id
            FROM objets p JOIN objets t ON p.perdu=1 AND t.perdu=0
            AND lower(trim(p.nom))=lower(trim(t.nom)) AND lower(trim(p.couleur))=lower(trim(t.couleur))''');
          await db.execute('''CREATE TRIGGER notifier AFTER INSERT ON objets BEGIN
            INSERT INTO notifications(perdu_id, trouve_id) SELECT perdu_id, trouve_id
            FROM correspondances WHERE perdu_id=NEW.id OR trouve_id=NEW.id; END''');
        });
      }();

  static Future<void> add(Map<String, String> data, bool lost) async {
    await (await _open).insert('objets', {...data, 'perdu': lost ? 1 : 0});
  }

  // Chaque mot doit être trouvé : « sac noir » = sac ET noir
  static Future<List<Item>> search(String q, {bool? lost}) async {
    final where = <String>[];
    final args = <Object>[];
    for (final word in q.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty)) {
      where.add('(${fieldsSql.map((f) => '$f LIKE ?').join(' OR ')})');
      args.addAll(List.filled(fieldsSql.length, '%$word%'));
    }
    if (lost != null) where.add('perdu=${lost ? 1 : 0}');
    final rows = await (await _open).query('objets',
        where: where.isEmpty ? null : where.join(' AND '), whereArgs: args, orderBy: 'id DESC');
    return rows.map(Item.from).toList();
  }

  static Future<List<(Item, Item)>> matches() async {
    final db = await _open;
    final rows = await db.query('notifications', orderBy: 'id DESC');
    final all = {for (final i in await search('')) i.id: i};
    return [
      for (final r in rows)
        if (all[r['perdu_id']] != null && all[r['trouve_id']] != null)
          (all[r['perdu_id']]!, all[r['trouve_id']]!)
    ];
  }

  static Future<void> markDone(int id) async {
    await (await _open).update('objets', {'rendu': 1}, where: 'id=?', whereArgs: [id]);
  }

  static Future<void> delete(int id) async {
    await (await _open).delete('objets', where: 'id=?', whereArgs: [id]);
  }
}
