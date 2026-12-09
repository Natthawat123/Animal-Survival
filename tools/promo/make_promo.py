"""
make_promo.py — ตัดต่อคลิปโปรโมต TikTok (1080x1920) จากวิดีโอที่ record_promo.ps1 อัดไว้

    python tools/promo/make_promo.py            -> build/promo/AnimalSurvival_TikTok.mp4 (+ _novoice / _nomusic)
    python tools/promo/make_promo.py --tts      -> สร้างเสียงพากย์ AI ใหม่อย่างเดียว
    python tools/promo/make_promo.py --frames   -> ดึงภาพตัวอย่างทุกช็อต (เลือกช่วงสวยๆ) ไว้ที่ build/promo/frames/

ขั้นตอน: หาแฟลชชมพู (ซิงก์เวลา + ขอบวิวพอร์ต) -> ตัดแต่ละช็อตตาม [REC] SHOT -> หมุนเป็นแนวตั้ง
-> เสียงพากย์ (edge-tts th-TH-NiwatNeural) + ดนตรี/เอฟเฟกต์สังเคราะห์ (numpy) + ซับ ASS (ฟอนต์ Kanit)
"""
import asyncio
import json
import os
import subprocess
import sys
import wave

import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
P = os.path.join(ROOT, "build", "promo")
RAW = os.path.join(P, "raw.mkv")
RECLOG = os.path.join(P, "rec_log.txt")
FONTS = os.path.join(P, "fonts")
TMP = os.path.join(P, "tmp")
ENDART = os.path.join(ROOT, "assets", "ui", "loading_clean.png")
W, H, FPS = 1080, 1920, 60
SR = 48000
# เสียงผู้หญิง: --female = Emma Multilingual (Microsoft พูดไทย · Premwadee เสียงไทยแท้ของ edge-tts ใช้ไม่ได้ช่วงนี้) · --female2 = Google TTS ไทย
FEMALE2 = "--female2" in sys.argv
FEMALE = "--female" in sys.argv or FEMALE2
VOICE = "en-US-EmmaMultilingualNeural" if FEMALE else "th-TH-NiwatNeural"
VTAG = "_female2" if FEMALE2 else "_female" if FEMALE else ""

# ---------------------------------------------------------------- บท (เสียงพากย์ + ซับ) และช็อตของแต่ละช่วง
# clips: (ชื่อช็อต, เริ่มที่วินาทีในช็อต, ยาวกี่วินาทีของต้นฉบับ, ความเร็ว)
SEGMENTS = [
    {
        "id": "hook", "say": "คุณจะรอดได้... กี่คืน?", "sub": "คุณจะรอดได้กี่คืน?", "min": 3.0,
        "clips": [("night_hook", 2.4, 3.8, 1.25, "night")], "boom": 0.0,
    },
    {
        "id": "day", "say": "กลางวัน ออกไปตัดไม้ หาของ สร้างแคมป์ให้แข็งแกร่ง", "sub": "กลางวัน: ตัดไม้ หาของ สร้างแคมป์", "min": 4.0,
        "clips": [("t1:day_chop", 1.8, 2.6, 1.0), ("t1:day_camp", 1.0, 5.0, 2.0)],
    },
    {
        "id": "biomes", "say": "สำรวจสี่ดินแดนธาตุ น้ำ ดิน ลม ไฟ", "sub": "4 ดินแดนธาตุ", "min": 4.8,
        "clips": [("t1:biome_Site_Water", 2.3, 2.4, 1.3), ("biome_Site_Earth", 3.7, 1.3, 0.75), ("biome_Site_Air", 3.7, 1.3, 0.75), ("biome_Site_Fire", 3.0, 1.6, 0.9)],
        "labels": ["{\\c&HFFB43C&}น้ำ", "{\\c&H50D25A&}ดิน", "{\\c&HFFF0B4&}ลม", "{\\c&H2878FF&}ไฟ"],
    },
    {
        "id": "raid", "say": "แต่พอตกกลางคืน... ฝูงสัตว์จะบุกแคมป์ของคุณ!", "sub": "ตกกลางคืน... ฝูงสัตว์บุกแคมป์!", "min": 6.0,
        "clips": [("raid_fight", 0.0, 3.2, 1.0, "night"), ("raid_charge", 2.0, 2.0, 1.0, "night"), ("t1:raid_wide", 0.2, 5.6, 2.2, "night"), ("raid_fight2", 3.4, 2.4, 1.0, "night")], "boom": 0.0,
    },
    {
        "id": "boss", "say": "และบอสยักษ์... กำลังรอคุณอยู่", "sub": "บอสยักษ์กำลังรอคุณอยู่", "min": 5.0,
        "clips": [("boss_intro", 5.9, 1.1, 1.0, "night"), ("boss_fight", 0.2, 3.4, 1.0, "night"), ("boss_fight", 6.8, 1.2, 1.0, "night")], "boom": 0.0,
    },
    {
        "id": "count", "say": "เอาชีวิตรอดให้ครบ เก้าสิบเก้าคืน!", "sub": "", "min": 3.4,
        "clips": [("night_crane", 2.0, 4.0, 1.2, "night")], "counter": True,
    },
    {
        "id": "end", "say": "แอนิมอล เซอร์ไววัล เล่นเลยบนโรบล็อกซ์!", "sub": "เล่นเลยบน Roblox!", "min": 3.4,
        "clips": [("ENDCARD", 0, 0, 1.0)], "boom": 0.0,
    },
]


