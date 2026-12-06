# 🛠️ Documentação do Desenvolvedor — Inception

## Setup do Ambiente do Zero

### Pré-requisitos

- Máquina virtual Linux (o subject exige VM; testado em Debian/Ubuntu)
- Docker Engine e o plugin Docker Compose v2 (comando `docker compose`, com espaço)
- `make`
- Usuário no grupo `docker` (para rodar sem `sudo`) e acesso a `sudo` (para o `/etc/hosts` e o `make fclean`)

```bash
sudo apt install docker.io docker-compose-v2 make
sudo usermod -aG docker $USER   # depois, faça logout/login
```

### Arquivos de configuração

| Arquivo | Função |
|---------|--------|
| `Makefile` | Ponto de entrada: cria os diretórios de dados e chama o Docker Compose |
| `srcs/docker-compose.yml` | Serviços, rede, volumes e política de restart |
| `srcs/.env` | Credenciais e configurações (veja [Variáveis de Ambiente](#variáveis-de-ambiente)) |
| `srcs/requirements/<serviço>/` | `Dockerfile`, `conf/` e `tools/` (scripts de entrada) de cada serviço |

**Secrets:** o projeto não usa Docker secrets; as credenciais vão como variáveis de ambiente lidas do `srcs/.env` (a comparação está no README). O `.env` está versionado de propósito, com senhas de teste: troque-as antes de usar fora de um ambiente de estudo.

### Login e domínio

O login vem do usuário do sistema (`$USER`). O Makefile deriva dele e exporta para o compose:

| Variável | Valor | Uso |
|----------|-------|-----|
| `LOGIN` | `$USER` (ou `make LOGIN=fulano`) | Base das outras duas |
| `DATA_DIR` | `/home/$LOGIN/data` | Bind dos volumes no host |
| `DOMAIN_NAME` | `$LOGIN.42.fr` | URL do WordPress, `server_name` e certificado do NGINX |

Aponte o domínio para a máquina local:

```bash
sudo sh -c "echo '127.0.0.1 $USER.42.fr' >> /etc/hosts"
```

---

## Build e Execução (Makefile + Docker Compose)

```bash
make            # build das imagens + sobe os containers (equivale a make build up)
make status     # confere se os 8 containers estão "Up"
make logs       # acompanha a primeira instalação do WordPress
```

Na primeira execução o `make build` cria `/home/$USER/data/mariadb` e `/home/$USER/data/wordpress`; o WordPress é baixado e instalado pelo `wp_setup.sh` no primeiro start (leva alguns segundos depois do `Up`).

| Alvo | O que executa |
|------|---------------|
| `make` / `make all` | `build` + `up` |
| `make build` | Cria os diretórios de dados e roda `docker compose build` |
| `make up` | `docker compose up -d` |
| `make down` | `docker compose down` (remove containers e rede; dados ficam) |
| `make stop` / `make start` | Para / retoma os containers sem removê-los |
| `make restart` | `down` + `up` |
| `make status` | `docker compose ps` |
| `make logs` | `docker compose logs -f` |
| `make clean` | `docker compose down --rmi all --remove-orphans` (containers, rede e imagens do projeto) |
| `make fclean` | `clean` + volumes do projeto + `sudo rm -rf /home/$USER/data` (**apaga banco e site**) |
| `make re` | `fclean` + `all` |

Para chamar o Docker Compose direto, sem `make`, exporte as variáveis antes (sem elas o compose para com um erro explicando o que falta):

```bash
export LOGIN=$USER DATA_DIR=/home/$USER/data DOMAIN_NAME=$USER.42.fr
docker compose -f srcs/docker-compose.yml --env-file srcs/.env up -d --build
```

### Gerenciar containers e volumes

```bash
docker compose -f srcs/docker-compose.yml ps                 # estado dos serviços
docker compose -f srcs/docker-compose.yml logs -f wordpress  # logs de um serviço
docker compose -f srcs/docker-compose.yml restart nginx      # reinicia um serviço
docker exec -it mariadb mariadb -u wpuser -p wordpress       # entra no banco
docker volume ls                                             # srcs_db_data e srcs_wp_data
docker volume inspect srcs_db_data                           # mostra o caminho /home/$USER/data/mariadb
```

Mais comandos na seção [Debugging](#debugging).

---

## Arquitetura do Projeto

### Estrutura de Diretórios

```
inception/
├── Makefile                          # Orquestração principal
├── README.md                         # Documentação geral
├── USER_DOC.md                       # Documentação do usuário
├── DEV_DOC.md                        # Este arquivo
├── .gitignore                        # Exclusões do Git
├── arquivos/                         # Subject e avaliação (referência)
└── srcs/
    ├── .env                          # Variáveis de ambiente (NÃO commitar!)
    ├── docker-compose.yml            # Orquestração dos containers
    └── requirements/
        ├── mariadb/
        │   ├── Dockerfile            # Imagem MariaDB custom
        │   ├── conf/
        │   │   └── 50-server.cnf     # Config do servidor MariaDB
        │   └── tools/
        │       └── init_db.sh        # Script de inicialização do BD
        ├── nginx/
        │   ├── Dockerfile            # Imagem NGINX custom
        │   └── conf/
        │       └── nginx.conf        # Config do servidor NGINX
        ├── wordpress/
        │   ├── Dockerfile            # Imagem WordPress custom
        │   ├── conf/
        │   │   └── www.conf          # Config do PHP-FPM
        │   └── tools/
        │       └── wp_setup.sh       # Script de setup do WordPress
        └── bonus/
            ├── redis/
            │   ├── Dockerfile        # Imagem Redis custom
            │   └── conf/
            │       └── redis.conf    # Config do Redis
            ├── adminer/
            │   └── Dockerfile        # Imagem Adminer custom
            ├── static-site/
            │   ├── Dockerfile        # Imagem do site estático
            │   └── site/
            │       ├── index.html    # Página principal
            │       ├── style.css     # Estilos
            │       └── script.js     # Animações
            ├── dozzle/
            │   └── Dockerfile        # Imagem Dozzle custom
            └── ftp/
                ├── Dockerfile        # Imagem FTP custom
                ├── conf/
                │   └── vsftpd.conf   # Config do vsftpd
                └── tools/
                    └── ftp_setup.sh  # Script de setup do FTP
```

---

## Fluxo de Comunicação entre Containers

```
[Cliente HTTPS] → :443 → [NGINX]
                            ├──→ FastCGI :9000 → [WordPress/PHP-FPM] → TCP :3306 → [MariaDB]
                            │                                                ↑
                            ├──→ Proxy :8080 → [Adminer] ────────────────────┘
                            │
                            ├──→ Proxy :8081 → [Static Site]
                            │
                            └──→ Proxy :8082 → [Dozzle] ↔ Leitura de logs (docker.sock)

[WordPress] ↔ TCP :6379 ↔ [Redis]
[Cliente FTP] → :21 / :30000-30009 → [FTP Server] ↔ Volume: wp_data
```

1. **NGINX** recebe a request HTTPS na porta 443
2. Se é um arquivo `.php`, faz proxy via FastCGI para `wordpress:9000`
3. Se é a rota `/adminer`, faz reverse proxy para `adminer:8080`
4. Se é a rota `/static`, faz reverse proxy para `static-site:8081`
5. Se é a rota `/dozzle`, faz reverse proxy para `dozzle:8082`
6. **WordPress/PHP-FPM** processa o PHP, consulta o banco via `mariadb:3306` e usa cache no `redis:6379`
7. O **FTP** permite acesso direto via porta 21 aos arquivos do WordPress no volume compartilhado

### Resolução de Nomes

Os containers se comunicam pelo **nome do serviço** definido no `docker-compose.yml`:
- `mariadb` → resolve para o IP do container MariaDB
- `wordpress` → resolve para o IP do container WordPress
- `nginx` → resolve para o IP do container NGINX

Isso funciona graças à rede Docker bridge customizada `inception`.

---

## Detalhes por Container

### MariaDB

| Aspecto | Detalhe |
|---------|---------|
| **Base** | `debian:bookworm` |
| **Pacotes** | `mariadb-server`, `mariadb-client` |
| **Porta** | 3306 (exposta internamente) |
| **Volume** | `/var/lib/mysql` → `/home/<login>/data/mariadb` |
| **Entrypoint** | `init_db.sh` |

**Fluxo de inicialização (`init_db.sh`):**
1. Verifica se o diretório do BD já existe
2. Se não: `mysql_install_db` → bootstrap com `mysqld --bootstrap`
3. Remove usuários anônimos, root remoto, DB test
4. Cria database e usuário para WordPress
5. Executa `mysqld --user=mysql` em foreground

### WordPress

| Aspecto | Detalhe |
|---------|---------|
| **Base** | `debian:bookworm` |
| **Pacotes** | PHP 8.2-FPM + extensões, WP-CLI, mariadb-client |
| **Porta** | 9000 (PHP-FPM TCP) |
| **Volume** | `/var/www/html` → `/home/<login>/data/wordpress` |
| **Entrypoint** | `wp_setup.sh` |

**Fluxo de inicialização (`wp_setup.sh`):**
1. Loop aguardando MariaDB ficar pronto (testa conexão)
2. Se `wp-config.php` não existe:
   - `wp core download` → baixa WordPress
   - `wp config create` → gera wp-config.php
   - `wp core install` → instala WordPress
   - `wp user create` → cria usuário editor adicional
3. `chown www-data:www-data` em tudo
4. Executa `php-fpm8.2 -F` em foreground

### NGINX

| Aspecto | Detalhe |
|---------|---------|
| **Base** | `debian:bookworm` |
| **Pacotes** | `nginx`, `openssl` |
| **Porta** | 443 (TLS) |
| **Volume** | `/var/www/html` (readonly dos arquivos WP) |
| **CMD** | `nginx -g "daemon off;"` |

**Certificado SSL:**
- Gerado no build com `openssl req -x509`
- Válido por 365 dias
- Apenas TLSv1.2 e TLSv1.3 habilitados

### Redis (Bônus)

| Aspecto | Detalhe |
|---------|---------|
| **Base** | `debian:bookworm` |
| **Pacotes** | `redis-server` |
| **Porta** | 6379 (exposta internamente) |
| **Config** | `maxmemory 128mb`, `allkeys-lru` |

### Adminer (Bônus)

| Aspecto | Detalhe |
|---------|---------|
| **Base** | `debian:bookworm` |
| **Pacotes** | `php8.2-cli`, `php8.2-mysql`, `curl` |
| **Porta** | 8080 (exposta internamente) |
| **Execução**| PHP Built-in server (`php -S`) |

### Site Estático (Bônus)

| Aspecto | Detalhe |
|---------|---------|
| **Base** | `debian:bookworm` |
| **Pacotes** | `python3` |
| **Porta** | 8081 (exposta internamente) |
| **Execução**| `python3 -m http.server` |

### Dozzle (Bônus)

| Aspecto | Detalhe |
|---------|---------|
| **Base** | `debian:bookworm` |
| **Binário** | Dozzle, extraído da imagem oficial `amir20/dozzle:v11.6.1` via multi-stage |
| **Porta** | 8082 (exposta internamente) |
| **Volume** | `/var/run/docker.sock` para leitura de logs |
| **Execução**| `dozzle --addr 0.0.0.0:8082 --base /dozzle` |

### FTP Server (Bônus)

| Aspecto | Detalhe |
|---------|---------|
| **Base** | `debian:bookworm` |
| **Pacotes** | `vsftpd` |
| **Porta** | 21, 30000-30009 (expostas ao host) |
| **Volume** | `/var/www/html` (compartilhado com WordPress) |
| **Entrypoint**| Cria usuário dinamicamente e roda `vsftpd` |

---

## Variáveis de Ambiente

Definidas em `srcs/.env`, exceto `LOGIN`, `DATA_DIR` e `DOMAIN_NAME`, que o Makefile deriva do `$USER` e exporta para o compose (`make LOGIN=fulano` sobrescreve):

| Variável | Usado por | Descrição |
|----------|-----------|-----------|
| `DOMAIN_NAME` | WordPress, NGINX | Gerado pelo Makefile como `<login>.42.fr` (não fica no `.env`) |
| `MYSQL_ROOT_PASSWORD` | MariaDB | Senha do root do MySQL |
| `MYSQL_DATABASE` | MariaDB, WordPress | Nome do banco de dados |
| `MYSQL_USER` | MariaDB, WordPress | Usuário do banco |
| `MYSQL_PASSWORD` | MariaDB, WordPress | Senha do usuário do banco |
| `WP_TITLE` | WordPress | Título do site WordPress |
| `WP_ADMIN_USER` | WordPress | Nome do usuário admin |
| `WP_ADMIN_PASSWORD` | WordPress | Senha do admin |
| `WP_ADMIN_EMAIL` | WordPress | Email do admin |
| `WP_USER` | WordPress | Nome do segundo usuário |
| `WP_USER_PASSWORD` | WordPress | Senha do segundo usuário |
| `WP_USER_EMAIL` | WordPress | Email do segundo usuário |
| `FTP_USER` | FTP | Nome do usuário do FTP |
| `FTP_PASSWORD` | FTP | Senha do usuário do FTP |

---

## Rede Docker

```yaml
networks:
  inception:
    driver: bridge
```

- **Tipo**: Bridge (rede isolada)
- **DNS interno**: Docker resolve nomes de serviço automaticamente
- **Isolamento**: Containers só se comunicam dentro da rede `inception`
- **Proibido**: `network: host`, `--link`, `links:`

---

## Volumes e Persistência

```yaml
volumes:
  db_data:
    driver: local
    driver_opts:
      type: none
      device: ${DATA_DIR}/mariadb
      o: bind
  wp_data:
    driver: local
    driver_opts:
      type: none
      device: ${DATA_DIR}/wordpress
      o: bind
```

Usamos **named volumes com bind mount** para:
- Manter o gerenciamento do Docker (`docker volume ls`)
- Ter controle do path no host (`/home/<login>/data/`)
- Garantir persistência após `docker compose down`
- Dados sobrevivem reboot da máquina

---

## Decisões Técnicas

### Por que Debian Bookworm?

O subject exige a **penúltima versão estável**. Bookworm (12) é a penúltima, sendo Trixie (13) a atual.

### Por que PHP-FPM em TCP e não Unix Socket?

Unix sockets só funcionam no mesmo filesystem. Como NGINX e WordPress estão em containers diferentes, usamos TCP na porta 9000.

### Por que `--bootstrap` no MariaDB?

O `mysqld --bootstrap` permite executar SQL de inicialização sem iniciar o servidor completo. É mais seguro e determinístico que usar `mysqld_safe` + `mysql` client.

### Por que WP-CLI?

Automatiza completamente a instalação do WordPress sem interface web. Essencial para idempotência — se já instalado, não reinstala.

---

## Debugging

### Acessar shell de um container

```bash
docker exec -it nginx /bin/bash
docker exec -it wordpress /bin/bash
docker exec -it mariadb /bin/bash
```

### Verificar a rede

```bash
docker network inspect srcs_inception
```

### Verificar volumes

```bash
docker volume ls
docker volume inspect srcs_db_data
docker volume inspect srcs_wp_data
```

### Testar a conexão SSL

```bash
openssl s_client -connect <login>.42.fr:443 -tls1_2
openssl s_client -connect <login>.42.fr:443 -tls1_3
```

### Testar MariaDB diretamente

```bash
docker exec -it mariadb mariadb -u wpuser -p wordpress
```

### Verificar PHP-FPM

```bash
docker exec -it wordpress ps aux | grep php-fpm
```

---

## Checklist de Avaliação

- [ ] Projeto roda dentro de uma VM
- [ ] Cada serviço em container dedicado
- [ ] Dockerfiles customizados (sem imagens prontas)
- [ ] Base: penúltima versão estável (Debian Bookworm)
- [ ] Apenas porta 443 exposta (NGINX)
- [ ] TLSv1.2 ou TLSv1.3 apenas
- [ ] Rede Docker bridge customizada
- [ ] Sem `network: host` ou `--link`
- [ ] Volumes persistentes em `/home/login/data/`
- [ ] Containers reiniciam automaticamente (`restart: always`)
- [ ] Sem senhas hardcoded nos Dockerfiles
- [ ] Credenciais em `.env` (neste repo de portfólio o `.env` está versionado de propósito)
- [ ] WordPress com 2 usuários (1 admin + 1 editor)
- [ ] MariaDB com database e usuário configurados
- [ ] Makefile funcional (all, clean, fclean, re)
- [ ] Dados sobrevivem a reboot
