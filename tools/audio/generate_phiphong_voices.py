"""เสียงผีโพงให้เลือก (ผ่านรอบแรก: 01 02 04 · เพิ่มแนว Clicker 06-08) (server/PhiPhong ตอนคลานหากินในนา) สังเคราะห์เองล้วน ไม่มีเสียงต้นทางจากที่อื่น = ไม่ติดลิขสิทธิ์

  รัน:  C:\\tools\\py3d\\Scripts\\python.exe tools/audio/generate_phiphong_voices.py
  ออก:  assets/sounds/phiphong/upload/phiphong_XX_<ชื่อ>.wav (mono 44.1k) + assets/sounds/phiphong/phiphong_voices.html (หน้าฟังเทียบ)

  ใช้ตัวสร้างเสียงคอ/ฟอร์แมนต์ร่วมกับ generate_kongkoi_voices.py
  เสียงดม = ลมหายใจเข้าผ่านโพรงจมูก (noise ผ่านเรโซแนนซ์จมูก ความถี่ไต่ขึ้นตามแรงลม)
  06-08 = แนวคลิกรัวในลำคอ (แรงบันดาลใจจากแนวเสียง Clicker) สังเคราะห์เองทั้งหมด ไม่ใช้เสียงจากเกมอื่น
"""

import base64
import subprocess
import sys
import tempfile
from pathlib import Path

import numpy as np
import soundfile as sf
from pedalboard import Compressor, Distortion, HighpassFilter, LowpassFilter, PeakFilter, Reverb
from scipy.signal import butter, iirnotch, lfilter, sosfilt

sys.path.insert(0, str(Path(__file__).resolve().parent))
from generate_kongkoi_voices import FIELD, SR, curve, finish, fx, lufs, mix, resonator, sil, smoothnoise, voice  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets" / "sounds" / "phiphong"
UPLOAD = OUT / "upload"


def norm(x):
    return x / (np.max(np.abs(x)) + 1e-9)


def place(total, t, part):
    """วาง part ลงใน total ที่เวลา t วินาที (ขยาย total ถ้าไม่พอ)"""
    i = int(t * SR)
    if i + len(part) > len(total):
        total = np.concatenate([total, np.zeros(i + len(part) - len(total))])
    total[i : i + len(part)] += part
    return total


def bp(x, lo, hi, order=2):
    return sosfilt(butter(order, [lo, hi], "bandpass", fs=SR, output="sos"), x)


def lp(x, hz, order=2):
    return sosfilt(butter(order, hz, "lowpass", fs=SR, output="sos"), x)


# ---------------------------------------------------------------- ชิ้นเสียง
def sniff(rng, dur=0.12, pitch=1.0, wet=0.0):
    """สูดจมูก 1 ที: ลมเข้าโพรงจมูก เรโซแนนซ์ไต่ขึ้นนิดๆ ตามแรงลม · wet = มีน้ำมูก/โคลนติดจมูก (สั่นกระพือ)"""
    n = int(SR * dur)
    t = np.linspace(0, 1, n)
    src = rng.standard_normal(n)
    rise = curve(t, [(0, 0.88), (0.6, 1.08), (1, 1.12)])
    one = np.ones(n)
    x = (
        resonator(src, 950 * pitch * rise, 380 * one) * 0.6
        + resonator(src, 2500 * pitch * rise, 650 * one)
        + resonator(src, 4300 * pitch * rise, 1100 * one) * 0.55
    )
    x = sosfilt(butter(2, 450, "highpass", fs=SR, output="sos"), x)
    env = np.sin(np.pi * np.clip(t * 1.15, 0, 1)) ** 0.6 * (0.6 + 0.4 * t)
    if wet > 0:
        flutter = 1 + wet * np.sin(2 * np.pi * (38 + 8 * smoothnoise(rng, n, 6)) * t * dur) * (0.5 + 0.5 * rng.random())
        env = env * np.clip(flutter, 0, 2)
    return norm(x) * env


def snort(rng, dur=0.4, wet=0.6):
    """พ่นลมออกจมูกแรงๆ แบบสัตว์ มีเสียงกระพือต่ำ (โพรงจมูกสั่น)"""
    n = int(SR * dur)
    t = np.linspace(0, 1, n)
    src = rng.standard_normal(n)
    flut = 1 + wet * np.sin(2 * np.pi * np.cumsum(32 + 10 * smoothnoise(rng, n, 8)) / SR)
    one = np.ones(n)
    x = resonator(src, 420 * one, 220 * one) * 1.2 + resonator(src, 1250 * one, 500 * one) * 0.7 + bp(src, 2000, 5000) * 0.25
    env = np.clip(t / 0.06, 0, 1) * np.exp(-3.2 * t)
    return norm(x) * env * np.clip(flut, 0, 2)


