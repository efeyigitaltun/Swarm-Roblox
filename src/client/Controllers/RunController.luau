--!strict
-- Run'a özel ekranlar (parçaları Util/RunView kurar, adlar docs/UI-sozlesmesi.md):
--
--   RunGui > BossFrame > BossNameLabel, FaceFrame, MainTagFrame, BossBarFrame > BossFillFrame, BossHealthLabel
--            ReplicatedStorage "BossId" / "BossHealth" (0..1) / "BossHP" / "BossMaxHP" niteliklerinden; boss yoksa gizli.
--   RunGui > ResultFrame > ResultTitleLabel, InfoLabel (harita ve zorluk), StageFrame (takımın karakterleri), Stat_1..
--            (süre, öldürme, seviye), Reward_1.. (altın ve sandıklar), UnlockedFrame (yeni zorluk), ReturnLabel,
--            ReturnButton, ResultReviveButton
--            Remotes.RunEnded ile gelen özet (Types.RunSummary); lobiye dönüşe geri sayar.
--            ReturnButton: beklemeden lobiye dön (basılmazsa süre bitince otomatik).
--            ResultReviveButton: takım düşünce açılan yenilgi ekranında (özet Pending) diril ve run'a devam et.
--   RunGui > SpectateFrame > TitleLabel, DeadLabel, WatchingLabel, PrevButton, NextButton, ReviveButton
--            Oyuncunun "OutOfRun" niteliği true iken: kamera yaşayan bir takım arkadaşını izler.
--            ReviveButton: diriltme taşı varsa "Diril (N taş)", yoksa "Diriltme taşı al" (satın alma
--            penceresini sunucu açar; alınan taş hemen kullanılır).
-- Oyuncunun "RunOverlay" niteliği HUD'a neyin gizleneceğini söyler: "Down" (düştü), "Result" (sonuç ekranı) ya da nil.
--
-- Sersemleme: sunucu sersemleyen karakterin "StunEndsAt" niteliğine bitişi (sunucu saati) yazar.
-- Sersemleyen her oyuncunun başında "SERSEMLEDİ" işareti çıkar (takım arkadaşları da görür);
-- oyuncu kendisi sersemleyince ekranda kalan süreyle yazı ("StunLabel").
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
local DesignKit = require(script.Parent.Parent.Util.DesignKit)
local RunView = require(script.Parent.Parent.Util.RunView)
local Sfx = require(script.Parent.Parent.Util.Sfx)
local TeamStage = require(script.Parent.Parent.Util.TeamStage)
local UiBuild = require(script.Parent.Parent.Util.UiBuild)

local make, label = UiBuild.make, UiBuild.label

local RunController = {}

local localPlayer = Players.LocalPlayer :: Player
local view: RunView.View
local gui: ScreenGui
local bossFrame: GuiObject
local bossName: TextLabel
local bossFill: GuiObject
local bossHealthLabel: TextLabel
local result: RunView.Result
local resultFrame: GuiObject
local resultTitle: TextLabel
local returnLabel: TextLabel
local returnButton: TextButton
local resultReviveButton: TextButton
local statValues: { TextLabel } = {} -- süre, öldürme, seviye
local resultStep: RBXScriptConnection? = nil
local returning = false
local grayEffect: ColorCorrectionEffect
local resultToken = 0
local lastSummary: { [string]: any }? = nil
local spectateFrame: GuiObject
local watchingLabel: TextLabel
local reviveButton: TextButton
local stunLabel: TextLabel
local watched: Player? = nil
local watchConnection: RBXScriptConnection? = nil

-- HUD'ın hangi parçaları gizlenecek (UIController okur).
local function updateOverlay()
	localPlayer:SetAttribute(
		"RunOverlay",
		if not gui.Enabled
			then nil
			elseif resultFrame.Visible then "Result"
			elseif spectateFrame.Visible then "Down"
			else nil
	)
end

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
	view.Down.Previous.Visible, view.Down.Next.Visible = #list > 1, #list > 1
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
	updateOverlay()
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
-- Can yenileyen bossta çubuğun rengi (DesignKit.setBarColor); listede yoksa kırmızı.
local REGEN_COLOR: { [string]: string } = { Fast = "Green", Normal = "Green", Invulnerable = "Blue" }
local ENDLESS_BOSS_OFFSET = 100 -- Endless Night'ta kontrol noktası çubuğunun altına iner (tasarım pikseli)

