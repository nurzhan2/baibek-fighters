"""Звуки сканера Baibek Staff (s10): «пропущен» — короткий восходящий двухтон, «отказ» — низкий двойной гудок.
Запуск: python tool/gen_scan_audio.py → assets/audio/{scan_ok,scan_fail}.wav (моно, 44.1 кГц, 16 бит).
Собственный синтез (CC0). На ресепшене шумно — тоны чистые, в диапазоне 600–1600 Гц, без длинных хвостов."""
import wave
from pathlib import Path

import numpy as np

SR = 44100
OUT = Path(__file__).resolve().parent.parent / 'assets' / 'audio'


def tone(freq: float, length: float, square: float = 0.0) -> np.ndarray:
    t = np.arange(int(SR * length)) / SR
    y = np.sin(2 * np.pi * freq * t) + 0.35 * np.sin(2 * np.pi * freq * 2 * t)
    if square:  # немного «жужжания» для отказа — отличается от успеха даже без слуха на высоту
        y += square * np.sign(np.sin(2 * np.pi * freq * t))
    attack, release = int(SR * 0.006), int(SR * 0.04)
    env = np.ones_like(y)
    env[:attack] = np.linspace(0, 1, attack)
    env[-release:] = np.linspace(1, 0, release)
    return y * env


def seq(parts: list[tuple[float, np.ndarray]], total: float) -> np.ndarray:
    out = np.zeros(int(SR * total))
    for start, sig in parts:
        i = int(SR * start)
        out[i:i + len(sig)] += sig[:len(out) - i]
    return out


def save(name: str, y: np.ndarray) -> None:
    y = y * (10 ** (-1 / 20) / np.max(np.abs(y)))  # пик −1 dBFS
    with wave.open(str(OUT / name), 'wb') as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(np.int16(y * 32767).tobytes())
    print(name, f'{len(y) / SR:.2f} с')


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    save('scan_ok.wav', seq([(0, tone(988, 0.09)), (0.09, tone(1480, 0.16))], 0.3))
    save('scan_fail.wav', seq([(0, tone(330, 0.16, square=0.25)), (0.22, tone(262, 0.24, square=0.25))], 0.5))


if __name__ == '__main__':
    main()
