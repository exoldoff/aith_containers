# Лабораторная 4. Нейровыся в Kubernetes

В Minikube работают два Deployment по одной реплике — `bot` и `postgres`. Бот и его init-контейнер используют один образ из [Dockerfile второй лабы](../lab2/Dockerfile). Init ждёт доступности PostgreSQL, накатывает миграции Alembic и загружает один учебный вопрос из CSV. После успешного завершения init запускается `python app.py`.

У PostgreSQL есть внутренний Service `postgres:5432`. Он отправляет трафик в под после успешной проверки `pg_isready`. Бот сам опрашивает Telegram, поэтому ему входящий Service не нужен.

Настройки бота и PostgreSQL разнесены по своим ConfigMap и Secret и попадают в контейнеры через `envFrom`. Пароль в манифесте учебный. Токен для запуска передаётся отдельно. У подов есть дополнительные метки `app.kubernetes.io/part-of` и `app.kubernetes.io/component`.

PostgreSQL хранит данные на PVC `postgres-data` на 1 GiB. При обновлении Deployment стратегия `Recreate` сначала останавливает старый под, затем запускает новый с тем же томом.

## Запуск

Из корня репозитория. Для сборки нужна локальная копия Нейровыси.

```bash
minikube start -p itmo-labs --driver=docker
./lab2/compose.sh "/путь/к/Нейровысе" build bot
minikube -p itmo-labs image load neurovisya-lab2:local
```

![Узел Minikube и класс хранилища](screenshots/01-cluster.png)

![Образ бота загружен в Minikube](screenshots/02-image.png)

Для запуска с Telegram нужен токен отдельного тестового бота.

```bash
kubectl --context itmo-labs create namespace lab4
printf 'Токен тестового бота '
read -rs BOT_TOKEN
printf '\n'
printf '%s' "$BOT_TOKEN" | kubectl --context itmo-labs -n lab4 create secret generic bot-telegram --from-file=BOT_TOKEN=/dev/stdin
unset BOT_TOKEN
kubectl --context itmo-labs -n lab4 apply -f lab4/k8s
kubectl --context itmo-labs -n lab4 rollout status deployment/bot
```

После запуска отправить тестовому боту `/start`.

## Проверка

```bash
./lab4/check.sh itmo-labs
```

Скрипт разворачивает оба Deployment во временном namespace. Он подаёт `/start` в обработчик бота через [тест из первой лабы](../lab1/verify.py) с подменой запросов к Telegram. PostgreSQL, миграции и запись ответа настоящие.

Оба пода готовы. По метке `app.kubernetes.io/part-of=neurovisya` видны оба компонента.

![Два Deployment и два готовых пода с метками](screenshots/03-workloads.png)

У Service есть адрес пода PostgreSQL на порту 5432.

![Service postgres и его EndpointSlice](screenshots/04-service.png)

![ConfigMap и Secret для бота и PostgreSQL](screenshots/05-config.png)

![Проверка готовности PostgreSQL через pg_isready](screenshots/06-readiness.png)

Init применил миграции, загрузил один вопрос и завершился с кодом 0.

![Логи и статус init-контейнера](screenshots/07-init.png)

Бот обработал `/start`, после чего тест записал правильный ответ на учебный вопрос.

![Обработка команды и запись ответа](screenshots/08-bot.png)

После удаления пода PostgreSQL появился под с новым именем. PVC остался привязан к тому же тому. Через бота снова прочитали статистику — 1 ответ из 1 правильный.

![Новый под PostgreSQL, тот же том и сохранённый ответ](screenshots/09-persistence.png)
