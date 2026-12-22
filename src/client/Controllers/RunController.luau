--!strict
-- Run'a özel ekranlar. Kişi 3'ün tasarımı assets/UI/RunGui altındaysa o kullanılır, yoksa yer
-- tutucu (Util/UiBuild, docs/UI-sozlesmesi.md). Sözleşme:
--
--   RunGui > BossFrame > BossNameLabel, BossBarFrame > BossFillFrame (+ isteğe bağlı BossHealthLabel)
--            ReplicatedStorage "BossId" / "BossHealth" (0..1) / "BossHP" / "BossMaxHP" niteliklerinden; boss yoksa gizli.
--   RunGui > ResultFrame > ResultTitleLabel, ResultStatsLabel, ReturnLabel, ReturnButton
--            Remotes.RunEnded ile gelen özet (Types.RunSummary); lobiye dönüşe geri sayar.
--            ReturnButton: beklemeden lobiye dön (basılmazsa süre bitince otomatik).
--            İsteğe bağlı ResultReviveButton: takım düşünce açılan yenilgi ekranında (özet Pending)
--            diril ve run'a devam et; şablonda yoksa ReturnButton kopyalanır, ikisi yan yana durur.
--   RunGui > SpectateFrame > DeadLabel, WatchingLabel, PrevButton, NextButton, ReviveButton
--            Oyuncunun "OutOfRun" niteliği true iken: kamera yaşayan bir takım arkadaşını izler.
--            ReviveButton: diriltme taşı varsa "Diril (N taş)", yoksa "Diriltme taşı al" (satın alma
--            penceresini sunucu açar; alınan taş hemen kullanılır).
--
-- Sersemleme: sunucu sersemleyen karakterin "StunEndsAt" niteliğine bitişi (sunucu saati) yazar.
-- Sersemleyen her oyuncunun başında "SERSEMLEDİ" işareti çıkar (takım arkadaşları da görür);
-- oyuncu kendisi sersemleyince ekranda kalan süreyle yazı. İsteğe bağlı şablon parçası: "StunLabel".
--
-- Varış: karakter doğunca ya da sunucu onu taşıyınca (karakterin "SwarmArrive" niteliği) ayağının
-- altındaki zemin akışla yüklenene kadar karakter yerinde sabit tutulur; yoksa telefonda zemin
-- gelmeden karakter zeminden geçip aşağı (lobiye) düşüyordu.
--
-- Hasar hissi: yerel karakterin canı düşünce (run'da) ekran kısa bir an kızarır ve kamera hafifçe
-- yana yatar. Roblox'un kendi hasar kızarması (CoreGui Health) sadece büyük darbelerde çıkıyordu;
-- kapatılır, her darbede bizimki çıkar (can çubuğu HUD'da).
--
-- Değerler sadece gösterilir; hepsi sunucuda hesaplanır.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local Chests = require(ReplicatedStorage.Shared.Progression.Chests)
local Difficulty = require(ReplicatedStorage.Shared.Progression.Difficulty)
local Maps = require(ReplicatedStorage.Shared.Progression.Maps)
local Text = require(ReplicatedStorage.Shared.Localization.Text)
local Sfx = require(script.Parent.Parent.Util.Sfx)
local UiBuild = require(script.Parent.Parent.Util.UiBuild)

local make, label, button = UiBuild.make, UiBuild.label, UiBuild.button

local RunController = {}

local localPlayer = Players.LocalPlayer :: Player
local gui: ScreenGui
local bossFrame: GuiObject
local bossName: TextLabel
local bossFill: GuiObject
local bossHealthLabel: TextLabel
local resultFrame: GuiObject
local resultTitle: TextLabel
local resultStats: TextLabel
local returnLabel: TextLabel
local returnButton: GuiButton
local resultReviveButton: GuiButton
local returnLayout: { Position: UDim2, Size: UDim2 }
local returning = false
local rewardGoldLabel: TextLabel? = nil
local grayEffect: ColorCorrectionEffect
local resultToken = 0
local lastSummary: { [string]: any }? = nil
local spectateFrame: GuiObject
local watchingLabel: TextLabel
local reviveButton: GuiButton
local watched: Player? = nil
local watchConnection: RBXScriptConnection? = nil

-- İzleme ---------------------------------------------------------------------------------
-- Ölüp izleyici olan (Endless Night portalından çıkan izlemez: sonuç ekranındadır).
local function isOut(): boolean
	return localPlayer:GetAttribute("OutOfRun") == true and localPlayer:GetAttribute("Escaped") ~= true
end

-- İzlenebilecekler: run'da olan (OutOfRun değil) ve karakteri canlı diğer oyuncular.
local function candidates(): { Player }
	local list = {}
	for _, player in Players:GetPlayers() do
		local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if player ~= localPlayer and player:GetAttribute("OutOfRun") ~= true and humanoid and humanoid.Health > 0 then
			table.insert(list, player)
		end
	end
	table.sort(list, function(a, b)
		return a.UserId < b.UserId
	end)
	return list
end

local watch: (step: number) -> ()

watch = function(step: number)
	if watchConnection then
		watchConnection:Disconnect()
		watchConnection = nil
	end
	local list = candidates()
	local camera = workspace.CurrentCamera
	if #list == 0 then
		watched = nil
		watchingLabel.Text = Text.Get("UI.Spectate.NoOne")
		return
	end
	local index = (watched and table.find(list, watched)) or 0
	index = ((index - 1 + step) % #list) + 1
	local target = list[index]
	watched = target
	local humanoid = (target.Character :: Model):FindFirstChildOfClass("Humanoid") :: Humanoid
	camera.CameraSubject = humanoid
	watchingLabel.Text = Text.Format("UI.Spectate.Watching", target.DisplayName)
	-- İzlenen ölürse sıradakine geç.
	watchConnection = humanoid.Died:Connect(function()
		if isOut() then
			watch(1)
		end
	end)
end

local function updateSpectate()
	local out = isOut() and gui.Enabled
	-- Ölünce ekran griye döner (sadece bu istemcide).
	grayEffect.Enabled = out
	spectateFrame.Visible = out and not resultFrame.Visible
	if out then
		watch(0)
	else
		if watchConnection then
			watchConnection:Disconnect()
			watchConnection = nil
		end
		watched = nil
		local humanoid = localPlayer.Character and localPlayer.Character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			local camera = workspace.CurrentCamera
			camera.CameraSubject = humanoid
		end
	end
end

local function difficultyName(id: any): string
	local mode = if type(id) == "string" then Difficulty.Get(id) else nil
	return if mode then Text.Get(mode.NameKey) else "?"
end

local function formatTime(seconds: number): string
	local total = math.floor(seconds)
	return string.format("%d:%02d", total // 60, total % 60)
end

local REGEN_TEXT: { [string]: string } = {
	Fast = "UI.Boss.RegenFast",
	Normal = "UI.Boss.Regen",
	Paused = "UI.Boss.RegenPaused",
	Off = "UI.Boss.RegenOff",
	Invulnerable = "UI.Boss.Invulnerable",
}
local REGEN_COLOR: { [string]: Color3 } = {
	Fast = Color3.fromRGB(90, 220, 110),
	Normal = Color3.fromRGB(170, 200, 90),
	Invulnerable = Color3.fromRGB(200, 200, 210),
}
local bossFillColor: Color3

-- 12345 -> "12,345"
local function groupDigits(value: number): string
	local text = tostring(math.max(math.floor(value), 0))
	local out = string.reverse((string.gsub(string.reverse(text), "(%d%d%d)", "%1,")))
	return if string.sub(out, 1, 1) == "," then string.sub(out, 2) else out
end

local function updateBoss()
	local bossId = ReplicatedStorage:GetAttribute("BossId")
	local config = type(bossId) == "string" and Config.Bosses[bossId]
	if not config then
		bossFrame.Visible = false
		return
	end
	local health = ReplicatedStorage:GetAttribute("BossHealth")
	local ratio = if type(health) == "number" then math.clamp(health, 0, 1) else 1
	-- Can yenileyen boss: durum adın yanında, can çubuğunun rengi de duruma göre (yer tutucu, Kişi 3 çizer).
	local regen = ReplicatedStorage:GetAttribute("BossRegen")
	local regenKey = type(regen) == "string" and REGEN_TEXT[regen]
	bossName.Text = if regenKey
		then `{Text.Get(config.DisplayNameKey)} · {Text.Get(regenKey)}`
		else Text.Get(config.DisplayNameKey)
	bossFill.BackgroundColor3 = if type(regen) == "string" and REGEN_COLOR[regen]
		then REGEN_COLOR[regen]
		else bossFillColor
	bossFill.Size = UDim2.fromScale(ratio, 1)
	-- Can sayısı barın üstünde: "8,432 / 12,000", hasar yedikçe azalır.
	local hp = ReplicatedStorage:GetAttribute("BossHP")
	local maxHp = ReplicatedStorage:GetAttribute("BossMaxHP")
	if type(hp) == "number" and type(maxHp) == "number" and maxHp > 0 then
		bossHealthLabel.Text = `{groupDigits(hp)} / {groupDigits(maxHp)}`
		bossHealthLabel.Visible = true
	else
		bossHealthLabel.Visible = false
	end
	bossFrame.Visible = true
end

local function updateRole()
	gui.Enabled = ReplicatedStorage:GetAttribute("ServerRole") == "Run"
	if not gui.Enabled then
		resultFrame.Visible = false
	end
end

-- Sonuç ekranının yazıları (dil değişince de yeniden yazılır).
local function writeResult(summary: any)
	-- Complete: yeni oyuncu rehberinin kısa ilk run'ı süresinde bitti (başarı sayılır).
	-- Endless Night: Escaped (portaldan çıktı) ve Fallen (düştü) de zaferden sonra gelir.
	local victory = summary.Result ~= "Defeat"
	local titles: { [string]: string } = {
		Complete = "UI.Run.Complete",
		Victory = "UI.Run.Victory",
		Escaped = "UI.Run.Escaped",
		Fallen = "UI.Run.Fallen",
	}
	resultTitle.Text = Text.Get(titles[summary.Result] or "UI.Run.Defeat")
	resultTitle.TextColor3 = if victory then Color3.fromRGB(255, 215, 90) else Color3.fromRGB(230, 90, 90)
	local lines = {
		Text.Format("UI.Run.Difficulty", difficultyName(summary.Difficulty)),
		Text.Format("UI.Run.Map", Text.Get(Maps.Resolve(summary.Map).NameKey)),
		Text.Format("UI.Run.Time", formatTime(tonumber(summary.Time) or 0)),
		Text.Format("UI.Run.Kills", tonumber(summary.Kills) or 0),
		Text.Format("UI.Run.Level", tonumber(summary.Level) or 1),
		Text.Format("UI.Run.Gold", tonumber(summary.Gold) or 0),
	}
	if type(summary.EndlessWave) == "number" then
		table.insert(lines, 2, Text.Format("UI.Run.Endless", summary.EndlessWave, tonumber(summary.Multiplier) or 1))
	end
	if type(summary.Chests) == "table" then
		local parts = {}
		for _, id in Chests.Order() do
			local count = tonumber(summary.Chests[id])
			if count and count > 0 then
				table.insert(parts, `{count} {Text.Get("Rarity." .. Config.Chests.Types[id].Rarity)}`)
			end
		end
		table.insert(lines, Text.Format("UI.Run.Chests", if #parts > 0 then table.concat(parts, ", ") else "0"))
	end
	if type(summary.Unlocked) == "string" then
		table.insert(lines, Text.Format("UI.Run.Unlocked", difficultyName(summary.Unlocked)))
	end
	resultStats.Text = table.concat(lines, "\n")
	if rewardGoldLabel then
		rewardGoldLabel.Text = `+{tonumber(summary.Gold) or 0}`
	end
end

-- Yenilgi ekranında (özet Pending) "Lobiye dön" ile "Diril" yan yana; normal sonuçta sadece dönüş.
local function layoutResultButtons(pending: boolean)
	resultReviveButton.Visible = pending
	if not pending then
		returnButton.Position = returnLayout.Position
		returnButton.Size = returnLayout.Size
		return
	end
	local width = returnLayout.Size.X
	local half = UDim.new(width.Scale / 2, width.Offset / 2 - 4)
	local quarter = UDim.new(width.Scale / 4, width.Offset / 4 + 2)
	local y = returnLayout.Position.Y
	returnButton.Size = UDim2.new(half, returnLayout.Size.Y)
	returnButton.Position = UDim2.new(returnLayout.Position.X - quarter, y)
	resultReviveButton.Size = returnButton.Size
	resultReviveButton.Position = UDim2.new(returnLayout.Position.X + quarter, y)
end

-- Yenilgi ekranının kalan süresi (sunucu "DefeatAt" ya da satın alma sürerken "DefeatHeld").
local function writeDefeatCountdown()
	local held = ReplicatedStorage:GetAttribute("DefeatHeld")
	local defeatAt = ReplicatedStorage:GetAttribute("DefeatAt")
	if returning then
		returnLabel.Text = Text.Get("UI.Run.ReturningNow")
	elseif type(held) == "number" then
		returnLabel.Text = Text.Format("UI.Run.ReturningHeld", held)
	elseif type(defeatAt) == "number" then
		returnLabel.Text =
			Text.Format("UI.Run.Returning", math.max(0, math.ceil(defeatAt - workspace:GetServerTimeNow())))
	end
end

local function showResult(summary: any)
	if type(summary) ~= "table" then
		return
	end
	-- Yenilgi ekranından sonra gelen kesin özet aynı ekranı günceller (ses tekrar çalmaz).
	local wasShowing = resultFrame.Visible and lastSummary ~= nil and lastSummary.Pending == true
	lastSummary = summary
	if not wasShowing then
		Sfx.Play(if summary.Result == "Defeat" then "Defeat" else "Victory")
	end
	writeResult(summary)
	resultFrame.Visible = true
	bossFrame.Visible = false
	spectateFrame.Visible = false

	resultToken += 1
	local token = resultToken
	local pending = summary.Pending == true
	local remaining = math.max(math.floor(tonumber(summary.ReturnIn) or 0), 0)
	returning = not pending and remaining <= 0 and wasShowing
	returnButton.Visible = not returning
	returnButton.Active = true
	layoutResultButtons(pending)
	task.spawn(function()
		while token == resultToken and (pending or remaining >= 0) do
			if pending then
				writeDefeatCountdown()
				task.wait(0.25)
			else
				returnLabel.Text = if returning
					then Text.Get("UI.Run.ReturningNow")
					else Text.Format("UI.Run.Returning", remaining)
				task.wait(1)
				remaining -= 1
			end
		end
	end)
end

-- Yenilgi ekranındayken biri dirildi: run sürüyor, ekran kapanır (ölüler izlemeye döner).
local function onDefeatResumed()
	if lastSummary == nil or lastSummary.Pending ~= true then
		return
	end
	resultToken += 1
	lastSummary = nil
	resultFrame.Visible = false
	returning = false
	layoutResultButtons(false)
	updateSpectate()
	updateBoss()
end

-- Hasar hissi ------------------------------------------------------------------------------
-- Görsel sabitler (Kişi 3 değiştirebilir).
local HURT_TINT = Color3.fromRGB(255, 110, 110) -- darbe anında ekranın rengi
local HURT_FLASH_TIME = 0.35 -- sn; kızarmanın sönmesi
local HURT_TILT = math.rad(2.5) -- kameranın en fazla yatma açısı
local HURT_TILT_TIME = 0.3 -- sn; yatıp geri dönme süresi
local HURT_MIN_INTERVAL = 0.1 -- sn; daha sık gelen darbeler efekti yeniden başlatmaz

local hurtEffect: ColorCorrectionEffect
local hurtFade: Tween
local tiltStart = -math.huge
local tiltSign = 1
local lastHurtAt = -math.huge

local function inRun(): boolean
	return ReplicatedStorage:GetAttribute("ServerRole") == "Run"
end

local function playHurt()
	local now = os.clock()
	if now - lastHurtAt < HURT_MIN_INTERVAL then
		return
	end
	lastHurtAt = now
	hurtFade:Cancel()
	hurtEffect.TintColor = HURT_TINT
	hurtEffect.Enabled = true
	hurtFade:Play()
	tiltSign = if math.random() < 0.5 then -1 else 1
	tiltStart = now
end

-- Kamera betiği kendi CFrame'ini yazdıktan sonra çalışır; sadece bakış ekseni etrafında döndürür.
local function applyTilt()
	local t = (os.clock() - tiltStart) / HURT_TILT_TIME
	if t >= 1 then
		return
	end
	local camera = workspace.CurrentCamera
	camera.CFrame *= CFrame.Angles(0, 0, tiltSign * HURT_TILT * math.sin(t * math.pi))
end

local function watchHurt(character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if not (humanoid and humanoid:IsA("Humanoid")) then
		return
	end
	local last = humanoid.Health
	humanoid.HealthChanged:Connect(function(health)
		if health < last and (inRun() or localPlayer:GetAttribute("InTraining") == true) then
			playHurt()
		end
		last = health
	end)
end

local function bindHurt()
	hurtEffect = make("ColorCorrectionEffect", {
		Name = "SwarmHurtTint",
		Enabled = false,
	}, Lighting) :: ColorCorrectionEffect
	hurtFade = TweenService:Create(
		hurtEffect,
		TweenInfo.new(HURT_FLASH_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ TintColor = Color3.new(1, 1, 1) }
	)
	hurtFade.Completed:Connect(function(state)
		if state == Enum.PlaybackState.Completed then
			hurtEffect.Enabled = false
		end
	end)
	-- Roblox'un hasar kızarması bizimkiyle üst üste binmesin (SetCore hazır olana kadar denenir).
	task.spawn(function()
		for _ = 1, 10 do
			local ok = pcall(function()
				StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
			end)
			if ok then
				break
			end
			task.wait(1)
		end
	end)
	RunService:BindToRenderStep("SwarmHurtTilt", Enum.RenderPriority.Camera.Value + 1, applyTilt)
	localPlayer.CharacterAdded:Connect(watchHurt)
	if localPlayer.Character then
		task.spawn(watchHurt, localPlayer.Character)
	end
end

-- Sersemleme ------------------------------------------------------------------------------
local STUN_REFRESH = 0.1 -- sn; kalan süre yazısının yenilenme aralığı
local stunLabel: TextLabel
local stunBadges: { [Player]: TextLabel } = {}
local stunToken: { [Player]: number } = {}

local function stunLeft(character: Model): number
	local endsAt = character:GetAttribute("StunEndsAt")
	return if type(endsAt) == "number" then endsAt - workspace:GetServerTimeNow() else 0
end

-- Oyuncu başına bir kez (ilk sersemlemede) yaratılır, sonra sadece açılıp kapanır.
local function stunBadge(player: Player): TextLabel
	local badgeLabel = stunBadges[player]
	if badgeLabel == nil then
		local badge = make("BillboardGui", {
			Name = "SwarmStunBadge",
			Size = UDim2.fromOffset(120, 28),
			StudsOffset = Vector3.new(0, 2.8, 0),
			AlwaysOnTop = true,
			MaxDistance = 150,
			ResetOnSpawn = false,
			Enabled = false,
		}, localPlayer:WaitForChild("PlayerGui")) :: BillboardGui
		local created = label("StunBadgeLabel", badge, {
			Size = UDim2.fromScale(1, 1),
			Text = Text.Get("UI.Stun.Badge"),
			TextColor3 = Color3.fromRGB(255, 220, 70),
			TextStrokeTransparency = 0.2,
		})
		stunBadges[player] = created
		badgeLabel = created
	end
	return badgeLabel
end

local function hideStun(player: Player)
	local badgeLabel = stunBadges[player]
	local badge = badgeLabel and badgeLabel.Parent
	if badge and badge:IsA("BillboardGui") then
		badge.Enabled = false
		badge.Adornee = nil
	end
	if player == localPlayer and stunLabel then
		stunLabel.Visible = false
	end
end

local function watchStun(player: Player)
	local token = (stunToken[player] or 0) + 1
	stunToken[player] = token
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if character == nil or humanoid == nil or stunLeft(character) <= 0 then
		hideStun(player)
		return
	end
	local badge = stunBadge(player).Parent :: BillboardGui
	badge.Adornee = character:FindFirstChild("Head") or character.PrimaryPart
	badge.Enabled = true
	task.spawn(function()
		while stunToken[player] == token do
			local left = stunLeft(character)
			if left <= 0 or player.Character ~= character or humanoid.Health <= 0 then
				break
			end
			if player == localPlayer and stunLabel then
				stunLabel.Text = Text.Format("UI.Stun.Self", string.format("%.1f", left))
				stunLabel.Visible = true
			end
			task.wait(STUN_REFRESH)
		end
		if stunToken[player] == token then
			hideStun(player)
		end
	end)
end

local function trackStun(player: Player)
	local function onCharacter(character: Model)
		character:GetAttributeChangedSignal("StunEndsAt"):Connect(function()
			watchStun(player)
		end)
		watchStun(player)
	end
	if player.Character then
		onCharacter(player.Character)
	end
	player.CharacterAdded:Connect(onCharacter)
end

local SPEC: UiBuild.Spec = {
	BossFrame = "GuiObject",
	["BossFrame/BossNameLabel"] = "TextLabel",
	["BossFrame/BossFillFrame"] = "GuiObject", -- genişliği (Size.X.Scale) 0..1 boss canı
	ResultFrame = "GuiObject",
	["ResultFrame/ResultTitleLabel"] = "TextLabel",
	["ResultFrame/ResultStatsLabel"] = "TextLabel",
	["ResultFrame/ReturnLabel"] = "TextLabel",
	["ResultFrame/ReturnButton"] = "GuiButton",
	SpectateFrame = "GuiObject",
	["SpectateFrame/DeadLabel"] = "TextLabel",
	["SpectateFrame/WatchingLabel"] = "TextLabel",
	["SpectateFrame/PrevButton"] = "GuiButton",
	["SpectateFrame/NextButton"] = "GuiButton",
	["SpectateFrame/ReviveButton"] = "GuiButton",
}

local function placeholder(screen: ScreenGui)
	local boss = make("Frame", {
		Name = "BossFrame",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 70),
		Size = UDim2.new(0.5, 0, 0, 46),
		BackgroundTransparency = 1,
		Visible = false,
	}, screen)
	label("BossNameLabel", boss, { Size = UDim2.new(1, 0, 0, 20) })
	local bar = make("Frame", {
		Name = "BossBarFrame",
		Position = UDim2.fromOffset(0, 24),
		Size = UDim2.new(1, 0, 0, 18),
		BackgroundColor3 = UiBuild.PANEL,
		BorderSizePixel = 0,
	}, boss)
	make("UICorner", { CornerRadius = UDim.new(0, 6) }, bar)
	local fill = make("Frame", {
		Name = "BossFillFrame",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(200, 60, 60),
		BorderSizePixel = 0,
	}, bar)
	make("UICorner", { CornerRadius = UDim.new(0, 6) }, fill)

	local result = make("Frame", {
		Name = "ResultFrame",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(340, 320),
		BackgroundColor3 = UiBuild.PANEL,
		BackgroundTransparency = 0.1,
		BorderSizePixel = 0,
		Visible = false,
	}, screen) :: Frame
	make("UICorner", { CornerRadius = UDim.new(0, 10) }, result)
	UiBuild.fitHeight(result)
	label("ResultTitleLabel", result, {
		Position = UDim2.fromOffset(10, 12),
		Size = UDim2.new(1, -20, 0, 44),
	})
	label("ResultStatsLabel", result, {
		Position = UDim2.fromOffset(20, 64),
		Size = UDim2.new(1, -40, 0, 160),
		Font = Enum.Font.Gotham,
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	UiBuild.button("ReturnButton", result, "", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 1, -86),
		Size = UDim2.fromOffset(180, 34),
	})
	label("ReturnLabel", result, {
		Position = UDim2.new(0, 10, 1, -44),
		Size = UDim2.new(1, -20, 0, 30),
		Font = Enum.Font.Gotham,
		TextColor3 = Color3.fromRGB(190, 190, 205),
	})

	local spectate = make("Frame", {
		Name = "SpectateFrame",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -20),
		Size = UDim2.fromOffset(360, 110),
		BackgroundColor3 = UiBuild.PANEL,
		BackgroundTransparency = 0.2,
		BorderSizePixel = 0,
		Visible = false,
	}, screen) :: Frame
	make("UICorner", { CornerRadius = UDim.new(0, 10) }, spectate)
	UiBuild.fitHeight(spectate)
	label("DeadLabel", spectate, {
		Position = UDim2.fromOffset(10, 6),
		Size = UDim2.new(1, -20, 0, 24),
		TextColor3 = Color3.fromRGB(230, 90, 90),
	})
	label("WatchingLabel", spectate, {
		Position = UDim2.fromOffset(50, 36),
		Size = UDim2.new(1, -100, 0, 26),
		Font = Enum.Font.Gotham,
	})
	button("PrevButton", spectate, "", {
		Position = UDim2.fromOffset(10, 34),
		Size = UDim2.fromOffset(34, 30),
	})
	button("NextButton", spectate, "", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -10, 0, 34),
		Size = UDim2.fromOffset(34, 30),
	})
	button("ReviveButton", spectate, "", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -8),
		Size = UDim2.fromOffset(160, 32),
		BackgroundColor3 = UiBuild.ACCENT,
	})
end

local function bind()
	gui = UiBuild.screen("RunGui", SPEC, placeholder, { Enabled = false, DisplayOrder = 5 })
	UiBuild.bindLayout(gui)
	-- İsteğe bağlı ödül kutusu (Kişi 3 şablonu): "RewardGoldLabel" bu run'da kazanılan altın.
	local rewardGold = UiBuild.find(gui, "RewardGoldLabel")
	rewardGoldLabel = if rewardGold and rewardGold:IsA("TextLabel") then rewardGold else nil
	-- Sersemleme yazısı: şablonda "StunLabel" yoksa ekranın ortasının biraz üstüne yer tutucu.
	local stun = UiBuild.find(gui, "StunLabel")
	stunLabel = if stun and stun:IsA("TextLabel")
		then stun
		else label("StunLabel", gui, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.36),
			Size = UDim2.fromOffset(260, 34),
			TextColor3 = Color3.fromRGB(255, 220, 70),
			TextStrokeTransparency = 0.2,
		})
	stunLabel.Visible = false
	-- Ölüm filtresi: kurulumda bir kez yaratılır, sadece açılıp kapanır.
	grayEffect = make("ColorCorrectionEffect", {
		Name = "SwarmSpectateGray",
		Saturation = -1,
		Contrast = 0.1,
		Brightness = -0.05,
		Enabled = false,
	}, Lighting)
	local get = UiBuild.get
	bossFrame = get(gui, "BossFrame")
	bossName = get(gui, "BossFrame/BossNameLabel")
	bossFill = get(gui, "BossFrame/BossFillFrame")
	bossFillColor = bossFill.BackgroundColor3
	-- Can sayısı: şablonda "BossHealthLabel" yoksa barın ortasına yazı kurulur.
	local healthText = UiBuild.find(bossFrame, "BossHealthLabel")
	bossHealthLabel = if healthText and healthText:IsA("TextLabel")
		then healthText
		else label("BossHealthLabel", bossFill.Parent or bossFrame, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 0.8),
			TextScaled = true,
			TextColor3 = Color3.new(1, 1, 1),
			TextStrokeTransparency = 0.2,
			ZIndex = bossFill.ZIndex + 1,
		})
	bossHealthLabel.Visible = false
	resultFrame = get(gui, "ResultFrame")
	resultTitle = get(gui, "ResultFrame/ResultTitleLabel")
	resultStats = get(gui, "ResultFrame/ResultStatsLabel")
	returnLabel = get(gui, "ResultFrame/ReturnLabel")
	returnButton = get(gui, "ResultFrame/ReturnButton")
	returnLayout = { Position = returnButton.Position, Size = returnButton.Size }
	-- Yenilgi ekranındaki "Diril": şablonda yoksa dönüş düğmesinin kopyası (aynı görünüm).
	local revivePart = UiBuild.find(resultFrame, "ResultReviveButton")
	if revivePart and revivePart:IsA("GuiButton") then
		resultReviveButton = revivePart
	else
		resultReviveButton = returnButton:Clone()
		resultReviveButton.Name = "ResultReviveButton"
		resultReviveButton.BackgroundColor3 = UiBuild.ACCENT
		resultReviveButton.Parent = returnButton.Parent
	end
	resultReviveButton.Visible = false
	spectateFrame = get(gui, "SpectateFrame")
	watchingLabel = get(gui, "SpectateFrame/WatchingLabel")
	reviveButton = get(gui, "SpectateFrame/ReviveButton")
	UiBuild.setTexts(gui, {
		["SpectateFrame/DeadLabel"] = "UI.Spectate.Dead",
		["ResultFrame/ReturnButton"] = "UI.Run.ReturnButton",
		["SpectateFrame/PrevButton"] = "UI.Spectate.Prev",
		["SpectateFrame/NextButton"] = "UI.Spectate.Next",
		RewardTitleLabel = "UI.Run.Reward",
	})
	bossFrame.Visible = false
	resultFrame.Visible = false
	spectateFrame.Visible = false
	local function updateRevive()
		local stones = tonumber(localPlayer:GetAttribute("ReviveStones")) or 0
		local text = if stones > 0 then Text.Format("UI.Spectate.Revive", stones) else Text.Get("UI.Spectate.ReviveBuy")
		for _, target in { reviveButton, resultReviveButton } do
			if target:IsA("TextButton") then
				target.Text = text
			end
		end
	end
	localPlayer:GetAttributeChangedSignal("ReviveStones"):Connect(updateRevive)
	updateRevive()

	-- Herkes düşünce: "Takım düştü! 8 sn içinde dirilmezsen run biter" geri sayımı (sunucu "DefeatAt");
	-- diriltme taşı satın alma penceresi açıkken sayaç durur (sunucu "DefeatHeld" = kalan sn).
	local deadLabel = get(gui, "SpectateFrame/DeadLabel") :: TextLabel
	local countdownToken = 0
	local function updateCountdown()
		countdownToken += 1
		local token = countdownToken
		local defeatAt = ReplicatedStorage:GetAttribute("DefeatAt")
		local held = ReplicatedStorage:GetAttribute("DefeatHeld")
		if type(held) == "number" then
			deadLabel.Text = Text.Format("UI.Spectate.CountdownHeld", held)
			return
		end
		if type(defeatAt) ~= "number" then
			deadLabel.Text = Text.Get("UI.Spectate.Dead")
			return
		end
		task.spawn(function()
			while token == countdownToken do
				local left = math.max(0, math.ceil(defeatAt - workspace:GetServerTimeNow()))
				deadLabel.Text = Text.Format("UI.Spectate.Countdown", left)
				task.wait(0.25)
			end
		end)
	end
	ReplicatedStorage:GetAttributeChangedSignal("DefeatAt"):Connect(updateCountdown)
	ReplicatedStorage:GetAttributeChangedSignal("DefeatHeld"):Connect(updateCountdown)
	ReplicatedStorage:GetAttributeChangedSignal("DefeatResumed"):Connect(onDefeatResumed)
	updateCountdown()
	Text.OnChanged(function()
		updateRevive()
		updateCountdown()
	end)
	local prevButton = get(gui, "SpectateFrame/PrevButton") :: GuiButton
	local nextButton = get(gui, "SpectateFrame/NextButton") :: GuiButton
	prevButton.Activated:Connect(function()
		watch(-1)
	end)
	nextButton.Activated:Connect(function()
		watch(1)
	end)
	returnButton.Activated:Connect(function()
		if returning or not resultFrame.Visible then
			return
		end
		returning = true
		returnButton.Visible = false
		returnLabel.Text = Text.Get("UI.Run.ReturningNow")
		Remotes.ReturnToLobby:FireServer()
	end)
	reviveButton.Activated:Connect(function()
		Remotes.ReviveRequest:FireServer()
	end)
	resultReviveButton.Activated:Connect(function()
		if resultFrame.Visible and lastSummary and lastSummary.Pending == true then
			Remotes.ReviveRequest:FireServer()
		end
	end)