def run(cmd, **kw):
    r = subprocess.run(cmd, capture_output=True, stdin=subprocess.DEVNULL, **kw)
    if r.returncode != 0:
        print(" ".join(map(str, cmd))[:400])
        print(r.stderr.decode("utf-8", "replace")[-2000:])
        raise SystemExit("ffmpeg failed")
    return r


def probe_dur(path):
    r = run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "json", path])
    return float(json.loads(r.stdout)["format"]["duration"])


# ---------------------------------------------------------------- เสียงพากย์
def make_tts():
    import edge_tts

    os.makedirs(TMP, exist_ok=True)

    if FEMALE2:
        from gtts import gTTS

        for s in SEGMENTS:
            raw = os.path.join(TMP, f"vo{VTAG}_{s['id']}_raw.mp3")
            gTTS(s["say"].replace("...", " "), lang="th").save(raw)
            # Google พูดช้า -> เร่ง 1.25 เท่า (ไม่เปลี่ยนโทนเสียง) + ตัดความเงียบหัว/ท้าย
            run(["ffmpeg", "-y", "-v", "error", "-i", raw, "-af", "silenceremove=start_periods=1:start_threshold=-45dB,areverse,silenceremove=start_periods=1:start_threshold=-45dB,areverse,atempo=1.25", os.path.join(TMP, f"vo{VTAG}_{s['id']}.mp3")])
        for s in SEGMENTS:
            print("tts", s["id"], round(probe_dur(os.path.join(TMP, f"vo{VTAG}_{s['id']}.mp3")), 2))
        return

    async def go():
        for s in SEGMENTS:
            out = os.path.join(TMP, f"vo{VTAG}_{s['id']}.mp3")
            await edge_tts.Communicate(s["say"], VOICE, rate="+6%", pitch="+0Hz" if FEMALE else "-6Hz").save(out)

    asyncio.run(go())
    for s in SEGMENTS:
        print("tts", s["id"], round(probe_dur(os.path.join(TMP, f"vo{VTAG}_{s['id']}.mp3")), 2))


def load_audio(path):
    r = run(["ffmpeg", "-v", "error", "-i", path, "-f", "f32le", "-ac", "1", "-ar", str(SR), "-"])
    return np.frombuffer(r.stdout, dtype=np.float32).copy()


