<?php
/**
 * Réveillon 31 : petit relais serveur.
 *  GET  api.php?a=live&p=aller|retour  -> prochains métros + fermetures + signalements
 *  POST api.php?a=report  id=...&level=1..4 -> signale l'affluence d'un lieu
 *
 * Aucune position n'est envoyée au serveur ni enregistrée.
 * Licence MIT. Données : Transitous (transitous.org/sources), Île-de-France Mobilités.
 */
declare(strict_types=1);

ini_set('display_errors', '0');
date_default_timezone_set('Europe/Paris');
header('Content-Type: application/json; charset=utf-8');
header('Cache-Control: no-store');
header('X-Content-Type-Options: nosniff');

const UA      = 'Reveillon31/1.0 (+https://31decembre.fixit-service.fr/)';
const API     = 'https://api.transitous.org/api/v5/stoptimes';
const PREFIX  = 'fr-reseau-urbain-et-interurbain-dile-de-france-mobilites_IDFM:';
const TTL     = 45;    // secondes entre deux lectures de la source
const STALE   = 1200;  // au-delà, on ne ressert plus d'anciennes données
const KEEP    = 5400;  // durée de vie d'un signalement

// clé => [identifiant officiel, nom, lignes utiles => destination attendue]
const STATIONS = [
    'aller' => [
        'jourdain'   => [71868, 'Jourdain',   ['11' => 'Châtelet']],
        'belleville' => [71853, 'Belleville', ['2' => 'Porte Dauphine']],
    ],
    'retour' => [
        'victorhugo' => [71315, 'Victor Hugo', ['2' => 'Nation']],
        'dauphine'   => [474152, 'Porte Dauphine', ['2' => 'Nation']],
        'alma'       => [71290, 'Alma - Marceau', ['9' => 'Mairie de Montreuil']],
        'trocadero'  => [71285, 'Trocadéro', ['6' => 'Nation', '9' => 'Mairie de Montreuil']],
        'courcelles' => [71376, 'Courcelles', ['2' => 'Nation']],
        'georgev'    => [71328, 'George V', ['1' => 'Château de Vincennes']],
        'etoile'     => [71347, 'Charles de Gaulle - Étoile', ['1' => 'Château de Vincennes', '2' => 'Nation']],
    ],
];
const PLACES = ['s-lincoln','s-charron','s-marbeuf','s-montaigne','s-clemenceau','s-foch',
                'victorhugo','dauphine','alma','trocadero','courcelles','georgev','etoile'];

function out(array $d, int $code = 200): never {
    http_response_code($code);
    echo json_encode($d, JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES);
    exit;
}
function dir_cache(): ?string {
    foreach ([__DIR__ . '/cache', sys_get_temp_dir() . '/reveillon31'] as $d) {
        if ((is_dir($d) || @mkdir($d, 0755, true)) && is_writable($d)) return $d;
    }
    return null;
}
function read_json(?string $f): ?array {
    if (!$f || !is_file($f)) return null;
    $j = json_decode((string)@file_get_contents($f), true);
    return is_array($j) ? $j : null;
}
function write_json(string $f, array $d): void {
    $tmp = $f . '.' . bin2hex(random_bytes(4));
    if (@file_put_contents($tmp, json_encode($d, JSON_UNESCAPED_UNICODE)) !== false) @rename($tmp, $f);
}
function norm(string $s): string {
    $s = mb_strtolower($s, 'UTF-8');
    $s = strtr($s, ['é'=>'e','è'=>'e','ê'=>'e','ë'=>'e','à'=>'a','â'=>'a','î'=>'i','ï'=>'i','ô'=>'o','û'=>'u','ç'=>'c']);
    return trim((string)preg_replace('/[^a-z0-9]+/u', ' ', $s));
}
function fresh_reports(?string $dir): array {
    $r = read_json($dir ? "$dir/reports.json" : null) ?? [];
    $min = time() - KEEP;
    return array_values(array_filter($r, fn($x) => ($x['t'] ?? 0) >= $min));
}
/** Version envoyée au téléphone : sans l'empreinte technique. */
function public_reports(?string $dir): array {
    return array_map(fn($x) => ['id' => $x['id'], 'level' => $x['level'], 't' => $x['t']], fresh_reports($dir));
}