end

-- Test için: ekranların görünen hali.
function RunController.GetState(_self: typeof(RunController)): { [string]: any }
	return {
		Enabled = gui.Enabled,
		BossVisible = bossFrame.Visible,
		BossName = bossName.Text,
		BossFill = bossFill.Size.X.Scale,
		BossHealthText = bossHealthLabel.Text,
		ResultVisible = resultFrame.Visible,
		ResultTitle = resultTitle.Text,
		ResultStats = resultStats.Text,
		SpectateVisible = spectateFrame.Visible,
		Watching = watchingLabel.Text,
		ReviveVisible = reviveButton.Visible,
		ReviveText = if reviveButton:IsA("TextButton") then reviveButton.Text else "",
		ResultReviveVisible = resultReviveButton.Visible,
		HurtTint = hurtEffect.Enabled,
		DeadText = (spectateFrame:FindFirstChild("DeadLabel") :: TextLabel).Text,
		CameraSubject = (function()
			local subject = workspace.CurrentCamera.CameraSubject
			local model = subject and subject.Parent
			return if model then model.Name else nil
		end)(),
		Return = returnLabel.Text,
		ReturnButton = returnButton.Visible,
		Summary = lastSummary,
		StunVisible = stunLabel.Visible,
		StunText = stunLabel.Text,
	}
