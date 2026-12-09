"""
make_promo2.py — คลิปโปรโมตชุด 2 (TikTok 1080x1920): คลาส 5 ดาว + บอสธาตุ 4 ตัว + หมู่บ้าน/ป้อมชนเผ่า -> 109 คืน

    python tools/build_rbxlx.py --promo2
    powershell -ExecutionPolicy Bypass -File tools/promo/record_promo.ps1 -PlaceName AnimalSurvival_PROMO2.rbxlx -OutDir build\\promo2
    python tools/promo/make_promo2.py            -> build/promo2/109Nights_Promo.mp4 (+ _nomusic / _novoice)
    python tools/promo/make_promo2.py --frames   -> ภาพตัวอย่างทุกช็อต build/promo2/frames/ (ใช้เลือกช่วงตัด)
    --female = เสียงผู้หญิง

ใช้ฟังก์ชันตัด/หมุน/เสียงพากย์/กลองจาก make_promo.py (ชุด 1)
"""
import os
import sys
import wave

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_promo as mp  # noqa: E402

ROOT = mp.ROOT
P = os.path.join(ROOT, "build", "promo2")
RAW = os.path.join(P, "raw.mkv")
RECLOG = os.path.join(P, "rec_log.txt")
TMP = os.path.join(P, "tmp")
FONTS = os.path.join(ROOT, "build", "promo", "fonts")
ENDART = os.path.join(ROOT, "assets", "ui", "loading_portal_clean.png")
W, H, FPS, SR = mp.W, mp.H, mp.FPS, mp.SR
OUTNAME = "109Nights_Promo"

GOLD = "&H33D6FF&"
ELC = {"Earth": "&H50D25A&", "Water": "&HFFB43C&", "Air": "&HFFF0B4&", "Fire": "&H2878FF&"}

# clips: (ช็อต, เริ่มวินาทีในช็อต, ยาวกี่วินาทีของต้นฉบับ, ความเร็ว, look)
SEGMENTS = [
    {"id": "hook", "say": "เอาชีวิตรอด... ร้อยเก้าคืน", "min": 3.0,
     "clips": [("boss_Solfang_fight", 4.6, 2.8, 1.0)]},
    {"id": "sorc", "say": "พ่อมดมืด ล่องหน แล้วเรียกอุกกาบาตถล่มทั้งฝูง!", "min": 4.6,
     "clips": [("t2:cls_sorc_veil", 1.2, 2.6, 1.0, "night"), ("t2:cls_sorc_meteor", 1.3, 3.6, 1.0, "night")],
     "cls": ("พ่อมดมืด", "อุกกาบาตมืด")},
    {"id": "vamp", "say": "แวมไพร์ เรียกฝูงค้างคาว ดูดเลือดศัตรู!", "min": 4.0,
     "clips": [("t2:cls_vamp_swarm", 1.0, 4.0, 1.25, "night"), ("t2:cls_vamp_fight", 0.5, 2.8, 1.0, "night")],
     "cls": ("แวมไพร์", "ฝูงค้างคาว")},
    {"id": "druid", "say": "ผู้พิทักษ์ป่า ตรึงศัตรูทั้งฝูงด้วยหนามพิษ!", "min": 4.0,
     "clips": [("t2:cls_druid_bind", 1.2, 3.6, 1.1, "night"), ("t2:cls_druid_fight", 0.5, 2.2, 1.0, "night")],
     "cls": ("ผู้พิทักษ์ป่า", "หนามพันธนาการ")},
    {"id": "bosses", "say": "บอสธาตุทั้งสี่... กำลังรอคุณอยู่!", "min": 2.8,
     "clips": [("boss_Terragon_intro", 2.0, 2.8, 1.0)]},
    {"id": "b1", "say": "โกลแกรน ภูผามีชีวิต", "min": 3.6, "boss": ("Earth", "GOLGRAN", 25),
     "clips": [("boss_Terragon_intro", 3.4, 1.8, 1.0), ("boss_Terragon_fight", 5.0, 3.6, 1.1)]},
    {"id": "b2", "say": "ไทรันโนโมซา ปีศาจใต้สมุทร", "min": 3.6, "boss": ("Water", "TYRANNOMOSA", 50),
     "clips": [("boss_Leviathan_intro", 3.6, 1.8, 1.0), ("boss_Leviathan_fight", 3.2, 3.6, 1.1)]},
    {"id": "b3", "say": "ฟรอสต์มอว์ เยติธารน้ำแข็ง", "min": 3.6, "boss": ("Air", "FROSTMAW", 75),
     "clips": [("boss_TempestRoc_intro", 4.4, 1.8, 1.0), ("boss_TempestRoc_fight", 1.5, 3.6, 1.1)]},
    {"id": "b4", "say": "และ อิกนาแรกซ์ มังกรลาวา!", "min": 3.8, "boss": ("Fire", "IGNARAX", 109),
     "clips": [("boss_Solfang_intro", 4.6, 1.8, 1.0), ("boss_Solfang_fight", 0.8, 3.6, 1.1)]},
    {"id": "village", "say": "บุกหมู่บ้านชนเผ่า ทะลวงป้อมปราการ ชิงสมบัติ!", "min": 5.6,
     "clips": [("t1:village1_drone", 3.0, 3.0, 1.2), ("t1:village1_fight", 3.4, 2.6, 1.0), ("t1:village2_drone", 2.4, 2.4, 1.0, "night"), ("t1:village2_fight", 3.6, 2.8, 1.0, "night")],
     "sub": "หมู่บ้านชนเผ่า & ป้อมปราการ"},
    {"id": "count", "say": "เอาชีวิตรอดให้ครบ ร้อยเก้าคืน!", "min": 3.6,
     "clips": [("t2:night_crane", 0.6, 4.0, 1.2, "night")]},
    {"id": "end", "say": "ร้อยเก้าไนท์ส เดอะ มิสทีเรียส พอร์ทัล เล่นเลยบนโรบล็อกซ์!", "min": 4.0,
     "clips": [("ENDCARD", 0, 0, 1.0)]},
]


