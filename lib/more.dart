import 'package:flutter/material.dart';
import 'db.dart';

const extraFields = {
'projects': ['name', 'location', 'property_type', 'available', 'price', 'size', 'description', 'status'],
'visits': ['phone', 'customer', 'project', 'location', 'assigned', 'status', 'feedback'],
'templates': ['name', 'body'],
};

class Records extends StatefulWidget {
final String table, title;
const Records(this.table, this.title, {super.key});
@override
State<Records> createState() => _RecordsState();
}

class _RecordsState extends State<Records> {
List<Map<String, Object?>> rows = [];

@override
void initState() {
super.initState();
load();
}

Future<void> load() async {
final r = await (await db()).query(widget.table, orderBy: 'id DESC');
if (mounted) setState(() => rows = r);
}

Future<void> edit(Map<String, Object?>? row) async {
final keys = extraFields[widget.table]!;
final c = {for (final k in keys) k: TextEditingController(text: '${row?[k] ?? (k == 'status' && widget.table == 'visits' ? 'Scheduled' : '')}')};
final res = await showDialog<String>(context: context, builder: (x) => AlertDialog(
content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
for (final k in keys) TextField(controller: c[k], maxLines: null, decoration: InputDecoration(labelText: k == 'body' ? 'Message ({name} likh sakte hain)' : k.replaceAll('_', ' '))),
])),
actions: [
if (row != null) TextButton(onPressed: () => Navigator.pop(x, 'delete'), child: const Text('Delete')),
TextButton(onPressed: () => Navigator.pop(x), child: const Text('Cancel')),
FilledButton(onPressed: () => Navigator.pop(x, 'save'), child: const Text('Save')),
],
));
if (res == null || !mounted) return;
final d = await db();
if (res == 'delete') {
await d.delete(widget.table, where: 'id=?', whereArgs: [row!['id']]);
return load();
}
final v = <String, Object?>{for (final k in keys) k: c[k]!.text.trim()};
if (widget.table == 'visits') {
final lead = await d.query('leads', where: 'phone=?', whereArgs: [norm('${v['phone']}')]);
if (!mounted) return;
if (lead.isEmpty) {
ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Pehle is number ki lead banayein')));
return;
}
if (row == null) {
final now = DateTime.now();
final day = await showDatePicker(context: context, firstDate: now, lastDate: DateTime(now.year + 2), initialDate: now);
if (day == null || !mounted) return;
final time = await showTimePicker(context: context, initialTime: const TimeOfDay(hour: 11, minute: 0));
if (time == null) return;
final at = DateTime(day.year, day.month, day.day, time.hour, time.minute).toIso8601String();
v['at'] = at;
v['customer'] = lead.first['name'];
await d.insert('reminders', {'lead_id': lead.first['id'], 'at': at, 'type': 'Site visit'});
await d.update('leads', {'status': 'Site Visit Scheduled'}, where: 'id=?', whereArgs: [lead.first['id']]);
}
}
if (row == null) {
await d.insert(widget.table, v);
} else {
await d.update(widget.table, v, where: 'id=?', whereArgs: [row['id']]);
}
await load();
}

@override
Widget build(BuildContext context) => Scaffold(
appBar: AppBar(title: Text(widget.title)),
floatingActionButton: FloatingActionButton(onPressed: () => edit(null), child: const Icon(Icons.add)),
body: ListView(children: [
for (final r in rows) ListTile(
onTap: () => edit(r),
title: Text('${r['name'] ?? r['customer']}'),
subtitle: Text(widget.table == 'templates' ? '${r['body']}' : widget.table == 'visits' ? '${r['project']} | ${r['status']} | ${'${r['at']}'.split('.').first.replaceAll('T', ' ')}' : '${r['location']} | ${r['price']} | ${r['status']}'),
),
]),
);
}

class Reports extends StatelessWidget {
final List<Map<String, Object?>> leads;
const Reports(this.leads, {super.key});

List<Widget> group(String title, String key) {
final n = <String, int>{};
for (final l in leads) {
final k = '${l[key] ?? ''}'.isEmpty ? 'Blank' : '${l[key]}';
n[k] = (n[k] ?? 0) + 1;
}
return [
Padding(padding: const EdgeInsets.only(top: 20), child: Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold))),
for (final e in n.entries) ...[Text('${e.key}: ${e.value}'), LinearProgressIndicator(value: e.value / leads.length, minHeight: 8)],
];
}

int since(int days) {
final now = DateTime.now();
final from = DateTime(now.year, now.month, now.day - days + 1);
return leads.where((l) => DateTime.tryParse('${l['created']}')?.isAfter(from) ?? false).length;
}

@override
Widget build(BuildContext context) => Scaffold(
appBar: AppBar(title: const Text('Reports')),
body: ListView(padding: const EdgeInsets.all(16), children: [
Text('Total: ${leads.length}\nAaj nayi: ${since(1)}\n7 din: ${since(7)}\n30 din: ${since(30)}', style: const TextStyle(fontSize: 18)),
...group('Status', 'status'),
...group('Priority', 'priority'),
...group('Source', 'source'),
...group('Project', 'project'),
]),
);
}
