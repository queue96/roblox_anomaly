"""เสียงกองกอยหลายแบบ "ก๊อย ก๊อย" (server/Kongkoi CONFIG.CallIds) สังเคราะห์เองล้วน ไม่มีเสียงต้นทางจากที่อื่น = ไม่ติดลิขสิทธิ์

  รัน:  C:\\tools\\py3d\\Scripts\\python.exe tools/audio/generate_kongkoi_voices.py
  ออก:  assets/sounds/kongkoi/upload/kongkoi_XX_<ชื่อ>.wav (mono 44.1k, อัปโหลดทั้งโฟลเดอร์) + kongkoi_voices.html (หน้าฟังเทียบ เปิดในเบราว์เซอร์)

  ตัวสร้างเสียงแบบ source-filter (แนว Klatt):
    คอ   = คลื่นเส้นเสียงเปิดช้าปิดเร็ว + สั่นไม่สม่ำเสมอ (jitter/shimmer) + ลมรั่ว
    ปาก  = ฟอร์แมนต์ 5 ตัวต่ออนุกรม เลื่อนตามเวลา: ก (เพดานอ่อน) -> ออ -> ย
    คำ   = ก๊อย /kɔ́ːj/ เสียงตรี: เริ่มกลางแล้วไต่สูง
  size = ขนาดช่องปาก (1 = ผู้ใหญ่, >1 = ตัวเล็ก/เด็ก ฟอร์แมนต์สูงขึ้น, <1 = ตัวใหญ่)
"""

import base64
import subprocess
import tempfile
from pathlib import Path

import numpy as np
import soundfile as sf
from pedalboard import Chorus, Compressor, Delay, Distortion, HighpassFilter, LowpassFilter, Pedalboard, PeakFilter, Reverb
from scipy.signal import butter, lfilter, sosfilt

SR = 44100
ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets" / "sounds" / "kongkoi"
UPLOAD = OUT / "upload"
HOP = 110  # 2.5 ms


def smoothnoise(rng, n, hz):
    """noise ช้าๆ ราบเรียบ ~±1 เปลี่ยนราว hz ครั้งต่อวินาที"""
    k = max(4, int(n / SR * hz) + 4)
    pts = rng.standard_normal(k)
    return np.interp(np.linspace(0, k - 1, n), np.arange(k), pts)


def curve(t, pts):
    """เส้นผ่านจุด (เวลา 0..1, ค่า) แบบโค้งนุ่ม"""
    xs, ys = zip(*pts)
    out = np.full_like(t, ys[0])
    for (x0, y0), (x1, y1) in zip(pts[:-1], pts[1:]):
        k = np.clip((t - x0) / max(x1 - x0, 1e-6), 0, 1)
        out = np.where(t >= x0, y0 + (y1 - y0) * k * k * (3 - 2 * k), out)
    return out


def resonator(x, freq, bw):
    """ฟอร์แมนต์หนึ่งตัว gain 1 ที่ DC (ต่ออนุกรมแล้วระดับแต่ละตัวถูกเองตามธรรมชาติ) เปลี่ยนทุก 2.5 ms"""
    y = np.zeros_like(x)
    zi = np.zeros(2)
    for i in range(0, len(x), HOP):
        f = min(freq[i], SR * 0.45)
        r = np.exp(-np.pi * bw[i] / SR)
        a1, a2 = -2 * r * np.cos(2 * np.pi * f / SR), r * r
        y[i : i + HOP], zi = lfilter([1 + a1 + a2], [1, a1, a2], x[i : i + HOP], zi=zi)
    return y


