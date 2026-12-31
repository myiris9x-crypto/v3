<?php
require __DIR__.'/db.php';
if ($_SERVER['REQUEST_METHOD'] === 'GET') {
if (($_GET['hub_verify_token'] ?? '') === $cfg['verify_token']) exit($_GET['hub_challenge'] ?? '');
http_response_code(403);
exit;
}
$raw = file_get_contents('php://input');
$sig = 'sha256='.hash_hmac('sha256', $raw, $cfg['app_secret']);
if (!hash_equals($sig, $_SERVER['HTTP_X_HUB_SIGNATURE_256'] ?? '')) {
http_response_code(403);
exit;
}
function graph($path, $fields, $cfg) {
$url = 'https://graph.facebook.com/'.$cfg['version'].'/'.$path.'?'.http_build_query(['fields' => $fields, 'access_token' => $cfg['page_token']]);
$ch = curl_init($url);
curl_setopt_array($ch, [CURLOPT_RETURNTRANSFER => true, CURLOPT_TIMEOUT => 15]);
$out = json_decode((string)curl_exec($ch), true);
if (!$out || isset($out['error'])) error_log('FB lead error: '.($out['error']['message'] ?? curl_error($ch)));
return ($out && !isset($out['error'])) ? $out : null;
}
$failed = false;
foreach (json_decode($raw, true)['entry'] ?? [] as $entry) {
foreach ($entry['changes'] ?? [] as $c) {
if (($c['field'] ?? '') !== 'leadgen') continue;
$id = (string)$c['value']['leadgen_id'];
$lead = graph($id, 'created_time,field_data,campaign_name,adset_name,ad_name,form_id', $cfg);
if (!$lead) { $failed = true; continue; }
$form = graph($lead['form_id'] ?? '', 'name', $cfg);
$lead['form_name'] = $form['name'] ?? '';
$db->prepare('INSERT OR IGNORE INTO leads(leadgen_id, data) VALUES(?, ?)')->execute([$id, json_encode($lead)]);
}
}
http_response_code($failed ? 500 : 200);
