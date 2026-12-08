# Лабораторная 2. Docker Compose

«Нейровыся» из первой лабы теперь хранит ответы в PostgreSQL. В Compose три сервиса. Сначала запускается `db`, потом `init` готовит базу, затем стартует `bot`.

## PostgreSQL

```yaml
ports:
  - "127.0.0.1:${NEUROVISYA_DB_PORT}:5432"
volumes:
  - postgres_data:/var/lib/postgresql/data
```

В `.env` указан порт `55432`. С компьютера к PostgreSQL можно подключиться по `127.0.0.1:55432`. Бот внутри сети обращается к `db:5432`. Данные PostgreSQL лежат в томе `postgres_data` и сохраняются при пересоздании контейнера. `healthcheck` запускает `pg_isready`, чтобы отличить запущенный контейнер от базы, которая уже принимает подключения.

## Подготовка базы

```yaml
command: ["sh", "-ec", "alembic upgrade head && python import_questions.py"]
depends_on:
  db:
    condition: service_healthy
```

`init` ждёт готовности PostgreSQL, применяет миграции «Нейровыси» и загружает учебный вопрос из ЛР 1. Это одноразовый сервис. Если обе команды прошли, контейнер завершается с кодом `0`.

## Бот

```yaml
build:
  context: ${NEUROVISYA_SOURCE:-.source}
  dockerfile: ../Dockerfile
image: neurovisya-lab2:local
depends_on:
  init:
    condition: service_completed_successfully
```

Compose собирает образ `neurovisya-lab2:local` из соседнего [Dockerfile](Dockerfile). Это хороший вариант из первой лабы, с `slim` и запуском от пользователя `bot`. `init` использует тот же образ. Учебные настройки передаются через `env_file` из [.env](.env). Все контейнеры подключены к одной сети `lab_net` и имеют явные имена `neurovisya-lab2-db`, `neurovisya-lab2-init` и `neurovisya-lab2-bot`.

## Проверка

Проверка запускается из корня репозитория. Для сборки нужна локальная копия «Нейровыси» с коммитом `c1923cc`.

```sh
./lab2/check.sh "/путь/к/Нейровысе"
```

PostgreSQL перешёл в `healthy`, `init` загрузил один вопрос и завершился с кодом `0`. Бот ответил на тестовый `/start` с подменой Telegram. После пересоздания контейнера PostgreSQL в базе остался записанный ответ. При запуске одного `db` порт `127.0.0.1:55432` был доступен с компьютера.

Для запуска в Telegram в `lab2/.env.local` нужно указать `BOT_TOKEN` отдельного тестового бота и выполнить `./lab2/compose.sh "/путь/к/Нейровысе" up -d --build`.

## Ответы на вопросы

**Можно ли ограничить CPU и память?** Да, через `deploy.resources.limits`. В этой работе лимиты заданы для PostgreSQL.

```yaml
deploy:
  resources:
    limits:
      cpus: "1.0"
      memory: 512M
```

Это максимум одного ядра по времени CPU и 512 МиБ памяти.

**Как запустить только один сервис?** В папке `lab2` выполнить `docker compose up -d --no-deps db`. `db` — имя сервиса, а `--no-deps` отключает автоматический запуск его зависимостей. Бот без подготовленной базы работать не сможет, даже если запустить его с этим флагом.