def endcard(out_len, path):
    # พื้นหลัง = ภาพหน้าโหลดเบลอเต็มจอ · กลาง = โลโก้ + ประตูมิติ + ตัวละคร (ตัดเหนือแถบโหลด) ซูมเข้าช้าๆ
    n = int(out_len * FPS) + 2
    fc = (
        f"[0:v]scale=-2:{H},crop={W}:{H},boxblur=24:2,eq=brightness=-0.15[bg];"
        f"[0:v]crop=1000:820:336:0,scale=1600:-2,zoompan=z='1+0.0008*on':x='iw/2-(iw/zoom/2)':y='ih/2-(ih/zoom/2)':d={n}:s=1080x886:fps={FPS}[fg];"
        f"[bg][fg]overlay=0:300,format=yuv420p"
    )
    mp.run([
        "ffmpeg", "-y", "-v", "error", "-loop", "1", "-i", ENDART, "-filter_complex", fc, "-t", f"{out_len:.3f}", "-r", str(FPS),
        "-c:v", "h264_nvenc", "-preset", "p6", "-rc", "vbr", "-cq", "15", "-b:v", "0", path,
    ])


# make_promo ใช้ค่าเหล่านี้ตอนเรียก -> ชี้มาที่ชุด 2
mp.SEGMENTS = SEGMENTS
mp.TMP = TMP
mp.endcard = endcard


