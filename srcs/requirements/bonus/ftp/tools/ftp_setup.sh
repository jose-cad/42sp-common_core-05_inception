#!/bin/bash
set -e

# Create FTP user if it doesn't exist
if ! id "${FTP_USER}" &>/dev/null; then
    echo "[Inception] Creating FTP user: ${FTP_USER}"
    # Grupo www-data: compartilha os arquivos com o PHP-FPM sem mudar o dono deles
    useradd -d /var/www/html -g www-data -s /bin/bash "${FTP_USER}"
    echo "${FTP_USER}:${FTP_PASSWORD}" | chpasswd
    echo "[Inception] FTP user created successfully."
else
    echo "[Inception] FTP user ${FTP_USER} already exists."
fi

echo "[Inception] Starting vsftpd..."
exec vsftpd /etc/vsftpd.conf
