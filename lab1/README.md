# Лабораторная 1. Dockerfile

[Dockerfile.bad](Dockerfile.bad) и [Dockerfile](Dockerfile) запускают одного и того же бота «Нейровыся» командой `python app.py` из `/app`. База SQLite лежит в `/state/bot.sqlite3`. При запуске `/state` подключается как том.

В проверке `check.sh` бот ответил на `/start` в обоих контейнерах. Telegram при этом подменён. Запись об ответе на учебный вопрос сохранилась после пересоздания контейнера с тем же томом.

## Чем отличаются Dockerfile

### 1. Размер образа

```dockerfile
# Dockerfile.bad
FROM python:3.12-bookworm

# Dockerfile
FROM python:3.12-slim-bookworm
```

Полный образ содержит компиляторы и другие инструменты, которые боту при запуске не нужны. Из-за них приходится скачивать больше данных. В `slim` остаётся та же версия Python. Собранный плохой образ занял **1,67 ГБ**, хороший — **416 МБ**.

### 2. Установка зависимостей

```dockerfile
# Dockerfile.bad
COPY . .
RUN python -m pip install --no-cache-dir -r requirements.txt -c requirements-production.constraints.txt

# Dockerfile
COPY requirements.txt requirements-production.constraints.txt ./
RUN python -m pip install --no-cache-dir -r requirements.txt -c requirements-production.constraints.txt
COPY . .
```

В плохом варианте `COPY . .` идёт перед `pip install`. Стоит поменять обработчик бота, и Docker при следующей сборке заново установит все пакеты. В хорошем варианте сначала копируются два файла с зависимостями. Пока они не меняются, Docker может взять готовый слой с пакетами из кэша.

### 3. Права процесса

В `Dockerfile.bad` нет `USER`, поэтому бот запускается от `root`. С такими правами процесс может менять системные файлы внутри контейнера. Боту достаточно читать код и писать в базу.

```dockerfile
# Dockerfile
RUN groupadd --gid 10001 bot \
    && useradd --uid 10001 --gid bot --no-create-home bot \
    && install -d -o bot -g bot /state
USER bot
```

В хорошем варианте создаётся пользователь `bot` с UID `10001`. Он может читать код и писать в `/state`. Этого хватает, чтобы запустить бота и сохранить ответы в SQLite.

## Две плохие практики при запуске

1. **Запускать бота без тома.** Тогда `bot.sqlite3` лежит в слое самого контейнера. При замене контейнера база с ответами пропадёт. С томом на `/state` новый контейнер сможет открыть ту же базу.
2. **Запускать контейнер без лимита памяти.** Если расход памяти у бота резко вырастет, её может не хватить другим контейнерам на той же машине. Лимит выбирается по замерам обычной нагрузки.
