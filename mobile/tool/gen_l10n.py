"""Генерирует lib/l10n/app_ru.arb и app_kk.arb из tool/strings.py, затем запускает flutter gen-l10n."""
import json
import os
import re
import subprocess
import sys

sys.path.insert(0, os.path.dirname(__file__))
from strings import S  # noqa: E402

root = os.path.join(os.path.dirname(__file__), '..')
out = os.path.join(root, 'lib', 'l10n')


def placeholders(text: str) -> dict:
    # порядок параметров сгенерированной функции = порядок первого появления в русской строке
    names = list(dict.fromkeys(re.findall(r'\{(\w+)(?:,|\})', text)))
    plural = set(re.findall(r'\{(\w+),\s*plural', text))
    return {n: {'type': 'int' if n in plural else 'String'} for n in names}


def build(lang_idx: int, locale: str, with_meta: bool) -> dict:
    d = {'@@locale': locale}
    seen = set()
    for row in S:
        key = row[0]
        assert key not in seen, f'duplicate key {key}'
        seen.add(key)
        text = row[lang_idx]
        d[key] = text
        if with_meta:
            # плейсхолдеры берём из русской строки (общий набор имён)
            ph = placeholders(row[1])
            if ph:
                d['@' + key] = {'placeholders': ph}
    return d


for idx, loc, meta in ((1, 'ru', True), (2, 'kk', False)):
    with open(os.path.join(out, f'app_{loc}.arb'), 'w', encoding='utf-8') as f:
        json.dump(build(idx, loc, meta), f, ensure_ascii=False, indent=2)
        f.write('\n')

print(f'{len(S)} строк записано')
if '--no-gen' not in sys.argv:
    subprocess.run('flutter gen-l10n', cwd=root, shell=True, check=True)
