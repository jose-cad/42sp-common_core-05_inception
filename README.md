*This project has been created as part of the 42 curriculum by jose-cad.*

# Inception

> `jose-cad` é o login do autor na 42. Esta versão de portfólio é genérica: ao rodar, o projeto usa o **seu** usuário do sistema (`$USER`) para o domínio (`$USER.42.fr`) e para os dados (`/home/$USER/data`). Veja a seção Instructions.

> Um exercício de Administração de Sistemas usando Docker para criar uma infraestrutura virtualizada completa.

## 📋 Description (Visão Geral)

Este projeto configura uma infraestrutura com 3 containers Docker interconectados:

| Serviço | Função | Porta |
|---------|--------|-------|
| **NGINX** | Reverse proxy + TLS termination | 443 |
| **WordPress** | CMS + PHP-FPM | 9000 (interna) |
| **MariaDB** | Banco de dados | 3306 (interna) |

## 🏗️ Arquitetura

```
                 Internet
                    │
                    ▼
             ┌──────────────┐
             │    NGINX      │ :443 (TLSv1.2/1.3)
             │  (SSL/HTTPS)  │
             └──────┬───────┘
                    │ FastCGI :9000
                    ▼
             ┌──────────────┐
             │  WordPress   │
             │  + PHP-FPM   │
             └──────┬───────┘
                    │ TCP :3306
                    ▼
             ┌──────────────┐
             │   MariaDB    │
             │  (Database)  │
             └──────────────┘
```

## 🚀 Instructions (Como Usar)

### Pré-requisitos
- Docker e Docker Compose instalados
- Máquina Virtual (recomendado)

### Setup Inicial

> **Login genérico:** o projeto não tem usuário fixo. O Makefile usa o usuário do sistema
> (`$USER`) como `LOGIN`; dele derivam os dados em `/home/$USER/data` e o domínio
> `$USER.42.fr`. Para usar outro login: `make LOGIN=fulano` (o `/home/fulano` precisa existir
> e ter permissão de escrita). Rode sempre via `make`, não `docker compose` direto.

1. **Configurar o domínio** (adicionar ao `/etc/hosts`):
   ```bash
   sudo sh -c "echo '127.0.0.1 $USER.42.fr' >> /etc/hosts"
   ```

2. **Configurar credenciais** — editar `srcs/.env` com suas senhas.

3. **Build e start:**
   ```bash
   make
   ```

4. **Acessar:** `https://<seu-usuario>.42.fr`

### Comandos Disponíveis

| Comando | Descrição |
|---------|-----------|
| `make` | Build + start de todos os containers |
| `make up` | Start dos containers |
| `make down` | Stop e remoção dos containers |
| `make stop` | Pausa os containers |
| `make start` | Resume os containers pausados |
| `make restart` | Reinicia os containers |
| `make logs` | Exibe os logs em tempo real |
| `make status` | Status dos containers |
| `make clean` | Remove containers, rede e imagens do projeto |
| `make fclean` | `clean` + volumes e dados do projeto (não toca em outros containers/imagens da máquina) |
| `make re` | Rebuild completo do zero |

---

## 🔒 Segurança

- TLS v1.2/v1.3 obrigatório (sem HTTP puro)
- Senhas em arquivo `.env`. **Neste repositório de portfólio o `.env` está versionado de propósito**, com senhas de teste, para qualquer pessoa conseguir rodar; num projeto real ele fica fora do Git
- Containers isolados em rede Docker bridge
- Sem `network: host` ou `--link`
- Certificados SSL auto-gerados

## 📊 Comparações Técnicas

### Docker vs. Máquinas Virtuais

| Aspecto | Docker | VM |
|---------|--------|----|
| **Isolamento** | Nível de processo (namespaces) | Nível de hardware (hypervisor) |
| **Overhead** | Mínimo (compartilha kernel) | Significativo (OS completo) |
| **Startup** | Segundos | Minutos |
| **Tamanho** | MBs | GBs |
| **Portabilidade** | Imagens universais | Arquivos de disco grandes |
| **Segurança** | Menor isolamento | Isolamento mais forte |

### Secrets vs. Variáveis de Ambiente

