import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'backup.dart';
import 'db.dart';
import 'fb.dart';
import 'form.dart';
import 'more.dart';
import 'notify.dart';

Future<void> main() async {
WidgetsFlutterBinding.ensureInitialized();
await initNotify();
runApp(MaterialApp(
title: 'Sukhman CRM',
theme: ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF0B2E59), secondary: const Color(0xFF1B8A5A))),
home: const Home(),
));
}

class Home extends StatefulWidget {
const Home({super.key});
@override
State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
List<Map<String, Object?>> rows = [];
String search = '';
String filter = 'All';

@override
void initState() {
super.initState();
load().then((_) => sync(false));
}

Future<void> sync(bool show) async {
if (!show && '${(await fbConfig())['url'] ?? ''}'.isEmpty) return;
final result = await fbSync();
if (!mounted) return;
msg(result);
await load();
}

Future<void> fbSettings() async {
final cfg = await fbConfig();
final c = [TextEditingController(text: '${cfg['url'] ?? ''}'), TextEditingController(text: '${cfg['key'] ?? ''}')];
if (await ask(['leads.php ka URL (https)', 'Sync key'], c) == null) return;
await (await fbFile()).writeAsString(jsonEncode({'url': c[0].text.trim(), 'key': c[1].text.trim()}));
}

Future<void> load() async {
final r = await allLeads();
if (mounted) setState(() => rows = r);
await autoBackup();
await reschedule();
}

bool match(Map r, String f) {
final at = DateTime.tryParse('${r['next']}');
final now = DateTime.now();
if (f == 'Today') return at != null && DateUtils.isSameDay(at, now);
if (f == 'Overdue') return at != null && at.isBefore(now);
if (f == 'Hot') return r['priority'] == 'Hot' || r['priority'] == 'Urgent';
if (f == '7 din') {
final last = DateTime.tryParse('${r['last_follow'] ?? r['created']}');
return last != null && now.difference(last).inDays >= 7 && !['Converted / Sold', 'Lost Lead', 'Not Interested'].contains(r['status']);
}
if (f == 'Old') return r['source'] == 'Old';
if (f == 'Converted') return r['status'] == 'Converted / Sold';
return true;
}

Future<void> form(Map<String, Object?>? lead) async {
await Navigator.push(context, MaterialPageRoute(builder: (_) => LeadForm(lead: lead)));
await load();
}

Future<void> menu(String m) async {
if (m == 'Facebook sync') return sync(true);
if (m == 'Facebook settings') return fbSettings();
const pages = {'Projects': 'projects', 'Site visits': 'visits', 'WhatsApp templates': 'templates'};
if (pages.containsKey(m) || m == 'Reports') {
await Navigator.push(context, MaterialPageRoute(builder: (_) => m == 'Reports' ? Reports(rows) : Records(pages[m]!, m)));
return load();
}
try {
if (m == 'Backup save karein') {
if (await backup()) msg('Backup save ho gaya');
} else if (m == 'CSV export') {
if (await exportCsv()) msg('CSV save ho gayi');
} else if (m == 'CSV import') {
final t = await pick();
if (t != null) msg(await importCsv(t));
} else {
final auto = await autoFile('auto.json');
final t = m == 'Backup restore' ? await pick() : await auto.readAsString();
if (t == null || !mounted) return;
final yes = await showDialog<bool>(context: context, builder: (x) => AlertDialog(
title: const Text('Abhi ka data backup wale data se badal jayega. Restore karein?'),
actions: [
TextButton(onPressed: () => Navigator.pop(x, false), child: const Text('Nahi')),
TextButton(onPressed: () => Navigator.pop(x, true), child: const Text('Restore')),
],
));
if (yes != true) return;
await restore(t);
msg('Restore ho gaya');
}
await load();
} catch (e) {
msg('Nahi ho paya: $e');
}
}

void msg(String t) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

Future<DateTime?> pickWhen() async {
final now = DateTime.now();
final d = await showDatePicker(context: context, firstDate: now, lastDate: DateTime(now.year + 3), initialDate: now);
if (d == null || !mounted) return null;
final t = await showTimePicker(context: context, initialTime: const TimeOfDay(hour: 11, minute: 0));
if (t == null) return null;
return DateTime(d.year, d.month, d.day, t.hour, t.minute);
}

Future<String?> ask(List<String> labels, List<TextEditingController> c) async => showDialog<String>(
context: context,
builder: (x) => AlertDialog(
content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
for (var i = 0; i < labels.length; i++) TextField(controller: c[i], decoration: InputDecoration(labelText: labels[i])),
])),
actions: [
TextButton(onPressed: () => Navigator.pop(x), child: const Text('Cancel')),
FilledButton(onPressed: () => Navigator.pop(x, 'ok'), child: const Text('Save')),
],
),
);

Future<void> move(Map r, DateTime at) async {
final d = await db();
if (r['rid'] == -1) {
await d.insert('reminders', {'lead_id': r['id'], 'at': at.toIso8601String(), 'type': 'Follow-up'});
} else {
await d.update('reminders', {'at': at.toIso8601String()}, where: 'id=?', whereArgs: [r['rid']]);
}
await load();
}

