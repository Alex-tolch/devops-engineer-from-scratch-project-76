VAULT_FILE := group_vars/webservers/vault.yml
prepare deploy vault-edit vault-view: export ANSIBLE_VAULT_PASSWORD_FILE ?= $(HOME)/.config/hexlet-76/vault-password

.PHONY: install prepare setup deploy check test vault-edit vault-view

install:
	ansible-galaxy install -r requirements.yml

prepare: install
	ansible-playbook -i inventory.ini playbook.yml --tags setup

setup: prepare

deploy:
	ansible-playbook -i inventory.ini playbook.yml --tags deploy $(ANSIBLE_ARGS)

check:
	@test -n "$$APP_URL" || { echo "Укажите адрес приложения в APP_URL, например make check APP_URL=https://hexlet76.duckdns.org" >&2; exit 1; }
	@./scripts/check-release.sh "$$APP_URL"

test:
	bash -n scripts/check-release.sh
	ansible-playbook -i inventory.ini playbook.yml --syntax-check

vault-edit:
	ansible-vault edit $(VAULT_FILE)

vault-view:
	ansible-vault view $(VAULT_FILE)