end

function RunController:Init()
	bind()
	bindHurt()
	for _, attribute in { "BossId", "BossHealth", "BossHP", "BossMaxHP", "BossRegen" } do
		ReplicatedStorage:GetAttributeChangedSignal(attribute):Connect(updateBoss)
	end
	ReplicatedStorage:GetAttributeChangedSignal("ServerRole"):Connect(function()
		updateRole()
		updateSpectate()
	end)
	localPlayer:GetAttributeChangedSignal("OutOfRun"):Connect(updateSpectate)
	localPlayer:GetAttributeChangedSignal("Escaped"):Connect(updateSpectate)
	-- Yeni karakter (diriltme) gelince kamera kendisine döner.
	localPlayer.CharacterAdded:Connect(function()
		task.defer(updateSpectate)
	end)
	Remotes.RunEnded.OnClientEvent:Connect(showResult)
	for _, player in Players:GetPlayers() do
		trackStun(player)
	end
	Players.PlayerAdded:Connect(trackStun)
	Players.PlayerRemoving:Connect(function(player)
		stunToken[player] = nil
		local badgeLabel = stunBadges[player]
		stunBadges[player] = nil
		if badgeLabel and badgeLabel.Parent then
			badgeLabel.Parent:Destroy()
		end
	end)
	Text.OnChanged(function()
		updateBoss()
		for _, badgeLabel in stunBadges do
			badgeLabel.Text = Text.Get("UI.Stun.Badge")
		end
		if isOut() then
			watch(0)
		end
		if lastSummary and resultFrame.Visible then
			writeResult(lastSummary)
		end
	end)
	updateRole()
	updateBoss()
