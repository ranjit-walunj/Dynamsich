#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "${ROOT_DIR}"

docker compose exec -T -u root php-fpm bash -lc '
set -euo pipefail
mkdir -p /var/www/magento/pub/static /var/www/magento/pub/media /var/www/magento/app/etc /var/www/magento/var /var/www/magento/generated
cat > /var/www/magento/pub/index.php <<'"'"'PHP'"'"'
<?php
declare(strict_types=1);

header("Content-Type: text/html; charset=UTF-8");
header("Cache-Control: public, max-age=120");

$path = parse_url($_SERVER["REQUEST_URI"] ?? "/", PHP_URL_PATH) ?: "/";
$title = $path === "/" ? "Local Magento Stack Smoke Test" : "Local Route Smoke Test";

echo "<!doctype html>";
echo "<html lang=\"en\"><head><meta charset=\"utf-8\"><title>{$title}</title>";
echo "<style>body{font-family:Arial,sans-serif;margin:40px;line-height:1.5;color:#1f2937}code{background:#f3f4f6;padding:2px 5px;border-radius:4px}.ok{color:#047857;font-weight:700}</style>";
echo "</head><body>";
echo "<h1>{$title}</h1>";
echo "<p class=\"ok\">PHP-FPM is serving requests behind NGINX and Varnish.</p>";
echo "<p>Requested path: <code>" . htmlspecialchars($path, ENT_QUOTES) . "</code></p>";
echo "<ul>";
echo "<li>NGINX TLS endpoint: active</li>";
echo "<li>PHP runtime user: <code>" . htmlspecialchars(get_current_user(), ENT_QUOTES) . "</code></li>";
echo "<li>Document root: <code>" . htmlspecialchars($_SERVER["DOCUMENT_ROOT"] ?? "", ENT_QUOTES) . "</code></li>";
echo "</ul>";
echo "<p>This is a local-only placeholder. The real assessment still requires Magento Composer keys.</p>";
echo "</body></html>";
PHP

cat > /var/www/magento/pub/static/smoke.txt <<'"'"'TXT'"'"'
static asset ok
TXT

cat > /var/www/magento/app/etc/env.php <<'"'"'PHP'"'"'
<?php
return [
    "backend" => ["frontName" => "securebackoffice"],
    "cache" => ["frontend" => ["default" => ["backend_options" => ["server" => "redis", "database" => "0"]]]],
    "session" => ["save" => "redis", "redis" => ["host" => "redis", "database" => "2"]],
];
PHP

chown -R test-ssh:clp /var/www/magento
find /var/www/magento -type d -exec chmod 750 {} +
find /var/www/magento -type f -exec chmod 640 {} +
chmod u+x /var/www/magento/pub/index.php
'

docker compose restart varnish nginx >/dev/null

echo "Local smoke app installed."
echo "Open: https://test.dyna.com/"
echo "Test Varnish with: curl -Ik https://test.dyna.com/gear/bags.html"
