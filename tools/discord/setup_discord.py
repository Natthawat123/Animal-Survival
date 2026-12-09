"""
ตั้งค่าเซิร์ฟเวอร์ Discord ของ "109 NIGHTS: The Mysterious Portal" อัตโนมัติ
(roles, categories, channels, สิทธิ์, ข้อความต้อนรับ/กฎ/FAQ/คลาส, ไอคอน, ความปลอดภัย)

ใช้แค่ Python มาตรฐาน (Pillow ถ้ามีจะใช้ย่อรูปไอคอน)

    # ดูแผนก่อน (ไม่ยิง API)
    python tools/discord/setup_discord.py --dry-run

    # ของจริง (token อ่านจาก env DISCORD_BOT_TOKEN หรือ secrets/discord_bot_token.txt)
    python tools/discord/setup_discord.py --guild 123456789012345678 --game-url https://www.roblox.com/games/XXXX

    # เปิดโหมด Community ด้วย (ได้ช่องประกาศแบบ Follow ได้ + Onboarding)
    python tools/discord/setup_discord.py --guild ... --community

รันซ้ำได้: role/ช่องที่มีชื่อซ้ำอยู่แล้วจะข้าม · ข้อความจะโพสต์เฉพาะช่องที่เพิ่งสร้าง (หรือใส่ --repost)
"""
import argparse
import base64
import io
import json
import os
import sys
import time
import urllib.error
import urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
API = "https://discord.com/api/v10"
GROUP_URL = "https://www.roblox.com/share/g/825659092"
GAME_NAME = "109 NIGHTS: The Mysterious Portal"

# ---------- permission bits ----------
P = {
    "KICK": 1 << 1, "BAN": 1 << 2, "ADMIN": 1 << 3, "MANAGE_CHANNELS": 1 << 4,
    "ADD_REACTIONS": 1 << 6, "VIEW_AUDIT_LOG": 1 << 7, "STREAM": 1 << 9, "VIEW": 1 << 10,
    "SEND": 1 << 11, "MANAGE_MESSAGES": 1 << 13, "EMBED_LINKS": 1 << 14, "ATTACH": 1 << 15,
    "HISTORY": 1 << 16, "MENTION_EVERYONE": 1 << 17, "CONNECT": 1 << 20, "SPEAK": 1 << 21,
    "MUTE": 1 << 22, "DEAFEN": 1 << 23, "MOVE": 1 << 24, "MANAGE_NICKNAMES": 1 << 27,
    "MANAGE_ROLES": 1 << 28, "MANAGE_THREADS": 1 << 34, "PUBLIC_THREADS": 1 << 35,
    "PRIVATE_THREADS": 1 << 36, "SEND_IN_THREADS": 1 << 38, "TIMEOUT": 1 << 40,
}


def perms(*names):
    v = 0
    for n in names:
        v |= P[n]
    return v


WRITE = perms("SEND", "PUBLIC_THREADS", "PRIVATE_THREADS", "SEND_IN_THREADS")
MOD_PERMS = perms("KICK", "BAN", "TIMEOUT", "MANAGE_MESSAGES", "MANAGE_THREADS",
                  "MANAGE_NICKNAMES", "VIEW_AUDIT_LOG", "MUTE", "DEAFEN", "MOVE", "MENTION_EVERYONE")