local function updateBoss()
	local bossId = ReplicatedStorage:GetAttribute("BossId")
	local config = type(bossId) == "string" and Config.Bosses[bossId]
	if not config then
		bossFrame.Visible = false
		return
	end
	local health = ReplicatedStorage:GetAttribute("BossHealth")
	local ratio = if type(health) == "number" then math.clamp(health, 0, 1) else 1
	-- Can yenileyen boss: durum adın yanında, can çubuğunun rengi de duruma göre.
	local regen = ReplicatedStorage:GetAttribute("BossRegen")
	local regenKey = type(regen) == "string" and REGEN_TEXT[regen]
	bossName.Text = if regenKey
		then `{Text.Get(config.DisplayNameKey)} · {Text.Get(regenKey)}`
		else Text.Get(config.DisplayNameKey)
	DesignKit.setBarColor(bossFill, if type(regen) == "string" then REGEN_COLOR[regen] or "Red" else "Red")
	bossFill.Size = UDim2.fromScale(ratio, 1)
	-- Can sayısı barın üstünde: "8,432 / 12,000", hasar yedikçe azalır.
	local hp = ReplicatedStorage:GetAttribute("BossHP")
	local maxHp = ReplicatedStorage:GetAttribute("BossMaxHP")
	if type(hp) == "number" and type(maxHp) == "number" and maxHp > 0 then
		bossHealthLabel.Text = `{DesignKit.number(hp)} / {DesignKit.number(maxHp)}`
		bossHealthLabel.Visible = true
	else
		bossHealthLabel.Visible = false
	end
	local night = type(ReplicatedStorage:GetAttribute("EndlessWave")) == "number"
	bossFrame.Position = UDim2.fromOffset(0, if night then ENDLESS_BOSS_OFFSET else 0)
	DesignKit.setImage(view.Boss.Face, `ui_{config.Id}`)
	view.Boss.Face.BackgroundTransparency = 1
	view.Boss.Tag.Visible = config.Kind == "MainBoss"
	bossFrame.Visible = not resultFrame.Visible
end