def voice(rng, f0, rough=0.02, fry=0.0, breath=0.1, openq=0.62):
    """เส้นเสียง: f0 (Hz ต่อ sample) · rough = สั่นไม่สม่ำเสมอ · fry = คาบเว้นคาบเบา (เสียงแตก) · breath = ลมรั่ว"""
    n = len(f0)
    f = f0 * (1 + rough * smoothnoise(rng, n, 45) + rough * 0.6 * smoothnoise(rng, n, 9))
    ph = np.cumsum(f / SR)
    cyc, frac = np.floor(ph).astype(int), ph % 1.0
    # การไหลของลม: เปิดช้า ปิดเร็ว แล้วดิฟ = แรงกระแทกตอนปิด
    o = openq
    flow = np.where(frac < o * 0.7, 0.5 - 0.5 * np.cos(np.pi * frac / (o * 0.7)), np.where(frac < o, np.cos(np.pi / 2 * (frac - o * 0.7) / (o * 0.3)), 0.0))
    amp = 1 + rough * 5 * rng.standard_normal(cyc.max() + 2)
    if fry > 0:
        amp[1::2] *= 1 - fry
        amp *= 1 - fry * 0.6 * rng.random(len(amp))
    src = np.diff(flow * np.clip(amp, 0.05, 2)[cyc], prepend=0.0)
    src /= np.sqrt(np.mean(src**2)) + 1e-9
    # ลมรั่วแรงตอนเส้นเสียงเปิด
    air = rng.standard_normal(n) * (0.35 + 0.65 * flow)
    return src * (1 - min(breath, 1.0) * 0.6) + air * breath


def koi(rng, dur, f0pts, size=1.0, hold=0.55, voiced=1.0, vib=0.0, vibhz=5.0, k=1.0, attack=0.02, release=0.18, bright=7.0, **kw):
    """คำว่า "ก๊อย" 1 คำ · f0pts = ทำนองเสียง · hold = สัดส่วนที่ค้างสระออก่อนเลื่อนไป ย
    bright = ยกเสียงสูง (ไม่งั้น ย เบาจนฟังเป็น "ก๊อ")"""
    n = int(SR * dur)
    t = np.linspace(0, 1, n)
    sec = t * dur
    f0 = curve(t, f0pts) * (1 + vib * np.sin(2 * np.pi * vibhz * sec) * np.clip((t - 0.2) / 0.3, 0, 1))
    if voiced > 0:
        src = voice(rng, f0, **kw)
    else:
        src = rng.standard_normal(n) * 0.5
    # ก (เพดานอ่อน: F2 กับ F3 บีบเข้าหากัน) 45 ms -> ออ -> ย
    kt = min(0.045 / dur, 0.2)
    end = min(0.96, hold + 0.33)
    F1 = curve(t, [(0, 320), (kt, 560), (hold, 590), (end, 300), (1, 285)]) * size
    F2 = curve(t, [(0, 1250), (kt, 880), (hold, 860), (end, 2180), (1, 2260)]) * size
    F3 = curve(t, [(0, 1900), (kt, 2420), (hold, 2450), (end, 2850), (1, 2950)]) * size
    one = np.ones(n)
    x = src
    for f, b in ((F1, 75), (F2, 95), (F3, 150), (3500 * size * one, 220), (4500 * size * one, 300)):
        x = resonator(x, f, b * one)
    # ยกเสียงสูง เพิ่มขึ้นอีกช่วง ย (F2/F3 ของ ย คือสิ่งที่ทำให้ได้ยินเป็น "อย")
    glide = np.clip((t - hold) / (end - hold), 0, 1)
    x = x + np.diff(x, prepend=0.0) * bright * (1 + 1.2 * glide)
    if voiced > 0:  # ตัดเสียงครางใต้เสียงพูด (มาจากแรงสั่นไม่สม่ำเสมอ)
        x = sosfilt(butter(4, 0.65 * f0.min(), "highpass", fs=SR, output="sos"), x)
    x /= np.max(np.abs(x)) + 1e-9
    env = np.clip(sec / attack, 0, 1) * np.clip((dur - sec) / (release * dur), 0, 1) ** 0.8
    # เสียงปิดท้าย ย เบาลงเอง
    x *= env * (1 - 0.15 * np.clip((t - hold) / (1 - hold), 0, 1))
    # ก: ลมระเบิดสั้นๆ ก่อนสระ
    m = int(SR * 0.022)
    b = rng.standard_normal(m) * np.exp(-np.linspace(0, 5, m))
    o = np.ones(m)
    b = resonator(resonator(b, 1350 * size * o, 260 * o), 2600 * size * o, 500 * o)
    b = np.diff(b, prepend=0.0)
    b = b / (np.max(np.abs(b)) + 1e-9) * 0.42 * k
    gap = np.zeros(int(SR * 0.012))
    return np.concatenate([b, gap, x])