# ---------------------------------------------------------------- ดนตรี: หัวใจเต้น -> กลองหนัก 140 bpm ตลอด + บูมตอนเปิดแต่ละบอส
def make_music(total, plan):
    np.random.seed(9)
    m = np.zeros(int((total + 1) * SR), np.float32)
    t_by = {seg["s"]["id"]: seg["t0"] for seg in plan}
    mp.place(m, mp.pad(total + 0.5, [55, 110, 130.8, 155.6], 0.11), 0)
    start = t_by["sorc"]
    for i in range(int(start / 0.75) + 1):
        mp.place(m, mp.kick() * 0.6, 0.25 + i * 0.75)
        mp.place(m, mp.kick() * 0.4, 0.45 + i * 0.75)
    beat = 60 / 140
    t = start
    stop = t_by["count"] + 0.2
    while t < stop:
        k = int(round((t - start) / beat))
        mp.place(m, mp.kick(), t, 0.9)
        if k % 2 == 1:
            mp.place(m, mp.snare(), t, 0.6)
        mp.place(m, mp.hat(), t + beat / 2, 1.2)
        t += beat
    # ช่วงนับคืน: กลองถี่ขึ้นเรื่อยๆ
    t, gap = t_by["count"], 0.32
    while t < t_by["end"] - 0.15:
        mp.place(m, mp.kick(), t, 0.8)
        t += gap
        gap = max(0.09, gap * 0.9)
    for key in ("hook", "sorc", "bosses", "b1", "b2", "b3", "b4", "village", "end"):
        mp.place(m, mp.boom(), t_by[key], 0.9 if key in ("hook", "b4", "end") else 0.6)
    return m


# ---------------------------------------------------------------- ซับ
def make_ass(plan):
    ev = []

    def add(t0, t1, style, x, y, text, layer=1, extra=""):
        ev.append(f"Dialogue: {layer},{mp.ass_time(t0)},{mp.ass_time(t1)},{style},,0,0,0,,{{\\pos({x},{y})}}{mp.POP}{extra}{text}")

    def flash(t):
        ev.append(f"Dialogue: 5,{mp.ass_time(t)},{mp.ass_time(t + 0.32)},Sub,,0,0,0,,{{\\an7\\pos(0,0)\\bord0\\shad0\\1c&HFFFFFF&\\fad(0,280)\\p1}}m 0 0 l 1080 0 1080 1920 0 1920{{\\p0}}")

    for seg in plan:
        s, t0, t1 = seg["s"], seg["t0"], seg["t1"]
        sid = s["id"]
        if sid == "hook":
            add(t0 + 0.05, t1, "Big", 540, 700, "เอาชีวิตรอด", extra=r"{\fs170\c&HFFFFFF&}")
            add(t0 + 0.6, t1, "Big", 540, 930, "109 คืน", extra=r"{\fs300}")
            flash(t0)
        elif "cls" in s:
            name, skill = s["cls"]
            if sid == "sorc":
                flash(t0)
            add(t0, t1, "Small", 540, 330, "คลาสระดับทอง 5 ดาว", extra=r"{\fs84\c" + GOLD + "}")
            add(t0 + 0.1, t1, "Label", 540, 470, name, extra=r"{\fs170\c" + GOLD + "}")
            add(t0 + 0.5, t1, "Sub", 540, 1330, "สกิล: " + skill, extra=r"{\fs110}")
        elif sid == "bosses":
            flash(t0)
            add(t0 + 0.05, t1, "Big", 540, 760, "บอสธาตุ", extra=r"{\fs230\c&HFFFFFF&}")
            add(t0 + 0.5, t1, "Big", 540, 1010, "4 ตัว!", extra=r"{\fs260\c&H2E2EFF&}")
        elif "boss" in s:
            el, name, night = s["boss"]
            flash(t0)
            add(t0, t1, "Small", 540, 330, f"คืนที่ {night}", extra=r"{\fs96}")
            add(t0 + 0.1, t1, "Label", 540, 470, name, extra=r"{\fs150\c" + ELC[el] + "}")
        elif sid == "village":
            ct = seg["clip_times"]
            add(ct[0][0], ct[1][1], "Label", 540, 420, "หมู่บ้านชนเผ่า", extra=r"{\fs150\c" + GOLD + "}")
            if len(ct) > 2:
                add(ct[2][0], t1, "Label", 540, 420, "ป้อมปราการ", extra=r"{\fs160\c&H2E2EFF&}")
            add(t0 + 0.3, t1, "Sub", 540, 1330, "ชิงหีบสมบัติ!", extra=r"{\fs110}")
        elif sid == "count":
            dur = (t1 - t0) * 0.72
            add(t0, t1, "Small", 540, 640, "คืนที่", extra=r"{\fs150}")
            n_prev, steps = None, 76
            for i in range(steps):
                a0 = t0 + dur * (i / steps) ** 0.6
                a1 = t0 + dur * ((i + 1) / steps) ** 0.6
                n = max(1, int(round(1 + 108 * (i / (steps - 1)) ** 1.6)))
                if n == n_prev:
                    continue
                n_prev = n
                ev.append(f"Dialogue: 1,{mp.ass_time(a0)},{mp.ass_time(a1)},Big,,0,0,0,,{{\\pos(540,900)\\fs400}}{n}")
            ev.append(
                f"Dialogue: 2,{mp.ass_time(t0 + dur)},{mp.ass_time(t1)},Big,,0,0,0,,{{\\pos(540,900)\\fs400\\fscx160\\fscy160\\t(0,180,\\fscx100\\fscy100)\\c&H2E2EFF&}}109"
            )
            add(t0 + dur, t1, "Sub", 540, 1200, "รอดให้ครบ 109 คืน!")
        elif sid == "end":
            flash(t0)
            add(t0 + 0.3, t1 + 0.5, "Big", 540, 1360, "เล่นเลยบน Roblox!", extra=r"{\fs160\c&HFFFFFF&}")
            add(t0 + 0.7, t1 + 0.5, "Small", 540, 1540, "ค้นหา \"109 Nights\"", extra=r"{\c" + GOLD + "}")
    with open(os.path.join(TMP, "subs.ass"), "w", encoding="utf-8") as f:
        f.write(mp.ASS_HEAD + "\n".join(ev) + "\n")


