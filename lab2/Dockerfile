FROM python:3.12-slim-bookworm

WORKDIR /app
COPY requirements.txt requirements-production.constraints.txt ./
RUN python -m pip install --no-cache-dir -r requirements.txt -c requirements-production.constraints.txt

COPY . .
RUN groupadd --gid 10001 bot \
    && useradd --uid 10001 --gid bot --no-create-home bot
USER bot

CMD ["python", "app.py"]