def sil(s):
    return np.zeros(int(SR * s))


def mix(*parts):
    n = max(len(p) for p in parts)
    out = np.zeros(n)
    for p in parts:
        out[: len(p)] += p
    return out


def fx(x, *board, tail=1.5):
    x = np.concatenate([x / (np.max(np.abs(x)) + 1e-9) * 0.7, sil(tail)]).astype(np.float32)
    return Pedalboard(list(board))(x, SR)


FIELD = lambda wet=0.22, size=0.75: Reverb(room_size=size, damping=0.6, wet_level=wet, dry_level=0.85, width=0.0)  # noqa: E731


# ---------------------------------------------------------------- 8 แบบ
def v_old():
    r = np.random.default_rng(11)
    kw = dict(size=0.96, rough=0.035, fry=0.18, breath=0.28)
    a = koi(r, 0.75, [(0, 98), (0.4, 104), (0.9, 138), (1, 128)], **kw)
    b = koi(r, 1.25, [(0, 92), (0.45, 100), (0.88, 146), (1, 118)], hold=0.62, vib=0.02, **kw)
    return fx(np.concatenate([a, sil(0.6), b]), HighpassFilter(80), Distortion(5), LowpassFilter(5200), Compressor(-20, 3), FIELD())


def v_child():
    r = np.random.default_rng(22)
    kw = dict(size=1.36, rough=0.014, breath=0.2, hold=0.5)
    a = koi(r, 0.42, [(0, 285), (0.4, 300), (0.9, 400), (1, 385)], **kw)
    b = koi(r, 0.42, [(0, 290), (0.4, 305), (0.9, 415), (1, 400)], **kw)
    c = koi(r, 0.85, [(0, 270), (0.35, 290), (0.8, 450), (1, 330)], vib=0.025, vibhz=6.5, **{**kw, "hold": 0.55})
    return fx(np.concatenate([a, sil(0.2), b, sil(0.55), c]), HighpassFilter(180), Chorus(rate_hz=0.6, depth=0.12, mix=0.25), LowpassFilter(7000), FIELD(0.28))


def v_whisper():
    r = np.random.default_rng(33)
    kw = dict(size=1.05, voiced=0, release=0.35, k=1.3)
    a = koi(r, 0.6, [(0, 100), (1, 100)], **kw)
    b = koi(r, 0.6, [(0, 100), (1, 100)], **kw)
    c = koi(r, 1.1, [(0, 100), (1, 100)], hold=0.6, **kw)
    x = np.concatenate([a, sil(0.35), b, sil(0.5), c])
    return fx(x, HighpassFilter(350), PeakFilter(2800, 4, 0.8), LowpassFilter(8500), Compressor(-24, 4), FIELD(0.1, 0.3), tail=0.7)


def v_howl():
    r = np.random.default_rng(44)
    kw = dict(size=1.08, rough=0.018, breath=0.3)
    a = koi(r, 2.3, [(0, 165), (0.15, 200), (0.55, 262), (0.8, 285), (1, 205)], hold=0.6, vib=0.035, vibhz=4.6, attack=0.12, release=0.2, bright=12, **kw)
    return fx(a, HighpassFilter(140), LowpassFilter(5200), Delay(0.42, 0.28, 0.22), FIELD(0.45, 0.92), tail=3.0)


def v_croak():
    r = np.random.default_rng(55)
    kw = dict(size=0.88, rough=0.07, fry=0.55, breath=0.16, openq=0.4)
    a = koi(r, 0.8, [(0, 46), (0.5, 42), (0.9, 62), (1, 55)], **kw)
    b = koi(r, 1.15, [(0, 44), (0.6, 38), (0.92, 66), (1, 48)], hold=0.65, **kw)
    return fx(np.concatenate([a, sil(0.5), b]), HighpassFilter(60), Distortion(9), PeakFilter(700, 3, 0.8), LowpassFilter(4600), Compressor(-20, 3), FIELD(0.18))


