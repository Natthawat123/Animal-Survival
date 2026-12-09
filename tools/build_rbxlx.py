"""
build_rbxlx.py — แพ็คโค้ดใน src/ เป็นไฟล์ place ของ Roblox (.rbxlx) เปิดด้วย Roblox Studio ได้เลย (ไม่ต้องมี Rojo)

    python tools/build_rbxlx.py              -> build/AnimalSurvival.rbxlx         (ไฟล์เล่นจริง)
    python tools/build_rbxlx.py --test       -> build/AnimalSurvival_TEST.rbxlx    (เทสต์อัตโนมัติ: แมพเล็ก เวลาเร็ว)
    python tools/build_rbxlx.py --mapshot    -> build/AnimalSurvival_MAP.rbxlx     (สร้างแมพตอน Edit แล้วถ่ายภาพมุมสูง)
    python tools/build_rbxlx.py --sandbox    -> build/AnimalSurvival_SANDBOX.rbxlx (ของเต็มกระเป๋า ไว้ลองเล่น)

กติกาชื่อไฟล์ (เหมือน Rojo):
    *.server.lua -> Script        *.client.lua -> LocalScript        *.lua -> ModuleScript
    โฟลเดอร์     -> Folder
"""

import os
import re
import sys

if hasattr(sys.stdout, "reconfigure"):
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")
from xml.sax.saxutils import escape

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "src")
OUT_DIR = os.path.join(ROOT, "build")
TESTS = os.path.join(ROOT, "tests")
MODELS = os.path.join(ROOT, "assets", "rbxm")  # โมเดลจาก Blender ที่แปลงเป็น .rbxmx แล้ว (ถ้ามี)