end

local ARRIVE_TIMEOUT = 8 -- sn; zemin bu sürede gelmezse karakter yine de bırakılır
local ARRIVE_RAY = Vector3.new(0, -24, 0)
local arriveToken: { [Model]: number } = {}
local anchoredByUs: { [Model]: boolean } = {}

local function holdUntilGround(character: Model)
	local root = character:WaitForChild("HumanoidRootPart", 10)
	if root == nil or not root:IsA("BasePart") or character.Parent == nil then
		return
	end
	local token = (arriveToken[character] or 0) + 1
	arriveToken[character] = token
	local target = character:GetAttribute("SwarmArrive")
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	local started = os.clock()
	while character.Parent and arriveToken[character] == token and os.clock() - started < ARRIVE_TIMEOUT do
		if typeof(target) == "Vector3" and (root.Position - target).Magnitude > 12 then
			-- Sunucunun taşıması henüz gelmedi ya da üzerine eski konum yazıldı: hedefe kendimiz geçeriz.
			root.CFrame = CFrame.new(target) * root.CFrame.Rotation
		end
		local origin = root.Position + Vector3.new(0, 3, 0)
		if workspace:Raycast(origin, ARRIVE_RAY, params) then
			break
		end
		if not anchoredByUs[character] then
			anchoredByUs[character] = true
			root.Anchored = true
		end
		task.wait(0.1)
	end
	-- Sadece en son bekleme bırakır (yeni bir taşıma öncekinin yerine geçmiş olabilir).
	if arriveToken[character] == token and anchoredByUs[character] then
		anchoredByUs[character] = nil
		root.Anchored = false
		root.AssemblyLinearVelocity = Vector3.zero
	end
end

function RunController:Start()
	local function onCharacter(character: Model)
		task.spawn(holdUntilGround, character)
		character:GetAttributeChangedSignal("SwarmArrive"):Connect(function()
			task.spawn(holdUntilGround, character)
		end)
		character.AncestryChanged:Connect(function()
			if character.Parent == nil then
				arriveToken[character] = nil
				anchoredByUs[character] = nil
			end
		end)
	end
	if localPlayer.Character then
		onCharacter(localPlayer.Character)
	end
	localPlayer.CharacterAdded:Connect(onCharacter)
end

return RunController
