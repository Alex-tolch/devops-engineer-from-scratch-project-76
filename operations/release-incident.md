# Отказ Redmine после смены порта

21.12.2026, время UTC. На `web1` и `web2` запущен `redmine:6.1.7-alpine` с меткой `release-2`.

В 09:26:14 `make check APP_URL=https://hexlet76.duckdns.org` вернул 0. Обе машины в Datadog имели статус `OK`, получатель уведомлений задан. Балансировщик показывал 100% успешных проверок.

| Запись | Результат |
| --- | --- |
| Симптом | В 09:28:10 `https://hexlet76.duckdns.org/login` вернул HTTP 503. Все 12 попыток дали 503. В 09:29:09 скрипт завершился с кодом 1, `make check` — с кодом 2. |
| Изменение | В 09:26:14 запустили `make deploy ANSIBLE_ARGS='-e redmine_port=3001'` при `app_release=release-2`. В `group_vars` остался порт 80. В 09:28:09 Ansible завершился с `failed=0` на обоих хостах. |
| Гипотеза | Redmine работает на новом порту, а балансировщик обращается к старому. |
| Проверка | На обоих серверах `docker inspect` показал `{"3000/tcp":[{"HostIp":"0.0.0.0","HostPort":"3001"}]}`. Запрос к `127.0.0.1:3001/login` вернул HTTP 200, к `127.0.0.1:80/login` — ошибку соединения (curl 7). |
| Логи | В `docker logs --tail 60 redmine` видны `Listening on http://0.0.0.0:3000` и `Completed 200 OK`. Приложение не видело отказа. |
| Datadog | `http_check` для `http://127.0.0.1:80/login` получил `Connection refused`. [Монитор](https://app.datadoghq.com/monitors/356433559) зафиксировал уведомления в 09:27:19 для `web1` и в 09:28:19 для `web2`. |
| Балансировщик | Целевой порт и проверка `GET /` остались на 80. В 09:32:45 оба узла подключены, ответ — `503 No server is available`. В замере `droplets_health_checks` за 09:34:00 у обоих 0% успешных проверок. |
| Причина | Ansible проверял новый порт 3001 и успешно завершил деплой. Docker перестал принимать подключения на порту 80, который использовали балансировщик и агент. |
| Восстановление | В 09:33:21 запустили `make deploy` без переопределений. На обоих хостах вернулся проброс `80 → 3000`. Образ и метка прежние. В 09:34:39 сайт ответил HTTP 200, в 09:35:18 повторный `make check` вернул 0. |
| Мониторинг после деплоя | Datadog перешёл в `OK` на `web1` в 09:35:19, на `web2` в 09:36:19. В 09:40:00 у обоих узлов 100% успешных проверок балансировщика. |
| Предотвращение | До замены первого контейнера сверять `redmine_port` с `forwarding_rules[].target_port` и `health_check.port` из API DigitalOcean. При расхождении останавливать выпуск через `ansible.builtin.assert`. |

## Проверка портов

```bash
export ANSIBLE_VAULT_PASSWORD_FILE="$HOME/.config/hexlet-76/vault-password"
ansible -i inventory.ini webservers -m ansible.builtin.command \
  -a "docker inspect --format '{% raw %}{{json .HostConfig.PortBindings}}{% endraw %}' redmine"
```
