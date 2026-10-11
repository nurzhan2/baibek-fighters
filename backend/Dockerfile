FROM python:3.12-slim
WORKDIR /app
ENV PYTHONUNBUFFERED=1 TZ=Asia/Almaty
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
COPY . .
# не root: даже при взломе приложения нет прав на систему контейнера; пишем только в uploads и logs
RUN useradd --system --uid 10001 --home /app app \
    && mkdir -p /app/uploads /app/logs \
    && chown -R app:app /app/uploads /app/logs
USER app
# миграции при старте, затем сервер; --proxy-headers нужен за Caddy/nginx, чтобы лимиты видели реальный IP клиента
CMD ["sh", "-c", "alembic upgrade head && uvicorn app.main:app --host 0.0.0.0 --port 8000 --proxy-headers --forwarded-allow-ips='*' --timeout-keep-alive 75"]
