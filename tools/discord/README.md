# Discord ของเกม 109 NIGHTS: The Mysterious Portal

สคริปต์ `setup_discord.py` สร้างเซิร์ฟเวอร์ให้ครบ ทั้งยศ ห้อง สิทธิ์ และข้อความต้อนรับ/กฎ/FAQ/คลาส ภายในประมาณ 1 นาที

## สิ่งที่ต้องมี
1. **บัญชี Discord** ที่เปิด 2FA ไว้ (ถ้าจะใช้ยศ Moderator ต้องเปิด 2FA)
2. **เซิร์ฟเวอร์เปล่า**: กด ➕ ในแอป Discord → Create My Own → For a club or community
3. **บอทสำหรับตั้งค่า** (ใช้ครั้งเดียว): https://discord.com/developers/applications
   - New Application → ตั้งชื่ออะไรก็ได้ เช่น `109 Setup`
   - ไปที่แท็บ **Bot** → กด **Reset Token** → คัดลอก token (ห้ามส่ง token ให้ใคร)
   - ไปที่แท็บ **OAuth2 → URL Generator** → ติ๊ก `bot` → Permissions ติ๊ก `Administrator` → เปิดลิงก์ที่ได้ แล้วเชิญบอทเข้าเซิร์ฟ
4. **Server ID**: Discord → User Settings → Advanced → เปิด **Developer Mode** → คลิกขวาที่ชื่อเซิร์ฟ → **Copy Server ID**
5. **ลิงก์หน้าเกม Roblox**, เช่น `https://www.roblox.com/games/xxxxxxxx`

## วิธีรัน
```powershell
# ใส่ token ไว้ในโฟลเดอร์ secrets/ (git ไม่เก็บโฟลเดอร์นี้)
Set-Content -Encoding utf8 secrets\discord_bot_token.txt "TOKEN_ที่คัดลอกมา"

# ดูแผนก่อน
python tools/discord/setup_discord.py --dry-run

# สร้างจริง
python tools/discord/setup_discord.py --guild SERVER_ID --game-url https://www.roblox.com/games/xxxxxxxx --community
```
- `--community`: เปิด Community mode ทำให้ใช้ช่องประกาศที่คนกด Follow ได้, Onboarding และ Server Discovery
- `--no-icon`: ไม่เปลี่ยนชื่อและไอคอนเซิร์ฟ (ถ้าไม่ใส่ จะใช้ `assets/ui/cover_109.png` เป็นไอคอน)
- `--repost`: โพสต์ข้อความต้อนรับ/กฎซ้ำอีกรอบ
- รันซ้ำได้ ยศหรือห้องที่มีอยู่แล้วจะถูกข้าม

## สิ่งที่สคริปต์สร้าง
**ยศ:** 👑 Developer · 🛡️ Moderator · 🧪 Tester · 🎥 Content Creator · 💎 VIP Supporter · 🌙 109 Nights Conqueror · 🔥 Survivor · 📢 Update Ping · 🎉 Event Ping · ยศภาษา 10 ภาษา (ตรงกับภาษาที่เกมรองรับ)

| หมวด | ห้อง |
|---|---|
| 📌 START HERE (อ่านอย่างเดียว) | welcome, rules, announcements, update-log, play-the-game, faq, roles |
| 💬 COMMUNITY | general, คุยภาษาไทย, international, looking-for-team, screenshots, fan-art, memes, bot-commands |
| 🌲 THE FOREST | tips-and-guides, classes, creatures-and-bosses, portal-theories, night-records |
| 🛠️ SUPPORT | tickets (ผู้เล่นเปิด Private Thread เห็นแค่ตัวเองกับทีมงาน), bug-reports (ฟอรัมมีแท็ก), suggestions (ฟอรัม), help |
| 🎉 EVENTS (อ่านอย่างเดียว) | events, giveaways |
| 🔊 VOICE | Campfire Lounge, Squad 1–3 (จำกัด 6 คน), Streaming |
| 🧪 TESTERS (ซ่อน) | tester-chat, test-builds |
| 🔒 STAFF (ซ่อน) | staff-chat, mod-log, Staff Voice |

ความปลอดภัย: ระดับยืนยันตัวตน Medium, สแกนสื่อของทุกคน, แจ้งเตือนเฉพาะเมื่อถูก @ และตั้ง slowmode ในห้องแชต

## สิ่งที่ต้องทำเองหลังรัน (ประมาณ 10 นาที)
1. **ให้ยศ 👑 Developer กับตัวเอง**: คลิกขวาที่ชื่อตัวเอง → Roles
2. **Onboarding** (Server Settings → Onboarding): ให้ผู้เล่นใหม่เลือกยศภาษา, 📢 Update Ping และ 🎉 Event Ping เอง และกำหนดห้องเริ่มต้นเป็น welcome / rules / general
3. **AutoMod** (Server Settings → AutoMod): เปิด Block Spam, Mention Spam และ Commonly Flagged Words
4. **ลิงก์เชิญ**: คลิกขวาที่ห้อง welcome → Invite People → Edit invite link → Expire: **Never**
5. **ลบบอทตั้งค่า**: เตะบอทออกจากเซิร์ฟ แล้วกด Reset Token ใน Developer Portal และลบไฟล์ `secrets/discord_bot_token.txt`
6. **บอทที่แนะนำ (ไม่บังคับ):**
   - **Bloxlink**: ผูกบัญชี Roblox กับ Discord และให้ยศตามแรงก์ในกลุ่ม "Follow My Dream" ได้
   - **Ticket Tool**: เปิดตั๋วแจ้งปัญหาแบบส่วนตัว เช่น ของหาย หรือแจ้งบั๊กโกง
   - **Carl-bot**: Reaction roles, log การแก้ไข/ลบข้อความ

## เอาลิงก์ Discord ไปใส่ในเกม (ต้องทำตามกฎ Roblox)
- ใส่ใน **Creator Hub → เกม → Social Links → Discord** และใส่ในหน้า **กลุ่ม Roblox** ได้ (Roblox จะแสดงลิงก์นี้เฉพาะผู้เล่นอายุ 13 ปีขึ้นไป)
- **ห้าม**ใส่ลิงก์ Discord หรือข้อความชวนออกนอก Roblox ไว้ในเกมเอง เช่น ป้าย, UI หรือแชต เพราะผิดกฎ Roblox และเกมอาจโดนแบน