# ---------------------------------------------------------------- ซิงก์เวลา
TAKES = {"": ("raw.mkv", "rec_log.txt"), "t1": ("raw_take1.mkv", "rec_log_take1.txt")}


def read_reclog(path=RECLOG):
    flash, shots = None, {}
    with open(path, encoding="utf-8-sig") as f:
        for line in f:
            p = line.split()
            if not p:
                continue
            if p[0] == "FLASH":
                flash = float(p[1])
            elif p[0] == "SHOT":
                shots[p[1]] = (float(p[2]), float(p[3]))
    return flash, shots


def find_flash(raw=RAW):
    """เวลาที่แฟลชชมพูโผล่ในวิดีโอ + กรอบวิวพอร์ต (x, y, w, h)"""
    cache = os.path.join(TMP, "flash_" + os.path.basename(raw) + ".json")
    if os.path.exists(cache) and os.path.getmtime(cache) > os.path.getmtime(raw):
        with open(cache) as f:
            return json.load(f)
    sw, sh = 160, 90
    r = run(["ffmpeg", "-v", "error", "-t", "40", "-i", raw, "-vf", f"fps=60,scale={sw}:{sh}", "-f", "rawvideo", "-pix_fmt", "rgb24", "-"])
    fr = np.frombuffer(r.stdout, dtype=np.uint8).reshape(-1, sh, sw, 3).astype(int)
    mag = (fr[..., 0] > 200) & (fr[..., 1] < 70) & (fr[..., 2] > 200)
    cnt = mag.reshape(len(fr), -1).sum(1)
    idx = int(np.argmax(cnt > sw * sh * 0.25))
    if cnt[idx] <= sw * sh * 0.25:
        raise SystemExit("ไม่เจอแฟลชซิงก์ในวิดีโอ")
    t = idx / 60.0
    # กรอบความละเอียดเต็มจากเฟรมกลางแฟลช
    r = run(["ffmpeg", "-v", "error", "-ss", f"{t + 0.15:.3f}", "-i", raw, "-frames:v", "1", "-f", "rawvideo", "-pix_fmt", "rgb24", "-"])
    full = np.frombuffer(r.stdout, dtype=np.uint8).reshape(1080, 1920, 3).astype(int)
    m = (full[..., 0] > 200) & (full[..., 1] < 70) & (full[..., 2] > 200)
    ys, xs = np.where(m)
    box = [int(xs.min()), int(ys.min()), int(xs.max() - xs.min() + 1), int(ys.max() - ys.min() + 1)]
    box = [box[0] + 2, box[1] + 2, (box[2] - 4) // 2 * 2, (box[3] - 4) // 2 * 2]
    res = {"t": t, "box": box}
    with open(cache, "w") as f:
        json.dump(res, f)
    print("flash", res)
    return res


# ---------------------------------------------------------------- วิดีโอแต่ละคลิป
ROTATE = os.environ.get("PROMO_ROTATE", "2")  # transpose=2 (ทวนเข็ม) / 1 (ตามเข็ม)


def vfilter(box, speed, extra=""):
    x, y, w, h = box
    # หมุนแล้ว: กว้าง=h สูง=w -> ตัด 9:16 ตรงกลาง
    pw = h
    ph = min(w, int(pw * 16 / 9)) // 2 * 2
    oy = (w - ph) // 2
    f = (
        f"fps=60,crop={w}:{h}:{x}:{y},transpose={ROTATE},crop={pw}:{ph}:0:{oy},"
        f"scale={W}:{H}:flags=lanczos,eq=saturation=1.18:contrast=1.06,unsharp=5:5:0.6,setpts=(PTS-STARTPTS)/{speed}"
    )
    return f + extra


def cut_clip(sync, shots, name, start, length, speed, out_len, path, look=""):
    if name == "ENDCARD":
        return endcard(out_len, path)
    take, _, nm = name.rpartition(":")
    sync = sync[take]
    t_shot, _ = sync["shots"][nm]
    t = sync["video_t0"] + (t_shot - sync["flash"]) + start
    src_len = max(length, out_len * speed) + 0.2
    run([
        "ffmpeg", "-y", "-v", "error", "-ss", f"{t:.3f}", "-t", f"{src_len:.3f}", "-i", sync["raw"],
        "-vf", vfilter(sync["box"], speed, ",eq=gamma=1.28:brightness=0.03" if look == "night" else ""), "-t", f"{out_len:.3f}", "-r", str(FPS), "-an",
        "-c:v", "h264_nvenc", "-preset", "p6", "-rc", "vbr", "-cq", "15", "-b:v", "0", "-pix_fmt", "yuv420p", path,
    ])


def endcard(out_len, path):
    # พื้นหลัง = ภาพเดียวกันเบลอเต็มจอ · ตรงกลาง = โลโก้+กองไฟ (ตัดเหนือแถบโหลด) ซูมเข้าช้าๆ
    n = int(out_len * FPS) + 2
    fc = (
        f"[0:v]scale=-2:{H},crop={W}:{H},boxblur=24:2,eq=brightness=-0.12[bg];"
        f"[0:v]crop=820:700:426:40,scale=1500:-2,zoompan=z='1+0.0009*on':x='iw/2-(iw/zoom/2)':y='ih/2-(ih/zoom/2)':d={n}:s=1080x922:fps={FPS}[fg];"
        f"[bg][fg]overlay=0:330,format=yuv420p"
    )
    run([
        "ffmpeg", "-y", "-v", "error", "-loop", "1", "-i", ENDART, "-filter_complex", fc, "-t", f"{out_len:.3f}", "-r", str(FPS),
        "-c:v", "h264_nvenc", "-preset", "p6", "-rc", "vbr", "-cq", "15", "-b:v", "0", path,
    ])


# ---------------------------------------------------------------- ดนตรี/เอฟเฟกต์สังเคราะห์
def env_exp(n, tau):
    return np.exp(-np.arange(n) / (tau * SR))


def lowpass(x, cutoff):
    a = np.exp(-2 * np.pi * cutoff / SR)
    y = np.zeros_like(x)
    acc = 0.0
    # IIR 1 ขั้น (ทำทีละบล็อกด้วย lfilter ถ้ามี scipy)
    try:
        from scipy.signal import lfilter

        return lfilter([1 - a], [1, -a], x).astype(np.float32)
    except Exception:
        for i in range(len(x)):
            acc = (1 - a) * x[i] + a * acc
            y[i] = acc
        return y


def boom(dur=2.2):
    n = int(dur * SR)
    t = np.arange(n) / SR
    f = 32 + 70 * np.exp(-t * 9)
    ph = 2 * np.pi * np.cumsum(f) / SR
    body = np.sin(ph) * env_exp(n, 0.55)
    noise = lowpass(np.random.randn(n).astype(np.float32), 900) * env_exp(n, 0.08) * 1.2
    return (body * 0.95 + noise * 0.5).astype(np.float32)


def kick():
    n = int(0.35 * SR)
    t = np.arange(n) / SR
    f = 45 + 110 * np.exp(-t * 30)
    return (np.sin(2 * np.pi * np.cumsum(f) / SR) * env_exp(n, 0.12)).astype(np.float32)


def snare():
    n = int(0.25 * SR)
    t = np.arange(n) / SR
    tone = np.sin(2 * np.pi * 190 * t) * env_exp(n, 0.04)
    nz = np.random.randn(n) * env_exp(n, 0.06)
    nz = nz - lowpass(nz.astype(np.float32), 1200)
    return (tone * 0.5 + nz * 0.7).astype(np.float32)


def hat():
    n = int(0.06 * SR)
    nz = np.random.randn(n).astype(np.float32)
    nz = nz - lowpass(nz, 6000)
    return (nz * env_exp(n, 0.015) * 0.35).astype(np.float32)


def whoosh(dur=0.45):
    n = int(dur * SR)
    nz = np.random.randn(n).astype(np.float32)
    e = np.sin(np.linspace(0, np.pi, n)) ** 2
    return (lowpass(nz, 2500) * e * 0.6).astype(np.float32)


def riser(dur=1.6):
    n = int(dur * SR)
    nz = np.random.randn(n).astype(np.float32)
    t = np.linspace(0, 1, n)
    out = np.zeros(n, np.float32)
    # แบ่งช่วงให้ความถี่ตัดค่อยๆ สูงขึ้น
    for i, c in enumerate(np.linspace(300, 6000, 8)):
        a, b = i * n // 8, (i + 1) * n // 8
        out[a:b] = lowpass(nz, c)[a:b]
    return out * (t ** 2) * 0.7


def pad(dur, freqs, vol=0.08):
    n = int(dur * SR)
    t = np.arange(n) / SR
    x = np.zeros(n)
    for f in freqs:
        for det in (-0.6, 0.0, 0.7):
            x += np.sin(2 * np.pi * (f + det) * t + np.random.rand() * 6)
            x += 0.3 * np.sin(2 * np.pi * 2 * (f + det) * t)
    x /= len(freqs) * 3
    fade = np.minimum(1, np.minimum(t / 0.8, (dur - t) / 0.8))
    return (x * fade * vol).astype(np.float32)


def place(buf, snd, t, gain=1.0):
    i = int(t * SR)
    if i >= len(buf):
        return
    j = min(len(buf), i + len(snd))
    buf[i:j] += snd[: j - i] * gain


def make_music(total, marks):
    """marks = เวลาเริ่มแต่ละช่วง {id: t}"""
    np.random.seed(7)
    m = np.zeros(int((total + 1) * SR), np.float32)
    # พื้น: แพดมืด (Am) ตลอด · กลางวันสว่างขึ้น (C)
    place(m, pad(marks["day"] + 0.3, [55, 110, 130.8, 164.8], 0.10), 0)
    place(m, pad(marks["raid"] - marks["day"] + 0.4, [65.4, 130.8, 164.8, 196], 0.07), marks["day"])
    place(m, pad(total - marks["raid"] + 0.5, [55, 110, 130.8, 155.6], 0.11), marks["raid"])
    # ฮุค: เสียงหัวใจเต้น
    for i in range(4):
        place(m, kick() * 0.6, 0.25 + i * 0.75)
        place(m, kick() * 0.4, 0.45 + i * 0.75)
    # กลางวัน/ไบโอม: กลองจังหวะ 120 bpm
    beat = 0.5
    t = marks["day"]
    while t < marks["raid"] - 1.7:
        k = int(round((t - marks["day"]) / beat))
        place(m, kick(), t, 0.7)
        if k % 2 == 1:
            place(m, snare(), t, 0.45)
        place(m, hat(), t + beat / 2, 1.0)
        t += beat
    # (ตัดเสียงลมไต่ระดับออก — ฟังเหมือนเสียงเป่าลม)
    # ฝูงบุก/บอส: กลองหนัก 140 bpm
    beat = 60 / 140
    t = marks["raid"]
    while t < marks["end"] - 0.2:
        k = int(round((t - marks["raid"]) / beat))
        place(m, kick(), t, 0.9)
        if k % 2 == 1:
            place(m, snare(), t, 0.6)
        place(m, hat(), t + beat / 2, 1.2)
        t += beat
    for key in ("raid", "boss", "end"):
        place(m, boom(), marks[key], 0.9)
    place(m, boom(), 0.0, 0.7)
    # (ตัดเสียง whoosh ตอนเปลี่ยนช็อตออก — ฟังเหมือนเสียงเป่าลม "ฟู่ๆ")
    return m


# ---------------------------------------------------------------- ซับ ASS
def ass_time(t):
    t = max(0, t)
    h = int(t // 3600)
    mnt = int(t % 3600 // 60)
    s = t % 60
    return f"{h}:{mnt:02d}:{s:05.2f}"


ASS_HEAD = """[Script Info]
ScriptType: v4.00+
PlayResX: 1080
PlayResY: 1920
WrapStyle: 0

[V4+ Styles]
Format: Name, Fontname, Fontsize, PrimaryColour, SecondaryColour, OutlineColour, BackColour, Bold, Italic, Underline, StrikeOut, ScaleX, ScaleY, Spacing, Angle, BorderStyle, Outline, Shadow, Alignment, MarginL, MarginR, MarginV, Encoding
Style: Sub,Kanit ExtraBold,124,&H00FFFFFF,&H000000FF,&H00000000,&H96000000,0,0,0,0,100,100,0,0,1,7,4,5,70,70,0,222
Style: Big,Kanit Black,240,&H0033D6FF,&H000000FF,&H00000000,&H96000000,0,0,0,0,100,100,0,0,1,10,6,5,40,40,0,222
Style: Label,Kanit ExtraBold,150,&H00FFFFFF,&H000000FF,&H00000000,&H96000000,0,0,0,0,100,100,0,0,1,7,4,5,40,40,0,222
Style: Small,Kanit Bold,92,&H00FFFFFF,&H000000FF,&H00000000,&H96000000,0,0,0,0,100,100,0,0,1,5,3,5,40,40,0,222

[Events]
Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text
"""

POP = r"{\fscx125\fscy125\t(0,140,\fscx100\fscy100)}"


def make_ass(plan, total):
    ev = []

    def add(t0, t1, style, x, y, text, layer=1, extra=""):
        ev.append(f"Dialogue: {layer},{ass_time(t0)},{ass_time(t1)},{style},,0,0,0,,{{\\pos({x},{y})}}{POP}{extra}{text}")

    for seg in plan:
        s, t0, t1 = seg["s"], seg["t0"], seg["t1"]
        if s["id"] == "hook":
            add(t0 + 0.1, t1, "Big", 540, 720, "คุณจะรอดได้", extra=r"{\fs180\c&HFFFFFF&}")
            add(t0 + 0.9, t1, "Big", 540, 940, "กี่คืน?", extra=r"{\fs310}")
        elif s["id"] == "biomes":
            for (c0, c1), lab in zip(seg["clip_times"], s["labels"]):
                add(c0 + 0.05, c1, "Label", 540, 820, lab, extra=r"{\fs230}")
            add(t0, t1, "Sub", 540, 1230, s["sub"])
        elif s["id"] == "count":
            # ตัวนับคืน 1 -> 99 (เร่งขึ้นเรื่อยๆ) แล้วเด้ง 99
            dur = (t1 - t0) * 0.72
            add(t0, t1, "Small", 540, 640, "คืนที่", extra=r"{\fs150}")
            n_prev = None
            steps = 70
            for i in range(steps):
                a0 = t0 + dur * (i / steps) ** 0.6
                a1 = t0 + dur * ((i + 1) / steps) ** 0.6
                n = max(1, int(round(1 + 98 * (i / (steps - 1)) ** 1.6)))
                if n == n_prev:
                    continue
                n_prev = n
                ev.append(f"Dialogue: 1,{ass_time(a0)},{ass_time(a1)},Big,,0,0,0,,{{\\pos(540,900)\\fs420}}{n}")
            ev.append(
                f"Dialogue: 2,{ass_time(t0 + dur)},{ass_time(t1)},Big,,0,0,0,,{{\\pos(540,900)\\fs420\\fscx160\\fscy160\\t(0,180,\\fscx100\\fscy100)\\c&H2E2EFF&}}99"
            )
            add(t0 + dur, t1, "Sub", 540, 1200, "รอดให้ครบ 99 คืน!")
        elif s["id"] == "end":
            add(t0 + 0.2, t1 + 0.5, "Big", 540, 1390, "เล่นเลยบน Roblox!", extra=r"{\fs170\c&HFFFFFF&}")
            add(t0 + 0.6, t1 + 0.5, "Small", 540, 1580, "ค้นหา \"Animal Survival\"", extra=r"{\c&H33D6FF&}")
        else:
            add(t0, t1, "Sub", 540, 1230, s["sub"])
    # แฟลชขาวตอนเปลี่ยนเป็นกลางคืน / บอส
    for seg in plan:
        if seg["s"]["id"] in ("raid", "boss"):
            t = seg["t0"]
            ev.append(
                f"Dialogue: 5,{ass_time(t)},{ass_time(t + 0.35)},Sub,,0,0,0,,{{\\an7\\pos(0,0)\\bord0\\shad0\\1c&HFFFFFF&\\fad(0,300)\\p1}}m 0 0 l 1080 0 1080 1920 0 1920{{\\p0}}"
            )
    with open(os.path.join(TMP, "subs.ass"), "w", encoding="utf-8") as f:
        f.write(ASS_HEAD + "\n".join(ev) + "\n")


# ---------------------------------------------------------------- เฟรมตัวอย่าง (เลือกช่วงสวย)
def dump_frames():
    flash, shots = read_reclog()
    fl = find_flash()
    out = os.path.join(P, "frames")
    os.makedirs(out, exist_ok=True)
    for name, (t, dur) in shots.items():
        for k in range(int(dur) + 1):
            tt = fl["t"] + (t - flash) + k
            run(["ffmpeg", "-y", "-v", "error", "-ss", f"{tt:.3f}", "-i", RAW, "-frames:v", "1", "-vf", vfilter(fl["box"], 1.0) + ",scale=270:480", os.path.join(out, f"{name}_{k}.jpg")])
    # ชีทรวม
    for name in shots:
        files = sorted([f for f in os.listdir(out) if f.startswith(name + "_") and f[len(name) + 1 :].split(".")[0].isdigit()], key=lambda f: int(f[len(name) + 1 :].split(".")[0]))
        ins = []
        for f in files:
            ins += ["-i", os.path.join(out, f)]
        run(["ffmpeg", "-y", "-v", "error", *ins, "-filter_complex", f"hstack=inputs={len(files)}" if len(files) > 1 else "null", os.path.join(out, f"SHEET_{name}.jpg")])
    print("frames ->", out)


# ---------------------------------------------------------------- รวมทั้งหมด
def build():
    os.makedirs(TMP, exist_ok=True)
    if not all(os.path.exists(os.path.join(TMP, f"vo{VTAG}_{s['id']}.mp3")) for s in SEGMENTS):
        make_tts()
    sync = {}
    for tk, (rawf, logf) in TAKES.items():
        if os.path.exists(os.path.join(P, rawf)):
            flash, shots_ = read_reclog(os.path.join(P, logf))
            fl = find_flash(os.path.join(P, rawf))
            sync[tk] = {"flash": flash, "video_t0": fl["t"], "box": fl["box"], "shots": shots_, "raw": os.path.join(P, rawf)}
    # วางเวลา: ยาวพอให้เสียงพากย์จบ (+เผื่อ)
    plan, t = [], 0.0
    vo = {}
    for s in SEGMENTS:
        a = load_audio(os.path.join(TMP, f"vo{VTAG}_{s['id']}.mp3"))
        vo[s["id"]] = a
        d = max(s["min"], len(a) / SR + 0.45)
        plan.append({"s": s, "t0": t, "t1": t + d})
        t += d
    total = t
    print(f"total {total:.2f}s")
    # ตัดวิดีโอ
    parts, cuts = [], []
    for seg in plan:
        s = seg["s"]
        clips = [c for c in s["clips"] if c[0] == "ENDCARD" or c[0].rpartition(":")[2] in sync[c[0].rpartition(":")[0]]["shots"]]
        seglen = seg["t1"] - seg["t0"]
        # แบ่งเวลาตามความยาวต้นฉบับ/ความเร็ว
        nat = [c[2] / c[3] if c[0] != "ENDCARD" else seglen for c in clips]
        k = seglen / sum(nat)
        ct = seg["t0"]
        seg["clip_times"] = []
        for c, n in zip(clips, nat):
            ol = n * k
            path = os.path.join(TMP, f"clip_{len(parts):02d}.mp4")
            cut_clip(sync, None, c[0], c[1], c[2], c[3] / k if c[0] != "ENDCARD" else 1, ol, path, c[4] if len(c) > 4 else "")
            parts.append(path)
            seg["clip_times"].append((ct, ct + ol))
            if ct > 0:
                cuts.append(ct)
            ct += ol
    lst = os.path.join(TMP, "concat.txt")
    with open(lst, "w") as f:
        for pth in parts:
            f.write(f"file '{pth.replace(os.sep, '/')}'\n")
    video = os.path.join(TMP, "video.mp4")
    run(["ffmpeg", "-y", "-v", "error", "-f", "concat", "-safe", "0", "-i", lst, "-c", "copy", video])
    # เสียง
    marks = {seg["s"]["id"]: seg["t0"] for seg in plan}
    marks["cuts"] = cuts
    music = make_music(total, marks)
    voice = np.zeros_like(music)
    for seg in plan:
        place(voice, vo[seg["s"]["id"]], seg["t0"] + 0.12)
    # ducking: เพลงเบาลงตอนมีเสียงพูด
    envv = lowpass(np.abs(voice), 8)
    duck = 1 - 0.55 * np.clip(envv / (envv.max() + 1e-9) * 4, 0, 1)
    mixes = {
        "AnimalSurvival_TikTok" + VTAG: voice * 1.0 + music * duck * 0.9,
        "AnimalSurvival_TikTok_nomusic" + VTAG: voice * 1.0,  # ใส่เพลงฮิตใน TikTok เอง
        "AnimalSurvival_TikTok_novoice" + VTAG: music * 0.9,  # อัดเสียงพากย์เอง
    }
    make_ass(plan, total)
    subs = os.path.join(TMP, "subs.ass").replace("\\", "/").replace(":", r"\:")
    fdir = FONTS.replace("\\", "/").replace(":", r"\:")
    vsub = os.path.join(TMP, "video_sub.mp4")
    run([
        "ffmpeg", "-y", "-v", "error", "-i", video, "-vf", f"subtitles='{subs}':fontsdir='{fdir}'", "-t", f"{total:.3f}",
        "-c:v", "libx264", "-preset", "slow", "-crf", "16", "-profile:v", "high", "-pix_fmt", "yuv420p", vsub,
    ])
    for name, mix in mixes.items():
        mix = mix[: int(total * SR)]
        peak = np.abs(mix).max() + 1e-9
        mix = np.tanh(mix / peak * 1.3) * 0.89
        wav = os.path.join(TMP, name + ".wav")
        with wave.open(wav, "wb") as w:
            w.setnchannels(1)
            w.setsampwidth(2)
            w.setframerate(SR)
            w.writeframes((mix * 32767).astype(np.int16).tobytes())
        out = os.path.join(P, name + ".mp4")
        run(["ffmpeg", "-y", "-v", "error", "-i", vsub, "-i", wav, "-c:v", "copy", "-c:a", "aac", "-b:a", "192k", "-ac", "2", "-shortest", "-movflags", "+faststart", out])
        print("->", out)
    # ภาพปก
    run(["ffmpeg", "-y", "-v", "error", "-ss", f"{plan[4]['t0'] + 1.2:.2f}", "-i", os.path.join(P, "AnimalSurvival_TikTok.mp4"), "-frames:v", "1", os.path.join(P, "cover.jpg")])


if __name__ == "__main__":
    if "--tts" in sys.argv:
        make_tts()
    elif "--frames" in sys.argv:
        dump_frames()
    else:
        build()
