# Деплой Redmine с Ansible

[![hexlet-check](https://github.com/Alex-tolch/devops-engineer-from-scratch-project-76/actions/workflows/hexlet-check.yml/badge.svg)](https://github.com/Alex-tolch/devops-engineer-from-scratch-project-76/actions/workflows/hexlet-check.yml)

[Открыть Redmine](https://hexlet76.duckdns.org/)

Два сервера DigitalOcean с Ubuntu 24.04 и Docker, общая база PostgreSQL 17. Балансировщик принимает HTTPS на 443 и передаёт HTTP на порт 80.

## Установка

Нужны Linux или WSL, Git, Bash, Make, curl, OpenSSH и Python 3.10+ с `venv`. В Ubuntu установите пакет `python3-venv`.

```bash
git clone https://github.com/Alex-tolch/devops-engineer-from-scratch-project-76.git
cd devops-engineer-from-scratch-project-76
python3 -m venv ~/.venvs/hexlet-76
source ~/.venvs/hexlet-76/bin/activate
pip install 'ansible-core>=2.17'
make install
make test
```

`make install` ставит зависимости из [requirements.yml](requirements.yml). `make test` проверяет синтаксис плейбука и скрипта без доступа к серверам.

## Настройка

- В [inventory.ini](inventory.ini) укажите SSH-пользователя и адреса двух хостов в группе `webservers`.
- В [group_vars/all.yml](group_vars/all.yml) задайте `redmine_port`. Укажите тот же порт для балансировщика и его проверки `GET /`.
- В [group_vars/webservers/vars.yml](group_vars/webservers/vars.yml) укажите параметры PostgreSQL и `datadog_site`. Разрешите доступ к базе с обоих серверов. Пользователю БД нужны права `USAGE` и `CREATE` на схему `public`.
- Направьте A-запись домена на балансировщик и подключите сертификат к правилу HTTPS. На этом стенде сертификат обновляется вручную.

Сохраните пароль Ansible Vault вне репозитория в `~/.config/hexlet-76/vault-password` с правами `600` или задайте путь через `ANSIBLE_VAULT_PASSWORD_FILE`. Команда `make vault-edit` открывает [vault.yml](group_vars/webservers/vault.yml) с переменными `vault_redmine_db_password`, `vault_redmine_secret_key_base` и `vault_datadog_api_key`.

## Деплой

Проверьте SSH-доступ к обоим серверам. Для ключа из Windows в WSL используйте `ssh-add - < /mnt/c/Users/USER/.ssh/hexlet76_ed25519`.

```bash
eval "$(ssh-agent -s)"
ssh-add ~/.ssh/hexlet76_ed25519
make prepare
make deploy
make check APP_URL=https://hexlet76.duckdns.org
```

`make prepare` запускает тег `setup` и настраивает pip, Docker и агент Datadog. Роль `geerlingguy.docker` автоматически подключает репозиторий Docker перед установкой пакетов. Агент работает только на `webservers` и проверяет локальный `/login`.

Для нового выпуска измените метку `app_release` в [group_vars/all.yml](group_vars/all.yml). Оставьте тег образа `redmine_version` прежним. Повторите `make deploy` и `make check`.

- `make deploy` запускает тег `deploy` и сверяет образ и метку на каждом сервере.
- `make check` проверяет сертификат и ждёт HTTP 200 на `/login`. До 12 попыток с паузой 5 секунд и тайм-аутом 10 секунд.

[Журнал учебного отказа и восстановления](operations/release-incident.md)