# ---------- roles (บนลงล่าง) ----------
# key, name, color, hoist(แยกโชว์ในรายชื่อ), mentionable, permissions
ROLES = [
    ("dev", "👑 Developer", 0xF5B342, True, False, perms("ADMIN")),
    ("mod", "🛡️ Moderator", 0x3BA8FF, True, True, MOD_PERMS),
    ("tester", "🧪 Tester", 0x9B59FF, True, False, 0),
    ("creator", "🎥 Content Creator", 0xFF4D4D, True, False, 0),
    ("vip", "💎 VIP Supporter", 0xFF7AD9, True, False, 0),
    ("conqueror", "🌙 109 Nights Conqueror", 0xFFD84A, True, False, 0),
    ("survivor", "🔥 Survivor", 0x57D27A, False, False, 0),
    ("ping_update", "📢 Update Ping", 0x99AAB5, False, True, 0),
    ("ping_event", "🎉 Event Ping", 0x99AAB5, False, True, 0),
    ("lang_th", "🇹🇭 ไทย", 0, False, False, 0),
    ("lang_en", "🇺🇸 English", 0, False, False, 0),
    ("lang_es", "🇪🇸 Español", 0, False, False, 0),
    ("lang_pt", "🇧🇷 Português", 0, False, False, 0),
    ("lang_id", "🇮🇩 Indonesia", 0, False, False, 0),
    ("lang_fil", "🇵🇭 Filipino", 0, False, False, 0),
    ("lang_vi", "🇻🇳 Tiếng Việt", 0, False, False, 0),
    ("lang_ja", "🇯🇵 日本語", 0, False, False, 0),
    ("lang_ko", "🇰🇷 한국어", 0, False, False, 0),
    ("lang_zh", "🇨🇳 中文", 0, False, False, 0),
]

# ---------- channels ----------
# access: "public" | "readonly" | "staff" | "tester"
# type: text / news (ช่องประกาศ) / forum / voice
CATEGORIES = [
    ("📌 START HERE", "readonly", [
        dict(name="👋┃welcome", msg="welcome"),
        dict(name="📜┃rules", msg="rules", key="rules"),
        dict(name="📢┃announcements", type="news", key="announce",
             topic="Official news about 109 NIGHTS · ข่าวทางการของเกม"),
        dict(name="🛠️┃update-log", type="news", topic="Patch notes · บันทึกอัปเดต"),
        dict(name="🎮┃play-the-game", msg="about"),
        dict(name="❓┃faq", msg="faq"),
        dict(name="🎭┃roles", msg="roles"),
    ]),
    ("💬 COMMUNITY", "public", [
        dict(name="💬┃general", slow=3, topic="English chat · Be nice around the campfire 🔥"),
        dict(name="🇹🇭┃คุยภาษาไทย", key="th", slow=3, topic="ห้องคุยภาษาไทย 🔥"),
        dict(name="🌏┃international", slow=3, topic="Chat in your own language · Bahasa / Español / Português / 日本語 / 한국어 ..."),
        dict(name="🤝┃looking-for-team", slow=30, msg="lfg",
             topic="Find a squad · หาทีม: night / class / language / server"),
        dict(name="📸┃screenshots", slow=10, topic="Share your best moments in the forest"),
        dict(name="🎨┃fan-art", slow=10, topic="Fan art of 109 NIGHTS"),
        dict(name="😂┃memes", slow=5),
        dict(name="🤖┃bot-commands"),
    ]),
    ("🌲 THE FOREST", "public", [
        dict(name="💡┃tips-and-guides", slow=5, topic="Survival tips, base layouts, routes · เทคนิคเอาชีวิตรอด"),
        dict(name="🏹┃classes", msg="classes", slow=5, topic="Talk about classes and builds"),
        dict(name="🐺┃creatures-and-bosses", slow=5, topic="Animals, raids, guardians and bosses"),
        dict(name="🌀┃portal-theories", slow=5, topic="What is the Mysterious Portal? Lore & theories"),
        dict(name="🏆┃night-records", slow=15, msg="records",
             topic="Post your highest night with a screenshot · โพสต์คืนสูงสุด + รูป"),
    ]),
    ("🛠️ SUPPORT", "public", [
        dict(name="🎫┃tickets", access="ticket", msg="ticket",
             topic="Private help from staff · ติดต่อทีมงานแบบส่วนตัว"),
        dict(name="🐛┃bug-reports", type="forum", msg="bugs",
             tags=["Bug", "Crash", "UI", "Mobile", "Fixed ✅"],
             topic="1 bug = 1 post · Device / What happened / Steps / Screenshot"),
        dict(name="💡┃suggestions", type="forum", msg="ideas",
             tags=["Gameplay", "Class", "Creature", "UI", "Accepted ✅"],
             topic="1 idea = 1 post · Explain what & why"),
        dict(name="🆘┃help", slow=5, topic="Ask questions about the game · ถามเรื่องเกม"),
    ]),
    ("🎉 EVENTS", "readonly", [
        dict(name="🎉┃events", topic="Events, double XP weekends, community nights"),
        dict(name="🎁┃giveaways", topic="Giveaways · แจกของ"),
    ]),
    ("🔊 VOICE", "public", [
        dict(name="🔥 Campfire Lounge", type="voice"),
        dict(name="🎮 Squad 1", type="voice", limit=6),
        dict(name="🎮 Squad 2", type="voice", limit=6),
        dict(name="🎮 Squad 3", type="voice", limit=6),
        dict(name="🎥 Streaming", type="voice"),
    ]),
    ("🧪 TESTERS", "tester", [
        dict(name="🧪┃tester-chat"),
        dict(name="🧪┃test-builds"),
    ]),
    ("🔒 STAFF", "staff", [
        dict(name="🔒┃staff-chat"),
        dict(name="📋┃mod-log", key="modlog"),
        dict(name="🔒 Staff Voice", type="voice"),
    ]),
]