def v_twin():
    def line(seed, base, size, late, **kw):
        r = np.random.default_rng(seed)
        a = koi(r, 0.7, [(0, base), (0.4, base * 1.05), (0.9, base * 1.36), (1, base * 1.3)], size=size, **kw)
        b = koi(r, 1.1, [(0, base * 0.97), (0.4, base * 1.02), (0.88, base * 1.45), (1, base * 1.15)], size=size, hold=0.6, **kw)
        return np.concatenate([sil(late), a, sil(0.55), b])

    x = mix(line(66, 88, 0.9, 0.0, rough=0.04, fry=0.25, breath=0.2), line(67, 262, 1.32, 0.045, rough=0.015, breath=0.25) * 0.55)
    return fx(x, HighpassFilter(80), Distortion(3), LowpassFilter(6000), FIELD(0.26))


def v_rapid():
    r = np.random.default_rng(77)
    out, gap = [], 0.2
    for i in range(7):
        base = 150 * (1 + 0.055 * i)
        out += [koi(r, 0.27 - 0.012 * i, [(0, base), (0.4, base * 1.06), (1, base * 1.34)], size=1.12, hold=0.45, rough=0.03, fry=0.1, breath=0.18, release=0.12), sil(gap)]
        gap *= 0.76
    return fx(np.concatenate(out), HighpassFilter(110), Distortion(6), LowpassFilter(6200), Compressor(-18, 3), FIELD(0.16, 0.5), tail=1.0)


def v_swallow():
    """เสียงกลับหลังดูดเข้ามา แล้วหลุดเป็นคำ"""
    r = np.random.default_rng(88)
    kw = dict(size=1.0, rough=0.03, breath=0.3)
    word = koi(r, 1.0, [(0, 118), (0.4, 124), (0.88, 172), (1, 140)], hold=0.6, **kw)
    wet = fx(word, HighpassFilter(90), Reverb(room_size=0.9, damping=0.4, wet_level=0.8, dry_level=0.15, width=0.0), tail=1.3)
    rev = wet[::-1] * np.linspace(0, 1, len(wet)) ** 1.6
    x = np.concatenate([rev[int(SR * 0.25) :] * 0.9, word])
    return fx(x, Distortion(4), LowpassFilter(5000), FIELD(0.24))


VOICES = [
    ("01_old", "คนแก่แหบ", "ต่ำ แหบ ลากยาว เหมือนคนแก่เรียกอยู่กลางนา", v_old),
    ("02_child", "เด็กเรียก", "เสียงเล็กแหลม สั้นๆ สองที แล้วลากยาวปิดท้าย", v_child),
    ("03_whisper", "กระซิบ", "มีแต่ลม ไม่มีเสียงคอ เหมือนอยู่ข้างหู", v_whisper),
    ("04_howl", "โหยหวน", "คำเดียวลากยาว สั่นเครือ ก้องมาจากไกลๆ", v_howl),
    ("05_croak", "คอแตก", "ต่ำมาก แตกเป็นเม็ดๆ คล้ายกบหรือตุ๊กแก ไม่เหมือนคน", v_croak),
    ("06_twin", "สองเสียงซ้อน", "เสียงต่ำกับเสียงเด็กพูดพร้อมกันจากปากเดียว", v_twin),
    ("07_rapid", "รัวเร็ว", "ก๊อยๆๆ ถี่ขึ้นและสูงขึ้น เหมือนเจอเหยื่อแล้วตื่นเต้น", v_rapid),
    ("08_swallow", "ดูดเข้าแล้วหลุดคำ", "เสียงย้อนกลับดังขึ้นเรื่อยๆ แล้วหลุดเป็นคำว่าก๊อย", v_swallow),
]


def lufs(path):
    e = subprocess.run(["ffmpeg", "-hide_banner", "-nostats", "-i", str(path), "-af", "ebur128", "-f", "null", "-"], capture_output=True, text=True, encoding="utf-8", errors="ignore").stderr
    return float(e.rsplit("I:", 1)[1].split("LUFS")[0])