Future<void> complete(Map r) async {
final c = [TextEditingController()];
if (await ask(['Kya baat hui?'], c) == null) return;
final next = await pickWhen();
final d = await db();
final now = DateTime.now().toIso8601String();
await d.insert('activities', {'lead_id': r['id'], 'at': now, 'note': c[0].text});
await d.update('leads', {if (r['status'] == 'New Lead' || r['status'] == 'Contact Pending') 'status': 'Contacted', 'last_follow': now}, where: 'id=?', whereArgs: [r['id']]);
await d.update('reminders', {'done': 1}, where: 'id=?', whereArgs: [r['rid']]);
if (next != null) await d.insert('reminders', {'lead_id': r['id'], 'at': next.toIso8601String(), 'type': 'Follow-up'});
await load();
}

Future<void> whatsapp(Map r) async {
final list = await (await db()).query('templates');
if (!mounted) return;
final body = await showModalBottomSheet<String>(context: context, builder: (x) => ListView(children: [
ListTile(title: const Text('Khali chat'), onTap: () => Navigator.pop(x, '')),
for (final t in list) ListTile(title: Text('${t['name']}'), onTap: () => Navigator.pop(x, '${t['body']}')),
]));
if (body == null) return;
final own = norm('${r['whatsapp'] ?? ''}');
await open('https://wa.me/91${own.length == 10 ? own : r['phone']}?text=${Uri.encodeComponent(body.replaceAll('{name}', '${r['name']}'))}');
}

Future<void> open(String url) async {
if (!await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication)) msg('Open nahi hua');
}

@override
Widget build(BuildContext context) {
final shown = rows.where((r) => match(r, filter) && '${r['name']} ${r['phone']} ${r['location']} ${r['project']} ${r['status']} ${r['priority']} ${r['budget']} ${r['source']}'.toLowerCase().contains(search.toLowerCase())).toList();
return Scaffold(
appBar: AppBar(title: const Text('Sukhman Home'), actions: [
PopupMenuButton<String>(onSelected: menu, itemBuilder: (_) => [
for (final m in ['Facebook sync', 'Facebook settings', 'Projects', 'Site visits', 'WhatsApp templates', 'Reports', 'Backup save karein', 'Backup restore', 'Auto backup restore', 'CSV import', 'CSV export']) PopupMenuItem(value: m, child: Text(m))
]),
]),
floatingActionButton: FloatingActionButton.extended(onPressed: () => form(null), label: const Text('Add lead'), icon: const Icon(Icons.add)),
body: Column(children: [
Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: TextField(decoration: const InputDecoration(hintText: 'Name, number, location, project', prefixIcon: Icon(Icons.search)), onChanged: (v) => setState(() => search = v))),
Wrap(spacing: 6, children: [
for (final f in ['All', 'Today', 'Overdue', 'Hot', 'Old', 'Converted', '7 din'])
ChoiceChip(label: Text('$f ${rows.where((r) => match(r, f)).length}'), selected: filter == f, onSelected: (_) => setState(() => filter = f)),
]),
Expanded(child: ListView.builder(
padding: const EdgeInsets.only(bottom: 90),
itemCount: shown.length,
itemBuilder: (_, i) {
final r = <String, Object?>{...shown[i], 'rid': null};
final at = DateTime.tryParse('${r['next']}');
final overdue = at != null && at.isBefore(DateTime.now());
Future<void> act(Future<void> Function(Map) f) async {
final q = await (await db()).query('reminders', where: 'lead_id=? AND done=0', whereArgs: [r['id']], orderBy: 'at', limit: 1);
r['rid'] = q.isEmpty ? -1 : q.first['id'];
await f(r);
}
return Card(child: Column(children: [
ListTile(
onTap: () => form(shown[i]),
title: Text('${r['name']} (${r['priority']})'),
subtitle: Text('${r['phone']} | ${r['location']} | ${r['project']}\n${r['status']} | ${at == null ? "Reminder nahi" : "${overdue ? "OVERDUE " : ""}${at.day}/${at.month} ${TimeOfDay.fromDateTime(at).format(context)}"}',
style: TextStyle(color: overdue ? Colors.red : null)),
),
Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
IconButton(tooltip: 'Call', icon: const Icon(Icons.call), onPressed: () => open('tel:${r['phone']}')),
IconButton(tooltip: 'WhatsApp', icon: const Icon(Icons.chat), onPressed: () => whatsapp(r)),
PopupMenuButton<int>(
icon: const Icon(Icons.snooze),
onSelected: (m) => act((x) => move(x, DateTime.now().add(Duration(minutes: m)))),
itemBuilder: (_) => [for (final m in [10, 30, 60]) PopupMenuItem(value: m, child: Text('$m min'))],
),
IconButton(tooltip: 'Reschedule', icon: const Icon(Icons.event), onPressed: () async {
final t = await pickWhen();
if (t != null) await act((x) => move(x, t));
}),
IconButton(tooltip: 'Done', icon: const Icon(Icons.check_circle), onPressed: () => act(complete)),
]),
]));
},
)),
]),
);
}
}
