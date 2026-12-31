import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

Database? _db;

Future<Database> db() async => _db ??= await openDatabase(
join(await getDatabasesPath(), 'sukhman.db'),
version: 2,
onUpgrade: (d, a, b) => extra(d),
onCreate: (d, v) async {
await d.execute('CREATE TABLE leads(id INTEGER PRIMARY KEY, name TEXT NOT NULL, phone TEXT NOT NULL UNIQUE, whatsapp TEXT, alt_phone TEXT, email TEXT, location TEXT, pref_location TEXT, project TEXT, property_type TEXT, budget TEXT, size TEXT, purpose TEXT, source TEXT, priority TEXT, status TEXT, requirements TEXT, notes TEXT, created TEXT, last_follow TEXT)');
await d.execute('CREATE TABLE reminders(id INTEGER PRIMARY KEY, lead_id INTEGER, at TEXT, type TEXT, done INTEGER DEFAULT 0)');
await d.execute('CREATE TABLE activities(id INTEGER PRIMARY KEY, lead_id INTEGER, at TEXT, note TEXT)');
await extra(d);
},
);

Future<List<Map<String, Object?>>> pending() async => (await db()).rawQuery(
'SELECT r.id rid, r.at, r.type, l.*, (SELECT note FROM activities a WHERE a.lead_id=l.id ORDER BY a.id DESC LIMIT 1) last_note FROM reminders r JOIN leads l ON l.id=r.lead_id WHERE r.done=0 ORDER BY r.at');

Future<void> extra(Database d) async {
await d.execute('CREATE TABLE projects(id INTEGER PRIMARY KEY, name TEXT, location TEXT, property_type TEXT, available TEXT, price TEXT, size TEXT, description TEXT, status TEXT)');
await d.execute('CREATE TABLE visits(id INTEGER PRIMARY KEY, phone TEXT, customer TEXT, project TEXT, location TEXT, assigned TEXT, status TEXT, feedback TEXT, at TEXT)');
await d.execute('CREATE TABLE templates(id INTEGER PRIMARY KEY, name TEXT, body TEXT)');
const t = {'New Property Inquiry': 'aapki property inquiry mili. Aapko kis area mein chahiye?', 'Follow-Up': 'pichli baat ke baare mein follow-up kar raha hoon.', 'Site Visit Confirmation': 'aapki site visit confirm karni thi.', 'Property Details': 'property ki details bhej raha hoon.', 'Budget Confirmation': 'aapka budget confirm karna tha.', 'Booking Follow-Up': 'booking ke baare mein baat karni thi.'};
for (final e in t.entries) {
await d.insert('templates', {'name': e.key, 'body': 'Namaste {name} ji, Sukhman Home se. ${e.value}'});
}
}

String norm(String p) {
var n = p.replaceAll(RegExp(r'\D'), '');
return n.length > 10 ? n.substring(n.length - 10) : n;
}

Future<List<Map<String, Object?>>> allLeads() async => (await db()).rawQuery(
'SELECT l.*, (SELECT MIN(at) FROM reminders r WHERE r.lead_id=l.id AND r.done=0) next FROM leads l ORDER BY next IS NULL, next');
