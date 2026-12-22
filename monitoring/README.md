# Практика 6. Мониторинг

Стенд запускается на Docker Desktop с раннером в WSL Ubuntu. Проверка выполняется командой `bash monitoring/deploy.sh` из корня репозитория. Workflow Monitoring вызывает тот же скрипт при push в ветку monitoring.

## Предварительные условия

* В проекте pr2 работают app и app-db в сети pr2_app_net, в pr4 работают mattermost и mattermost-postgres в сети mattermost_network.
* Для новой установки в локальном .env задаются уникальные DB_PASSWORD, DB_POSTGRES_PASSWORD, GRAFANA_PASSWORD и PG_EXPORTER_PASSWORD. Используйте случайные шестнадцатеричные значения. Секреты остаются вне Git.
* Сначала выполните `docker build -t app-backend:1.0.0 backend`, затем `docker compose -p pr2 -f docker-compose.yml up -d --build`. Для Mattermost нужны внешняя сеть mattermost_network и тома mattermost_data и mattermost_logs. Запуск выполняется командой `docker compose -p pr4 -f docker-compose.prod.yml up -d`.
* В appdb создаётся роль exporter с LOGIN и членством в pg_read_all_stats. Задайте пароль интерактивно через команду psql `\password exporter`. Для роли включён default_transaction_read_only. Сбор WAL отключён, чтобы не выдавать дополнительные права.
* В закрытом файле ~/.config/devopsik/monitoring.env на раннере с правами 600 нужны GRAFANA_PASSWORD и PG_EXPORTER_PASSWORD из .env. В WSL используются docker.exe и curl.exe. Конфигурации включаются в локальные образы. Перед развёртыванием проверяются Compose, конфигурация Prometheus и файлы правил.

## Проверка

Откройте [цели](http://localhost:9090/targets) и [Grafana](http://localhost:3000). Ожидаются четыре UP, pg_up равен 1, доступны три дашборда. Для Docker Desktop метрики хоста описывают Linux-среду Docker. Использованы [1860](https://grafana.com/grafana/dashboards/1860), [14282](https://grafana.com/grafana/dashboards/14282) и [9628](https://grafana.com/grafana/dashboards/9628). Номер 11003 из задания ведёт на Metasploit dashboard.

Адрес входящего вебхука хранится в Grafana. Для чистого тома grafana_data создайте контакт Mattermost через совместимый Slack webhook с внутренним адресом сервиса mattermost на порту 8065. В политике уведомлений выберите этот контакт. Настройте два правила Grafana с условием ниже 1 в течение минуты для `up` и `min(pg_up{job="postgres"}) or vector(0)`. Проверьте тестовое сообщение. При остановке только учебной app-db метрика pg_up падает до нуля, хотя сам экспортёр продолжает отвечать. После запуска app-db ожидается Resolved. Не удаляйте тома при повторном запуске.
