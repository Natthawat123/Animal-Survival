--[[
	Remotes — สร้าง/หา RemoteEvent ทั้งหมดของเกม
	Server: Remotes.Init() ครั้งเดียว   ทั้งสองฝั่ง: Remotes.Get("Attack")
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Remotes = {}

Remotes.Events = {
	-- client -> server
	"Attack", -- (aimDirection: Vector3)
	"Craft", -- (recipeId, count?) count 1-20 (server ตรวจ/จำกัดเอง)
	"PlaceStructure", -- (kitId, cframe)
	"MoveStructure", -- (structure, cframe) ค้อนช่าง: ย้ายสิ่งก่อสร้าง
	"Demolish", -- (structure) ค้อนช่าง: รื้อ (คืนวัตถุดิบครึ่งหนึ่ง)
	"UseSkill", -- (aimPos?) สกิลกดของคลาส (SkillService)
	"UseItem", -- (itemId)  กิน/ใช้ยา
	"ChooseClass", -- (classId)
	"BuyClass", -- (classId)
	"BuyKit", -- (kitId) ร้านในล็อบบี้
	"RerollStock", -- () สุ่มสต็อกร้านคลาสใหม่ (Ruby)
	"SkipClassLevel", -- (classId) จ่าย Ruby ข้ามเลเวล
	"ClaimDaily", -- () หม้อรางวัลประจำวัน
	"Trade", -- (offerId) พ่อค้าเร่
	"Brew", -- s->c ("Open", potPos) เปิดหน้าต่างปรุงยา · c->s ("Brew", potionId) ปรุงยา 1 ขวด (BrewService)
	"KrathongTrade", -- (offerId) ร้านงานวัดในมิติลอยกระทง (จ่ายด้วยกระทง)
	"Ping", -- เทสต์
	"DropItem", -- (itemId, count) ทิ้งของจากกระสอบลงพื้น
	"Storage", -- c->s (action "Put"/"Take"/"PutAll"/"TakeAll", box, itemId?, count?) · s->c ("Open", box) กล่องเก็บของ (StorageService)
	"DropHeld", -- () [Backspace] ทิ้งของที่ถืออยู่ในมือ (อาวุธ/เครื่องมือ/สิ่งปลูกสร้าง/ยา · ถือกระสอบ = ทิ้งของชิ้นล่าสุดในกระสอบ)
	"PickupDrop", -- (dropModel) เก็บของบนพื้น (คลิกตอนถือกระสอบ)
	"DragDrop", -- (dropModel, on) จับ/ปล่อยของบนพื้น (ลากแบบ 99 Nights · DropService)
	"ThrowFuel", -- () ถือกระสอบคลิกกองไฟ: โยนเชื้อเพลิง/เนื้อดิบเข้าไป
	"ThrowGrind", -- () ถือกระสอบคลิกเครื่องย่อย: โยนวัตถุดิบลงช่องบด
	"PickBerry", -- (source, berryPart, "Sack"/"Eat") ชี้ลูกเบอร์รี่บนต้น/แปลงแล้วเก็บ
	"PadSize", -- (padIndex, n) หัวหน้าแท่นเลือกจำนวนคน 1-8
	"LeavePad", -- () กดออกจากกลุ่มแท่น (ขึ้นแท่นแล้วเดินออกเองไม่ได้)
	"LeaveRun", -- () คนที่ตายแล้ว (ดูเพื่อน) กดกลับล็อบบี้
	"EscapeVote", -- c->s (voteId, yes) โหวตออกประตูกลับบ้านหลัง 99 คืน · s->c payload โหวต (EscapeService)
	"SaveSettings", -- (table) การตั้งค่าเสียง/กราฟิก/ปุ่ม
	"TutorialDone", -- () ดูหน้าสอนเล่นจบแล้ว
	"SummaryOK", -- c->s กด OK ที่หน้าสรุปจบรอบ -> ส่งกลับล็อบบี้ (DirectorService:AwaitSummary)
	"GuideAction", -- c->s ("skip" | "restart" | "hint", key) ภารกิจนำทางผู้เล่นใหม่ (GuideService)
	"ClaimQuest", -- (scope "Daily"/"Weekly", index) รับรางวัลภารกิจ (QuestService)
	"ClaimAchievement", -- (achId) รับ Ruby จากความสำเร็จ (หน้า "ป้าย")
	"ClaimSeason", -- (track "Free"/"Prem"/"All", tier) รับรางวัล Season Pass
	"EquipCosmetic", -- (kind "Title"/"Color", id) ใส่ฉายา/สีฉายา ("" = ถอด)
	"TeamPing", -- c->s (position, target?) ปิงจุดที่เล็ง · s->c ({ From, Name, Position, Kind, Target })
	"Waypoint", -- c->s ("Set", pos) / ("Clear") หมุดแผนที่ · s->c ("Set", userId, name, pos) / ("Clear", userId) หมุดของเพื่อน (PingService)
	"RejoinAnswer", -- (accept: boolean) ตอบคำถาม "กลับเข้ารอบเดิม?"
	"GiftTarget", -- (userId | nil) เลือกเพื่อนที่จะซื้อ Ruby เป็นของขวัญให้ (ก่อนกดซื้อแพ็ก)
	"UseReviveToken", -- () ใช้ตั๋วคืนชีพตอนล้ม
	"WorldAction", -- (action, a, b) ห้องโลก: Open(password,size) / Delete / Join(hostId,password) / Leave / Start (WorldService)
	"WipeSkip", -- () ทีมล้มหมด: ไม่ชุบ กลับล็อบบี้ (ทุกคนในทีมกดครบ = จบทันที ไม่ต้องรอ 30 วิ)
	"ReviveAllMode", -- (on: boolean) ทีมล้มหมด: ซื้อคืนชีพแบบ "ชุบทั้งทีม" (ซื้อแต่ละครั้ง = ชุบคนถัดไป)
	"PadResume", -- (padIndex, on) หัวหน้าแท่น (มี Save Run) เลือกเล่นต่อจากเซฟ
	"Fish", -- c->s ("Cast", waterPos) / ("Reel") / ("Cancel") · s->c ("Bite") / ("Caught", n) / ("Escape") / ("Early") เบ็ดตกปลา (FishingService)
	"Teleporter", -- c->s ("Go", fromId, toId) วาร์ปไปหินวาร์ปอื่น · s->c ("Menu", fromId) เปิดหน้าต่างเลือกปลายทาง (TeleporterService)
	-- server -> client
	"Notify", -- (text, kind)
	"GroupJoin", -- s->c (groupId) เด้งหน้าต่างเข้าชุมชนก่อนรับหม้อรางวัล · c->s (statusName) กดเข้าแล้ว -> รับรางวัลต่อ
	"Inventory", -- (table)
	"Cinematic", -- (kind, data)
	"Dismount", -- ลงจากหลังสัตว์ที่ขี่อยู่ (MountService)
	"HitFx", -- (kind, data)
	"Profile", -- (profile table)
	"RejoinOffer", -- ({ Left = วินาทีที่เหลือ, Local = bool }) มีรอบเดิมให้กลับเข้า
	"WorldEvent", -- (kind, data) เหตุการณ์กลางวัน/วิหารโบราณ (EventService, SanctumService)
}
Remotes.Functions = {
	"GetProfile",
	"GetShopInfo", -- () -> { Passes = { [id] = true }, Packs = Config.DiamondPacks ... }
	"DevCmd", -- (action, a, b) เครื่องมือนักพัฒนา (DevService)
	"RedeemCode", -- (code) -> { Ok, Text } แลกโค้ดรางวัล (QuestService)
}

local folder

function Remotes.Init()
	assert(RunService:IsServer(), "Remotes.Init must be called from the server")
	folder = ReplicatedStorage:FindFirstChild("Remotes")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "Remotes"
		folder.Parent = ReplicatedStorage
	end
	for _, name in ipairs(Remotes.Events) do
		if not folder:FindFirstChild(name) then
			local r = Instance.new("RemoteEvent")
			r.Name = name
			r.Parent = folder
		end
	end
	for _, name in ipairs(Remotes.Functions) do
		if not folder:FindFirstChild(name) then
			local r = Instance.new("RemoteFunction")
			r.Name = name
			r.Parent = folder
		end
	end
	return folder
end

function Remotes.Get(name)
	if not folder then
		folder = ReplicatedStorage:WaitForChild("Remotes")
	end
	return folder:WaitForChild(name)
end

return Remotes
