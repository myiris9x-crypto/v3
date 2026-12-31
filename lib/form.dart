import 'package:flutter/material.dart';
import 'db.dart';

const statuses = ['New Lead', 'Contact Pending', 'Contacted', 'Interested', 'Follow-Up Required', 'Site Visit Scheduled', 'Site Visit Completed', 'Negotiation', 'Booking in Progress', 'Converted / Sold', 'Not Interested', 'Lost Lead'];
const priorities = ['Hot', 'Warm', 'Cold', 'Urgent'];
const fields = {'name': 'Name', 'phone': 'Mobile', 'whatsapp': 'WhatsApp', 'alt_phone': 'Alternate number', 'email': 'Email', 'location': 'Customer location', 'pref_location': 'Preferred location', 'project': 'Project', 'property_type': 'Property type', 'budget': 'Budget', 'size': 'Size', 'purpose': 'Buy / Rent / Investment', 'source': 'Lead source', 'requirements': 'Requirements', 'notes': 'Notes'};

class LeadForm extends StatefulWidget {
final Map<String, Object?>? lead;
const LeadForm({super.key, this.lead});
@override
State<LeadForm> createState() => _LeadFormState();
}

class _LeadFormState extends State<LeadForm> {
late final c = {for (final k in fields.keys) k: TextEditingController(text: '${widget.lead?[k] ?? ''}')};
late String status = '${widget.lead?['status'] ?? 'New Lead'}';
late String priority = '${widget.lead?['priority'] ?? 'Warm'}';
List<Map<String, Object?>> history = [];

@override
void initState() {
super.initState();
if (widget.lead != null) db().then((d) async {
final h = await d.query('activities', where: 'lead_id=?', whereArgs: [widget.lead!['id']], orderBy: 'id DESC');
if (mounted) setState(() => history = h);
});
}

Future<void> save() async {
final v = <String, Object?>{for (final e in c.entries) e.key: e.value.text.trim()};
v['phone'] = norm('${v['phone']}');
v['status'] = status;
v['priority'] = priority;
final d = await db();
final id = widget.lead?['id'];
final same = await d.query('leads', where: 'phone=? AND id!=?', whereArgs: [v['phone'], id ?? -1]);
if (!mounted) return;
if (v['name'] == '' || (v['phone'] as String).length != 10 || same.isNotEmpty) {
ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(same.isNotEmpty ? 'Ye number pehle se saved hai' : 'Name aur 10 digit mobile zaroori hai')));
return;
}
if (id == null) {
v['created'] = DateTime.now().toIso8601String();
final newId = await d.insert('leads', v);
await d.insert('reminders', {'lead_id': newId, 'at': DateTime.now().add(const Duration(hours: 1)).toIso8601String(), 'type': 'Call-back'});
} else {
await d.update('leads', v, where: 'id=?', whereArgs: [id]);
}
if (mounted) Navigator.pop(context);
}

Future<void> remove() async {
final yes = await showDialog<bool>(context: context, builder: (x) => AlertDialog(
title: const Text('Lead, reminders aur history delete karein?'),
actions: [
TextButton(onPressed: () => Navigator.pop(x, false), child: const Text('Nahi')),
TextButton(onPressed: () => Navigator.pop(x, true), child: const Text('Delete')),
],
));
if (yes != true) return;
final d = await db();
final id = widget.lead!['id'];
await d.delete('reminders', where: 'lead_id=?', whereArgs: [id]);
await d.delete('activities', where: 'lead_id=?', whereArgs: [id]);
await d.delete('leads', where: 'id=?', whereArgs: [id]);
if (mounted) Navigator.pop(context);
}

Widget drop(String label, String value, List<String> items, void Function(String) onSet) => DropdownButtonFormField<String>(
value: value,
decoration: InputDecoration(labelText: label),
items: [for (final s in {...items, value}) DropdownMenuItem(value: s, child: Text(s))],
onChanged: (s) => onSet(s!),
);

@override
Widget build(BuildContext context) => Scaffold(
appBar: AppBar(title: Text(widget.lead == null ? 'Nayi lead' : 'Lead profile'), actions: [
if (widget.lead != null) IconButton(onPressed: remove, icon: const Icon(Icons.delete)),
IconButton(onPressed: save, icon: const Icon(Icons.save)),
]),
body: SingleChildScrollView(padding: const EdgeInsets.all(16), child: Column(children: [
drop('Status', status, statuses, (s) => status = s),
drop('Priority', priority, priorities, (s) => priority = s),
for (final e in fields.entries) TextField(controller: c[e.key], decoration: InputDecoration(labelText: e.value)),
const SizedBox(height: 16),
for (final a in history) ListTile(title: Text('${a['note']}'), subtitle: Text('${a['at']}'.substring(0, 16).replaceAll('T', ' '))),
])),
);
}
