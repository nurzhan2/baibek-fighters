"""Встраивает assets/demo/app_config.json (демо-конфиг зала, формат GET /app/config) в Dart-константу.
Чтение через rootBundle асинхронное и не работает в fake-async тестах, поэтому демо берёт строку из кода.
Запуск после правки json: python tool/gen_demo_config.py"""
import json
import os

root = os.path.join(os.path.dirname(__file__), '..')
src = os.path.join(root, 'assets', 'demo', 'app_config.json')
data = json.load(open(src, encoding='utf-8'))  # заодно проверяем, что json валиден
text = json.dumps(data, ensure_ascii=False, separators=(',', ':'))
out = os.path.join(root, 'lib', 'data', 'demo_app_config.dart')
with open(out, 'w', encoding='utf-8', newline='\n') as f:
    f.write('// СГЕНЕРИРОВАНО tool/gen_demo_config.py из assets/demo/app_config.json — не править руками.\n')
    f.write("const String kDemoAppConfig = r'''" + text + "''';\n")
print('ok', out)
