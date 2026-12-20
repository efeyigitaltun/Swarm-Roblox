--!strict
-- Arayüz seslerinin genel kısmı: düğmeler, paneller, oyuncunun durumu (ölüm, diriltme, hasar) ve run
-- olayları (seviye, altın, raund, boss). Ekrana özel sesler (kart seçme, sandık, Soul, ekipman ...)
-- olayın bilindiği controller'da Sfx.Play ile çalınır. Sesler: Config/Sounds.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local MobSyncController = require(script.Parent.MobSyncController)
local Sfx = require(script.Parent.Parent.Util.Sfx)

-- Açılıp kapanınca panel sesi çalan ekranlar: ScreenGui adı -> panel çerçevesi.
local PANELS: { [string]: string } = {
	GachaGui = "GachaFrame",
	SoulGui = "SoulFrame",
	EquipmentGui = "EquipmentFrame",
	TreeGui = "TreeFrame",
	ShopGui = "ShopFrame",
	DailyGui = "DailyFrame",
	AchievementsGui = "AchievementsFrame",
	WeaponGui = "WeaponFrame",
	RoomGui = "RoomFrame",
}

local SoundController = {
	Name = "SoundController",
}

local localPlayer = Players.LocalPlayer :: Player

local function inRun(): boolean
	return ReplicatedStorage:GetAttribute("ServerRole") == "Run"
end

-- Düğmeler ve paneller ---------------------------------------------------------------------
local function bindButton(object: Instance)
	if not object:IsA("GuiButton") then
		return
	end
	object.Activated:Connect(function()
		-- Düğmenin kendi işi bitsin: panel ya da kart sesi çaldıysa tıklama çalmaz.
		task.defer(function()
			if not Sfx.ClickReplaced() then
				Sfx.Play("ButtonClick")
			end
		end)
	end)
	object.MouseEnter:Connect(function()
		if UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse then
			Sfx.Play("ButtonHover")
		end
	end)
end

local function bindPanels(playerGui: Instance)
	for guiName, frameName in PANELS do
		local gui = playerGui:FindFirstChild(guiName)
		local frame = gui and gui:FindFirstChild(frameName, true)
		if frame and frame:IsA("GuiObject") then
			frame:GetPropertyChangedSignal("Visible"):Connect(function()
				-- Run'a geçerken paneller topluca kapanır: ses yok.
				if not inRun() then
					Sfx.Play(if frame.Visible then "PanelOpen" else "PanelClose")
				end
			end)
		end
	end
end

-- Oyuncu -------------------------------------------------------------------------------------
local lastHurt = -math.huge

local function watchHealth(character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if not (humanoid and humanoid:IsA("Humanoid")) then
		return
	end
	local last = humanoid.Health
	humanoid.HealthChanged:Connect(function(health)
		local hurt = health < last and health > 0
		last = health
		local now = os.clock()
		if hurt and inRun() and now - lastHurt >= Config.Sounds.HurtMinInterval then
			lastHurt = now
			-- Sunucu karaktere göre seçer (AvatarVoiceService); gelene kadar varsayılan.
			local voice = tostring(localPlayer:GetAttribute("HurtVoice"))
			local voices = Config.Sounds.HurtVoices[voice] or Config.Sounds.HurtVoices[Config.Sounds.HurtVoice]
			Sfx.Play(voices[math.random(#voices)])
		end
	end)
end

local function bindPlayer()
	localPlayer.CharacterAdded:Connect(watchHealth)
	if localPlayer.Character then
		task.spawn(watchHealth, localPlayer.Character)
	end

	local wasOut = localPlayer:GetAttribute("OutOfRun") == true
	localPlayer:GetAttributeChangedSignal("OutOfRun"):Connect(function()
		local out = localPlayer:GetAttribute("OutOfRun") == true
		if out == wasOut then
			return
		end
		wasOut = out
		if out then
			-- Endless Night portalından çıkan ölmedi.
			if localPlayer:GetAttribute("Escaped") ~= true then
				Sfx.Play("Death")
			end
		elseif localPlayer:GetAttribute("RunWeapons") ~= nil then
			-- Run bitince de "OutOfRun" silinir ama silahlar da silinmiştir; dirilende dururlar.
			Sfx.Play("Revive")
		end
	end)

	local lastGold = tonumber(localPlayer:GetAttribute("RunGold")) or 0
	localPlayer:GetAttributeChangedSignal("RunGold"):Connect(function()
		local gold = tonumber(localPlayer:GetAttribute("RunGold")) or 0
		if gold > lastGold then
			Sfx.Play("GoldPickup")
		end
		lastGold = gold
	end)
end

-- Run ------------------------------------------------------------------------------------------
-- Raund: run süresi RoundLength'lik parçalara bölünür (Config/Chests); Endless Night'ta her dalga.
local function currentRound(): number
	local wave = ReplicatedStorage:GetAttribute("EndlessWave")
	if type(wave) == "number" then
		return wave
	end
	local time = tonumber(ReplicatedStorage:GetAttribute("RunTime")) or 0
	return if time > 0 then time // Config.Chests.RoundLength + 1 else 0
end

local function bindRun()
	local runState = ReplicatedStorage:WaitForChild("RunState")
	local lastLevel = tonumber(runState:GetAttribute("Level")) or 1
	runState:GetAttributeChangedSignal("Level"):Connect(function()
		local level = tonumber(runState:GetAttribute("Level")) or 1
		if level > lastLevel and inRun() then
			Sfx.Play("LevelUp")
		end
		lastLevel = level
	end)

	local lastRound = currentRound()
	local lastEndless = ReplicatedStorage:GetAttribute("EndlessWave") ~= nil
	local function updateRound()
		local round = currentRound()
		local endless = ReplicatedStorage:GetAttribute("EndlessWave") ~= nil
		-- Endless Night başlarken numara 1'e döner; o da yeni bir raunddur.
		if inRun() and (round > lastRound or (endless and not lastEndless)) then
			Sfx.Play("RoundStart")
		end
		lastRound, lastEndless = round, endless
	end
	ReplicatedStorage:GetAttributeChangedSignal("RunTime"):Connect(updateRound)
	ReplicatedStorage:GetAttributeChangedSignal("EndlessWave"):Connect(updateRound)

	MobSyncController:OnSpawn(function(mob)
		if Config.Bosses[mob.TypeId] then
			Sfx.Play("BossAlarm")
		end
	end)
end

function SoundController:Init()
	bindPlayer()
	bindRun()
end

function SoundController:Start()
	-- Bütün ekranlar Init'te kuruldu; sonradan eklenen satırlar (envanter, oyuncu listesi) da bağlanır.
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	playerGui.DescendantAdded:Connect(bindButton)
	for _, object in playerGui:GetDescendants() do
		bindButton(object)
	end
	bindPanels(playerGui)
end

return SoundController
