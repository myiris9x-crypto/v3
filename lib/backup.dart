import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:csv/csv.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import 'db.dart';

const tables = ['leads', 'reminders', 'activities', 'projects', 'visits', 'templates'];

Future<File> autoFile(String n) async => File(join(await getDatabasesPath(), n));

Future<String> dump() async {
final d = await db();
return jsonEncode({'app': 'sukhman', for (final t in tables) t: await d.query(t)});
}

Future<void> autoBackup() async {
if ((await (await db()).query('leads', limit: 1)).isEmpty) return;
final f = await autoFile('auto.json');
final now = DateTime.now();
if (await f.exists() && DateUtilsSame(await f.lastModified(), now)) return;
await f.writeAsString(await dump());
}

bool DateUtilsSame(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

Future<bool> save(String name, String text) async =>
await FilePicker.platform.saveFile(fileName: name, bytes: Uint8List.fromList(utf8.encode(text))) != null;

String stamp() => DateTime.now().toIso8601String().substring(0, 16).replaceAll(':', '-');

Future<bool> backup() async => save('sukhman_backup_${stamp()}.json', await dump());

Future<String?> pick() async {
final r = await FilePicker.platform.pickFiles(withData: true);
final b = r?.files.single.bytes;
return b == null ? null : utf8.decode(b, allowMalformed: true);
}

Future<void> restore(String text) async {
final m = jsonDecode(text) as Map<String, dynamic>;
if (m['app'] != 'sukhman') throw const FormatException('Galat file');
await (await autoFile('before_restore.json')).writeAsString(await dump());
await (await db()).transaction((tx) async {
for (final t in tables) {
await tx.delete(t);
for (final row in (m[t] ?? []) as List) {
await tx.insert(t, Map<String, Object?>.from(row as Map));
}
}
});
}

Future<bool> exportCsv() async {
final rows = await allLeads();
if (rows.isEmpty) return false;
final data = [rows.first.keys.toList(), for (final r in rows) r.values.toList()];
return save('sukhman_leads_${stamp()}.csv', '\uFEFF${const ListToCsvConverter().convert(data)}');
}

Future<String> importCsv(String text) async {
final rows = const CsvToListConverter(eol: '\n', shouldParseNumbers: false).convert(text.replaceAll('\r\n', '\n').replaceAll('\uFEFF', ''));
if (rows.length < 2) return 'File khali hai';
final head = [for (final h in rows.first) '$h'.trim().toLowerCase()];
int col(List<String> names) => head.indexWhere(names.contains);
final map = {
'name': col(['name', 'customer name']),
'phone': col(['phone', 'mobile', 'mobile number', 'phone number']),
'location': col(['location', 'city', 'address']),
'project': col(['project', 'project name']),
'budget': col(['budget']),
'notes': col(['notes', 'remarks']),
'created': col(['date', 'date added', 'created']),
};
if (map['phone']! < 0) return 'Phone/Mobile column nahi mila';
var ok = 0, dup = 0, bad = 0;
final start = DateTime.now();
await (await db()).transaction((tx) async {
for (final r in rows.skip(1)) {
final v = <String, Object?>{for (final e in map.entries) if (e.value >= 0 && e.value < r.length) e.key: '${r[e.value]}'.trim()};
final phone = norm('${v['phone'] ?? ''}');
if (phone.length != 10) { bad++; continue; }
if ((await tx.query('leads', where: 'phone=?', whereArgs: [phone])).isNotEmpty) { dup++; continue; }
v['phone'] = phone;
v['name'] ??= phone;
v['source'] = 'Old';
v['status'] = 'Contact Pending';
v['priority'] = 'Warm';
v['created'] ??= start.toIso8601String();
final id = await tx.insert('leads', v);
final at = DateTime(start.year, start.month, start.day + 1 + ok ~/ 20, 11);
await tx.insert('reminders', {'lead_id': id, 'at': at.toIso8601String(), 'type': 'Old lead follow-up'});
ok++;
}
});
return 'Import: $ok, duplicate: $dup, galat number: $bad';
}