# ---------------------------------------------------------------- ภาพตัวอย่าง: ทุกช็อต ทุก 0.5 วิ -> ชีทแถวละช็อต
def dump_frames():
    from PIL import Image, ImageDraw

    flash, shots = mp.read_reclog(RECLOG)
    fl = mp.find_flash(RAW)
    out = os.path.join(P, "frames")
    os.makedirs(out, exist_ok=True)
    for name, (t, dur) in shots.items():
        tiles = []
        k = 0.0
        while k <= dur:
            tt = fl["t"] + (t - flash) + k
            f = os.path.join(out, f"_{name}_{k:.1f}.jpg")
            mp.run(["ffmpeg", "-y", "-v", "error", "-ss", f"{tt:.3f}", "-i", RAW, "-frames:v", "1", "-vf", mp.vfilter(fl["box"], 1.0) + ",scale=135:240", f])
            tiles.append((k, f))
            k += 0.5
        sheet = Image.new("RGB", (135 * len(tiles), 260), "black")
        d = ImageDraw.Draw(sheet)
        for i, (k, f) in enumerate(tiles):
            sheet.paste(Image.open(f), (i * 135, 20))
            d.text((i * 135 + 4, 4), f"{k:.1f}", fill="yellow")
            os.remove(f)
        sheet.save(os.path.join(out, f"SHEET_{name}.jpg"), quality=85)
    print("frames ->", out)


