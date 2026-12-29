import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

class Item {
  final String name, color, place, date;
  final bool lost;
  Item(this.name, this.color, this.place, this.date, this.lost);
}

class Db {
  static Future<Database>? _db;

  static Future<Database> get _open => _db ??= () async {
        return openDatabase(
          join(await getDatabasesPath(), 'lostfound.db'),
          version: 1,
          onCreate: (db, _) async {
            await db.execute('CREATE TABLE objets(id INTEGER PRIMARY KEY AUTOINCREMENT, nom TEXT NOT NULL, couleur TEXT NOT NULL, lieu TEXT NOT NULL, date TEXT NOT NULL, perdu INTEGER NOT NULL)');
            await db.execute('CREATE TABLE notifications(id INTEGER PRIMARY KEY AUTOINCREMENT, message TEXT)');
            // Vue : objet perdu et objet trouvé de même nom et couleur
            await db.execute('''CREATE VIEW correspondances AS SELECT p.id AS perdu_id, t.id AS trouve_id, p.nom AS nom, t.lieu AS lieu
              FROM objets p JOIN objets t ON p.perdu=1 AND t.perdu=0
              AND lower(trim(p.nom))=lower(trim(t.nom)) AND lower(trim(p.couleur))=lower(trim(t.couleur))''');
            // Trigger : notification automatique
            await db.execute('''CREATE TRIGGER notifier AFTER INSERT ON objets BEGIN
              INSERT INTO notifications(message) SELECT 'Correspondance : ' || nom || ' (trouvé à ' || lieu || ')'
              FROM correspondances WHERE perdu_id=NEW.id OR trouve_id=NEW.id; END''');
          },
        );
      }();

  static Future<void> add(Item i) async {
    await (await _open).insert('objets', {
      'nom': i.name, 'couleur': i.color, 'lieu': i.place, 'date': i.date, 'perdu': i.lost ? 1 : 0,
    });
  }

  static Future<List<Item>> search(String q) async {
    final rows = await (await _open).rawQuery(
      'SELECT * FROM objets WHERE nom LIKE ?1 OR couleur LIKE ?1 OR lieu LIKE ?1 OR date LIKE ?1 ORDER BY id DESC',
      ['%${q.trim()}%'],
    );
    return [
      for (final r in rows)
        Item(r['nom'] as String, r['couleur'] as String, r['lieu'] as String, r['date'] as String, r['perdu'] == 1)
    ];
  }

  static Future<List<String>> notifications() async {
    final rows = await (await _open).query('notifications', orderBy: 'id DESC');
    return [for (final r in rows) r['message'] as String];
  }
}
