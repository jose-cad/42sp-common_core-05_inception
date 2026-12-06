NAME        = inception
# Login vem do usuário do sistema ($USER); sobrescreva com: make LOGIN=fulano
LOGIN       ?= $(USER)
DATA_DIR    = /home/$(LOGIN)/data
DOMAIN_NAME = $(LOGIN).42.fr
export LOGIN DATA_DIR DOMAIN_NAME
DOCKER_CONF = srcs/docker-compose.yml
ENV_FILE    = srcs/.env

COMPOSE     = docker compose -f $(DOCKER_CONF) --env-file $(ENV_FILE)

GREEN       = \033[0;32m
RED         = \033[0;31m
RESET       = \033[0m

all: build up

build:
	@echo "$(GREEN)Preparando diretórios de dados em $(DATA_DIR)...$(RESET)"
	@mkdir -p $(DATA_DIR)/mariadb
	@mkdir -p $(DATA_DIR)/wordpress
	@$(COMPOSE) build

up:
	@echo "$(GREEN)Subindo containers do Inception...$(RESET)"
	@$(COMPOSE) up -d

down:
	@echo "$(RED)Parando e removendo containers...$(RESET)"
	@$(COMPOSE) down

stop:
	@$(COMPOSE) stop

start:
	@$(COMPOSE) start

status:
	@$(COMPOSE) ps

restart: down up

logs:
	@$(COMPOSE) logs -f

# clean/fclean removem só o que este compose criou; nada de outros projetos da máquina
clean:
	@echo "$(RED)Removendo containers, rede e imagens do Inception...$(RESET)"
	@$(COMPOSE) down --rmi all --remove-orphans

fclean:
	@echo "$(RED)Removendo volumes e dados persistentes em $(DATA_DIR)...$(RESET)"
	@$(COMPOSE) down --rmi all --volumes --remove-orphans
	@sudo rm -rf $(DATA_DIR)
	@echo "$(GREEN)Limpeza completa concluída.$(RESET)"

re: fclean all

.PHONY: all build up down stop start restart status logs clean fclean re