COLOR = 0xFF8A2A  # ส้มไฟแคมป์


def messages(game_url):
    play = f"**[▶ PLAY 109 NIGHTS]({game_url})**" if game_url else "▶ **Play:** _(game link coming soon)_"
    group = f"**[👥 Join the Roblox Community]({GROUP_URL})**"
    return {
        "welcome": [dict(
            title="🔥 Welcome to 109 NIGHTS: The Mysterious Portal",
            description=(
                "A mysterious portal dropped you into a huge, dark forest.\n"
                "Gather, build your camp, and **survive the animals that raid every night** — "
                "all the way to **Night 109**.\n\n"
                f"{play}\n{group}\n\n"
                "**Start here**\n"
                "📜 Read the rules → <#rules>\n"
                "🎭 Pick your roles & language → <#roles>\n"
                "🤝 Find a squad → <#lfg>\n"
                "🐛 Found a bug? → <#bugs>\n\n"
                "──────────\n"
                "🇹🇭 **ยินดีต้อนรับ!** ประตูมิติปริศนาพาคุณมาติดอยู่ในป่าใหญ่ "
                "เก็บของ สร้างแคมป์ และเอาชีวิตรอดจากสัตว์ที่บุกทุกคืนจนถึง **คืนที่ 109** "
                "อ่านกฎก่อนนะ แล้วไปคุยกันที่ <#th>"),
        )],
        "rules": [
            dict(title="📜 Server Rules", description=(
                "**1. Be respectful.** No harassment, hate speech, racism, bullying or threats.\n"
                "**2. Keep it safe for everyone.** No NSFW, gore or disturbing content.\n"
                "**3. No spam.** No flooding, ear-rape audio, mass pings or chain messages.\n"
                "**4. No self-promotion / ads** outside channels made for it. No DM advertising.\n"
                "**5. No scams.** Never ask for passwords, Robux, or account info. "
                "Staff will **never** DM you for your password.\n"
                "**6. No cheats or exploits.** Don't share or sell exploits. "
                "Found one? Report it privately to staff — you might get rewarded.\n"
                "**7. Protect privacy.** Don't share personal info (yours or others').\n"
                "**8. Use the right channel.** Bugs in <#bugs>, ideas in <#ideas>.\n"
                "**9. English in general**, your own language in the language channels.\n"
                "**10. Follow** the [Discord Terms](https://discord.com/terms), "
                "[Discord Guidelines](https://discord.com/guidelines) and the "
                "[Roblox Community Standards](https://en.help.roblox.com/hc/articles/203313410).\n\n"
                "⚖️ Warn → Timeout → Kick → Ban. Staff decisions are final.\n"
                "You must be **13+** to use Discord.")),
            dict(title="📜 กฎของเซิร์ฟเวอร์ (ภาษาไทย)", description=(
                "**1. ให้เกียรติกัน** ห้ามด่า เหยียด บูลลี่ หรือข่มขู่\n"
                "**2. เนื้อหาต้องปลอดภัย** ห้าม 18+ ภาพรุนแรง/น่ากลัว\n"
                "**3. ห้ามสแปม** ห้ามพิมพ์รัว แท็กรัว เปิดเสียงดังแกล้ง\n"
                "**4. ห้ามโฆษณา** นอกห้องที่กำหนด และห้ามทัก DM ไปโฆษณา\n"
                "**5. ห้ามหลอกลวง** ห้ามขอรหัสผ่าน/Robux/ข้อมูลบัญชี — ทีมงาน**ไม่เคย**ขอรหัสผ่านใคร\n"
                "**6. ห้ามโปร/บั๊กโกง** ห้ามแจกหรือขายโปร เจอบั๊กโกงให้แจ้งทีมงานแบบส่วนตัว\n"
                "**7. รักษาความเป็นส่วนตัว** ห้ามเผยข้อมูลส่วนตัวของตัวเองหรือคนอื่น\n"
                "**8. ใช้ห้องให้ถูก** บั๊กไปที่ <#bugs> ไอเดียไปที่ <#ideas>\n"
                "**9. ปฏิบัติตาม** กฎของ Discord และ Roblox\n\n"
                "⚖️ เตือน → ปิดปาก (Timeout) → เตะ → แบน · การตัดสินของทีมงานถือเป็นที่สิ้นสุด\n"
                "ต้องอายุ **13 ปีขึ้นไป** ตามกฎของ Discord")),
        ],
        "about": [dict(
            title="🎮 About the game",
            description=(
                f"{play}\n\n"
                "🌀 **The Mysterious Portal** — you wake up in an enormous forest. The only way home is to survive.\n\n"
                "🌙 **109 Nights** — every night animals raid your camp. Each night gets harder.\n"
                "🔥 **Campfire & base building** — chop, mine, craft at the bench, build walls and defenses.\n"
                "🌊⛰️🌪️🔥 **4 elemental biomes** — Water, Earth, Wind and Fire, in random places every run.\n"
                "🏛️ **Shrines, lairs & sanctums** — explore, solve rune puzzles, fight guardians, open chests.\n"
                "🐾 **Rescue caged creatures** — they come live at your camp, some you can ride.\n"
                "🏹 **10 classes** — from Survivor to Dark Sorcerer and Vampire. See <#classes>.\n"
                "🤝 **Play with friends** — revive downed teammates and pick your team size.\n"
                "🌍 **10 languages** — English, ไทย, Español, Português, Indonesia, Filipino, "
                "Tiếng Việt, 日本語, 한국어, 中文\n\n"
                f"{group}"),
        )],
        "faq": [dict(
            title="❓ FAQ",
            description=(
                "**Is the game free?**\nYes! Some optional extras (VIP, Season Pass) support development.\n\n"
                "**What happens at Night 109?**\nYou conquer the story — but you can keep going to set records. "
                "Post yours in <#records>.\n\n"
                "**Can I play on mobile?**\nYes — PC, mobile, tablet and console are supported.\n\n"
                "**I lost my progress / my item disappeared!**\nPost in <#bugs> with your Roblox username, "
                "server time and what you lost.\n\n"
                "**How do I become a Tester / Moderator?**\nWatch <#announce> — applications open from time to time.\n\n"
                "**Can I make videos of the game?**\nOf course! Creators with videos can ask staff for the "
                "🎥 Content Creator role.\n\n"
                "──────────\n"
                "🇹🇭 **เล่นฟรีไหม?** ฟรี! · **ครบ 109 คืนแล้วไง?** จบเนื้อเรื่อง แต่เล่นต่อทำสถิติได้ · "
                "**เล่นมือถือได้ไหม?** ได้ · **ของหาย/เซฟหาย?** แจ้งที่ <#bugs> พร้อมชื่อ Roblox"),
        )],
        "roles": [dict(
            title="🎭 Roles",
            description=(
                "**Staff**\n👑 Developer — makes the game\n🛡️ Moderator — keeps the server safe\n"
                "🧪 Tester — tests new updates early\n\n"
                "**Special**\n🎥 Content Creator — makes videos/streams of the game\n"
                "💎 VIP Supporter — supports the game\n"
                "🌙 109 Nights Conqueror — survived all 109 nights (post proof in <#records>)\n\n"
                "**Pick your own** (Channels & Roles / ช่อง & บทบาท at the top of the channel list)\n"
                "📢 Update Ping · 🎉 Event Ping · 🌍 your language"),
        )],
        "classes": [dict(
            title="🏹 Classes",
            description=(
                "🔥 **Survivor** ★ — All-Rounder (free)\n"
                "🍓 **Forager** ★★ — Supplies: more drops, slower hunger\n"
                "🪓 **Lumberjack** ★★ — Gathering: chop & mine faster\n"
                "🩹 **Field Medic** ★★ — Support: stronger healing & revives\n"
                "🏹 **Hunter** ★★★ — Combat: more weapon damage\n"
                "🔨 **Builder** ★★★ — Base Defense: cheaper, tougher buildings\n"
                "🧭 **Scout** ★★★★ — Exploration: speed & stamina\n"
                "🔮 **Dark Sorcerer** ★★★★★ — Dark Magic\n"
                "🦇 **Vampire** ★★★★★ — Lifesteal\n"
                "🌿 **Wildwood Druid** ★★★★★ — Season Pass exclusive\n\n"
                "Every class levels up and unlocks stronger perks. Share your builds here!"),
        )],
        "lfg": [dict(
            title="🤝 Looking for a team?",
            description=(
                "Copy this template:\n```\nNight: \nClass: \nLanguage: \nRegion / Time: \n"
                "Roblox username: \nLooking for: (x players / chill / try-hard)\n```\n"
                "Use the 🎮 Squad voice channels to play together. "
                "**Never share your password** with anyone."),
        )],
        "records": [dict(
            title="🏆 Night Records",
            description=(
                "Post a **screenshot** showing your night count.\n"
                "Format: `Night ___ · Class ___ · Team size ___`\n\n"
                "Reach **Night 109** with proof → ask staff for 🌙 **109 Nights Conqueror**!"),
        )],
        "ticket": [
            dict(title="🎫 Need help from staff? Open a private ticket", description=(
                "**Use a ticket for:**\n"
                "• Lost items or progress\n• A purchase you didn't receive (VIP / Season Pass / Ruby)\n"
                "• Reporting a player\n• Exploits or cheats (never post them publicly)\n• Ban appeals\n\n"
                "**How to open one (PC):**\n"
                "1. Click the **🧵 Threads** icon at the top-right of this channel → **Create**\n"
                "2. Name it `Topic - RobloxUsername` (e.g. `Lost items - Player123`)\n"
                "3. Switch it to **Private Thread** 🔒\n"
                "4. Explain the problem, add screenshots, then type **@🛡️ Moderator**\n\n"
                "**Mobile:** tap the channel name at the top → **Threads** → **+** → turn on **Private**.\n\n"
                "🔒 Only you and staff can see your ticket. Staff will **never** ask for your password.\n"
                "⏳ Please be patient — we'll reply as soon as we can. Don't ping staff in DMs.")),
            dict(title="🎫 ติดต่อทีมงาน (เปิด ticket ส่วนตัว)", description=(
                "**ใช้ ticket เมื่อ:** ของ/เซฟหาย · ซื้อของแล้วไม่ได้รับ · รายงานผู้เล่น · แจ้งโปร/บั๊กโกง · ขออุทธรณ์แบน\n\n"
                "**วิธีเปิด (คอม):**\n"
                "1. กดไอคอน **🧵 เธรด (Threads)** มุมขวาบนของห้องนี้ → **สร้าง (Create)**\n"
                "2. ตั้งชื่อ `เรื่อง - ชื่อRoblox` เช่น `ของหาย - Player123`\n"
                "3. เปลี่ยนเป็น **เธรดส่วนตัว (Private Thread)** 🔒\n"
                "4. เล่าปัญหา แนบรูป แล้วพิมพ์ **@🛡️ Moderator**\n\n"
                "**มือถือ:** แตะชื่อห้องด้านบน → **เธรด** → **+** → เปิด **ส่วนตัว**\n\n"
                "🔒 เห็นแค่คุณกับทีมงาน · ทีมงาน**ไม่เคย**ขอรหัสผ่าน")),
        ],
        "bugs": "Please include:\n• Device (PC / Mobile / Tablet / Console)\n• Roblox username\n• What happened\n"
                "• Steps to reproduce\n• Screenshot or video\n\nExploits → DM staff privately, don't post them.",
        "ideas": "One idea per post. Explain **what** you want and **why** it makes the game more fun. "
                 "React 👍 to ideas you like!",
    }