-- Kart seçilirken (UIController yazar: "CardPickOpen") boss çubuğu kartların başlığıyla üst üste gelmesin.
local function updateRole()
	local run = ReplicatedStorage:GetAttribute("ServerRole") == "Run"
	gui.Enabled = run and Players.LocalPlayer:GetAttribute("CardPickOpen") ~= true
	if not run then
		resultFrame.Visible = false
	end
	updateOverlay()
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
	local info = { Text.Get(Maps.Resolve(summary.Map).NameKey), difficultyName(summary.Difficulty) }
	if type(summary.EndlessWave) == "number" then
		table.insert(info, Text.Format("UI.Run.Endless", summary.EndlessWave, tonumber(summary.Multiplier) or 1))
	end
	result.Info.Text = table.concat(info, " · ")
	statValues[1].Text = formatTime(tonumber(summary.Time) or 0)
	statValues[2].Text = DesignKit.number(tonumber(summary.Kills) or 0)
	statValues[3].Text = tostring(tonumber(summary.Level) or 1)

	-- Ödüller: altın, sonra düşük nadirlikten yükseğe sandıklar.
	local list = {
		{
			Image = "ui_i_gold",
			Color = "Gold",
			Count = `+{DesignKit.number(tonumber(summary.Gold) or 0)}`,
			Name = Text.Get("UI.Run.Gold"),
		},
	}
	for _, id in Chests.Order() do
		local count = type(summary.Chests) == "table" and tonumber(summary.Chests[id]) or 0
		if count > 0 then
			local rarity = Config.Chests.Types[id].Rarity
			table.insert(list, {
				Image = DesignKit.chestImage(id),
				Color = rarity,
				Count = `x{count}`,
				Name = Text.Format("UI.Chest.Name", Text.Get(`Rarity.{rarity}`)),
			})
		end
	end
	RunView.layoutResult(result, victory, #list, summary.Pending == true)
	for index, reward in result.Rewards do
		local entry = list[index]
		reward.Tile.Frame.Visible = entry ~= nil
		if entry then
			DesignKit.setTile(reward.Tile, entry.Color)
			DesignKit.setImage(reward.Icon, entry.Image)
			reward.Icon.BackgroundTransparency = 1
			reward.Count.Text, reward.Name.Text = entry.Count, entry.Name
		end
	end

	local unlocked = if type(summary.Unlocked) == "string" then summary.Unlocked else nil
	result.Unlocked.Visible = unlocked ~= nil
	if unlocked then
		result.UnlockedLabel.Text = Text.Format("UI.Run.Unlocked", difficultyName(unlocked))
		DesignKit.setImage(result.UnlockedFace, `ui_mode_{string.lower(unlocked)}`)
		result.UnlockedFace.BackgroundTransparency = 1
	end
end

-- Sonuç ekranı açıkken: ışınlar döner, zaferde konfeti yağar ve takım zıplar.
local function stepResult(delta: number)
	local now = os.clock()
	result.Rays.Rotation = now * 6 % 360
	if result.StageFrame.Visible then
		result.Stage:Step(delta)
		for index, piece in result.Confetti do
			local way = (index * 0.237 + now * (0.1 + index % 5 * 0.018)) % 1
			piece.Position = UDim2.fromOffset(index * 191 % 1920 + math.sin(now * 1.4 + index) * 30, way * 1240 - 80)
			piece.Rotation = (now * (90 + index % 4 * 40) + index * 50) % 360
		end
	end
end

local function openResult(victory: boolean, mapId: string)
	if victory then
		result.Stage:Open()
		result.Stage:SetMap(mapId)
		local members: { TeamStage.Member } = {}
		for _, player in Players:GetPlayers() do
			local member = { UserId = player.UserId, Name = player.DisplayName }
			table.insert(members, if player == localPlayer then 1 else #members + 1, member)
		end
		result.Stage:Set(members)
		result.Stage:SetMotion("Hop")
		for _, slot in result.Stage.Slots do
			slot.Tag.Visible = false
		end
	end
	RunView.playResult(result)
	if resultStep == nil then
		resultStep = RunService.RenderStepped:Connect(stepResult)
	end
end

local function closeResult()
	if resultStep then
		resultStep:Disconnect()
		resultStep = nil
	end
	result.Stage:Close()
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
	if not wasShowing then
		openResult(summary.Result ~= "Defeat", Maps.Resolve(summary.Map).Id)
	end
	bossFrame.Visible = false
	spectateFrame.Visible = false
	updateOverlay()

	resultToken += 1
	local token = resultToken
	local pending = summary.Pending == true
	local remaining = math.max(math.floor(tonumber(summary.ReturnIn) or 0), 0)
	returning = not pending and remaining <= 0 and wasShowing
	returnButton.Visible = not returning
	returnButton.Active = true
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

local function bind()
	view = RunView.build(localPlayer:WaitForChild("PlayerGui"))
	gui, result = view.Gui, view.Result
	bossFrame, bossName = view.Boss.Frame, view.Boss.Name
	bossFill, bossHealthLabel = view.Boss.Bar.Fill, view.Boss.Bar.Label
	resultFrame, resultTitle, returnLabel = result.Root, result.Title, result.Note
	returnButton, resultReviveButton = result.Return, result.Revive
	for index, stat in result.Stats do
		statValues[index] = stat.Value
	end
	spectateFrame, watchingLabel, reviveButton = view.Down.Root, view.Down.Watching, view.Down.Revive
	stunLabel = view.Stun
	resultFrame:GetPropertyChangedSignal("Visible"):Connect(function()
		DesignKit.setBlur(resultFrame, resultFrame.Visible)
		if not resultFrame.Visible then
			closeResult()
		end
	end)
	-- Ölüm filtresi: kurulumda bir kez yaratılır, sadece açılıp kapanır.
	grayEffect = make("ColorCorrectionEffect", {
		Name = "SwarmSpectateGray",
		Saturation = -0.6,
		Contrast = 0.05,
		Brightness = -0.05,
		Enabled = false,
	}, Lighting)
	local get = UiBuild.get
	UiBuild.setTexts(gui, {
		["SpectateFrame/TitleLabel"] = "UI.Spectate.Title",
		["ResultFrame/ReturnButton"] = "UI.Run.ReturnButton",
	})
	local function updateRevive()
		local stones = tonumber(localPlayer:GetAttribute("ReviveStones")) or 0
		local text = if stones > 0 then Text.Format("UI.Spectate.Revive", stones) else Text.Get("UI.Spectate.ReviveBuy")
		for _, target in { reviveButton, resultReviveButton } do
			target.Text = text
		end
	end
	localPlayer:GetAttributeChangedSignal("ReviveStones"):Connect(updateRevive)
	updateRevive()

	-- Herkes düşünce başlığın altında: "Takım düştü! 8 sn içinde dirilmezsen run biter" geri sayımı (sunucu "DefeatAt");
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
			deadLabel.Text = "" -- takım ayakta; kimin izlendiği altta yazar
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
		ResultInfo = result.Info.Text,
		ResultStats = `{statValues[1].Text} | {statValues[2].Text} | {statValues[3].Text}`,
		SpectateVisible = spectateFrame.Visible,
		Watching = watchingLabel.Text,
		ReviveVisible = reviveButton.Visible,
		ReviveText = reviveButton.Text,
		ResultReviveVisible = resultReviveButton.Visible,
		HurtTint = hurtEffect.Enabled,
		DeadText = view.Down.Dead.Text,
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
	for _, attribute in { "BossId", "BossHealth", "BossHP", "BossMaxHP", "BossRegen", "EndlessWave" } do
		ReplicatedStorage:GetAttributeChangedSignal(attribute):Connect(updateBoss)
	end
	Players.LocalPlayer:GetAttributeChangedSignal("CardPickOpen"):Connect(updateRole)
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
