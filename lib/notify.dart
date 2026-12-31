import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import 'db.dart';

final plugin = FlutterLocalNotificationsPlugin();
bool exact = false;

AndroidFlutterLocalNotificationsPlugin? get android =>
plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

Future<void> initNotify() async {
tzdata.initializeTimeZones();
tz.setLocalLocation(tz.getLocation(await FlutterTimezone.getLocalTimezone()));
await plugin.initialize(const InitializationSettings(android: AndroidInitializationSettings('@mipmap/ic_launcher')));
await android?.requestNotificationsPermission();
await android?.requestExactAlarmsPermission();
}

Future<void> _schedule(int id, String title, String body, DateTime at) async {
if (!at.isAfter(DateTime.now())) return;
await plugin.zonedSchedule(
id, title, body, tz.TZDateTime.from(at, tz.local),
NotificationDetails(android: AndroidNotificationDetails('followups', 'Follow-ups',
importance: Importance.max, priority: Priority.high, styleInformation: BigTextStyleInformation(body))),
androidScheduleMode: exact ? AndroidScheduleMode.exactAllowWhileIdle : AndroidScheduleMode.inexactAllowWhileIdle,
uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
);
}

Future<void> reschedule() async {
exact = await android?.canScheduleExactNotifications() ?? false;
for (final p in await plugin.pendingNotificationRequests()) {
await plugin.cancel(p.id);
}
final rows = await pending();
final now = DateTime.now();
for (var d = 0; d < 14; d++) {
for (final hour in [8, 10]) {
final at = DateTime(now.year, now.month, now.day + d, hour);
final end = DateTime(at.year, at.month, at.day + 1);
final due = rows.where((r) => DateTime.parse(r['at'] as String).isBefore(end)).toList();
if (due.isEmpty) continue;
if (hour == 10) {
int rank(Map r) => r['priority'] == 'Urgent' ? 0 : r['priority'] == 'Hot' ? 1 : 2;
due.sort((a, b) => rank(a).compareTo(rank(b)));
}
final body = due.map((r) => '${r['name']} ${r['phone']} | ${r['location']} | ${r['project']} | ${r['priority']} | ${r['type']}'
'${r['status'] == 'New Lead' ? ' | NOT CONTACTED' : ''}${r['last_note'] == null ? '' : ' | Last: ${r['last_note']}'}').join('\n');
await _schedule(100000 + d * 100 + hour, '${hour == 8 ? "Aaj ke follow-ups" : "Abhi bhi pending"}: ${due.length}', body, at);
}
}
for (final r in rows.where((r) => DateTime.parse(r['at'] as String).isAfter(now)).take(200)) {
await _schedule(r['rid'] as int, '${r['type']}: ${r['name']}', '${r['phone']} | ${r['project']}', DateTime.parse(r['at'] as String));
}
}
