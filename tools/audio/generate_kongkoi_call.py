"""เสียงเรียก "ก๊อย... ก๊อย" ของกองกอย (server/Kongkoi CONFIG.CallId) สังเคราะห์ล้วน ไม่มีไฟล์ต้นทางจากที่อื่น

  /k/ = เสียงลมกระแทกสั้นๆ · "อ็อย" = เสียงคอแหบต่ำ (glottal pulse + ลมหายใจ) ผ่านฟอร์แมนต์ที่เลื่อนจาก /ɔ/ ไป /i/
  วรรณยุกต์ตรี (ก๊อย) = เสียงสูงขึ้นตอนท้าย · ซ้อนเสียงต่ำกว่า 1 อ็อกเทฟเบาๆ ให้ไม่เหมือนคนจริง · เสียงก้องเหมือนดังมาจากกลางทุ่ง

  รัน:  C:\\tools\\py3d\\Scripts\\python.exe tools/audio/generate_kongkoi_call.py
  ออก:  assets/sounds/ghost_kongkoi_call.wav (+ ghost_kongkoi_call_spectrogram.png ไว้ดูด้วยตา)
"""

from pathlib import Path

import numpy as np
import soundfile as sf
from pedalboard import Compressor, Distortion, HighpassFilter, LowpassFilter, Pedalboard, Reverb
from scipy.signal import lfilter

SR = 44100
ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets" / "sounds" / "ghost_kongkoi_call.wav"
rng = np.random.default_rng(7)


def glottal(f0: np.ndarray) -> np.ndarray:
    """pulse train ตาม f0 ทีละ sample + jitter/shimmer = เสียงคอแหบสั่นๆ"""
    jitter = 1 + 0.035 * np.convolve(rng.standard_normal(len(f0)), np.ones(400) / 400, "same") * 8
    phase = np.cumsum(f0 * jitter / SR)
    frac = phase % 1.0
    # Rosenberg-ish: เปิดช้า ปิดเร็ว
    src = np.where(frac < 0.6, 0.5 - 0.5 * np.cos(np.pi * frac / 0.6), np.cos(np.pi * (frac - 0.6) / 0.8))
    src = np.diff(src, prepend=0.0)
    shimmer = 1 + 0.25 * np.convolve(rng.standard_normal(len(f0)), np.ones(900) / 900, "same") * 10
    return src * shimmer


def formants(x: np.ndarray, tracks: list[tuple[np.ndarray, float]]) -> np.ndarray:
    """ฟอร์แมนต์ขนานกัน เปลี่ยนความถี่ทีละเฟรม 5 ms (เก็บ state ข้ามเฟรม)"""
    out = np.zeros_like(x)
    hop = int(SR * 0.005)
    for freqs, bw in tracks:
        zi = np.zeros(2)
        y = np.zeros_like(x)
        for i in range(0, len(x), hop):
            f = freqs[min(i, len(freqs) - 1)]
            r = np.exp(-np.pi * bw / SR)
            a = [1, -2 * r * np.cos(2 * np.pi * f / SR), r * r]
            b = [1 - r]
            seg, zi = lfilter(b, a, x[i : i + hop], zi=zi)
            y[i : i + hop] = seg
        out += y
    return out


def koy(dur: float, f_start: float, f_peak: float) -> np.ndarray:
    n = int(SR * dur)
    t = np.linspace(0, 1, n)
    # วรรณยุกต์ตรี: ต่ำแล้วไต่ขึ้นสูงช่วงท้าย แล้วหลุดลงนิดๆ ตอนหมดเสียง
    f0 = f_start + (f_peak - f_start) * np.clip((t - 0.25) / 0.6, 0, 1) ** 1.6
    f0 *= 1 - 0.12 * np.clip((t - 0.88) / 0.12, 0, 1)
    voiced = glottal(f0)
    voiced /= np.sqrt(np.mean(voiced**2)) + 1e-9  # เทียบระดับกับลมให้เสียงคอเด่น (ไม่งั้นกลายเป็นกระซิบ)
    breath = rng.standard_normal(n) * 0.28  # ลมแหบ
    src = voiced + breath * (0.6 + 0.4 * t)
    # อ็อ -> อี (ช่วงหลัง 45% เลื่อนเป็นสระอิ)
    g = np.clip((t - 0.5) / 0.4, 0, 1)
    g = g * g * (3 - 2 * g)
    f1 = 620 + (300 - 620) * g
    f2 = 950 + (2150 - 950) * g
    f3 = 2450 + (2850 - 2450) * g
    v = formants(src, [(f1, 110), (f2, 140), (f3, 220)])
    env = np.clip(t / 0.06, 0, 1) * np.clip((1 - t) / 0.18, 0, 1) ** 0.7
    v *= env
    # เสียงต่ำกว่า 1 อ็อกเทฟซ้อนเบาๆ: เหมือนมีอีกเสียงพูดพร้อมกันจากในคอ
    lowsrc = glottal(f0 * 0.5)
    lowsrc /= np.sqrt(np.mean(lowsrc**2)) + 1e-9
    low = formants(lowsrc + rng.standard_normal(n) * 0.12, [(f1 * 0.9, 120), (f2 * 0.85, 160)]) * env * 0.45
    # /k/ ลมกระแทกสั้นๆ นำหน้า
    k = np.zeros(int(SR * 0.035))
    burst = rng.standard_normal(len(k)) * np.exp(-np.linspace(0, 6, len(k)))
    k = formants(burst, [(np.full(len(k), 1900.0), 600)]) * 2.5
    gap = np.zeros(int(SR * 0.025))
    return np.concatenate([k, gap, v + low])


def main() -> None:
    a = koy(0.62, 105, 150)
    b = koy(0.95, 98, 165)  # ครั้งที่สองลากยาวกว่า สูงกว่า
    pause = np.zeros(int(SR * 0.5))
    tail = np.zeros(int(SR * 1.6))
    x = np.concatenate([np.zeros(int(SR * 0.05)), a, pause, b, tail]).astype(np.float32)
    x /= np.max(np.abs(x)) + 1e-9
    board = Pedalboard(
        [
            HighpassFilter(cutoff_frequency_hz=70),
            Distortion(drive_db=9),  # คอแหบ
            LowpassFilter(cutoff_frequency_hz=4200),  # ไกลๆ อู้อี้นิดๆ
            Compressor(threshold_db=-18, ratio=3),
            Reverb(room_size=0.82, damping=0.55, wet_level=0.32, dry_level=0.78, width=0.6),
        ]
    )
    y = board(x, SR)
    y = y / (np.max(np.abs(y)) + 1e-9) * 0.89  # ~ -1 dBFS
    OUT.parent.mkdir(parents=True, exist_ok=True)
    sf.write(OUT, y, SR, subtype="PCM_16")
    print(f"wrote {OUT} {len(y) / SR:.2f}s")

    try:
        import matplotlib

        matplotlib.use("Agg")
        import matplotlib.pyplot as plt

        fig, ax = plt.subplots(2, 1, figsize=(10, 6))
        ax[0].plot(np.arange(len(y)) / SR, y, lw=0.4)
        ax[0].set_title("ghost_kongkoi_call waveform")
        ax[1].specgram(y, Fs=SR, NFFT=1024, noverlap=768, cmap="magma")
        ax[1].set_ylim(0, 5000)
        fig.tight_layout()
        fig.savefig(OUT.with_name("ghost_kongkoi_call_spectrogram.png"), dpi=90)
    except ImportError:
        pass


if __name__ == "__main__":
    main()