TEST = "--test" in sys.argv
PROMO2 = "--promo2" in sys.argv  # คลิปโปรโมตชุด 2: คลาส 5 ดาว + บอส 4 ตัว + หมู่บ้าน (tests/ASPromo2.server.lua) -> AnimalSurvival_PROMO2.rbxlx
PROMO = "--promo" in sys.argv or PROMO2  # บอทเล่น + กล้องแนวตั้งถ่ายคลิปโปรโมต TikTok (tests/ASPromo.*.lua · tools/promo/) -> AnimalSurvival_PROMO.rbxlx
MAPSHOT = "--mapshot" in sys.argv
ANIMALSHOT = "--animalshot" in sys.argv
SANDBOX = "--sandbox" in sys.argv
SHOTS = "--shots" in sys.argv  # เทสต์ + ถ่ายภาพฉากสวยๆ ระหว่างเล่น
SEED = next((a.split("=", 1)[1] for a in sys.argv if a.startswith("--seed=")), None)
FETCH = next((a.split("=", 1)[1] for a in sys.argv if a.startswith("--fetch=")), None)  # ดึงโมเดล Creator Store: --fetch=id,id
PROBE = "--probe" in sys.argv
ARMORPROBE = "--armorprobe" in sys.argv  # คราฟต์เกราะ 3 ระดับ + ภาพบนตัว (tests/ASArmorProbe.*.lua)
SKILLPROBE = "--skillprobe" in sys.argv  # สกิลกดคลาส 5 ดาว (tests/ASSkillProbe.*.lua)
HAMMERPROBE = "--hammerprobe" in sys.argv  # ค้อนช่าง ย้าย/รื้อสิ่งก่อสร้าง (tests/ASHammerProbe.*.lua)
MEDPROBE = "--medprobe" in sys.argv  # ถือยา + ท่าพันแผล/ช่วยเพื่อน (tests/ASMedProbe.*.lua)
ARENAPROBE = next((a for a in sys.argv if a.startswith("--arenaprobe")), None)  # รังบอส + ใช้สกิลบอสครบ 3 ท่า ถ่ายภาพมุมสูง (tests/ASArenaProbe.*.lua) · =Earth,Fire เฉพาะธาตุ -> AnimalSurvival_ARENA.rbxlx
GEYSERPROBE = "--geyserprobe" in sys.argv  # พวยน้ำบอสน้ำ (tests/ASGeyserProbe.client.lua) -> AnimalSurvival_GEYSER.rbxlx
TRADERPROBE = "--traderprobe" in sys.argv  # พ่อค้าเดินเข้า/ยืนนอกเขตแคมป์/เดินหลบ (tests/ASTraderProbe.*.lua) -> AnimalSurvival_TRADER.rbxlx
FISHPROBE = "--fishprobe" in sys.argv  # เบ็ดตกปลา: ถือ/เหวี่ยง/ดึง/ปลาบนพื้น (tests/ASFishProbe.*.lua) -> AnimalSurvival_FISH.rbxlx
SWINGPROBE = "--swingprobe" in sys.argv  # ท่าตีหอก/ตรีศูล ค้างภาพกลางท่า (tests/ASSwingProbe.*.lua) -> build/AnimalSurvival_SWING.rbxlx
GRIPPROBE = "--gripprobe" in sys.argv  # หมุนท่าจับหน้าไม้/เคียวหลายทิศ (tests/ASGripProbe.*.lua)
ELEPHPROBE = "--elephprobe" in sys.argv  # ช้างวารีเดินจริง (tests/ASElephProbe.*.lua) -> AnimalSurvival_ELEPH.rbxlx
LIDPROBE = "--lidprobe" in sys.argv  # หีบฝาเปิดได้จริง (tests/ASLidProbe.*.lua) -> build/AnimalSurvival_LID.rbxlx
GAPPROBE = "--gapprobe" in sys.argv  # สัตว์บุกลอดช่องกำแพง/กำแพงพัง (tests/ASGapProbe.*.lua) -> AnimalSurvival_GAP.rbxlx
RAIDPROBE = "--raidprobe" in sys.argv  # ตารางคืนบุก + คนป่าบุก (tests/ASRaidProbe.server.lua)
STORYPROBE = "--storyprobe" in sys.argv  # ฉากเปิดเรื่อง (tests/ASStoryProbe.client.lua)
TOOLTIPPROBE = "--tooltipprobe" in sys.argv  # การ์ดไอเทม "หาได้จากไหน" (tests/ASTooltipProbe.client.lua)
XMASRUN = "--xmasrun" in sys.argv  # อีเวนต์คริสต์มาสในรอบเล่น: กล่อง/แคมป์/กล่องเพชรชนเผ่า (tests/ASXmasRun.*.lua) -> AnimalSurvival_XMASRUN.rbxlx
XMASPROBE = "--xmasprobe" in sys.argv  # ต้นคริสต์มาส + ซานต้า หน้าประตูวาปในล็อบบี้ + รับ Ruby วันละครั้ง (tests/ASXmasProbe.*.lua) -> AnimalSurvival_XMAS.rbxlx
TRUNKPROBE = "--trunkprobe" in sys.argv  # ยืนแนบลำต้นใหญ่แล้วตีโดน (tests/ASTrunkProbe.server.lua) -> AnimalSurvival_TRUNK.rbxlx
BREWPROBE = "--brewprobe" in sys.argv  # หม้อปรุงยา + หน้าต่างปรุงยา (tests/ASBrewProbe.*.lua) -> AnimalSurvival_BREW.rbxlx
DOWNPROBE = "--downprobe" in sys.argv  # ป้าย 🆘 เพื่อนล้ม (tests/ASDownedProbe.*.lua) -> AnimalSurvival_DOWN.rbxlx
ZONEPROBE = "--zoneprobe" in sys.argv  # เขตแคมป์สี่เหลี่ยม + เส้นขอบโหมดสร้าง (tests/ASZoneProbe.*.lua) -> AnimalSurvival_ZONE.rbxlx
RUNSTATSPROBE = "--runstatsprobe" in sys.argv  # Auto Sack + จอสรุปจบรอบ/MVP (tests/ASRunStatsProbe.server.lua) -> AnimalSurvival_RUNSTATS.rbxlx
STORAGEPROBE = "--storageprobe" in sys.argv  # กล่องเก็บของ 20/40 + ประตูไม้ (tests/ASStorageProbe.server.lua)
CHESTPROBE = "--chestprobe" in sys.argv  # กล่อง 3 ระดับ + อาวุธใหม่ (tests/ASChestProbe.*.lua)
PADPROBE = "--padprobe" in sys.argv  # แท่นเริ่มเกม: เลือกจำนวนก่อนค่อยนับ (tests/ASPadProbe.client.lua)
WALLPROBE = "--wallprobe" in sys.argv
ESCAPEPROBE = "--escapeprobe" in sys.argv
TOTEMPROBE = "--totemprobe" in sys.argv
STORETOOLPROBE = "--storetoolprobe" in sys.argv  # กล่องเก็บของรับเครื่องมือ/ยา (tests/ASStoreToolProbe.*.lua)
PERFPROBE = "--perfprobe" in sys.argv  # วัดความลื่น FPS/กระตุก (tests/ASPerfProbe.*.lua)
KRGATEPROBE = "--krgateprobe" in sys.argv  # ประตูลอยกระทงไม่หายเพราะตัวคูณวัน (tests/ASKrGateProbe.*.lua)
STRUCTUPPROBE = "--structupprobe" in sys.argv  # อัปเกรดหอธนู/เสาธาตุที่โต๊ะคราฟต์ (tests/ASStructUpProbe.*.lua)
TRIBEPROBE = "--tribeprobe" in sys.argv  # หีบชนเผ่าล็อกจนเคลียร์ + บันไดป้อม (tests/ASTribeProbe.*.lua)
HITFXPROBE = "--hitfxprobe" in sys.argv  # เอฟเฟกต์ตีธรรมดาอาวุธธาตุ (tests/ASHitFxProbe.*.lua)
VMAPPROBE = "--villagemapprobe" in sys.argv  # หมุดหน้ากากหมู่บ้านชนเผ่าบนแผนที่ (tests/ASVillageMapProbe.*.lua)
WATERPROBE = "--waterprobe" in sys.argv  # วาฬว่ายในน้ำลึกรอบผู้เล่น (tests/ASWaterProbe.*.lua)
ASSETPROBE = "--assetprobe" in sys.argv  # โมเดลนำเข้า (Import 3D) โหลดได้ในบัญชีนี้ไหม (tests/ASAssetProbe.client.lua)  # เสา 4 ธาตุโมเดลใหม่ (tests/ASTotemProbe.*.lua)  # ประตูกลับบ้านหลัง 99 คืน + โหวต + ฉากจบ (tests/ASEscapeProbe.server.lua)  # กำแพงไม้/หินดูดต่อกันอัตโนมัติ (tests/ASWallProbe.server.lua)
COOKPROBE = "--cookprobe" in sys.argv  # ย่างเนื้อที่กองไฟ + ไม่ดูดของจากไกล (tests/ASCookProbe.*.lua)
BERRYPROBE = "--berryprobe" in sys.argv  # พุ่มเบอร์รี่ เก็บ/กิน + ปุ่มกินบน HUD (tests/ASBerryProbe.*.lua)
REJOINPROBE = "--rejoinprobe" in sys.argv  # จำลองทุกคนหลุด -> เซฟรอบ -> คืนรอบ (tests/ASRejoinProbe.server.lua)
SKIPPROBE = "--skipprobe" in sys.argv  # นับคืน + ข้ามวัน + ฝูงบุก + คืนบอส (tests/ASSkipProbe.server.lua)
GATEPROBE = "--gateprobe" in sys.argv  # ซุ้มประตูมิติ 8 แบบ (tests/ASGateProbe.*.lua)
SHRINEPROBE = "--shrineprobe" in sys.argv  # ฉากเปิด/จบศาลเจ้า + เสาผลึก + ลูกสัตว์ที่แคมป์ + ขี่ (tests/ASShrineProbe.*.lua)
MONPROBE = any(a.startswith("--monprobe") for a in sys.argv)
MONIDS = next((a.split("=", 1)[1] for a in sys.argv if a.startswith("--monprobe=")), "")  # --monprobe=Id,Id เลือกตัว  # สัตว์ไบโอมน้ำ ยืน/เดิน/โจมตี/ตาย (tests/ASMonProbe.*.lua)
SACKPROBE = "--sackprobe" in sys.argv  # ภาพถือกระสอบ 3 แบบ (tests/ASSackProbe.*.lua)
FOGPROBE = "--fogprobe" in sys.argv  # เช็กกำแพงหมอกตามเลเวลกองไฟ (tests/ASFogProbe.*.lua)
BOSSSKILL = next((a for a in sys.argv if a.startswith("--bossskill")), None)  # ใช้ทุกสกิลบอส + ถ่ายภาพ (tests/ASBossSkill.*.lua) · =Id,Id เฉพาะตัว
REALMPROBE = any(a.startswith("--realmprobe") for a in sys.argv)  # เดินผ่านประตูมิติศาลเจ้า/วิหาร + สู้บอสในรังจริง (tests/ASRealmProbe.*.lua) แมพขนาดจริง
BOSSPROBE = "--bossprobe" in sys.argv  # ถ่ายภาพฉากเปิดตัวบอสทั้ง 4 (tests/ASBossProbe.*.lua)
CLASSPROBE = "--classprobe" in sys.argv  # ถ่ายภาพร้านคลาสทีละคลาส (tests/ASClassProbe.client.lua)
SKYPROBE = "--skyprobe" in sys.argv  # ปราสาทประภาคารลอยฟ้า + ดันเจี้ยนชั้น 1 (tests/ASSkyProbe.*.lua) -> AnimalSurvival_SKY.rbxlx
TRIBEBOXPROBE = "--tribeboxprobe" in sys.argv  # กล่องชนเผ่า/หน้ากาก/อาวุธชนเผ่า (tests/ASTribeBoxProbe.*.lua) -> AnimalSurvival_TRIBEBOX.rbxlx
WOLFPROBE = "--wolfprobe" in sys.argv  # กลางคืน: จิ้งจอกจันทรา/สัตว์ป่าไล่คนไหม (tests/ASWolfProbe.*.lua) -> AnimalSurvival_WOLF.rbxlx
ALTARPROBE = "--altarprobe" in sys.argv  # แท่นหินกะโหลกกลางหมู่บ้านชนเผ่า (tests/ASAltarProbe.*.lua) -> AnimalSurvival_ALTAR.rbxlx
KRPROBE = "--krprobe" in sys.argv  # อีเวนต์ลอยกระทง (tests/ASKrProbe.*.lua) -> AnimalSurvival_KR.rbxlx
SIGNPROBE = "--signprobe" in sys.argv  # ป้ายหน้าประตู + กันสัตว์ตีตอนดูฉาก + ฉากบัพทั้งทีม (tests/ASSignProbe.*.lua) -> AnimalSurvival_SIGN.rbxlx
TREEPROBE = "--treeprobe" in sys.argv  # ต้นไม้งอกคืนแยกทีละต้น (tests/ASTreeProbe.server.lua) -> AnimalSurvival_TREE.rbxlx
TPPROBE = "--tpprobe" in sys.argv  # หินวาร์ป: วาง/เมนู/วาร์ป/แผนที่ (tests/ASTpProbe.*.lua) -> AnimalSurvival_TP.rbxlx
SIZEPROBE = "--sizeprobe" in sys.argv  # วัด/ถ่ายขนาดม่อนป่า 3 ระดับต่อธาตุ (tests/ASSizeProbe.*.lua) -> AnimalSurvival_SIZE.rbxlx
CRATEPROBE = any(a.startswith("--crateprobe") for a in sys.argv)  # กล่องในแมพจริง: จม/ถูกบัง/หมุดตรงไหม + ภาพ (tests/ASCrateProbe.*.lua) -> AnimalSurvival_CRATE.rbxlx
PROPPROBE = "--propprobe" in sys.argv  # วัดขนาดพุ่ม/เห็ด/ต้นไม้ในแมพจริง + ถ่ายภาพ (tests/ASPropProbe.server.lua)
FORCELANG = next((a.split("=", 1)[1] for a in sys.argv if a.startswith("--lang=")), None)  # บังคับภาษา (เทสคำแปล) เช่น --uiaudit=touch --lang=th
UIAUDIT = next((a for a in sys.argv if a.startswith("--uiaudit")), None)  # จำลองจอหลายขนาด ตรวจ UI ล้น/ทับ/ตัวเล็ก (tests/ASUIAudit.*.lua) · =touch มือถือ/แท็บเล็ต
UIPROBE = "--uiprobe" in sys.argv  # ถ่ายภาพหน้าต่าง ภารกิจ/ป้าย/ร้านค้า/ตั้งค่า (tests/ASUIProbe.client.lua)
SITEPROBE = "--siteprobe" in sys.argv  # ถ่ายภาพศาลเจ้า/ฐานบอส/วิหาร ทุกธาตุ (tests/ASSiteProbe.*.lua)
LOOTPROBE = "--lootprobe" in sys.argv  # กติกาดรอปใหม่: AnyEssence/บอสรัง/วิหารออร่า/เกราะหน่วยลาดตระเวน (tests/ASLootProbe.*.lua)
BREAKPROBE = "--breakprobe" in sys.argv  # วาง/พังสิ่งก่อสร้างทุกแบบ + โค่นต้นไม้/หิน/คริสตัล (tests/ASBreakProbe.*.lua)
TOOLSPAM = "--toolspam" in sys.argv  # กดสลับของในแถบเครื่องมือรัวๆ เช็ก Tool งอก + ช่องยา (tests/ASToolSpam.*.lua)
DROPPROBE = any(a.startswith("--dropprobe") for a in sys.argv)  # เสกของตกหน้าผู้เล่น เช็กว่ามองเห็น/อยู่บนพื้น/เก็บได้ (tests/ASDropProbe.*.lua)
CAMPPROBE = "--campprobe" in sys.argv  # ถ่ายภาพกองไฟล็อบบี้/แคมป์ (tests/ASCampProbe.client.lua)
SUMMARYPROBE = "--summaryprobe" in sys.argv  # หน้าสรุปสถิติจบรอบค้างในล็อบบี้ (tests/ASSummaryProbe.*)
BIOMEPROBE = "--biomeprobe" in sys.argv  # สภาพอากาศเฉพาะไบโอม + ที่ทำยา (tests/ASBiomeProbe.*)
WEATHERPROBE = "--weatherprobe" in sys.argv  # สภาพอากาศทุกแบบ (tests/ASWeatherProbe.*)
BONUSPROBE = "--bonusprobe" in sys.argv  # ตัวคูณวันช่วยลูกสัตว์ x2 x4 x7 x11 (tests/ASBonusProbe.*)
TAGPROBE = "--tagprobe" in sys.argv  # ป้ายบนหัวในล็อบบี้หลายระยะกล้อง (tests/ASTagProbe.*)
LOBBYPROBE = "--lobbyprobe" in sys.argv  # วัดของจม/ลอยในล็อบบี้เทียบพื้นจริง (tests/ASLobbyProbe.client.lua)
GALLERY = "--gallery" in sys.argv  # สตูดิโอถ่ายภาพ: สัตว์/ไอเทม/คลาส ทีละตัว
VFXSHOW = next((a.split("=", 1)[1] if "=" in a else "*" for a in sys.argv if a.startswith("--vfxshow")), None)  # เทสต์: เล่น VFX ทีละตัวแล้วถ่ายภาพ (--vfxshow=Massive = เฉพาะแพ็ก)

if GALLERY or VFXSHOW:
    TEST = True