# ---------- HTTP ----------
class ApiError(Exception):
    def __init__(self, code, text):
        super().__init__(f"HTTP {code}: {text[:300]}")
        self.code = code


class Discord:
    def __init__(self, token, dry=False):
        self.token, self.dry, self.fake = token, dry, 1000

    def req(self, method, path, body=None, reason=None):
        if self.dry:
            if method == "GET":
                return []
            self.fake += 1
            return {"id": str(self.fake)}
        headers = {
            "Authorization": f"Bot {self.token}",
            "User-Agent": "DiscordBot (https://discord.com, 1.0)",
            "Content-Type": "application/json",
        }
        if reason:
            headers["X-Audit-Log-Reason"] = urllib.request.quote(reason)
        data = json.dumps(body).encode() if body is not None else None
        for _ in range(8):
            r = urllib.request.Request(API + path, data=data, method=method, headers=headers)
            try:
                with urllib.request.urlopen(r, timeout=30) as resp:
                    raw = resp.read()
                    time.sleep(0.25)
                    return json.loads(raw) if raw else None
            except urllib.error.HTTPError as e:
                text = e.read().decode("utf-8", "replace")
                if e.code == 429:
                    try:
                        wait = float(json.loads(text).get("retry_after", 1))
                    except Exception:
                        wait = 2
                    print(f"   ...rate limited, wait {wait:.1f}s")
                    time.sleep(wait + 0.2)
                    continue
                raise ApiError(e.code, text)
        raise ApiError(429, "rate limited too many times")