def nasal(src, size=1.0):
    """โพรงจมูก: ฟอร์แมนต์จมูก + ร่องดูดเสียง (anti-formant) ~800 Hz = เสียง อึม/อึง ปิดปาก"""
    one = np.ones(len(src))
    x = src
    for f, b in ((260, 70), (1020, 220), (2250, 320), (3350, 450)):
        x = resonator(x, f * size * one, b * one)
    b, a = iirnotch(800 * size, 2.2, fs=SR)
    x = lfilter(b, a, x)
    return x + np.diff(x, prepend=0.0) * 3.0


def click_sharp(rng, f=1.0):
    """คลิกแหลมจากลิ้น/เพดานปาก 1 ที (แข็ง สั้น ความถี่กลาง-สูง) ไม่ใช่เสียงกลวงในคอแบบ click()"""
    m = int(SR * 0.03)
    imp = np.zeros(m)
    imp[0] = 1.0
    imp[1:6] = rng.standard_normal(5) * 0.45
    one = np.ones(m)
    x = (
        resonator(imp, 1750 * f * one, 230 * one)
        + resonator(imp, 3100 * f * one, 380 * one) * 0.8
        + resonator(imp, 820 * f * one, 140 * one) * 0.45
    )
    return x / (np.max(np.abs(x)) + 1e-9)


def rattle(rng, dur, rate_pts, amp_pts=((0, 1), (1, 1)), knock=0.22):
    """คลิกรัวในปาก/คอ: ความถี่การคลิก (ครั้ง/วิ) ตาม rate_pts เวลา 0..1 · ไม่สม่ำเสมอ ดังเบาสลับ
    knock = โอกาสแทรกเสียงกลวงในคอ (click) ให้มีสองเนื้อเสียงสลับกัน"""
    x = np.zeros(int(SR * (dur + 0.1)))
    t = 0.0
    while t < dur:
        u = t / dur
        rate = float(curve(np.array([u]), list(rate_pts))[0])
        a = float(curve(np.array([u]), list(amp_pts))[0]) * rng.uniform(0.45, 1.0)
        if rng.random() < knock:
            c = click(rng, 520 * rng.uniform(0.9, 1.15), 1450 * rng.uniform(0.9, 1.1))
            c = c / (np.max(np.abs(c)) + 1e-9) * 0.8
        else:
            c = click_sharp(rng, rng.uniform(0.85, 1.2))
        x = place(x, t, c * a)
        # จังหวะไม่สม่ำเสมอ บางทีคลิกเบิ้ลติดกัน บางทีเว้น
        step = 1.0 / rate * rng.uniform(0.6, 1.45)
        if rng.random() < 0.12:
            step *= 0.35
        t += step
    return x


def rasp(rng, dur, f0pts, fry=0.5, breath=0.45, open_=1.0):
    """เสียงคอตีบสำลัก แหบดิบ (เส้นเสียงเกร็ง + ลมแรง) ปากอ้าครึ่งเดียว"""
    n = int(SR * dur)
    tt = np.linspace(0, 1, n)
    f0 = curve(tt, list(f0pts))
    src = voice(rng, f0, rough=0.09, fry=fry, breath=breath, openq=0.38)
    one = np.ones(n)
    y = src
    for f, b in ((620 * open_, 140), (1650, 180), (2650, 260), (3600, 380)):
        y = resonator(y, f * one, b * one)
    y = y + bp(rng.standard_normal(n), 1800, 5200) * 0.12 * np.sqrt(np.mean(y**2)) / 0.1
    y = sosfilt(butter(4, max(30, 0.55 * f0.min()), "highpass", fs=SR, output="sos"), y)
    env = np.clip(tt * dur / 0.06, 0, 1) * np.clip((dur - tt * dur) / (0.3 * dur), 0, 1)
    return norm(y) * env