if BIOMEPROBE or WEATHERPROBE or SUMMARYPROBE or BONUSPROBE or TAGPROBE or TEST or SHOTS or TOOLSPAM or BREAKPROBE or LOOTPROBE or DROPPROBE or LOBBYPROBE or SITEPROBE or CLASSPROBE or UIPROBE or UIAUDIT or PROPPROBE or BOSSPROBE or FOGPROBE or SACKPROBE or BOSSSKILL or REALMPROBE or MONPROBE or SHRINEPROBE or GATEPROBE or REJOINPROBE or SKIPPROBE or BERRYPROBE or COOKPROBE or WALLPROBE or ESCAPEPROBE or TOTEMPROBE or WATERPROBE or VMAPPROBE or HITFXPROBE or TRIBEPROBE or STRUCTUPPROBE or KRGATEPROBE or PERFPROBE or STORETOOLPROBE or ASSETPROBE or PADPROBE or ARMORPROBE or MEDPROBE or CHESTPROBE or LIDPROBE or ELEPHPROBE or GRIPPROBE or HAMMERPROBE or SKILLPROBE or SWINGPROBE or FISHPROBE or TRADERPROBE or GEYSERPROBE or ARENAPROBE or CRATEPROBE or SIZEPROBE or TPPROBE or TREEPROBE or SIGNPROBE or KRPROBE or ALTARPROBE or WOLFPROBE or TRIBEBOXPROBE or SKYPROBE or STORAGEPROBE or TOOLTIPPROBE or STORYPROBE or RAIDPROBE or RUNSTATSPROBE or GAPPROBE or ZONEPROBE or DOWNPROBE or BREWPROBE or TRUNKPROBE or XMASPROBE or XMASRUN:
    OUT = os.path.join(OUT_DIR, "AnimalSurvival_TEST.rbxlx")
    if RUNSTATSPROBE:
        OUT = os.path.join(OUT_DIR, "AnimalSurvival_RUNSTATS.rbxlx")
    if ZONEPROBE:
        OUT = os.path.join(OUT_DIR, "AnimalSurvival_ZONE.rbxlx")
    if DOWNPROBE:
        OUT = os.path.join(OUT_DIR, "AnimalSurvival_DOWN.rbxlx")
    if BREWPROBE:
        OUT = os.path.join(OUT_DIR, "AnimalSurvival_BREW.rbxlx")
    if TRUNKPROBE:
        OUT = os.path.join(OUT_DIR, "AnimalSurvival_TRUNK.rbxlx")
    if XMASPROBE:
        OUT = os.path.join(OUT_DIR, "AnimalSurvival_XMAS.rbxlx")
    if XMASRUN:
        OUT = os.path.join(OUT_DIR, "AnimalSurvival_XMASRUN.rbxlx")
    if GAPPROBE:
        OUT = os.path.join(OUT_DIR, "AnimalSurvival_GAP.rbxlx")
    if SIZEPROBE:
        OUT = os.path.join(OUT_DIR, "AnimalSurvival_SIZE.rbxlx")
    if TPPROBE:
        OUT = os.path.join(OUT_DIR, "AnimalSurvival_TP.rbxlx")
    if TREEPROBE:
        OUT = os.path.join(OUT_DIR, "AnimalSurvival_TREE.rbxlx")
    if SIGNPROBE:
        OUT = os.path.join(OUT_DIR, "AnimalSurvival_SIGN.rbxlx")
    if KRPROBE:
        OUT = os.path.join(OUT_DIR, "AnimalSurvival_KR.rbxlx")
    if ALTARPROBE:
        OUT = os.path.join(OUT_DIR, "AnimalSurvival_ALTAR.rbxlx")
    if TRIBEBOXPROBE:
        OUT = os.path.join(OUT_DIR, "AnimalSurvival_TRIBEBOX.rbxlx")
    if SKYPROBE:
        OUT = os.path.join(OUT_DIR, "AnimalSurvival_SKY.rbxlx")
    if WOLFPROBE:
        OUT = os.path.join(OUT_DIR, "AnimalSurvival_WOLFFULL.rbxlx" if "--fullmap" in sys.argv else "AnimalSurvival_WOLF.rbxlx")
    if CRATEPROBE:
        OUT = os.path.join(OUT_DIR, "AnimalSurvival_CRATE.rbxlx")
        if "--crateprobe=touch" in sys.argv:
            OUT = os.path.join(OUT_DIR, "AnimalSurvival_CRATETOUCH.rbxlx")
    if SWINGPROBE:
        OUT = os.path.join(OUT_DIR, "AnimalSurvival_SWING.rbxlx")
    if FISHPROBE:
        OUT = os.path.join(OUT_DIR, "AnimalSurvival_FISH.rbxlx")
    if TRADERPROBE:
        OUT = os.path.join(OUT_DIR, "AnimalSurvival_TRADER.rbxlx")
    if GEYSERPROBE:
        OUT = os.path.join(OUT_DIR, "AnimalSurvival_GEYSER.rbxlx")
    if ARENAPROBE:
        OUT = os.path.join(OUT_DIR, "AnimalSurvival_ARENA.rbxlx")
    if LIDPROBE:
        OUT = os.path.join(OUT_DIR, "AnimalSurvival_LID.rbxlx")
    if ELEPHPROBE:
        OUT = os.path.join(OUT_DIR, "AnimalSurvival_ELEPH.rbxlx")  # ไฟล์ของตัวเอง ไม่ชนเทสต์ของเซสชันอื่น
elif MAPSHOT:
    OUT = os.path.join(OUT_DIR, "AnimalSurvival_MAP.rbxlx")
elif ANIMALSHOT:
    OUT = os.path.join(OUT_DIR, "AnimalSurvival_ANIMALS.rbxlx")
elif FETCH or PROBE:
    OUT = os.path.join(OUT_DIR, "AnimalSurvival_FETCH.rbxlx")
elif SANDBOX:
    OUT = os.path.join(OUT_DIR, "AnimalSurvival_SANDBOX.rbxlx")
else:
    OUT = os.path.join(OUT_DIR, "AnimalSurvival.rbxlx")
if MONIDS:  # เลือกตัวเอง = เช็กเฉพาะกิจ ใช้ไฟล์แยกเหมือนกัน
    OUT = os.path.join(OUT_DIR, "AnimalSurvival_MON.rbxlx")
if SHRINEPROBE:  # ไฟล์แยก: หลายเซสชันเทสพร้อมกัน ไม่ทับ AnimalSurvival_TEST ของกันและกัน
    OUT = os.path.join(OUT_DIR, "AnimalSurvival_SHRINE.rbxlx")
if "--realmprobe=portals" in sys.argv:  # ไฟล์แยกเหมือนกัน
    OUT = os.path.join(OUT_DIR, "AnimalSurvival_PORTAL.rbxlx")
if "--dropprobe=overlap" in sys.argv:  # ไฟล์แยก
    OUT = os.path.join(OUT_DIR, "AnimalSurvival_DROPOV.rbxlx")
if "--dropprobe=world" in sys.argv:
    OUT = os.path.join(OUT_DIR, "AnimalSurvival_WORLD.rbxlx")
if "--dropprobe=bossfling" in sys.argv:
    OUT = os.path.join(OUT_DIR, "AnimalSurvival_BOSSFLING.rbxlx")
if "--dropprobe=salvage" in sys.argv:
    OUT = os.path.join(OUT_DIR, "AnimalSurvival_SALVAGE.rbxlx")
if "--dropprobe=story" in sys.argv:
    OUT = os.path.join(OUT_DIR, "AnimalSurvival_STORYSIGN.rbxlx")
if "--dropprobe=worldsave" in sys.argv:
    OUT = os.path.join(OUT_DIR, "AnimalSurvival_WSAVE.rbxlx")
if any(a.startswith("--resumejson=") for a in sys.argv):
    OUT = os.path.join(OUT_DIR, "AnimalSurvival_WRESUME.rbxlx")
if "--dropprobe=ride" in sys.argv:
    OUT = os.path.join(OUT_DIR, "AnimalSurvival_RIDE.rbxlx")
if "--dropprobe=guide" in sys.argv:
    OUT = os.path.join(OUT_DIR, "AnimalSurvival_GUIDE.rbxlx")
if "--dropprobe=drag" in sys.argv:  # จับลากของ + ร่างเพื่อน (BodyService)
    OUT = os.path.join(OUT_DIR, "AnimalSurvival_DRAG.rbxlx")
if SUMMARYPROBE:
    OUT = os.path.join(OUT_DIR, "AnimalSurvival_SUMMARY.rbxlx")
if PERFPROBE:
    OUT = os.path.join(OUT_DIR, "AnimalSurvival_PERF.rbxlx")
if BONUSPROBE:
    OUT = os.path.join(OUT_DIR, "AnimalSurvival_BONUS.rbxlx")
if BIOMEPROBE:
    OUT = os.path.join(OUT_DIR, "AnimalSurvival_BIOMEWX.rbxlx")
if WEATHERPROBE:
    OUT = os.path.join(OUT_DIR, "AnimalSurvival_WEATHER.rbxlx")
if TAGPROBE:
    OUT = os.path.join(OUT_DIR, "AnimalSurvival_TAG.rbxlx")
if UIAUDIT:  # ไฟล์แยกเหมือนกัน
    OUT = os.path.join(OUT_DIR, "AnimalSurvival_UIAUDIT.rbxlx")
if PROMO:
    OUT = os.path.join(OUT_DIR, "AnimalSurvival_PROMO2.rbxlx" if PROMO2 else "AnimalSurvival_PROMO.rbxlx")

_ref = 0


def next_ref():
    global _ref
    _ref += 1
    return f"RBX{_ref:08X}"