# ---------------------------------------------------------------- รวม
def build():
    os.makedirs(TMP, exist_ok=True)
    if not all(os.path.exists(os.path.join(TMP, f"vo{mp.VTAG}_{s['id']}.mp3")) for s in SEGMENTS):
        mp.make_tts()
    sync = {}
    for tk, (rawf, logf) in {"": ("raw.mkv", "rec_log.txt"), "t1": ("raw_take1.mkv", "rec_log_take1.txt"), "t2": ("raw_take2.mkv", "rec_log_take2.txt")}.items():
        if os.path.exists(os.path.join(P, rawf)):
            flash, shots_ = mp.read_reclog(os.path.join(P, logf))
            fl = mp.find_flash(os.path.join(P, rawf))
            sync[tk] = {"flash": flash, "video_t0": fl["t"], "box": fl["box"], "shots": shots_, "raw": os.path.join(P, rawf)}

    def have(name):
        tk, _, nm = name.rpartition(":")
        return tk in sync and nm in sync[tk]["shots"]

    plan, t, vo = [], 0.0, {}
    for s in SEGMENTS:
        a = mp.load_audio(os.path.join(TMP, f"vo{mp.VTAG}_{s['id']}.mp3"))
        vo[s["id"]] = a
        d = max(s["min"], len(a) / SR + 0.4)
        plan.append({"s": s, "t0": t, "t1": t + d})
        t += d
    total = t
    print(f"total {total:.2f}s")
    parts = []
    for seg in plan:
        s = seg["s"]
        clips = [c for c in s["clips"] if c[0] == "ENDCARD" or have(c[0])]
        missing = [c[0] for c in s["clips"] if c not in clips]
        if missing:
            print("missing shots", missing)
        if not clips:
            clips = [("night_crane", 1.0, 3.0, 1.0, "night")]
        seglen = seg["t1"] - seg["t0"]
        nat = [c[2] / c[3] if c[0] != "ENDCARD" else seglen for c in clips]
        k = seglen / sum(nat)
        ct = seg["t0"]
        seg["clip_times"] = []
        for c, n in zip(clips, nat):
            ol = n * k
            path = os.path.join(TMP, f"clip_{len(parts):02d}.mp4")
            mp.cut_clip(sync, None, c[0], c[1], c[2], c[3] / k if c[0] != "ENDCARD" else 1, ol, path, c[4] if len(c) > 4 else "")
            parts.append(path)
            seg["clip_times"].append((ct, ct + ol))
            ct += ol
    lst = os.path.join(TMP, "concat.txt")
    with open(lst, "w") as f:
        for pth in parts:
            f.write(f"file '{pth.replace(os.sep, '/')}'\n")
    video = os.path.join(TMP, "video.mp4")
    mp.run(["ffmpeg", "-y", "-v", "error", "-f", "concat", "-safe", "0", "-i", lst, "-c", "copy", video])
    music = make_music(total, plan)
    voice = np.zeros_like(music)
    for seg in plan:
        mp.place(voice, vo[seg["s"]["id"]], seg["t0"] + 0.1)
    envv = mp.lowpass(np.abs(voice), 8)
    duck = 1 - 0.55 * np.clip(envv / (envv.max() + 1e-9) * 4, 0, 1)
    mixes = {
        OUTNAME: music * 0.9,  # ไม่มีเสียงพากย์ (ผู้ใช้เลือกใส่เพลงเอง)
        OUTNAME + "_silent": np.zeros_like(music),  # ไม่มีเสียงเลย ใส่เพลงใน TikTok/CapCut เอง
    }
    make_ass(plan)
    subs = os.path.join(TMP, "subs.ass").replace("\\", "/").replace(":", r"\:")
    fdir = FONTS.replace("\\", "/").replace(":", r"\:")
    vsub = os.path.join(TMP, "video_sub.mp4")
    mp.run([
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
        mp.run(["ffmpeg", "-y", "-v", "error", "-i", vsub, "-i", wav, "-c:v", "copy", "-c:a", "aac", "-b:a", "192k", "-ac", "2", "-shortest", "-movflags", "+faststart", out])
        print("->", out)
    # ปก + ชีทตรวจงาน (ภาพทุก 1 วิ)
    b4 = next(p for p in plan if p["s"]["id"] == "b4")
    main = os.path.join(P, OUTNAME + ".mp4")
    mp.run(["ffmpeg", "-y", "-v", "error", "-ss", f"{b4['t0'] + 1.0:.2f}", "-i", main, "-frames:v", "1", os.path.join(P, "cover.jpg")])
    mp.run(["ffmpeg", "-y", "-v", "error", "-i", main, "-vf", "fps=1,scale=180:320,tile=10x5", "-frames:v", "1", os.path.join(P, "review_sheet.jpg")])


if __name__ == "__main__":
    if "--tts" in sys.argv:
        mp.make_tts()
    elif "--frames" in sys.argv:
        dump_frames()
    else:
        build()
