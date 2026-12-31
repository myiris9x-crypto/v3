<?php
require __DIR__.'/db.php';
if (!hash_equals($cfg['sync_key'], $_SERVER['HTTP_X_KEY'] ?? '')) {
http_response_code(403);
exit;
}
$q = $db->prepare('SELECT id, data FROM leads WHERE id > ? ORDER BY id LIMIT 500');
$q->execute([(int)($_GET['since'] ?? 0)]);
$out = [];
foreach ($q as $r) $out[] = ['id' => (int)$r['id'], 'lead' => json_decode($r['data'], true)];
header('Content-Type: application/json');
echo json_encode($out);