def cdata(text):
    return "<![CDATA[" + text.replace("]]>", "]]]]><![CDATA[>") + "]]>"


def item(cls, name, children="", extra_props=""):
    return (
        f'<Item class="{cls}" referent="{next_ref()}"><Properties>'
        f'<string name="Name">{escape(name)}</string>{extra_props}</Properties>{children}</Item>\n'
    )


def value_item(cls, name, value=None):
    props = ""
    if value is not None:
        tag = {"StringValue": "string", "IntValue": "int64", "NumberValue": "double", "BoolValue": "bool"}[cls]
        props = f'<{tag} name="Value">{escape(str(value))}</{tag}>'
    return item(cls, name, extra_props=props)


def script_item(path):
    fname = os.path.basename(path)
    if fname.endswith(".server.lua"):
        cls, name = "Script", fname[: -len(".server.lua")]
    elif fname.endswith(".client.lua"):
        cls, name = "LocalScript", fname[: -len(".client.lua")]
    else:
        cls, name = "ModuleScript", fname[: -len(".lua")]
    with open(path, encoding="utf-8") as f:
        source = f.read()
    return item(cls, name, extra_props=f'<ProtectedString name="Source">{cdata(source)}</ProtectedString>')


def dir_children(path):
    out = ""
    if not os.path.isdir(path):
        return out
    for entry in sorted(os.listdir(path)):
        full = os.path.join(path, entry)
        if os.path.isdir(full):
            out += item("Folder", entry, dir_children(full))
        elif entry.endswith(".lua") or entry.endswith(".luau"):
            out += script_item(full)
    return out


SHARED = {}  # SharedStrings จากโมเดล Import 3D (ข้อมูลเมช/รูปทรงชน) -> รวมไว้ท้ายไฟล์ place


def model_items(sub):
    """โมเดล .rbxmx ใน assets/rbxm/<sub>/ -> ใส่ไว้ใน ReplicatedStorage.Assets.<sub>"""
    folder = os.path.join(MODELS, sub)
    out = ""
    if not os.path.isdir(folder):
        return out
    for i, f in enumerate(sorted(os.listdir(folder))):
        if f.endswith(".rbxmx"):
            xml = open(os.path.join(folder, f), encoding="utf-8").read()
            start = xml.index("<Item ")
            end = xml.rindex("</roblox>")
            body = xml[start:end]
            # SharedStrings ต้องอยู่ระดับบนสุดของไฟล์ ไม่ใช่ในโฟลเดอร์ -> แยกเก็บไว้ใส่ท้ายไฟล์
            m = re.search(r"<SharedStrings>(.*?)</SharedStrings>", body, re.S)
            if m:
                # รวมแบบปิดตัวเอง <SharedString md5="..." /> (สตริงว่าง) ด้วย -> ไม่งั้น Studio เปิดไม่ได้ (Unknown referenced shared string)
                for ss in re.finditer(r'<SharedString md5="([^"]+)"\s*(?:/>|>(.*?)</SharedString>)', m.group(1), re.S):
                    SHARED[ss.group(1)] = f'<SharedString md5="{ss.group(1)}">{ss.group(2) or ""}</SharedString>'
                body = body[: m.start()] + body[m.end():]
            body = re.sub(r'referent="([^"]+)"', lambda m: f'referent="{sub}{i}_{m.group(1)}"', body)
            body = re.sub(r'(<Ref name="[^"]+">)(RBX[^<]+)(</Ref>)', lambda m: f"{m.group(1)}{sub}{i}_{m.group(2)}{m.group(3)}", body)
            if sub == "Animals":  # โมเดล Store (store_to_rbxmx) ใช้รหัส S...: ไม่แก้ด้วย ข้อต่อ Motor6D จะชี้ไปชิ้นที่ไม่มีอยู่
                body = re.sub(r'(<Ref name="Part[01]">)(S\d[^<]*)(</Ref>)', lambda m: f"{m.group(1)}{sub}{i}_{m.group(2)}{m.group(3)}", body)
            out += body
    return out


def lint_strings():
    """กันพลาด: สตริง "..." ที่ขึ้นบรรทัดใหม่กลางสตริง (ทำให้สคริปต์ทั้งไฟล์พัง)"""
    bad = []
    for root, _, files in os.walk(SRC):
        for f in files:
            if f.endswith(".lua"):
                path = os.path.join(root, f)
                in_long = False
                for i, line in enumerate(open(path, encoding="utf-8"), 1):
                    if "[[" in line and "]]" not in line:
                        in_long = True
                    if in_long:
                        if "]]" in line:
                            in_long = False
                        continue
                    code = re.sub(r"\\.", "", line.split("--")[0])
                    code = re.sub(r"'[^']*'", "", code)
                    if code.count('"') % 2 == 1:
                        bad.append(f"{os.path.relpath(path, ROOT)}:{i}: {line.strip()[:80]}")
    if bad:
        print("!! found broken strings:")
        for b in bad:
            print("  " + b)
        sys.exit(1)


