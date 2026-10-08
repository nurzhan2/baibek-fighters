#!/bin/sh
# Раунд сверки: сборка web → скриншоты до расписания → картинки сравнения с референсом
cd "$(dirname "$0")/.." || exit 1
flutter build web --release --dart-define=DEMO=true >/dev/null 2>&1 || { echo build failed; exit 1; }
CORE_ONLY=1 python tool/screenshots.py >/dev/null 2>&1
python tool/make_refcompare.py