/** Transforme la réponse brute de Transitous en données courtes. */
function digest(array $raw, string $name, array $lines): array {
    $now = time();
    $dep = array_fill_keys(array_map('strval', array_keys($lines)), []);
    $closed = $soon = $info = $shut = [];
    $cancel = 0;
    foreach ($raw['stopTimes'] ?? [] as $x) {
        $line = (string)($x['routeShortName'] ?? '');
        $p = $x['place'] ?? [];
        foreach ($p['alerts'] ?? [] as $a) {
            $txt = trim((string)preg_replace('/\s+/u', ' ', html_entity_decode(strip_tags(str_replace(['<br>', '</p>'], ' ', (string)($a['descriptionText'] ?? ''))))));
            $effect = (string)($a['effect'] ?? '');
            if ($effect === 'ACCESSIBILITY_ISSUE' || $txt === '') continue;
            foreach ($a['impactPeriod'] ?? [] as $w) {
                $s = strtotime((string)($w['start'] ?? '')) ?: 0;
                $e = strtotime((string)($w['end'] ?? '')) ?: 0;
                if ($e > 86400 && $e < $now) continue;
                $here = $effect === 'NO_SERVICE' && str_contains(norm($txt), norm($name));
                if ($s <= $now) {
                    if ($here) $closed[$line] = $txt;
                    elseif ($effect === 'NO_SERVICE') $shut[$line][$txt] = 1;   // d'autres arrêts de la ligne
                    else $info[$txt] = 1;
                } elseif ($here && $s - $now < 6 * 3600 && (!isset($soon[$line]) || $s < $soon[$line]['t'])) {
                    $soon[$line] = ['t' => $s, 'txt' => $txt];                  // fermeture annoncée à venir
                }
            }
        }
        if (!isset($lines[$line]) || !str_contains((string)($x['headsign'] ?? ''), $lines[$line])) continue;
        if (!empty($x['cancelled']) || !empty($x['tripCancelled'])) { $cancel++; continue; }
        $t = strtotime((string)($p['departure'] ?? '')) ?: 0;
        if ($t < $now - 20) continue;
        $dep[$line][] = ['t' => $t, 's' => strtotime((string)($p['scheduledDeparture'] ?? '')) ?: $t, 'rt' => !empty($x['realTime'])];
    }
    foreach ($dep as &$d) { usort($d, fn($a, $b) => $a['t'] <=> $b['t']); $d = array_slice($d, 0, 14); }
    unset($d);
    return ['dep' => $dep, 'closed' => (object)$closed, 'soon' => (object)$soon, 'cancel' => $cancel,
            'shut' => (object)array_map('array_keys', $shut), 'info' => array_slice(array_keys($info), 0, 3)];
}

function fetch_live(string $phase): ?array {
    if (!function_exists('curl_multi_init')) return null;
    $mh = curl_multi_init();
    $hs = [];
    foreach (STATIONS[$phase] as $k => [$id, , ]) {
        $u = API . '?' . http_build_query(['stopId' => PREFIX . $id, 'n' => $k === 'etoile' ? 110 : 50, 'mode' => 'SUBWAY']);
        $h = curl_init($u);
        curl_setopt_array($h, [
            CURLOPT_RETURNTRANSFER => true, CURLOPT_TIMEOUT => 9, CURLOPT_CONNECTTIMEOUT => 4,
            CURLOPT_USERAGENT => UA, CURLOPT_ENCODING => '', CURLOPT_FOLLOWLOCATION => true,
        ]);
        curl_multi_add_handle($mh, $h);
        $hs[$k] = $h;
    }
    do { $st = curl_multi_exec($mh, $run); if ($run) curl_multi_select($mh, 0.5); } while ($run && $st === CURLM_OK);
    $res = [];
    foreach ($hs as $k => $h) {
        $raw = curl_getinfo($h, CURLINFO_RESPONSE_CODE) === 200 ? json_decode((string)curl_multi_getcontent($h), true) : null;
        if (is_array($raw)) $res[$k] = digest($raw, STATIONS[$phase][$k][1], STATIONS[$phase][$k][2]);
        curl_multi_remove_handle($mh, $h);
    }
    return $res ? ['at' => time(), 'stations' => $res] : null;
}

$dir = dir_cache();
$a = $_GET['a'] ?? '';

if ($a === 'live') {
    $phase = ($_GET['p'] ?? '') === 'aller' ? 'aller' : 'retour';
    $file = $dir ? "$dir/live-$phase.json" : null;
    $data = read_json($file);
    $age = $data ? time() - (int)$data['at'] : PHP_INT_MAX;
    if ($age > TTL) {
        $lock = $dir ? @fopen("$dir/$phase.lock", 'c') : null;
        if (!$lock || flock($lock, LOCK_EX | LOCK_NB)) {       // un seul appel à la fois vers la source
            $new = fetch_live($phase);
            if ($new) {
                foreach ($data['stations'] ?? [] as $k => $v) {    // garde une station qui n'a pas répondu
                    if (!isset($new['stations'][$k]) && $age < 300) $new['stations'][$k] = $v;
                }
                $data = $new;
                if ($file) write_json($file, $data);
            }
            if ($lock) flock($lock, LOCK_UN);
        }
    }
    $age = $data ? time() - (int)$data['at'] : PHP_INT_MAX;
    $ok = $data && $age <= STALE;
    out(['ok' => $ok, 'now' => time(), 'at' => $ok ? $data['at'] : null,
         'stations' => $ok ? $data['stations'] : (object)[], 'reports' => public_reports($dir)]);
}

if ($a === 'report') {
    if ($_SERVER['REQUEST_METHOD'] !== 'POST') out(['ok' => false, 'error' => 'méthode'], 405);
    $id = (string)($_POST['id'] ?? '');
    $level = (int)($_POST['level'] ?? 0);
    if (!in_array($id, PLACES, true) || $level < 1 || $level > 4) out(['ok' => false, 'error' => 'données'], 400);
    if (!$dir) out(['ok' => false, 'error' => 'stockage'], 503);
    $fh = @fopen("$dir/reports.lock", 'c');
    if ($fh) flock($fh, LOCK_EX);
    $who = substr(hash('sha256', date('Y-m-d') . ($_SERVER['REMOTE_ADDR'] ?? '')), 0, 10);
    $list = fresh_reports($dir);
    // un appareil = un seul avis par lieu : le dernier remplace le précédent
    $list = array_values(array_filter($list, fn($x) => !($x['id'] === $id && ($x['w'] ?? '') === $who)));
    $list[] = ['id' => $id, 'level' => $level, 't' => time(), 'w' => $who];
    write_json("$dir/reports.json", array_slice($list, -200));
    if ($fh) flock($fh, LOCK_UN);
    out(['ok' => true, 'reports' => public_reports($dir)]);
}

out(['ok' => false, 'error' => 'inconnu'], 404);
