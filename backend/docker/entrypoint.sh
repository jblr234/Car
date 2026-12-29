#!/usr/bin/env bash
set -e

PORT="${PORT:-8000}"

# Configure Apache to listen on the platform-assigned PORT (Render / Railway / Coolify)
sed -i "s/^Listen .*/Listen ${PORT}/" /etc/apache2/ports.conf
sed -i "s/<VirtualHost \*:[0-9]*>/<VirtualHost *:${PORT}>/" /etc/apache2/sites-available/000-default.conf

# Ensure Laravel writable directories exist
mkdir -p storage/framework/sessions storage/framework/views storage/framework/cache/data storage/logs bootstrap/cache

# Clear stale cached config and ensure public storage symlink
php artisan config:clear || true
php artisan storage:link || true

# Run database migrations automatically
php artisan migrate --force

# Auto-seed once on brand-new empty databases (when users table has 0 rows)
if [ "${AUTO_SEED_IF_EMPTY:-true}" = "true" ]; then
    USER_COUNT=$(php -r "require 'vendor/autoload.php'; \$app = require 'bootstrap/app.php'; \$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap(); echo App\Models\User::count();" 2>/dev/null || echo "skip")
    if [ "$USER_COUNT" = "0" ]; then
        echo "Empty database detected — running DatabaseSeeder..."
        php artisan db:seed --force
    fi
fi

# Cache routes and views for faster responses
php artisan route:cache || true
php artisan view:cache || true

# Ensure Apache worker user owns runtime files created during boot
chown -R www-data:www-data storage bootstrap/cache
chmod -R 775 storage bootstrap/cache

exec apache2-foreground
