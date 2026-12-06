#!/bin/bash
set -e

# Wait for MariaDB to be ready
echo "[Inception] Waiting for MariaDB to be ready..."
while ! mariadb -h mariadb -u"${MYSQL_USER}" -p"${MYSQL_PASSWORD}" -e "SELECT 1;" > /dev/null 2>&1; do
    echo "[Inception] MariaDB is not ready yet. Retrying in 2 seconds..."
    sleep 2
done
echo "[Inception] MariaDB is ready!"

# Download WordPress if not already present
if [ ! -f "/var/www/html/wp-config.php" ]; then
    echo "[Inception] Downloading WordPress..."

    # Download WordPress core
    wp core download --allow-root --path=/var/www/html

    # Create wp-config.php
    wp config create \
        --allow-root \
        --dbname="${MYSQL_DATABASE}" \
        --dbuser="${MYSQL_USER}" \
        --dbpass="${MYSQL_PASSWORD}" \
        --dbhost="mariadb:3306" \
        --path=/var/www/html

    # Install WordPress
    wp core install \
        --allow-root \
        --url="https://${DOMAIN_NAME}" \
        --title="${WP_TITLE}" \
        --admin_user="${WP_ADMIN_USER}" \
        --admin_password="${WP_ADMIN_PASSWORD}" \
        --admin_email="${WP_ADMIN_EMAIL}" \
        --skip-email \
        --path=/var/www/html

    # Create an additional non-admin user
    wp user create \
        --allow-root \
        "${WP_USER}" "${WP_USER_EMAIL}" \
        --user_pass="${WP_USER_PASSWORD}" \
        --role=editor \
        --path=/var/www/html

    # ========================
    # BONUS: Redis Object Cache
    # ========================
    echo "[Inception] Configuring Redis cache..."

    # Add Redis configuration to wp-config.php (before the "That's all" line)
    wp config set WP_REDIS_HOST "redis" --allow-root --path=/var/www/html
    wp config set WP_REDIS_PORT "6379" --allow-root --path=/var/www/html --raw

    # Install and activate Redis Object Cache plugin
    wp plugin install redis-cache --activate --allow-root --path=/var/www/html

    # Enable Redis object cache
    wp redis enable --allow-root --path=/var/www/html || echo "[Inception] Redis cache enable attempted."

    echo "[Inception] Redis cache configured!"

    # Set correct ownership
    chown -R www-data:www-data /var/www/html
    # Grupo com escrita: o usuário do FTP (grupo www-data) também edita os arquivos
    chmod -R g+w /var/www/html

    echo "[Inception] WordPress installed and configured successfully!"
else
    echo "[Inception] WordPress already configured. Skipping installation."
fi

echo "[Inception] Starting PHP-FPM..."
exec php-fpm8.2 -F