def gurgle(rng, dur):
    """สำลักน้ำลายในคอ: เสียงแตกต่ำมาก + ฟองครอกแครกที่เปลี่ยนความดังไม่เป็นจังหวะ"""
    n = int(SR * dur)
    tt = np.linspace(0, 1, n)
    f0 = curve(tt, [(0, 30), (0.5, 24), (1, 28)])
    src = voice(rng, f0, rough=0.12, fry=0.7, breath=0.15, openq=0.3)
    one = np.ones(n)
    y = resonator(resonator(src, 380 * one, 120 * one), 1000 * one, 200 * one)
    bub = np.clip(smoothnoise(rng, n, 28), 0, None) ** 1.5
    y = norm(y) * (0.35 + 0.9 * bub)
    env = np.clip(tt * dur / 0.1, 0, 1) * np.clip((dur - tt * dur) / 0.3, 0, 1)
    return norm(y) * env


def click(rng, f1=420, f2=1300):
    """คลิกในลำคอ 1 ที (เส้นเสียงปิดกระแทก) เสียงกลวงแบบไม้"""
    m = int(SR * 0.05)
    imp = np.zeros(m)
    imp[0] = 1.0
    imp[1:4] = rng.standard_normal(3) * 0.3
    one = np.ones(m)
    return resonator(imp, f1 * one, 90 * one) + resonator(imp, f2 * one, 160 * one) * 0.6 + resonator(imp, 2600 * one, 300 * one) * 0.25


# ---------------------------------------------------------------- 5 แบบ
def v_snuffle():
    """ดมฟุดฟิดหาของกิน: ดมถี่ 4 ที เงียบฟัง ดมอีก 2 แล้วพ่นลมแรง"""
    r = np.random.default_rng(101)
    x = np.zeros(1)
    t = 0.0
    for d in (0.11, 0.09, 0.1, 0.14):
        x = place(x, t, sniff(r, d, r.uniform(0.95, 1.08), wet=0.3))
        t += d + r.uniform(0.04, 0.07)
    t += 0.55
    for d in (0.1, 0.18):
        x = place(x, t, sniff(r, d, r.uniform(0.9, 1.0), wet=0.45))
        t += d + 0.06
    t += 0.12
    x = place(x, t, snort(r, 0.45, 0.7) * 0.9)
    return fx(x, HighpassFilter(120), PeakFilter(2600, 3, 0.9), LowpassFilter(7500), Compressor(-22, 3), FIELD(0.16, 0.5), tail=0.9)


def v_hungry_groan():
    """ครางหิวในลำคอแบบปิดปาก "อึมมม..." ต่ำ แหบเป็นเม็ด แล้วดมสั้นๆ 2 ที"""
    r = np.random.default_rng(202)
    dur = 2.1
    n = int(SR * dur)
    tt = np.linspace(0, 1, n)
    f0 = curve(tt, [(0, 62), (0.25, 70), (0.6, 66), (0.85, 74), (1, 58)]) * (1 + 0.025 * np.sin(2 * np.pi * 3.1 * tt * dur))
    src = voice(r, f0, rough=0.06, fry=0.45, breath=0.22, openq=0.42)
    g = nasal(src, 0.95)
    g = sosfilt(butter(4, 40, "highpass", fs=SR, output="sos"), g)
    env = np.clip(tt * dur / 0.25, 0, 1) * np.clip((dur - tt * dur) / 0.5, 0, 1) * (0.75 + 0.25 * smoothnoise(r, n, 2.5))
    x = norm(g) * env
    x = place(x, dur + 0.25, sniff(r, 0.1, 0.92, wet=0.4) * 0.6)
    x = place(x, dur + 0.42, sniff(r, 0.16, 0.88, wet=0.5) * 0.7)
    return fx(x, HighpassFilter(45), Distortion(6), PeakFilter(260, 3, 0.7), LowpassFilter(5000), Compressor(-22, 3), FIELD(0.2, 0.6), tail=1.0)


def v_throat_click():
    """คลิกกลวงในลำคอ กึก...กึก..กึกกึกกึก ถี่ขึ้นจนเป็นเสียงแตกในคอ แล้วถอนหายใจออกจมูก"""
    r = np.random.default_rng(404)
    x = np.zeros(1)
    t, gap = 0.0, 0.34
    while gap > 0.035:
        f = r.uniform(0.9, 1.12)
        x = place(x, t, click(r, 420 * f, 1300 * f) * r.uniform(0.6, 1.0))
        t += gap * r.uniform(0.85, 1.15)
        gap *= 0.8
    # ต่อเป็นเสียงแตกในคอ (เส้นเสียงสั่นช้ามาก 22-30 ครั้ง/วิ)
    dur = 1.1
    n = int(SR * dur)
    tt = np.linspace(0, 1, n)
    f0 = curve(tt, [(0, 34), (0.5, 26), (1, 20)])
    src = voice(r, f0, rough=0.09, fry=0.6, breath=0.08, openq=0.3)
    one = np.ones(n)
    y = src
    for f, b in ((480, 90), (1250, 140), (2500, 260)):
        y = resonator(y, f * one, b * one)
    y = norm(y) * np.clip(tt * dur / 0.05, 0, 1) * np.clip((dur - tt * dur) / 0.4, 0, 1) * 0.85
    x = place(x, t, y)
    x = place(x, t + dur + 0.15, snort(r, 0.55, 0.25) * 0.45)
    return fx(x, HighpassFilter(90), Distortion(3), LowpassFilter(6000), Compressor(-20, 3), FIELD(0.18, 0.5), tail=0.9)


