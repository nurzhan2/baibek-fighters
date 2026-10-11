#!/bin/sh
# s14: витрина экранов docs/screens/final/app — каждый набор в отдельном процессе flutter test
# (декодирование фото в тестовом движке надёжно только в первом тесте процесса).
set -e
cd "$(dirname "$0")/.."
rm -rf ../docs/screens/final/app/*
for name in "клиент 360x640-ru" "клиент 430x932-ru" "клиент 360x640-kk" "клиент 430x932-kk-font130" "клиент 360x640-ru-font130" \
            "клиент: вход" "клиент: состояния" "клиент: загрузка" \
            "staff admin 360x640-ru" "staff admin 430x932-ru" "staff admin 360x640-kk" "staff admin 430x932-kk-font130" "staff admin 360x640-ru-font130" "staff trainer1 430x932-ru"; do
  flutter test --dart-define=SHOTS=true test/final_screens_test.dart --plain-name "$name" | tail -1
done
python tool/make_final_compare.py
