FROM python:3.12-slim
WORKDIR /app
ENV PYTHONUNBUFFERED=1 TZ=Asia/Almaty
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
COPY . .
# миграции при старте, затем сервер
CMD ["sh", "-c", "alembic upgrade head && uvicorn app.main:app --host 0.0.0.0 --port 8000"]