def v_click_hunt():
    """แนว Clicker 1 — คลิกรัวตอนหาเหยื่อ: รัว 3 ชุดยาวไม่เท่ากัน เว้นด้วยลมหายใจเข้าแหบๆ"""
    r = np.random.default_rng(606)
    x = rattle(r, 0.55, [(0, 20), (1, 26)])
    x = place(x, 0.62, rasp(r, 0.32, [(0, 70), (1, 60)], fry=0.6, breath=0.8) * 0.35)
    x = place(x, 1.05, rattle(r, 0.35, [(0, 28), (1, 24)]))
    x = place(x, 1.55, rattle(r, 0.85, [(0, 18), (0.5, 30), (1, 22)], amp_pts=((0, 0.8), (0.4, 1), (1, 0.7))))
    x = place(x, 2.45, rasp(r, 0.4, [(0, 64), (1, 52)], fry=0.6, breath=0.85) * 0.3)
    return fx(x, HighpassFilter(150), Distortion(4), PeakFilter(2400, 3, 0.9), LowpassFilter(7500), Compressor(-20, 3), FIELD(0.18, 0.55), tail=0.9)


def v_click_choke():
    """แนว Clicker 2 — คลิกทับเสียงสำลักครางในคอ: คลิกรัวไม่หยุดบนเสียงครอกแครกต่ำๆ แล้วครางเกร็งสั้นๆ"""
    r = np.random.default_rng(707)
    g = gurgle(r, 2.6) * 0.55
    k = rattle(r, 2.4, [(0, 14), (0.3, 24), (0.6, 18), (1, 28)], amp_pts=((0, 0.7), (0.5, 1), (1, 0.9)), knock=0.3)
    x = mix(g, np.concatenate([sil(0.15), k]))
    x = place(x, 2.0, rasp(r, 0.7, [(0, 150), (0.4, 175), (1, 120)], fry=0.55, breath=0.4) * 0.55)
    return fx(x, HighpassFilter(60), Distortion(5), PeakFilter(2300, 2, 0.8), LowpassFilter(7000), Compressor(-20, 3), FIELD(0.2, 0.55), tail=1.0)


def v_click_screech():
    """แนว Clicker 3 — ตื่นตัวแล้วกรีดขู่ (ใช้ตอนโดนไฟฉาย/พุ่งชาร์จ): คลิกถี่ขึ้นจนรัวติด แล้วกรีดแหบเกร็ง คลิกต่อท้าย"""
    r = np.random.default_rng(808)
    x = rattle(r, 1.1, [(0, 9), (0.6, 22), (1, 42)], amp_pts=((0, 0.6), (1, 1)))
    scr = rasp(r, 1.0, [(0, 330), (0.18, 520), (0.5, 470), (0.8, 430), (1, 280)], fry=0.35, breath=0.35, open_=1.25)
    x = place(x, 1.08, scr * 1.1)
    x = place(x, 2.0, rattle(r, 0.6, [(0, 30), (1, 14)], amp_pts=((0, 0.9), (1, 0.4))))
    return fx(x, HighpassFilter(140), Distortion(9), PeakFilter(2600, 3, 0.8), LowpassFilter(7200), Compressor(-18, 4), FIELD(0.2, 0.6), tail=1.1)


