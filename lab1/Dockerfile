FROM python:3.12-slim-bookworm

WORKDIR /app
ENV PYTHONUNBUFFERED=1 \
    PYTHONDONTWRITEBYTECODE=1 \
    DATABASE_BACKEND=sqlite \
    DATABASE_PATH=/state/bot.sqlite3 \
    QUESTIONS_CSV_PATH=/app/questions.csv

COPY requirements.txt requirements-production.constraints.txt ./
RUN python -m pip install --no-cache-dir -r requirements.txt -c requirements-production.constraints.txt

COPY . .
RUN groupadd --gid 10001 bot \
    && useradd --uid 10001 --gid bot --no-create-home bot \
    && install -d -o bot -g bot /state
USER bot

CMD ["python", "app.py"]