def finish(y):
    """ตัดหางเงียบ + เฟดปลาย"""
    y = np.asarray(y, dtype=np.float64).ravel()
    loud = np.where(np.abs(y) > np.max(np.abs(y)) * 0.004)[0]
    y = y[max(0, loud[0] - int(SR * 0.01)) : min(len(y), loud[-1] + int(SR * 0.05))]
    f = min(int(SR * 0.15), len(y) // 4)
    y[-f:] *= np.linspace(1, 0, f) ** 1.5
    return y


def main():
    UPLOAD.mkdir(parents=True, exist_ok=True)
    cards = []
    for key, name, desc, fn in VOICES:
        y = finish(fn())
        p = UPLOAD / f"kongkoi_{key}.wav"
        sf.write(p, y / np.max(np.abs(y)) * 0.5, SR, subtype="PCM_16")
        # ความดังเท่ากันทุกแบบ (-17 LUFS) ยอดไม่เกิน -1 dBFS: สุ่มเล่นในเกมแล้วไม่มีเสียงไหนโดด
        gain = 10 ** ((-17 - lufs(p)) / 20)
        z = y / np.max(np.abs(y)) * 0.5 * gain
        z = np.tanh(z / 0.89) * 0.89 if np.max(np.abs(z)) > 0.89 else z
        sf.write(p, z, SR, subtype="PCM_16")
        print(f"{p.name:28s} {len(z) / SR:5.2f}s peak {20 * np.log10(np.max(np.abs(z))):5.1f} dB  {lufs(p):6.1f} LUFS")
        with tempfile.TemporaryDirectory() as d:
            mp3 = Path(d) / "a.mp3"
            subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", str(p), "-b:a", "128k", str(mp3)], check=True)
            b64 = base64.b64encode(mp3.read_bytes()).decode()
        cards.append(
            f'<li><div class="n">{key[:2]}</div><div class="t"><h2>{name}</h2><p>{desc}</p><code>{p.name}</code></div>'
            f'<audio controls preload="auto" src="data:audio/mpeg;base64,{b64}"></audio></li>'
        )
    html = """<!DOCTYPE html><html lang="th"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>เสียงกองกอย</title><style>
:root{color-scheme:light dark;--bg:#f5f5f0;--fg:#20231d;--mut:#666b5e;--line:#d6d8cc;--acc:#6d7a1c}
@media(prefers-color-scheme:dark){:root{--bg:#14160f;--fg:#e7e8dc;--mut:#9a9e8c;--line:#31352a;--acc:#cdc86e}}
body{margin:0;background:var(--bg);color:var(--fg);font:16px/1.6 "Leelawadee UI","Noto Sans Thai",system-ui,sans-serif}
main{max-width:820px;margin:0 auto;padding:32px 16px 48px}h1{font-size:26px;margin:0 0 4px}main>p{color:var(--mut);margin:0 0 20px}
ul{list-style:none;margin:0;padding:0}li{display:flex;flex-wrap:wrap;gap:8px 16px;align-items:center;padding:16px 0;border-top:1px solid var(--line)}
.n{font-size:20px;font-weight:700;color:var(--acc);width:32px}.t{flex:1 1 300px;min-width:0}h2{font-size:18px;margin:0}.t p{margin:0;color:var(--mut)}
code{font-size:13px;color:var(--mut)}audio{flex:0 1 300px;width:100%;min-width:220px}</style></head><body><main>
<h1>เสียงกองกอย</h1><p>กดฟังเทียบกันได้ ทุกเสียงปรับความดังเท่ากันแล้ว เลือกใช้กี่แบบก็ได้ เกมจะสุ่มเล่น</p><ul>""" + "".join(cards) + """</ul></main>
<script>const a=[...document.querySelectorAll("audio")];a.forEach(x=>x.addEventListener("play",()=>a.forEach(y=>{if(y!==x)y.pause()})))</script></body></html>"""
    (OUT / "kongkoi_voices.html").write_text(html, encoding="utf-8")


if __name__ == "__main__":
    main()
