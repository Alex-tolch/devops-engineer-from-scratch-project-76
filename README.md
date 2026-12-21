# Деплой Docker-образов с помощью Ansible

[![hexlet-check](https://github.com/Alex-tolch/devops-engineer-from-scratch-project-76/actions/workflows/hexlet-check.yml/badge.svg)](https://github.com/Alex-tolch/devops-engineer-from-scratch-project-76/actions)

[Открыть Redmine](https://hexlet76.duckdns.org/)

Ansible разворачивает Redmine на двух серверах DigitalOcean. Оба контейнера используют одну базу PostgreSQL. Балансировщик принимает HTTP на порту 80 и HTTPS на порту 443, завершает TLS и передаёт запросы на порт 80 серверов.

Учебный проект Хекслета: https://ru.hexlet.io/programs/devops-engineer-from-scratch
Как это должно работать: https://asciinema.org/a/v4evn7XjCdou7Yh71IG0ljb0W

## Стек

- На серверах установлены Ubuntu 24.04 LTS и Docker Engine. Для Redmine используется Managed PostgreSQL 17.
- Для запуска команд нужен Linux или WSL с Bash, curl, GNU Make, OpenSSH и Ansible Core 2.17 или новее.

## Установка

```bash
git clone https://github.com/Alex-tolch/devops-engineer-from-scratch-project-76.git
cd devops-engineer-from-scratch-project-76
```

Если Ansible ещё не установлен, установите его в виртуальное окружение Python. В Ubuntu для этого понадобится пакет `python3-venv`.

```bash
python3 -m venv ~/.venvs/hexlet-76
source ~/.venvs/hexlet-76/bin/activate
python -m pip install 'ansible-core>=2.17'
```

## Секреты Ansible Vault

Файл [group_vars/webservers/vault.yml](group_vars/webservers/vault.yml) зашифрован целиком. В нём хранятся пароль PostgreSQL `vault_redmine_db_password` и общий ключ приложения `vault_redmine_secret_key_base`. В [vars.yml](group_vars/webservers/vars.yml) на них ссылаются переменные шаблона.

Для подготовки серверов и деплоя нужен пароль от существующего Vault. На машине с Ansible сохраните его вне репозитория в файле `~/.config/hexlet-76/vault-password` с правами `600`. Если он находится в другом месте, задайте путь через `ANSIBLE_VAULT_PASSWORD_FILE`.

- `make vault-edit` открывает секреты в редакторе и шифрует файл после сохранения.
- `make vault-view` выводит расшифрованные значения в терминал. Используйте команду только в приватном сеансе.

## Подготовка серверов

В [inventory.ini](inventory.ini) указаны адреса и SSH-пользователь для серверов `web1` и `web2` группы `webservers`. Настройки ролей находятся в [group_vars/webservers/vars.yml](group_vars/webservers/vars.yml).

Добавьте приватный ключ в SSH-агент. В WSL, если ключ хранится в Windows, замените вторую команду на `ssh-add - < /mnt/c/Users/USER/.ssh/hexlet76_ed25519`, подставив своё имя пользователя вместо `USER`.

```bash
eval "$(ssh-agent -s)"
ssh-add ~/.ssh/hexlet76_ed25519
```

Перед первым запуском проверьте SSH-доступ к обоим серверам из текущего окружения и подтвердите их ключи.

```bash
ssh root@159.223.230.168 hostname
ssh root@167.71.11.145 hostname
make prepare
```

`make prepare` устанавливает роли и коллекции из [requirements.yml](requirements.yml) и запускает [playbook.yml](playbook.yml) с тегом `setup`. Плейбук устанавливает pip и Python-модуль `docker`, проверяет пакеты Docker и запускает службу. Повторять подготовку при каждом выпуске не требуется.

## Деплой Redmine

Проверьте параметры в [group_vars/webservers/vars.yml](group_vars/webservers/vars.yml). Переменная `redmine_port` задаёт порт сервера, который Docker перенаправляет на порт 3000 контейнера. Он должен совпадать с целевым портом балансировщика и портом проверки состояния.

Для новой установки создайте базу и пользователя `redmine` в PostgreSQL. Дайте пользователю права `USAGE` и `CREATE` на схему `public` этой базы. Разрешите подключение с обоих серверов и укажите частное DNS-имя кластера в `redmine_db_host`.

Укажите порт, имя базы и пользователя в `redmine_db_port`, `redmine_db_name` и `redmine_db_user`. Для новой базы обновите пароль через `make vault-edit`. Оба сервера подключаются к PostgreSQL по TLS.

## Выпуск и проверка

В [vars.yml](group_vars/webservers/vars.yml) за выпуск отвечают две переменные.

- `redmine_version` задаёт тег образа `redmine:6.1.7-alpine`. При выпуске конфигурации оставляйте его прежним. Другая версия Redmine может изменить схему БД при запуске.
- `app_release` задаёт ревизию конфигурации и записывается в одноимённую метку контейнера. Для следующего выпуска измените это значение, например с `release-1` на `release-2`, и закоммитьте изменение.

Из корня проекта выполните обе команды по порядку.

```bash
make deploy
make check APP_URL=https://hexlet76.duckdns.org
```

1. `make deploy` запускает только тег `deploy`. Ansible по очереди запускает контейнеры, ждёт HTTP 200 и сверяет образ и метку каждого контейнера с переменными. Несовпадение прерывает выпуск. При изменении метки Docker пересоздаёт контейнер, а при повторном деплое без изменений сохраняет его.
2. `make check` запускает [скрипт проверки](scripts/check-release.sh) с внешней машины. Он запрашивает `/login` через балансировщик и проверяет TLS-сертификат для HTTPS. Только HTTP 200 даёт код выхода 0. Скрипт делает до 12 попыток с паузой 5 секунд и ограничением 10 секунд на запрос.

Выпуск готов, когда обе команды завершились успешно. Для локальной проверки синтаксиса плейбука и скрипта выполните `make test` с установленными зависимостями из `requirements.yml`. Эта команда не подключается к серверам и не запрашивает сайт.

Во время деплоя Ansible формирует временный `/opt/redmine/.env` из [шаблона](templates/redmine.env.j2), передаёт переменные контейнеру через `env_file` и удаляет файл. Вложения хранятся в локальном Docker-томе `redmine_files` на каждом сервере.

## Доступ через балансировщик

Для новой установки смените стандартный пароль администратора Redmine до открытия публичного доступа. Направьте A-запись домена на IP балансировщика, подключите оба сервера и настройте проверку `GET /` на порту `redmine_port`. Для HTTPS загрузите сертификат домена в DigitalOcean и выберите его в правиле HTTPS 443 → HTTP 80.

Для `hexlet76.duckdns.org` сертификат Let's Encrypt загружен вручную. До окончания срока действия его нужно перевыпустить и заменить в правиле балансировщика.

---

<details>
<summary>Автоматические тесты Хекслета</summary>

Тесты запускаются на каждый коммит. За запуск отвечает файл `.github/workflows/hexlet-check.yml` — не удаляйте и не переименовывайте ни его, ни репозиторий.

</details>

## О Хекслете

[Хекслет](https://ru.hexlet.io/) — школа программирования: авторские программы обучения с практикой, поддержкой наставников и реальными проектами, которые остаются в резюме. Этот репозиторий — один из таких проектов.
