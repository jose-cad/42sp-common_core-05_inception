# 📖 Documentação do Usuário — Inception

## Introdução

O Inception é uma infraestrutura web completa que roda WordPress sobre NGINX com banco de dados MariaDB, tudo orquestrado via Docker Compose. Este documento explica como iniciar, usar e gerenciar o projeto.

---

## 🚀 Início Rápido

### 1. Pré-requisitos

- **Sistema operacional**: Linux (preferencialmente Debian/Ubuntu)
- **Software necessário**:
  - Docker (versão 20+)
  - Docker Compose (versão 2+)
  - Make

### 2. Configuração do DNS

Antes de iniciar, adicione a entrada DNS local:

```bash
sudo sh -c "echo '127.0.0.1 $USER.42.fr' >> /etc/hosts"
```

### 3. Configuração das Credenciais

Edite o arquivo `srcs/.env` com senhas seguras. **Nunca** compartilhe este arquivo.

O domínio (`<login>.42.fr`) não fica no `.env`: o Makefile gera a partir do `$USER`.

```env
MYSQL_ROOT_PASSWORD=<sua_senha_forte>
MYSQL_DATABASE=wordpress
MYSQL_USER=wpuser
MYSQL_PASSWORD=<sua_senha_forte>
WP_TITLE=Inception
WP_ADMIN_USER=boss
WP_ADMIN_PASSWORD=<sua_senha_forte>
WP_ADMIN_EMAIL=seu@email.com
WP_USER=editor
WP_USER_PASSWORD=<sua_senha_forte>
WP_USER_EMAIL=editor@email.com
FTP_USER=ftpuser
FTP_PASSWORD=<sua_senha_forte>
```

### 4. Iniciar o Projeto

```bash
make
```

Aguarde os containers serem construídos e iniciados. Na primeira vez, pode levar alguns minutos.

### 5. Acessar o Site

Abra o navegador e acesse:

- **Site WordPress**: https://<login>.42.fr
- **Site Estático (Bônus)**: https://<login>.42.fr/static
- **Adminer (Bônus)**: https://<login>.42.fr/adminer
- **Dozzle Logs (Bônus)**: https://<login>.42.fr/dozzle
- **Painel Admin WP**: https://<login>.42.fr/wp-admin

> ⚠️ O navegador exibirá um aviso de certificado SSL auto-assinado. Isso é esperado. Clique em "Avançado" → "Prosseguir" para acessar.

---

## 🔧 Gerenciamento do Dia a Dia

### Verificar Status

```bash
make status
```

### Ver Logs em Tempo Real

```bash
make logs
```

### Parar os Serviços

```bash
make down
```

### Reiniciar

```bash
make restart
```

### Reconstruir do Zero

Se algo estiver errado (**atenção:** `make re` roda o `fclean`, que apaga o banco e os arquivos do WordPress; para só reiniciar, use `make restart`):

```bash
make re
```

---

## 📁 Acesso FTP (Bônus)

Você pode gerenciar os arquivos do WordPress via FTP:

1. Use um cliente FTP (como FileZilla) ou terminal:
   ```bash
   ftp <login>.42.fr
   ```
2. Faça login com as credenciais definidas no `.env` (`FTP_USER` e `FTP_PASSWORD`).
3. Você estará direto na pasta do WordPress (`/var/www/html`).

---

## 📊 Dados e Persistência

Os dados são armazenados em volumes persistentes mapeados para o host:

| Dado | Caminho no Host |
|------|-----------------|
| Banco de dados MariaDB | `/home/<login>/data/mariadb` |
| Arquivos do WordPress | `/home/<login>/data/wordpress` |

Estes dados **sobrevivem** a reinicializações dos containers e da máquina.

### Backup

Para fazer backup dos dados:

```bash
# Backup do banco de dados
sudo tar -czf backup_db.tar.gz /home/<login>/data/mariadb

# Backup dos arquivos WordPress
sudo tar -czf backup_wp.tar.gz /home/<login>/data/wordpress
```

---

## ❓ Solução de Problemas

| Problema | Solução |
|----------|---------|
| Página não carrega | Verifique se o DNS está configurado: `ping <login>.42.fr` |
| Erro de certificado SSL | Normal para certificados auto-assinados. Aceite a exceção no navegador. |
| Container reiniciando | Verifique os logs: `make logs` |
| WordPress não conecta ao DB | Verifique as credenciais no `.env` e espere o MariaDB iniciar completamente. |
| Permissão negada | Execute com `sudo` ou adicione seu usuário ao grupo `docker`. |
