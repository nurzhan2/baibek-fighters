"""Поддельный OpenAI-совместимый сервер для локальной проверки ИИ-помощника без ключа и денег.

    python scripts/fake_ai_server.py 8099
    # в backend/.env:  AI_BASE_URL=http://127.0.0.1:8099/v1   AI_API_KEY=fake
    # в админке: Настройки → ИИ-помощник включён

Отвечает на /v1/chat/completions правдоподобным JSON по виду запроса (фото / план тренировок / план питания / чат).
"""
import json
import sys
from datetime import date, timedelta
from http.server import BaseHTTPRequestHandler, HTTPServer


def reply_for(body: dict) -> str:
    messages = body.get("messages", [])
    last = messages[-1]["content"] if messages else ""
    if isinstance(last, list):  # запрос с картинкой (vision)
        return json.dumps({"items": [
            {"name": "Плов с говядиной", "grams": 320, "kcal": 560, "protein": 24, "fat": 24, "carbs": 61,
             "confidence": 0.86}], "comment": "Порция оценена по размеру тарелки."}, ensure_ascii=False)
    if "план тренировок" in last:
        start = date.today()
        days = [{"date": (start + timedelta(days=i)).isoformat(), "type": "home" if i % 3 == 1 else "rest",
                 "title": "ОФП дома" if i % 3 == 1 else "Отдых", "duration_min": 35,
                 "exercises": ["Отжимания 4×15", "Планка 3×45 с", "Приседания 4×20"] if i % 3 == 1 else []}
                for i in range(7)]
        return json.dumps({"summary": "Неделя вокруг ваших занятий в зале.", "days": days,
                           "tips": ["Пейте воду", "Спите 7-9 часов"]}, ensure_ascii=False)
    if "план питания" in last:
        meals = [{"meal": m, "title": t, "items": ["гречка — 150 г", "курица — 150 г"], "kcal": 700, "protein": 40,
                  "fat": 20, "carbs": 80} for m, t in (("breakfast", "Овсянка"), ("lunch", "Плов"),
                                                     ("dinner", "Курица с гречкой"), ("snack", "Творог"))]
        return json.dumps({"summary": "Меню под вашу норму.", "days": [{"day": 1, "meals": meals}],
                           "tips": ["Белок после тренировки"]}, ensure_ascii=False)
    return "Это тестовый ответ тренера: больше спите, пейте воду и не гоните вес."


class Handler(BaseHTTPRequestHandler):
    def do_POST(self):
        length = int(self.headers.get("Content-Length", 0))
        body = json.loads(self.rfile.read(length) or b"{}")
        text = reply_for(body)
        out = json.dumps({"choices": [{"message": {"role": "assistant", "content": text}}]}).encode()
        self.send_response(200)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(out)))
        self.end_headers()
        self.wfile.write(out)

    def log_message(self, *args):
        pass


if __name__ == "__main__":
    port = int(sys.argv[1]) if len(sys.argv) > 1 else 8099
    print(f"fake AI on http://127.0.0.1:{port}/v1")
    HTTPServer(("127.0.0.1", port), Handler).serve_forever()