def icon_data(path):
    with open(path, "rb") as f:
        raw = f.read()
    try:
        from PIL import Image
        im = Image.open(io.BytesIO(raw)).convert("RGB")
        side = min(im.size)
        l, t = (im.width - side) // 2, (im.height - side) // 2
        im = im.crop((l, t, l + side, t + side)).resize((512, 512))
        buf = io.BytesIO()
        im.save(buf, "PNG")
        raw = buf.getvalue()
    except ImportError:
        if len(raw) > 8 * 1024 * 1024:
            return None
    return "data:image/png;base64," + base64.b64encode(raw).decode()


def load_token():
    tok = os.environ.get("DISCORD_BOT_TOKEN", "").strip()
    p = os.path.join(ROOT, "secrets", "discord_bot_token.txt")
    if not tok and os.path.exists(p):
        with open(p, encoding="utf-8") as f:
            tok = f.read().strip()
    return tok


def main():
    ap = argparse.ArgumentParser(description="Set up the 109 NIGHTS Discord server")
    ap.add_argument("--guild", help="Server ID (คลิกขวาที่ชื่อเซิร์ฟ > Copy Server ID)")
    ap.add_argument("--game-url", default="https://www.roblox.com/share?code=867212a28579a245847df8e3acc1e6a2&type=ExperienceDetails&stamp=1796447868331", help="ลิงก์หน้าเกม Roblox")
    ap.add_argument("--dry-run", action="store_true", help="แสดงแผนอย่างเดียว ไม่ยิง API")
    ap.add_argument("--community", action="store_true", help="เปิด Community mode + ช่องประกาศแบบ Follow ได้")
    ap.add_argument("--repost", action="store_true", help="โพสต์ข้อความซ้ำแม้ช่องมีอยู่แล้ว")
    ap.add_argument("--no-icon", action="store_true", help="ไม่ตั้งไอคอน/ชื่อเซิร์ฟ")
    a = ap.parse_args()

    if sys.stdout.encoding and sys.stdout.encoding.lower() != "utf-8":
        try:
            sys.stdout.reconfigure(encoding="utf-8")
        except Exception:
            pass

    token = "" if a.dry_run else load_token()
    if not a.dry_run and (not token or not a.guild):
        sys.exit("ต้องมี --guild และ token (env DISCORD_BOT_TOKEN หรือ secrets/discord_bot_token.txt) · "
                 "อ่าน tools/discord/README.md")
    g = a.guild or "0"
    d = Discord(token, dry=a.dry_run)

    if not a.dry_run:
        me = d.req("GET", "/users/@me")
        guild = d.req("GET", f"/guilds/{g}")
        print(f"Bot: {me['username']} → server: {guild['name']}")

    # 1) server settings
    print("\n[1] Server settings")
    patch = {"verification_level": 2, "explicit_content_filter": 2, "default_message_notifications": 1}
    if not a.no_icon:
        patch["name"] = "109 NIGHTS: The Mysterious Portal"
        cover = os.path.join(ROOT, "assets", "ui", "cover_109.png")
        if os.path.exists(cover) and not a.dry_run:
            ic = icon_data(cover)
            if ic:
                patch["icon"] = ic
    d.req("PATCH", f"/guilds/{g}", {k: v for k, v in patch.items()}, reason="109 NIGHTS setup")
    print("   name/icon, verification=Medium, content filter=All members, notifications=@mentions only")

    # 2) roles
    print("\n[2] Roles")
    existing = {r["name"]: r for r in d.req("GET", f"/guilds/{g}/roles") or []}
    role_id = {"everyone": g}
    for key, name, color, hoist, ment, pm in ROLES:
        if name in existing:
            role_id[key] = existing[name]["id"]
            print(f"   = {name} (มีอยู่แล้ว)")
            continue
        r = d.req("POST", f"/guilds/{g}/roles", dict(name=name, color=color, hoist=hoist,
                                                    mentionable=ment, permissions=str(pm)))
        role_id[key] = r["id"]
        print(f"   + {name}")

    # เรียงตำแหน่ง role ใต้ role ของบอท
    if not a.dry_run:
        try:
            me_member = d.req("GET", f"/guilds/{g}/members/{me['id']}")
            all_roles = {r["id"]: r for r in d.req("GET", f"/guilds/{g}/roles")}
            top = max(all_roles[r]["position"] for r in me_member["roles"]) if me_member["roles"] else 1
            order = [role_id[k] for k, *_ in ROLES]
            pos = [{"id": rid, "position": max(1, top - 1 - i)} for i, rid in enumerate(order)]
            d.req("PATCH", f"/guilds/{g}/roles", pos)
        except ApiError as e:
            print(f"   ! เรียง role ไม่ได้ (ลากเรียงเองใน Server Settings > Roles): {e}")

    # 3) channels
    print("\n[3] Channels")
    chans = d.req("GET", f"/guilds/{g}/channels") or []
    by_name = {(c["name"], c.get("parent_id")): c for c in chans}
    allow_staff = WRITE | P["VIEW"] | P["CONNECT"] | P["SPEAK"]

    def overwrites(access):
        ev, mod, tester = role_id["everyone"], role_id["mod"], role_id["tester"]
        if access == "readonly":
            return [dict(id=ev, type=0, allow="0", deny=str(WRITE)),
                    dict(id=mod, type=0, allow=str(WRITE), deny="0")]
        if access == "staff":
            return [dict(id=ev, type=0, allow="0", deny=str(P["VIEW"])),
                    dict(id=mod, type=0, allow=str(allow_staff), deny="0")]
        if access == "ticket":
            # ทุกคนเปิด private thread ได้ แต่พิมพ์ในห้องหลักไม่ได้ · ทีมงาน (MANAGE_THREADS) เห็นทุกห้อง
            return [dict(id=ev, type=0, allow=str(P["PRIVATE_THREADS"] | P["SEND_IN_THREADS"]),
                         deny=str(P["SEND"] | P["PUBLIC_THREADS"])),
                    dict(id=mod, type=0, allow=str(WRITE | P["MANAGE_THREADS"]), deny="0")]
        if access == "tester":
            return [dict(id=ev, type=0, allow="0", deny=str(P["VIEW"])),
                    dict(id=mod, type=0, allow=str(allow_staff), deny="0"),
                    dict(id=tester, type=0, allow=str(allow_staff), deny="0")]
        return []

    TYPES = {"text": 0, "voice": 2, "news": 5, "forum": 15}
    ch_key = {}       # key -> channel id (สำหรับ <#...>)
    to_post = []      # (channel_id, msgkey, is_forum)
    news_ids = []
    for cat_name, access, items in CATEGORIES:
        ow = overwrites(access)
        cat = by_name.get((cat_name, None))
        if cat:
            cat_id = cat["id"]
            print(f"   = {cat_name}")
        else:
            cat_id = d.req("POST", f"/guilds/{g}/channels",
                           dict(name=cat_name, type=4, permission_overwrites=ow))["id"]
            print(f"   + {cat_name}")
        for it in items:
            t = it.get("type", "text")
            ch_name = it["name"] if t == "voice" else it["name"].lower().replace(" ", "-")
            ex = by_name.get((ch_name, cat_id))
            cow = overwrites(it["access"]) if it.get("access") else ow
            created = False
            if ex:
                cid = ex["id"]
                print(f"      = {ch_name}")
            else:
                body = dict(name=ch_name, type=TYPES[t], parent_id=cat_id, permission_overwrites=cow)
                if it.get("topic") and t != "voice":
                    body["topic"] = it["topic"]
                if it.get("slow"):
                    body["rate_limit_per_user"] = it["slow"]
                if it.get("limit"):
                    body["user_limit"] = it["limit"]
                if t == "forum":
                    body["available_tags"] = [{"name": n} for n in it.get("tags", [])]
                try:
                    cid = d.req("POST", f"/guilds/{g}/channels", body)["id"]
                except ApiError:
                    # ช่องประกาศต้องเปิด Community ก่อน / forum บางเซิร์ฟยังใช้ไม่ได้ → สร้างเป็นช่องข้อความแทน
                    body["type"] = 0
                    body.pop("available_tags", None)
                    cid = d.req("POST", f"/guilds/{g}/channels", body)["id"]
                    if t == "news":
                        news_ids.append(cid)
                    t = "text"
                created = True
                print(f"      + {ch_name}" + (f"  [{t}]" if t != "text" else ""))
            if it.get("key"):
                ch_key[it["key"]] = cid
            if it.get("msg"):
                ch_key.setdefault(it["msg"], cid)
                if created or a.repost:
                    to_post.append((cid, it["msg"], t == "forum"))

    # 4) community mode
    if a.community:
        print("\n[4] Community mode")
        try:
            d.req("PATCH", f"/guilds/{g}", dict(
                features=["COMMUNITY"], rules_channel_id=ch_key.get("rules"),
                public_updates_channel_id=ch_key.get("modlog"),
                verification_level=2, explicit_content_filter=2))
            for cid in news_ids:
                d.req("PATCH", f"/channels/{cid}", {"type": 5})
            print("   เปิดแล้ว · ช่องประกาศเปลี่ยนเป็น Announcement")
        except ApiError as e:
            print(f"   ! เปิดไม่ได้ (ทำเองใน Server Settings > Enable Community): {e}")

    # 5) messages
    print("\n[5] Messages")
    msgs = messages(a.game_url)

    def fill(text):
        for k, cid in ch_key.items():
            text = text.replace(f"<#{k}>", f"<#{cid}>" if cid else f"#{k}")
        return text

    for cid, key, is_forum in to_post:
        content = msgs[key]
        if is_forum:
            # forum: ใส่เป็น guideline ของ forum (topic) แทนการโพสต์
            d.req("PATCH", f"/channels/{cid}", {"topic": content[:4096]})
            print(f"   ✓ guideline → {key}")
            continue
        for emb in content:
            d.req("POST", f"/channels/{cid}/messages", {"embeds": [dict(
                title=emb["title"], description=fill(emb["description"])[:4096], color=COLOR)]})
        print(f"   ✓ {key}")

    print("\nเสร็จแล้ว ✅  ขั้นต่อไปที่ต้องทำเองดูใน tools/discord/README.md (Onboarding, ลิงก์เชิญ, Bloxlink, รีเซ็ต token)")


if __name__ == "__main__":
    main()
