<?php
$cfg = require __DIR__.'/config.php';
$db = new PDO('sqlite:'.dirname($_SERVER['DOCUMENT_ROOT']).'/sukhman_fb.sqlite');
$db->setAttribute(PDO::ATTR_ERRMODE, PDO::ERRMODE_EXCEPTION);
$db->exec('CREATE TABLE IF NOT EXISTS leads(id INTEGER PRIMARY KEY AUTOINCREMENT, leadgen_id TEXT UNIQUE, data TEXT)');
