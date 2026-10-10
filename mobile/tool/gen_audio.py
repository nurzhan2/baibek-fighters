"""Синтез звуков таймера: боксёрский ринг-гонг (колокол), предупреждение за 10 с и тик.
Запуск: python tool/gen_audio.py  → assets/audio/{gong,gong_end,warning,tick}.wav (моно, 44.1 кГц, 16 бит).

Колокол — набор неармонических парциалов (≈ 1 : 2.76 : 5.40 : 8.93 : 13.34, как у реального металлического колокола)
с разным затуханием, парами с лёгкой расстройкой (даёт «дрожание» металла) и коротким шумовым щелчком молоточка.
Затем мягкий лимитер (tanh) уплотняет звук, пик нормализуется до −0.5 dBFS.
Звуки — собственный синтез (CC0), лицензии сторонних файлов не нужны."""
import wave
from pathlib import Path

import numpy as np
from scipy.signal import butter, sosfilt

SR = 44100
OUT = Path(__file__).resolve().parent.parent / 'assets' / 'audio'
RNG = np.random.default_rng(7)

# отношения частот, амплитуды, постоянные затухания (с) для колокола
RATIOS = [1.0, 2.76, 5.40, 8.93, 13.34]
AMPS = [1.0, 0.75, 0.55, 0.35, 0.18]
DECAYS = [1.9, 1.2, 0.7, 0.4, 0.22]


def strike(f0: float, length: float, decay_scale: float = 1.0, hit: float = 1.0) -> np.ndarray:
    n = int(SR * length)
    t = np.arange(n) / SR
    y = np.zeros(n)
    for r, a, d in zip(RATIOS, AMPS, DECAYS):
        f = f0 * r
        if f > 16000:
            continue
        env = np.exp(-t / (d * decay_scale))
        # две близкие частоты → биения, «живой» металл
        y += a * env * (np.sin(2 * np.pi * f * t) + 0.6 * np.sin(2 * np.pi * f * 1.004 * t + 1.3))
    # резкая атака: 2 мс нарастания
    y *= np.minimum(1.0, t / 0.002)
    # щелчок молоточка: узкополосный шум 2–7 кГц, ~12 мс
    click = RNG.standard_normal(n) * np.exp(-t / 0.004)
    sos = butter(4, [2000, 7000], btype='band', fs=SR, output='sos')
    y += hit * 0.9 * sosfilt(sos, click)
    return y / np.max(np.abs(y))


def mix(parts, total: float) -> np.ndarray:
    out = np.zeros(int(SR * total))
    for start, sig, gain in parts:
        i = int(SR * start)
        j = min(len(out), i + len(sig))
        out[i:j] += gain * sig[:j - i]
    return out


def finish(y: np.ndarray, drive: float = 2.2, fade: float = 0.06) -> np.ndarray:
    # лёгкая компрессия/лимитер: tanh поднимает среднюю громкость, пики остаются под контролем
    y = np.tanh(drive * y / np.max(np.abs(y)))
    n = int(SR * fade)
    y[-n:] *= np.linspace(1, 0, n)
    y *= 10 ** (-0.5 / 20) / np.max(np.abs(y))  # пик −0.5 dBFS
    return y


def save(name: str, y: np.ndarray) -> None:
    pcm = np.int16(np.clip(y, -1, 1) * 32767)
    path = OUT / name
    with wave.open(str(path), 'wb') as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())
    print(f'{name}: {path.stat().st_size / 1024:.0f} КБ, {len(y) / SR:.2f} с, пик {20 * np.log10(np.max(np.abs(y))):.2f} dBFS')


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    bell = strike(680, 2.6)
    # старт раунда: один удар с длинным звоном
    save('gong.wav', finish(mix([(0, bell, 1.0)], 2.6)))
    # конец раунда: «дзынь-дзынь-дзынь» — три быстрых удара, каждый добавляется к звону предыдущего
    short = strike(680, 2.2)
    save('gong_end.wav', finish(mix([(0, short, 0.9), (0.40, short, 0.95), (0.80, short, 1.0)], 3.0)))
    # предупреждение за 10 с: два коротких высоких удара (отличается от гонга по высоте и длине)
    hi = strike(1100, 0.9, decay_scale=0.45)
    save('warning.wav', finish(mix([(0, hi, 0.9), (0.28, hi, 1.0)], 1.1), drive=2.6))
    # тик последних секунд: короткий металлический «клик»
    tk = strike(1900, 0.12, decay_scale=0.12, hit=1.2)
    save('tick.wav', finish(tk, drive=2.0, fade=0.02))


if __name__ == '__main__':
    main()