VOICES = [
    ("01_snuffle", "ดมฟุดฟิดหาของกิน", "ดมถี่ๆ แบบสัตว์ เงียบฟัง ดมอีกสองที แล้วพ่นลมออกจมูกแรงๆ", v_snuffle),
    ("02_groan", "ครางหิวในลำคอ", "อึมมม... ต่ำ แหบแตกเป็นเม็ด ปิดปากคราง แล้วดมสั้นๆ ปิดท้าย", v_hungry_groan),
    ("04_click", "คลิกกลวงในคอ", "กึก...กึก..กึกกึกกึก ถี่ขึ้นจนเป็นเสียงแตกในคอ แล้วถอนหายใจ", v_throat_click),
    ("06_clickhunt", "คลิกรัวหาเหยื่อ (แนว Clicker)", "คลิกแหลมรัวในปากสลับเสียงกลวงในคอ 3 ชุด เว้นด้วยหายใจเข้าแหบๆ", v_click_hunt),
    ("07_clickchoke", "คลิกทับเสียงสำลัก (แนว Clicker)", "คลิกรัวไม่หยุดบนเสียงครอกแครกในคอ แล้วครางเกร็งสั้นๆ", v_click_choke),
    ("08_clickscreech", "คลิกถี่แล้วกรีดขู่ (แนว Clicker)", "คลิกถี่ขึ้นจนรัวติดแล้วกรีดแหบเกร็ง เหมาะตอนโดนไฟฉาย/พุ่งชาร์จ", v_click_screech),
]


def main():
    UPLOAD.mkdir(parents=True, exist_ok=True)
    cards = []
    for key, name, desc, fn in VOICES:
        y = finish(fn())
        p = UPLOAD / f"phiphong_{key}.wav"
        sf.write(p, y / np.max(np.abs(y)) * 0.5, SR, subtype="PCM_16")
        # ความดังเท่ากันทุกแบบ (-17 LUFS) ยอดไม่เกิน -1 dBFS
        gain = 10 ** ((-17 - lufs(p)) / 20)
        z = y / np.max(np.abs(y)) * 0.5 * gain
        z = np.tanh(z / 0.89) * 0.89 if np.max(np.abs(z)) > 0.89 else z
        sf.write(p, z, SR, subtype="PCM_16")
        print(f"{p.name:30s} {len(z) / SR:5.2f}s peak {20 * np.log10(np.max(np.abs(z))):5.1f} dB  {lufs(p):6.1f} LUFS")
        with tempfile.TemporaryDirectory() as d:
            mp3 = Path(d) / "a.mp3"
            subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", str(p), "-b:a", "128k", str(mp3)], check=True)
            b64 = base64.b64encode(mp3.read_bytes()).decode()
        cards.append(
            f'<li><div class="n">{key[:2]}</div><div class="t"><h2>{name}</h2><p>{desc}</p><code>{p.name}</code></div>'
            f'<audio controls preload="auto" src="data:audio/mpeg;base64,{b64}"></audio></li>'
        )
    html = """<!DOCTYPE html><html lang="th"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>เสียงผีโพง</title><style>
:root{color-scheme:light dark;--bg:#f3f5f0;--fg:#1d231d;--mut:#5f6b5e;--line:#d3d9cc;--acc:#2f8a3a}
@media(prefers-color-scheme:dark){:root{--bg:#0f1410;--fg:#e2e8dc;--mut:#94a08c;--line:#2b352a;--acc:#8fe07a}}
body{margin:0;background:var(--bg);color:var(--fg);font:16px/1.6 "Leelawadee UI","Noto Sans Thai",system-ui,sans-serif}
main{max-width:820px;margin:0 auto;padding:32px 16px 48px}h1{font-size:26px;margin:0 0 4px}main>p{color:var(--mut);margin:0 0 20px}
ul{list-style:none;margin:0;padding:0}li{display:flex;flex-wrap:wrap;gap:8px 16px;align-items:center;padding:16px 0;border-top:1px solid var(--line)}
.n{font-size:20px;font-weight:700;color:var(--acc);width:32px}.t{flex:1 1 300px;min-width:0}h2{font-size:18px;margin:0}.t p{margin:0;color:var(--mut)}
code{font-size:13px;color:var(--mut)}audio{flex:0 1 300px;width:100%;min-width:220px}</style></head><body><main>
<h1>เสียงผีโพง</h1><p>เสียงตอนมันคลานหากินในนา กดฟังเทียบกันได้ ทุกเสียงปรับความดังเท่ากันแล้ว เลือกได้มากกว่า 1 แบบ เกมจะสุ่มเล่น</p><ul>""" + "".join(cards) + """</ul></main>
<script>const a=[...document.querySelectorAll("audio")];a.forEach(x=>x.addEventListener("play",()=>a.forEach(y=>{if(y!==x)y.pause()})))</script></body></html>"""
    (OUT / "phiphong_voices.html").write_text(html, encoding="utf-8")


if __name__ == "__main__":
    main()
