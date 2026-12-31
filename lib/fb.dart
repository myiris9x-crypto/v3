import 'dart:convert';
import 'dart:io';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import 'db.dart';

Future<File> fbFile() async => File(join(await getDatabasesPath(), 'fb.json'));

Future<Map<String, dynamic>> fbConfig() async {
final f = await fbFile();
return await f.exists() ? jsonDecode(await f.readAsString()) : {};
}

bool busy = false;

Future<String> fbSync() async {
final cfg = await fbConfig();
if ('${cfg['url'] ?? ''}'.isEmpty) return 'Pehle Facebook settings bharein';
if (!'${cfg['url']}'.startsWith('https://')) return 'URL https:// se shuru hona chahiye';
if (busy) return 'Sync chal raha hai';
busy = true;
final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
try {
final d = await db();
var added = 0;
while (true) {
final cur = await d.query('activities', where: "lead_id=0 AND at='fbcursor'");
var since = cur.isEmpty ? 0 : int.parse('${cur.first['note']}');
final req = await client.getUrl(Uri.parse('${cfg['url']}?since=$since'));
req.headers.set('X-Key', '${cfg['key']}');
final res = await req.close();
if (res.statusCode != 200) return 'Server error ${res.statusCode}';
final list = jsonDecode(await res.transform(utf8.decoder).join()) as List;
if (list.isEmpty) break;
await d.transaction((tx) async {
for (final item in list) {
final lead = item['lead'];
final f = {for (final x in lead['field_data'] ?? []) '${x['name']}': (x['values'] as List).join(', ')};
var phone = norm(f['phone_number'] ?? f['phone'] ?? '');
if (phone.length != 10) phone = 'FB${item['id']}';
final info = 'Campaign: ${lead['campaign_name'] ?? ''}\nAd set: ${lead['adset_name'] ?? ''}\nAd: ${lead['ad_name'] ?? ''}\nForm: ${lead['form_name'] ?? ''}\n${f.entries.map((e) => '${e.key}: ${e.value}').join('\n')}';
final old = await tx.query('leads', where: 'phone=?', whereArgs: [phone]);
final now = DateTime.now();
final id = old.isNotEmpty ? old.first['id'] as int : await tx.insert('leads', {
'name': f['full_name'] ?? f['first_name'] ?? 'Facebook lead', 'phone': phone, 'email': f['email'] ?? '',
'project': lead['form_name'] ?? '', 'source': 'Facebook Ads', 'status': 'New Lead', 'priority': 'Hot',
'notes': info, 'created': '${lead['created_time'] ?? now.toIso8601String()}',
});
await tx.insert('activities', {'lead_id': id, 'at': now.toIso8601String(), 'note': 'Facebook enquiry\n$info'});
await tx.insert('reminders', {'lead_id': id, 'at': now.add(const Duration(minutes: 5)).toIso8601String(), 'type': 'Facebook lead call'});
added++;
since = item['id'] as int;
}
await tx.delete('activities', where: "lead_id=0 AND at='fbcursor'");
await tx.insert('activities', {'lead_id': 0, 'at': 'fbcursor', 'note': '$since'});
});
}
return '$added Facebook leads aayi';
} catch (e) {
return 'Sync nahi hua: $e';
} finally {
client.close();
busy = false;
}
}