| Aspecto | Docker Secrets | Variáveis de Ambiente |
|---------|----------------|------------------------|
| **Armazenamento** | Arquivo montado em `/run/secrets/` (tmpfs) | Ambiente do processo |
| **Visibilidade** | Só o serviço que declara o secret | `docker inspect`, `/proc/<pid>/environ`, processos filhos |
| **Risco de vazar** | Baixo | Médio (logs, dumps, `env`) |
| **Simplicidade** | Exige ler o arquivo na aplicação | Leitura direta (`$VAR`) |
| **Uso neste projeto** | — | ✅ (`srcs/.env`, obrigatório pelo subject) |

### Volumes vs. Bind Mounts

| Aspecto | Volumes | Bind Mounts |
|---------|---------|-------------|
| **Gerenciamento** | Docker gerencia | Usuário gerencia |
| **Localização** | `/var/lib/docker/volumes/` | Qualquer path do host |
| **Portabilidade** | Alta (nomeados) | Depende do path |
| **Backup** | Via `docker volume` | Direto no filesystem |
| **Performance** | Otimizada pelo Docker | Direto no FS do host |
| **Uso neste projeto** | Sim (com driver_opts bind) | — |

### Rede de Container vs. Rede Host

| Aspecto | Container Network | Host Network |
|---------|-------------------|--------------|
| **Isolamento** | Rede isolada por bridge | Compartilha rede do host |
| **Segurança** | Mais seguro (sem exposição) | Menos seguro |
| **Comunicação** | Por nome do serviço (DNS) | localhost direto |
| **Portas** | Mapeamento explícito | Usa portas do host |
| **Uso neste projeto** | ✅ (bridge customizada) | ❌ (proibido) |

## 🧭 Design Choices (Decisões de Projeto)

- **Debian Bookworm (12)** em todas as imagens: é a penúltima versão estável, já que a Trixie (13) é a atual.
- **Um container por serviço, processo principal como PID 1:** os scripts de entrada terminam com `exec` (`mysqld`, `php-fpm8.2 -F`, `vsftpd`) e o NGINX roda com `daemon off;`. Nada de `tail -f`, `sleep infinity` ou `while true`.
- **NGINX como única porta de entrada (443):** TLS 1.2/1.3 com certificado autoassinado gerado no build; os bônus web (Adminer, site estático, Dozzle) passam por ele como reverse proxy.
- **PHP-FPM em TCP (porta 9000):** NGINX e WordPress estão em containers diferentes, então não compartilham um Unix socket.
- **MariaDB inicializado com `mysqld --bootstrap`:** executa o SQL de configuração sem subir o servidor completo e só roda se o banco ainda não existir.
- **WordPress instalado via WP-CLI:** instalação sem interface web e idempotente: se o `wp-config.php` já existe, não reinstala.
- **Volumes nomeados com `driver_opts` de bind:** o Docker continua gerenciando os volumes, mas os dados ficam em `/home/<login>/data` no host, como pede o subject.
- **Imagens com o nome do serviço e tag `inception`:** cumpre a regra do nome e evita a tag `latest`.
- **FTP no grupo `www-data`:** o usuário do FTP edita os arquivos do WordPress sem tomar posse deles, e o PHP-FPM continua gravando uploads e plugins.
- **`clean`/`fclean` restritos ao projeto:** usam `docker compose down`, sem `prune` global, para não apagar containers, imagens ou volumes de outros projetos da máquina.
- **Login genérico (só nesta versão de portfólio):** o Makefile usa `$USER` como login; dele saem o domínio (`$USER.42.fr`) e o caminho dos dados (`/home/$USER/data`).

### Dozzle: binário extraído, imagem própria

O Dozzle deixou de publicar binário nas releases e passou a ser distribuído só como imagem Docker. O Dockerfile usa um *multi-stage build*: o primeiro estágio parte da imagem oficial (versão fixa, sem `latest`) **apenas para copiar o executável**; a imagem que roda é a do segundo estágio, construída por nós a partir de `debian:bookworm`. Nenhuma imagem pronta é usada como serviço.

## 📚 Resources

- [Documentação do Docker](https://docs.docker.com/) e [Docker Compose](https://docs.docker.com/compose/)
- [Boas práticas para Dockerfiles](https://docs.docker.com/build/building/best-practices/)
- [NGINX: configuração de HTTPS](https://nginx.org/en/docs/http/configuring_https_servers.html)
- [WP-CLI](https://developer.wordpress.org/cli/commands/)
- [MariaDB Server](https://mariadb.com/kb/en/documentation/)
- [Docker secrets](https://docs.docker.com/engine/swarm/secrets/)