def main():
    lint_strings()
    rs = dir_children(os.path.join(SRC, "ReplicatedStorage"))
    assets = item("Folder", "Animals", model_items("Animals"))
    assets += item("Folder", "Props", model_items("Props"))
    assets += item("Folder", "Weapons", model_items("Weapons"))
    assets += item("Folder", "Items", model_items("Items"))
    assets += item("Folder", "Armor", model_items("Armor"))  # เกราะ 3 ระดับจาก Creator Store (tools/import_armor.py)
    assets += item("Folder", "Characters", model_items("Characters"))
    assets += item("Folder", "VFX", model_items("VFX"))  # เอฟเฟกต์อนุภาคจาก Creator Store (ใช้กับสกิลบอส)
    rs += item("Folder", "Assets", assets)
    if TEST or SHOTS:
        rs += value_item("BoolValue", "ASAutoTest", "true")
        if SHOTS:
            rs += value_item("BoolValue", "ASShots", "true")
        rs += value_item("BoolValue", "ASLobbyTest", "true")
        if GALLERY:
            rs += value_item("BoolValue", "ASGallery", "true")
        if VFXSHOW:
            rs += value_item("StringValue", "ASVFXShow", VFXSHOW)
    if CAMPPROBE:
        rs += value_item("BoolValue", "ASAutoTest", "true")
        rs += value_item("BoolValue", "ASCampProbe", "true")
    if SUMMARYPROBE:
        rs += value_item("BoolValue", "ASAutoTest", "true")
        rs += value_item("BoolValue", "ASSummaryProbe", "true")
        rs += value_item("BoolValue", "ASSkipCollision", "true")
    if BIOMEPROBE:
        rs += value_item("BoolValue", "ASAutoTest", "true")
        rs += value_item("BoolValue", "ASBiomeProbe", "true")
        rs += value_item("BoolValue", "ASSkipCollision", "true")
    if WEATHERPROBE:
        rs += value_item("BoolValue", "ASAutoTest", "true")
        rs += value_item("BoolValue", "ASWeatherProbe", "true")
        rs += value_item("BoolValue", "ASSkipCollision", "true")
    if BONUSPROBE:
        rs += value_item("BoolValue", "ASAutoTest", "true")
        rs += value_item("BoolValue", "ASBonusProbe", "true")
        rs += value_item("BoolValue", "ASSkipCollision", "true")
    if TAGPROBE:
        rs += value_item("BoolValue", "ASAutoTest", "true")
        rs += value_item("BoolValue", "ASLobbyTest", "true")
        rs += value_item("BoolValue", "ASTagProbe", "true")
    if LOBBYPROBE:
        rs += value_item("BoolValue", "ASAutoTest", "true")
        rs += value_item("BoolValue", "ASLobbyTest", "true")
        rs += value_item("BoolValue", "ASLobbyProbe", "true")
    if KRPROBE:
        rs += value_item("BoolValue", "ASKrProbe", "true")
    if ALTARPROBE:
        rs += value_item("BoolValue", "ASAltarProbe", "true")
    if SKYPROBE:
        rs += value_item("BoolValue", "ASSkyProbe", "true")
        rs += value_item("BoolValue", "ASSiteProbe", "true")  # แมพขนาดจริง (ไบโอมดินโซนลึก)
        rs += value_item("BoolValue", "ASAutoTest", "true")
    if TRIBEBOXPROBE:
        rs += value_item("BoolValue", "ASTribeBoxProbe", "true")
        rs += value_item("BoolValue", "ASSiteProbe", "true")  # แมพขนาดจริง (มีหมู่บ้าน/ป้อมครบ)
        rs += value_item("BoolValue", "ASAutoTest", "true")
    if PROMO:
        rs += value_item("BoolValue", "ASPromo", "true")
        if PROMO2:
            rs += value_item("BoolValue", "ASPromo2", "true")
            if "--bossonly" in sys.argv:
                rs += value_item("BoolValue", "ASPromo2BossOnly", "true")
            if "--retake" in sys.argv or "--bossonly" in sys.argv:
                rs += value_item("BoolValue", "ASPromo2Retake", "true")
        rs += value_item("BoolValue", "ASSiteProbe", "true")  # แมพ/เวลาขนาดจริง
        rs += value_item("BoolValue", "ASAutoTest", "true")
    if WOLFPROBE:
        rs += value_item("BoolValue", "ASWolfProbe", "true")
        if "--fullmap" in sys.argv:
            rs += value_item("BoolValue", "ASSiteProbe", "true")  # แมพ/เวลาขนาดจริง (เหมือนเกมจริง)
        rs += value_item("BoolValue", "ASAutoTest", "true")
    if SIGNPROBE:
        rs += value_item("BoolValue", "ASSignProbe", "true")
        if "--fullmap" in sys.argv:
            rs += value_item("BoolValue", "ASSiteProbe", "true")  # แมพขนาดจริง (มีวิหาร)
        rs += value_item("BoolValue", "ASAutoTest", "true")
    if TREEPROBE:
        rs += value_item("BoolValue", "ASTreeProbe", "true")
        rs += value_item("BoolValue", "ASAutoTest", "true")
    if TPPROBE:
        rs += value_item("BoolValue", "ASTpProbe", "true")
        rs += value_item("BoolValue", "ASAutoTest", "true")
    if SIZEPROBE:
        rs += value_item("BoolValue", "ASSizeProbe", "true")
        rs += value_item("BoolValue", "ASAutoTest", "true")
    if CRATEPROBE:
        rs += value_item("BoolValue", "ASCrateProbe", "true")
        if "--crateprobe=touch" in sys.argv:  # จำลองมือถือ (ไอคอนนำทาง/แตะแผนที่)
            rs += value_item("BoolValue", "ASSimTouch", "true")
        rs += value_item("BoolValue", "ASSiteProbe", "true")  # แมพขนาดจริง
        rs += value_item("BoolValue", "ASAutoTest", "true")
    if PROPPROBE:
        rs += value_item("BoolValue", "ASPropProbe", "true")
        rs += value_item("BoolValue", "ASSiteProbe", "true")
        rs += value_item("BoolValue", "ASSkipCollision", "true")
        rs += value_item("BoolValue", "ASAutoTest", "true")
        rs += value_item("BoolValue", "ASLobbyTest", "true")
    if UIAUDIT:
        rs += value_item("BoolValue", "ASUIAudit", "true")
        rs += value_item("BoolValue", "ASAutoTest", "true")
        rs += value_item("BoolValue", "ASLobbyTest", "true")
        if UIAUDIT.startswith("--uiaudit=touch"):
            rs += value_item("BoolValue", "ASSimTouch", "true")
        if ":" in UIAUDIT:  # --uiaudit=touch:iPhone14 = ตรวจ/ถ่ายเฉพาะเครื่องนั้น (ทุกหน้าต่าง)
            rs += value_item("StringValue", "ASUIAuditOnly", UIAUDIT.split(":", 1)[1])
    if FORCELANG:
        rs += value_item("StringValue", "ASForceLang", FORCELANG)
    if UIPROBE:
        rs += value_item("BoolValue", "ASUIProbe", "true")
        rs += value_item("BoolValue", "ASAutoTest", "true")
        rs += value_item("BoolValue", "ASLobbyTest", "true")
    if CLASSPROBE:
        rs += value_item("BoolValue", "ASClassProbe", "true")
        rs += value_item("BoolValue", "ASAutoTest", "true")
        rs += value_item("BoolValue", "ASLobbyTest", "true")
        rs += value_item("BoolValue", "ASSkipCollision", "true")
    if LOOTPROBE:
        rs += value_item("BoolValue", "ASLootProbe", "true")
        rs += value_item("BoolValue", "ASSkipCollision", "true")
        rs += value_item("BoolValue", "ASAutoTest", "true")
        rs += value_item("BoolValue", "ASLobbyTest", "true")
    if BREAKPROBE:
        rs += value_item("BoolValue", "ASBreakProbe", "true")
        rs += value_item("BoolValue", "ASSkipCollision", "true")
        rs += value_item("BoolValue", "ASAutoTest", "true")
        rs += value_item("BoolValue", "ASLobbyTest", "true")
    if TOOLSPAM:
        rs += value_item("BoolValue", "ASToolSpam", "true")
        rs += value_item("BoolValue", "ASSkipCollision", "true")
        rs += value_item("BoolValue", "ASAutoTest", "true")
        rs += value_item("BoolValue", "ASLobbyTest", "true")
    if DROPPROBE:
        rs += value_item("BoolValue", "ASDropProbe", "true")
        rs += value_item("BoolValue", "ASAutoTest", "true")
        rs += value_item("BoolValue", "ASLobbyTest", "true")
        if "--dropprobe=overlap" in sys.argv:  # วางของรัวๆ + ดรอปแบบตัดไม้ แล้ววัดว่าทับกันไหม
            rs += value_item("StringValue", "ASDropMode", "overlap")
        if "--dropprobe=drag" in sys.argv:
            rs += value_item("StringValue", "ASDropMode", "drag")
        if "--dropprobe=ride" in sys.argv:  # ขี่สัตว์เลี้ยงลงน้ำลึก วัดว่าหัวพ้นน้ำไหม
            rs += value_item("StringValue", "ASDropMode", "ride")
        if "--dropprobe=bossfling" in sys.argv:  # บอสเดินเหยียบผู้เล่น: ยังกระเด็น/ตกแมพไหม
            rs += value_item("StringValue", "ASDropMode", "bossfling")
        if "--dropprobe=salvage" in sys.argv:  # ถือค้อนช่าง/อาวุธ แล้วย่อยที่เครื่องย่อย ได้วัตถุดิบคืนไหม
            rs += value_item("StringValue", "ASDropMode", "salvage")
        if "--dropprobe=story" in sys.argv:  # ป้ายเรื่องราวหน้าล็อบบี้ (ภาพอังกฤษ + ไทย)
            rs += value_item("StringValue", "ASDropMode", "story")
            rs += value_item("BoolValue", "ASSkipCollision", "true")
        if "--dropprobe=worldsave" in sys.argv:  # เล่นในโลก -> เจ้าของออก -> จับข้อมูลเซฟโลกพิมพ์ออก log
            rs += value_item("StringValue", "ASDropMode", "worldsave")
        _rj = next((a.split("=", 1)[1] for a in sys.argv if a.startswith("--resumejson=")), None)
        if _rj:  # เปิดเกมจากข้อมูลเซฟโลก (ไฟล์ JSON) -> เช็กว่าได้แมพ/คืน/ของเดิม
            rs += value_item("StringValue", "ASDropMode", "worldresume")
            rs += value_item("StringValue", "ASResumeJSON", open(_rj, encoding="utf-8").read())
        if "--dropprobe=guide" in sys.argv:  # ภารกิจนำทางผู้เล่นใหม่ 5 ขั้น + คำแนะนำครั้งแรก (ภาพทุกขั้น)
            rs += value_item("StringValue", "ASDropMode", "guide")
            rs += value_item("BoolValue", "ASSkipCollision", "true")
        if "--dropprobe=world" in sys.argv:  # เมนู Worlds + เปิดห้องโลก + หน้าต่างชุบตอนทีมล้มหมด (ภาพ)
            rs += value_item("StringValue", "ASDropMode", "world")
    if ARENAPROBE:
        rs += value_item("BoolValue", "ASArenaProbe", "true")
        rs += value_item("BoolValue", "ASAutoTest", "true")
        rs += value_item("BoolValue", "ASSkipCollision", "true")
        if "=" in ARENAPROBE:
            rs += value_item("StringValue", "ASArenaOnly", ARENAPROBE.split("=", 1)[1])
    if GEYSERPROBE:
        rs += value_item("BoolValue", "ASGeyserProbe", "true")
        rs += value_item("BoolValue", "ASAutoTest", "true")
        rs += value_item("BoolValue", "ASSkipCollision", "true")
    if TRADERPROBE:
        rs += value_item("BoolValue", "ASTraderProbe", "true")
        rs += value_item("BoolValue", "ASAutoTest", "true")
        rs += value_item("BoolValue", "ASSkipCollision", "true")
    if FISHPROBE:
        rs += value_item("BoolValue", "ASFishProbe", "true")
        rs += value_item("BoolValue", "ASAutoTest", "true")
    if SWINGPROBE:
        rs += value_item("BoolValue", "ASSwingProbe", "true")
        rs += value_item("BoolValue", "ASAutoTest", "true")
        rs += value_item("BoolValue", "ASSkipCollision", "true")
    if GRIPPROBE:
        rs += value_item("BoolValue", "ASGripProbe", "true")
        rs += value_item("BoolValue", "ASAutoTest", "true")
        rs += value_item("BoolValue", "ASSkipCollision", "true")
    if ELEPHPROBE:
        rs += value_item("BoolValue", "ASElephProbe", "true")
        rs += value_item("BoolValue", "ASAutoTest", "true")
        rs += value_item("BoolValue", "ASSkipCollision", "true")
    if LIDPROBE:
        rs += value_item("BoolValue", "ASLidProbe", "true")
        rs += value_item("BoolValue", "ASAutoTest", "true")
        rs += value_item("BoolValue", "ASSkipCollision", "true")
    if GAPPROBE:
        rs += value_item("BoolValue", "ASGapProbe", "true")
        rs += value_item("BoolValue", "ASAutoTest", "true")
    if RAIDPROBE:
        rs += value_item("BoolValue", "ASRaidProbe", "true")
        rs += value_item("BoolValue", "ASAutoTest", "true")
        rs += value_item("BoolValue", "ASSkipCollision", "true")
    if STORYPROBE:
        rs += value_item("BoolValue", "ASStoryProbe", "true")
        rs += value_item("BoolValue", "ASAutoTest", "true")
        rs += value_item("BoolValue", "ASSkipCollision", "true")
        rs += value_item("BoolValue", "ASLobbyTest", "true")
    if TOOLTIPPROBE:
        rs += value_item("BoolValue", "ASTooltipProbe", "true")
        rs += value_item("BoolValue", "ASAutoTest", "true")
        rs += value_item("BoolValue", "ASSkipCollision", "true")
    if XMASRUN:
        rs += value_item("BoolValue", "ASXmasRun", "true")
        rs += value_item("BoolValue", "ASAutoTest", "true")
        rs += value_item("BoolValue", "ASSkipCollision", "true")
    if XMASPROBE:
        rs += value_item("BoolValue", "ASXmasProbe", "true")
        rs += value_item("BoolValue", "ASAutoTest", "true")
        rs += value_item("BoolValue", "ASLobbyTest", "true")
    if TRUNKPROBE:
        rs += value_item("BoolValue", "ASTrunkProbe", "true")
        rs += value_item("BoolValue", "ASAutoTest", "true")
    if BREWPROBE:
        rs += value_item("BoolValue", "ASBrewProbe", "true")
        rs += value_item("BoolValue", "ASAutoTest", "true")
        rs += value_item("BoolValue", "ASSkipCollision", "true")
    if DOWNPROBE:
        rs += value_item("BoolValue", "ASDownedProbe", "true")
        rs += value_item("BoolValue", "ASAutoTest", "true")
        rs += value_item("BoolValue", "ASSkipCollision", "true")
    if ZONEPROBE:
        rs += value_item("BoolValue", "ASZoneProbe", "true")
        rs += value_item("BoolValue", "ASAutoTest", "true")
        rs += value_item("BoolValue", "ASSkipCollision", "true")
    if RUNSTATSPROBE:
        rs += value_item("BoolValue", "ASRunStatsProbe", "true")
        rs += value_item("BoolValue", "ASAutoTest", "true")
        rs += value_item("BoolValue", "ASSkipCollision", "true")
    if STORAGEPROBE:
        rs += value_item("BoolValue", "ASStorageProbe", "true")
        rs += value_item("BoolValue", "ASAutoTest", "true")
        rs += value_item("BoolValue", "ASSkipCollision", "true")
    if CHESTPROBE:
        rs += value_item("BoolValue", "ASChestProbe", "true")
        rs += value_item("BoolValue", "ASAutoTest", "true")
        rs += value_item("BoolValue", "ASSkipCollision", "true")
    if SKILLPROBE:
        rs += value_item("BoolValue", "ASSkillProbe", "true")
        rs += value_item("BoolValue", "ASAutoTest", "true")
        rs += value_item("BoolValue", "ASSkipCollision", "true")
    if HAMMERPROBE:
        rs += value_item("BoolValue", "ASHammerProbe", "true")
        rs += value_item("BoolValue", "ASAutoTest", "true")
        rs += value_item("BoolValue", "ASSkipCollision", "true")
    if MEDPROBE:
        rs += value_item("BoolValue", "ASMedProbe", "true")
        rs += value_item("BoolValue", "ASAutoTest", "true")
        rs += value_item("BoolValue", "ASSkipCollision", "true")
    if STORETOOLPROBE:
        rs += value_item("BoolValue", "ASStoreToolProbe", "true")
        rs += value_item("BoolValue", "ASAutoTest", "true")
        rs += value_item("BoolValue", "ASSkipCollision", "true")
    if PERFPROBE:  # แมพขนาดจริง + กำแพงหมอกจริง (ASSiteProbe/ASFogProbe ปิดโหมดแมพเล็ก) · ไม่ข้ามคอลลิชัน = เหมือนเล่นจริง
        rs += value_item("BoolValue", "ASPerfProbe", "true")
        rs += value_item("BoolValue", "ASAutoTest", "true")
        rs += value_item("BoolValue", "ASSiteProbe", "true")
        rs += value_item("BoolValue", "ASFogProbe", "true")
    if KRGATEPROBE:
        rs += value_item("BoolValue", "ASKrGateProbe", "true")
        rs += value_item("BoolValue", "ASAutoTest", "true")
        rs += value_item("BoolValue", "ASSkipCollision", "true")
    if STRUCTUPPROBE:
        rs += value_item("BoolValue", "ASStructUpProbe", "true")
        rs += value_item("BoolValue", "ASAutoTest", "true")
        rs += value_item("BoolValue", "ASSkipCollision", "true")
    if ARMORPROBE:
        rs += value_item("BoolValue", "ASArmorProbe", "true")
        rs += value_item("BoolValue", "ASAutoTest", "true")
        rs += value_item("BoolValue", "ASSkipCollision", "true")
    if PADPROBE:
        rs += value_item("BoolValue", "ASPadProbe", "true")
        rs += value_item("BoolValue", "ASAutoTest", "true")
        rs += value_item("BoolValue", "ASLobbyTest", "true")
        rs += value_item("BoolValue", "ASSkipCollision", "true")
    if WALLPROBE:
        rs += value_item("BoolValue", "ASWallProbe", "true")
    if ESCAPEPROBE:
        rs += value_item("BoolValue", "ASEscapeProbe", "true")
    if TOTEMPROBE:
        rs += value_item("BoolValue", "ASTotemProbe", "true")
    if TRIBEPROBE:
        rs += value_item("BoolValue", "ASTribeProbe", "true")
        rs += value_item("BoolValue", "ASAutoTest", "true")
        rs += value_item("BoolValue", "ASSkipCollision", "true")
    if HITFXPROBE:
        rs += value_item("BoolValue", "ASHitFxProbe", "true")
        rs += value_item("BoolValue", "ASAutoTest", "true")
        rs += value_item("BoolValue", "ASSkipCollision", "true")
    if VMAPPROBE:
        rs += value_item("BoolValue", "ASVillageMapProbe", "true")
        rs += value_item("BoolValue", "ASAutoTest", "true")
        rs += value_item("BoolValue", "ASSkipCollision", "true")
    if WATERPROBE:
        rs += value_item("BoolValue", "ASWaterProbe", "true")
        rs += value_item("BoolValue", "ASAutoTest", "true")
        rs += value_item("BoolValue", "ASSkipCollision", "true")
    if ASSETPROBE:
        rs += value_item("BoolValue", "ASAssetProbe", "true")
        rs += value_item("BoolValue", "ASAutoTest", "true")
        rs += value_item("BoolValue", "ASSkipCollision", "true")
    if COOKPROBE:
        rs += value_item("BoolValue", "ASCookProbe", "true")
        rs += value_item("BoolValue", "ASAutoTest", "true")
        rs += value_item("BoolValue", "ASSkipCollision", "true")
    if BERRYPROBE:
        rs += value_item("BoolValue", "ASBerryProbe", "true")
        rs += value_item("BoolValue", "ASAutoTest", "true")
        rs += value_item("BoolValue", "ASSkipCollision", "true")
    if REJOINPROBE:
        rs += value_item("BoolValue", "ASRejoinProbe", "true")
        rs += value_item("BoolValue", "ASAutoTest", "true")
        rs += value_item("BoolValue", "ASSkipCollision", "true")
    if SKIPPROBE:
        rs += value_item("BoolValue", "ASSkipProbe", "true")
        rs += value_item("BoolValue", "ASAutoTest", "true")
        rs += value_item("BoolValue", "ASSkipCollision", "true")
    if GATEPROBE:
        rs += value_item("BoolValue", "ASGateProbe", "true")
        rs += value_item("BoolValue", "ASAutoTest", "true")
        rs += value_item("BoolValue", "ASSkipCollision", "true")
    if SHRINEPROBE:
        rs += value_item("BoolValue", "ASShrineProbe", "true")
        rs += value_item("BoolValue", "ASAutoTest", "true")
        rs += value_item("BoolValue", "ASSkipCollision", "true")
    if MONPROBE:
        rs += value_item("BoolValue", "ASMonProbe", "true")
        rs += value_item("StringValue", "ASMonIds", MONIDS)
        rs += value_item("BoolValue", "ASAutoTest", "true")
        rs += value_item("BoolValue", "ASSkipCollision", "true")  # ไม่ต้องรอคำนวณกล่องชนอาคาร (หลายนาที)
    if SACKPROBE:
        rs += value_item("BoolValue", "ASSackProbe", "true")
        rs += value_item("BoolValue", "ASAutoTest", "true")
    if FOGPROBE:
        rs += value_item("BoolValue", "ASFogProbe", "true")
        rs += value_item("BoolValue", "ASAutoTest", "true")
    if BOSSSKILL:
        rs += value_item("BoolValue", "ASBossSkill", "true")
        rs += value_item("BoolValue", "ASAutoTest", "true")
        rs += value_item("BoolValue", "ASSkipCollision", "true")  # ไม่รอคำนวณกล่องชน (หลายนาที)
        if "=" in BOSSSKILL:
            rs += value_item("StringValue", "ASBossOnly", BOSSSKILL.split("=", 1)[1])
    if REALMPROBE:
        rs += value_item("BoolValue", "ASRealmProbe", "true")
        rs += value_item("BoolValue", "ASSiteProbe", "true")  # แมพขนาดจริง (ไม่ใช่แมพเล็กของเทสต์)
        rs += value_item("BoolValue", "ASAutoTest", "true")
        rs += value_item("BoolValue", "ASLobbyTest", "true")
        rs += value_item("StringValue", "ASSiteKinds", "None")  # สคริปต์ siteprobe ไม่ต้องเดินเอง
        _rp = next((a.split("=", 1)[1] for a in sys.argv if a.startswith("--realmprobe=lairs")), None)
        if _rp:
            rs += value_item("StringValue", "ASRealmOnly", _rp)
        elif "--realmprobe=realms" in sys.argv:
            rs += value_item("StringValue", "ASRealmOnly", "realms")
        elif "--realmprobe=portals" in sys.argv:  # ประตูเข้า/ออก 8 แห่ง: จมดิน/เดินได้/ปิดผนึก
            rs += value_item("StringValue", "ASRealmOnly", "portals")
    if BOSSPROBE:
        rs += value_item("BoolValue", "ASBossProbe", "true")
        rs += value_item("BoolValue", "ASAutoTest", "true")
    if SITEPROBE:
        rs += value_item("BoolValue", "ASSiteProbe", "true")
        kinds = next((a.split("=", 1)[1] for a in sys.argv if a.startswith("--sitekinds=")), "")
        if kinds:
            rs += value_item("StringValue", "ASSiteKinds", kinds)
        rs += value_item("BoolValue", "ASAutoTest", "true")
        rs += value_item("BoolValue", "ASLobbyTest", "true")
    if SANDBOX:
        rs += value_item("BoolValue", "ASSandbox", "true")
    if SEED:
        rs += value_item("IntValue", "ASSeed", SEED)

    sss = dir_children(os.path.join(SRC, "ServerScriptService"))
    sps = dir_children(os.path.join(SRC, "StarterPlayer", "StarterPlayerScripts"))
    scs = ""
    sgui = os.path.join(SRC, "StarterGui")
    if os.path.isdir(sgui):
        scs = dir_children(sgui)
    if TEST or SHOTS:
        sss += script_item(os.path.join(TESTS, "ASAutoTestServer.server.lua"))
        sps += script_item(os.path.join(TESTS, "ASAutoTestClient.client.lua"))
    if CLASSPROBE:
        sps += script_item(os.path.join(TESTS, "ASClassProbe.client.lua"))
        sss += script_item(os.path.join(TESTS, "ASClassPassProbe.server.lua"))
    if SKYPROBE:
        sss += script_item(os.path.join(TESTS, "ASSkyProbe.server.lua"))
        sps += script_item(os.path.join(TESTS, "ASSkyProbe.client.lua"))
    if TRIBEBOXPROBE:
        sss += script_item(os.path.join(TESTS, "ASTribeBoxProbe.server.lua"))
        sps += script_item(os.path.join(TESTS, "ASTribeBoxProbe.client.lua"))
    if PROMO:
        sss += script_item(os.path.join(TESTS, "ASPromo2.server.lua" if PROMO2 else "ASPromo.server.lua"))
        sps += script_item(os.path.join(TESTS, "ASPromo.client.lua"))
    if WOLFPROBE:
        sss += script_item(os.path.join(TESTS, "ASWolfProbe.server.lua"))
        sps += script_item(os.path.join(TESTS, "ASWolfProbe.client.lua"))
    if ALTARPROBE:
        sss += script_item(os.path.join(TESTS, "ASAltarProbe.server.lua"))
        sps += script_item(os.path.join(TESTS, "ASAltarProbe.client.lua"))
    if KRPROBE:
        sss += script_item(os.path.join(TESTS, "ASKrProbe.server.lua"))
        sps += script_item(os.path.join(TESTS, "ASKrProbe.client.lua"))
    if SIGNPROBE:
        sss += script_item(os.path.join(TESTS, "ASSignProbe.server.lua"))
        sps += script_item(os.path.join(TESTS, "ASSignProbe.client.lua"))
    if TREEPROBE:
        sss += script_item(os.path.join(TESTS, "ASTreeProbe.server.lua"))
    if TPPROBE:
        sss += script_item(os.path.join(TESTS, "ASTpProbe.server.lua"))
        sps += script_item(os.path.join(TESTS, "ASTpProbe.client.lua"))
    if SIZEPROBE:
        sss += script_item(os.path.join(TESTS, "ASSizeProbe.server.lua"))
        sps += script_item(os.path.join(TESTS, "ASSizeProbe.client.lua"))
    if CRATEPROBE:
        sss += script_item(os.path.join(TESTS, "ASCrateProbe.server.lua"))
        sps += script_item(os.path.join(TESTS, "ASCrateProbe.client.lua"))
    if PROPPROBE:
        sss += script_item(os.path.join(TESTS, "ASPropProbe.server.lua"))
    if UIAUDIT:
        sss += script_item(os.path.join(TESTS, "ASUIAudit.server.lua"))
        sps += script_item(os.path.join(TESTS, "ASUIAudit.client.lua"))
    if UIPROBE:
        sps += script_item(os.path.join(TESTS, "ASUIProbe.client.lua"))
    if ARENAPROBE:
        sss += script_item(os.path.join(TESTS, "ASArenaProbe.server.lua"))
        sps += script_item(os.path.join(TESTS, "ASArenaProbe.client.lua"))
    if GEYSERPROBE:
        sps += script_item(os.path.join(TESTS, "ASGeyserProbe.client.lua"))
    if TRADERPROBE:
        sss += script_item(os.path.join(TESTS, "ASTraderProbe.server.lua"))
        sps += script_item(os.path.join(TESTS, "ASTraderProbe.client.lua"))
    if FISHPROBE:
        sss += script_item(os.path.join(TESTS, "ASFishProbe.server.lua"))
        sps += script_item(os.path.join(TESTS, "ASFishProbe.client.lua"))
    if SWINGPROBE:
        sss += script_item(os.path.join(TESTS, "ASSwingProbe.server.lua"))
        sps += script_item(os.path.join(TESTS, "ASSwingProbe.client.lua"))
    if GRIPPROBE:
        sss += script_item(os.path.join(TESTS, "ASGripProbe.server.lua"))
        sps += script_item(os.path.join(TESTS, "ASGripProbe.client.lua"))
    if ELEPHPROBE:
        sss += script_item(os.path.join(TESTS, "ASElephProbe.server.lua"))
        sps += script_item(os.path.join(TESTS, "ASElephProbe.client.lua"))
    if LIDPROBE:
        sss += script_item(os.path.join(TESTS, "ASLidProbe.server.lua"))
        sps += script_item(os.path.join(TESTS, "ASLidProbe.client.lua"))
    if GAPPROBE:
        sss += script_item(os.path.join(TESTS, "ASGapProbe.server.lua"))
        sps += script_item(os.path.join(TESTS, "ASGapProbe.client.lua"))
    if RAIDPROBE:
        sss += script_item(os.path.join(TESTS, "ASRaidProbe.server.lua"))
    if STORYPROBE:
        sps += script_item(os.path.join(TESTS, "ASStoryProbe.client.lua"))
    if TOOLTIPPROBE:
        sps += script_item(os.path.join(TESTS, "ASTooltipProbe.client.lua"))
    if XMASRUN:
        sss += script_item(os.path.join(TESTS, "ASXmasRun.server.lua"))
        sps += script_item(os.path.join(TESTS, "ASXmasRun.client.lua"))
    if XMASPROBE:
        sss += script_item(os.path.join(TESTS, "ASXmasProbe.server.lua"))
        sps += script_item(os.path.join(TESTS, "ASXmasProbe.client.lua"))
    if TRUNKPROBE:
        sss += script_item(os.path.join(TESTS, "ASTrunkProbe.server.lua"))
    if BREWPROBE:
        sss += script_item(os.path.join(TESTS, "ASBrewProbe.server.lua"))
        sps += script_item(os.path.join(TESTS, "ASBrewProbe.client.lua"))
    if DOWNPROBE:
        sss += script_item(os.path.join(TESTS, "ASDownedProbe.server.lua"))
        sps += script_item(os.path.join(TESTS, "ASDownedProbe.client.lua"))
    if ZONEPROBE:
        sss += script_item(os.path.join(TESTS, "ASZoneProbe.server.lua"))
        sps += script_item(os.path.join(TESTS, "ASZoneProbe.client.lua"))
    if RUNSTATSPROBE:
        sss += script_item(os.path.join(TESTS, "ASRunStatsProbe.server.lua"))
    if STORAGEPROBE:
        sss += script_item(os.path.join(TESTS, "ASStorageProbe.server.lua"))
    if CHESTPROBE:
        sss += script_item(os.path.join(TESTS, "ASChestProbe.server.lua"))
        sps += script_item(os.path.join(TESTS, "ASChestProbe.client.lua"))
        sss += script_item(os.path.join(TESTS, "ASPetProbe.server.lua"))
        sps += script_item(os.path.join(TESTS, "ASPetProbe.client.lua"))
    if SKILLPROBE:
        sss += script_item(os.path.join(TESTS, "ASSkillProbe.server.lua"))
        sps += script_item(os.path.join(TESTS, "ASSkillProbe.client.lua"))
    if HAMMERPROBE:
        sss += script_item(os.path.join(TESTS, "ASHammerProbe.server.lua"))
        sps += script_item(os.path.join(TESTS, "ASHammerProbe.client.lua"))
    if MEDPROBE:
        sss += script_item(os.path.join(TESTS, "ASMedProbe.server.lua"))
        sps += script_item(os.path.join(TESTS, "ASMedProbe.client.lua"))
        sps += script_item(os.path.join(TESTS, "ASNotifyProbe.client.lua"))
        sss += script_item(os.path.join(TESTS, "ASWildProbe.server.lua"))
        sss += script_item(os.path.join(TESTS, "ASShopProbe.server.lua"))
        sps += script_item(os.path.join(TESTS, "ASShopProbe.client.lua"))
    if STORETOOLPROBE:
        sss += script_item(os.path.join(TESTS, "ASStoreToolProbe.server.lua"))
        sps += script_item(os.path.join(TESTS, "ASStoreToolProbe.client.lua"))
    if PERFPROBE:
        sss += script_item(os.path.join(TESTS, "ASPerfProbe.server.lua"))
        sps += script_item(os.path.join(TESTS, "ASPerfProbe.client.lua"))
    if KRGATEPROBE:
        sss += script_item(os.path.join(TESTS, "ASKrGateProbe.server.lua"))
        sps += script_item(os.path.join(TESTS, "ASKrGateProbe.client.lua"))
    if STRUCTUPPROBE:
        sss += script_item(os.path.join(TESTS, "ASStructUpProbe.server.lua"))
        sps += script_item(os.path.join(TESTS, "ASStructUpProbe.client.lua"))
    if ARMORPROBE:
        sss += script_item(os.path.join(TESTS, "ASArmorProbe.server.lua"))
        sps += script_item(os.path.join(TESTS, "ASArmorProbe.client.lua"))
    if PADPROBE:
        sps += script_item(os.path.join(TESTS, "ASPadProbe.client.lua"))
    if WALLPROBE:
        sss += script_item(os.path.join(TESTS, "ASWallProbe.server.lua"))
        sps += script_item(os.path.join(TESTS, "ASWallProbe.client.lua"))
    if ESCAPEPROBE:
        sss += script_item(os.path.join(TESTS, "ASEscapeProbe.server.lua"))
        sps += script_item(os.path.join(TESTS, "ASEscapeProbe.client.lua"))
    if TOTEMPROBE:
        sss += script_item(os.path.join(TESTS, "ASTotemProbe.server.lua"))
        sps += script_item(os.path.join(TESTS, "ASTotemProbe.client.lua"))
    if TRIBEPROBE:
        sss += script_item(os.path.join(TESTS, "ASTribeProbe.server.lua"))
        sps += script_item(os.path.join(TESTS, "ASTribeProbe.client.lua"))
    if HITFXPROBE:
        sss += script_item(os.path.join(TESTS, "ASHitFxProbe.server.lua"))
        sps += script_item(os.path.join(TESTS, "ASHitFxProbe.client.lua"))
    if VMAPPROBE:
        sss += script_item(os.path.join(TESTS, "ASVillageMapProbe.server.lua"))
        sps += script_item(os.path.join(TESTS, "ASVillageMapProbe.client.lua"))
    if WATERPROBE:
        sss += script_item(os.path.join(TESTS, "ASWaterProbe.server.lua"))
        sps += script_item(os.path.join(TESTS, "ASWaterProbe.client.lua"))
    if ASSETPROBE:
        sps += script_item(os.path.join(TESTS, "ASAssetProbe.client.lua"))
    if COOKPROBE:
        sss += script_item(os.path.join(TESTS, "ASCookProbe.server.lua"))
        sps += script_item(os.path.join(TESTS, "ASCookProbe.client.lua"))
    if BERRYPROBE:
        sss += script_item(os.path.join(TESTS, "ASBerryProbe.server.lua"))
        sps += script_item(os.path.join(TESTS, "ASBerryProbe.client.lua"))
    if REJOINPROBE:
        sss += script_item(os.path.join(TESTS, "ASRejoinProbe.server.lua"))
    if SKIPPROBE:
        sss += script_item(os.path.join(TESTS, "ASSkipProbe.server.lua"))
        sps += script_item(os.path.join(TESTS, "ASSkipProbe.client.lua"))
    if GATEPROBE:
        sps += script_item(os.path.join(TESTS, "ASGateProbe.client.lua"))
        sss += script_item(os.path.join(TESTS, "ASGateProbe.server.lua"))
    if SHRINEPROBE:
        sps += script_item(os.path.join(TESTS, "ASShrineProbe.client.lua"))
        sss += script_item(os.path.join(TESTS, "ASShrineProbe.server.lua"))
    if MONPROBE:
        sps += script_item(os.path.join(TESTS, "ASMonProbe.client.lua"))
        sss += script_item(os.path.join(TESTS, "ASMonProbe.server.lua"))
    if SACKPROBE:
        sps += script_item(os.path.join(TESTS, "ASSackProbe.client.lua"))
        sss += script_item(os.path.join(TESTS, "ASSackProbe.server.lua"))
    if FOGPROBE:
        sps += script_item(os.path.join(TESTS, "ASFogProbe.client.lua"))
        sss += script_item(os.path.join(TESTS, "ASFogProbe.server.lua"))
    if BOSSSKILL:
        sps += script_item(os.path.join(TESTS, "ASBossSkill.client.lua"))
        sss += script_item(os.path.join(TESTS, "ASBossSkill.server.lua"))
    if REALMPROBE:
        sps += script_item(os.path.join(TESTS, "ASRealmProbe.client.lua"))
        sss += script_item(os.path.join(TESTS, "ASRealmProbe.server.lua"))
    if BOSSPROBE:
        sps += script_item(os.path.join(TESTS, "ASBossProbe.client.lua"))
        sss += script_item(os.path.join(TESTS, "ASBossProbe.server.lua"))
    if SITEPROBE:
        sps += script_item(os.path.join(TESTS, "ASSiteProbe.client.lua"))
        sss += script_item(os.path.join(TESTS, "ASSiteProbe.server.lua"))
    if LOOTPROBE:
        sps += script_item(os.path.join(TESTS, "ASLootProbe.client.lua"))
        sss += script_item(os.path.join(TESTS, "ASLootProbe.server.lua"))
    if BREAKPROBE:
        sps += script_item(os.path.join(TESTS, "ASBreakProbe.client.lua"))
        sss += script_item(os.path.join(TESTS, "ASBreakProbe.server.lua"))
    if TOOLSPAM:
        sps += script_item(os.path.join(TESTS, "ASToolSpam.client.lua"))
        sss += script_item(os.path.join(TESTS, "ASToolSpam.server.lua"))
    if DROPPROBE:
        sps += script_item(os.path.join(TESTS, "ASDropProbe.client.lua"))
        sss += script_item(os.path.join(TESTS, "ASDropProbe.server.lua"))
        if "--dropprobe=drag" in sys.argv:
            sps += script_item(os.path.join(TESTS, "ASDragProbe.client.lua"))
            sss += script_item(os.path.join(TESTS, "ASDragProbe.server.lua"))
    if CAMPPROBE:
        sps += script_item(os.path.join(TESTS, "ASCampProbe.client.lua"))
    if SUMMARYPROBE:
        sps += script_item(os.path.join(TESTS, "ASSummaryProbe.client.lua"))
        sss += script_item(os.path.join(TESTS, "ASSummaryProbe.server.lua"))
    if BIOMEPROBE:
        sps += script_item(os.path.join(TESTS, "ASBiomeProbe.client.lua"))
        sss += script_item(os.path.join(TESTS, "ASBiomeProbe.server.lua"))
    if WEATHERPROBE:
        sps += script_item(os.path.join(TESTS, "ASWeatherProbe.client.lua"))
        sss += script_item(os.path.join(TESTS, "ASWeatherProbe.server.lua"))
    if BONUSPROBE:
        sps += script_item(os.path.join(TESTS, "ASBonusProbe.client.lua"))
        sss += script_item(os.path.join(TESTS, "ASBonusProbe.server.lua"))
    if TAGPROBE:
        sps += script_item(os.path.join(TESTS, "ASTagProbe.client.lua"))
        sss += script_item(os.path.join(TESTS, "ASTagProbe.server.lua"))
    if LOBBYPROBE:
        sps += script_item(os.path.join(TESTS, "ASLobbyProbe.client.lua"))
        sss += script_item(os.path.join(TESTS, "ASWeaponProbe.server.lua"))

    ss = item("Folder", "LobbyArt", model_items("LobbyArt"))  # ฉากล็อบบี้ป่าโบราณ (tools/lobby_art.py)
    ss += item("Folder", "WorldArt", model_items("WorldArt"))  # วิหารโบราณ 4 ธาตุ (tools/world_art.py)
    if MAPSHOT:
        ss += value_item("BoolValue", "ASMapShot", "true")
    if ANIMALSHOT:
        ss += value_item("BoolValue", "ASAnimalShot", "true")
        rs += value_item("BoolValue", "ASSkipCollision", "true")  # ถ่ายรูปสัตว์ไม่ต้องรอคำนวณกล่องชน (หลายนาที)
    if FETCH:
        ss += value_item("StringValue", "ASFetch", FETCH)
    if PROBE:
        ss += value_item("BoolValue", "ASProbe", "true")

    workspace_props = (
        '<bool name="StreamingEnabled">true</bool>'
        '<int name="StreamingMinRadius">192</int>'
        '<int name="StreamingTargetRadius">900</int>'
        '<float name="Gravity">196.2</float>'
    )
    lighting_props = (
        '<token name="Technology">4</token>'  # Future
        '<float name="Brightness">2.4</float>'
        '<float name="EnvironmentDiffuseScale">1</float>'
        '<float name="EnvironmentSpecularScale">1</float>'
        '<bool name="GlobalShadows">true</bool>'
        '<float name="ShadowSoftness">0.18</float>'
        '<float name="ClockTime">8.5</float>'
        '<float name="GeographicLatitude">23</float>'
    )

    body = ""
    body += item("Workspace", "Workspace", extra_props=workspace_props)
    body += item("Lighting", "Lighting", extra_props=lighting_props)
    body += item("ReplicatedStorage", "ReplicatedStorage", rs)
    body += item("ServerScriptService", "ServerScriptService", sss)
    body += item("ServerStorage", "ServerStorage", ss)
    body += item("StarterGui", "StarterGui", scs, extra_props='<bool name="ResetPlayerGuiOnSpawn">false</bool>')
    body += item(
        "StarterPlayer",
        "StarterPlayer",
        item("StarterPlayerScripts", "StarterPlayerScripts", sps)
        + item("StarterCharacterScripts", "StarterCharacterScripts", dir_children(os.path.join(SRC, "StarterPlayer", "StarterCharacterScripts"))),
        extra_props='<float name="CharacterWalkSpeed">18</float><float name="CameraMaxZoomDistance">90</float>',
    )

    xml = (
        '<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" '
        'xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" '
        'xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">\n'
        "<External>null</External><External>nil</External>\n" + body
        + (("<SharedStrings>" + "".join(SHARED.values()) + "</SharedStrings>\n") if SHARED else "")
        + "</roblox>\n"
    )
    os.makedirs(OUT_DIR, exist_ok=True)
    with open(OUT, "w", encoding="utf-8", newline="\n") as f:
        f.write(xml)
    print("Built:", OUT, f"({len(xml) // 1024} KB)")


if __name__ == "__main__":
    sys.exit(main())
