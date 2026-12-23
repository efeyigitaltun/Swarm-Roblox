--!strict
-- Soul yetenekleri: Q (Skill) ve R (Ultimate) tuşları, HUD düğmeleri ve kalkanın görünümü.
-- Sunucuya sadece "hangi yetenek" gider; bekleme, kullanım hakkı ve etki sunucuda.
-- Okunan oyuncu nitelikleri (SwarmService yazar): SoulAbility (Soul ID'si), SoulSkillCooldown ve
-- SoulUltimateCooldown (kalan sn; 0 hazır, -1 bu run'da kullanıldı), SoulShield (kalan kalkan; herkeste görünür),
-- SoulGuard (true: gelen ilk darbeyi engelleyen küre hazır; Core/SoulRuntime yazar, herkeste görünür).
-- HudGui > SoulAbilitiesFrame > SkillButton, UltiButton. Bekleme yazısı ve perdesi UltiButton'da yoksa
-- SkillButton'dan kopyalanır.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local SoulInfo = require(script.Parent.SoulInfo)
local UiBuild = require(script.Parent.UiBuild)

type Slot = "Skill" | "Ultimate"

local BUTTONS: { [Slot]: string } = { Skill = "SkillButton", Ultimate = "UltiButton" }
local KEYS: { [Slot]: string } = { Skill = "Q", Ultimate = "R" }
local SLOT_OF_KEY: { [Enum.KeyCode]: Slot } = {
	[Enum.KeyCode.Q] = "Skill",
	[Enum.KeyCode.R] = "Ultimate",
}
local SHIELD_COLOR = Color3.fromRGB(255, 200, 90)
local GUARD_COLOR = Color3.fromRGB(190, 120, 60) -- gelen ilk darbeyi engelleyen küre

local SoulHud = {}

-- Bir yetenek düğmesini bağlar (run HUD'ı ve antrenman ekranı). Soul'da o yetenek yoksa düğme gizlenir.
function SoulHud.BindButton(button: GuiObject, slot: Slot, skillButton: Instance?)
	local player = Players.LocalPlayer
	if skillButton and skillButton ~= button then
		for name, zIndex in { CooldownOverlay = 4, CooldownLabel = 5 } do
			local source = skillButton:FindFirstChild(name)
			if source and source:IsA("GuiObject") and button:FindFirstChild(name) == nil then
				local copy = source:Clone()
				copy.ZIndex = zIndex
				copy.Parent = button
			end
		end
	end
	local overlay = button:FindFirstChild("CooldownOverlay")
	local cooldownLabel = button:FindFirstChild("CooldownLabel")

	local hit = UiBuild.make("TextButton", {
		Name = "HitButton",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Text = "",
		ZIndex = 10,
	}, button) :: TextButton
	-- Üzerine gelince (telefonda basılı tutunca) yetenek açıklamaları.
	local readingInfo = SoulInfo.BindAbility(hit, function()
		return player:GetAttribute("SoulAbility") :: string?
	end)
	hit.Activated:Connect(function()
		if readingInfo() then
			return
		end
		Remotes.SoulCast:FireServer(slot)
	end)

	local function update()
		local soulId = player:GetAttribute("SoulAbility")
		local soul = if type(soulId) == "string" then Config.Souls[soulId] else nil
		local ability = soul and (if slot == "Skill" then soul.Skill else soul.Ultimate)
		button.Visible = ability ~= nil
		if soul == nil or ability == nil then
			return
		end
		UiBuild.setIcon(button, soul.IconAssetId)
		local remaining = tonumber(player:GetAttribute(`Soul{slot}Cooldown`)) or 0
		if cooldownLabel and cooldownLabel:IsA("TextLabel") then
			-- Hazırken tuşun harfi yazar (telefonda tuş rozeti gizli, ikon da olmayabilir).
			cooldownLabel.Text = if remaining > 0 then tostring(remaining) elseif remaining < 0 then "" else KEYS[slot]
		end
		if overlay and overlay:IsA("GuiObject") then
			local ratio = if remaining < 0 then 1 else math.clamp(remaining / math.max(ability.Cooldown, 1), 0, 1)
			overlay.Size = UDim2.new(overlay.Size.X.Scale, overlay.Size.X.Offset, ratio, 0)
		end
	end
	player:GetAttributeChangedSignal("SoulAbility"):Connect(update)
	player:GetAttributeChangedSignal(`Soul{slot}Cooldown`):Connect(update)
	update()
end

-- Kalkanı ya da darbe engelleyen küresi olan oyuncunun (takım arkadaşları dahil) çevresi parlar.
local function watchShield(player: Player)
	local highlight: Highlight? = nil
	local function update()
		local character = player.Character
		local shield = (tonumber(player:GetAttribute("SoulShield")) or 0) > 0
		local active = (shield or player:GetAttribute("SoulGuard") == true) and character ~= nil
		if not active then
			if highlight then
				highlight:Destroy()
				highlight = nil
			end
			return
		end
		if highlight == nil or highlight.Parent ~= character then
			if highlight then
				highlight:Destroy()
			end
			local created = Instance.new("Highlight")
			created.Name = "SoulShield"
			created.FillTransparency = 0.65
			created.DepthMode = Enum.HighlightDepthMode.Occluded
			created.Parent = character
			highlight = created
		end
		local color = if shield then SHIELD_COLOR else GUARD_COLOR
		highlight.FillColor = color
		highlight.OutlineColor = color
	end
	player:GetAttributeChangedSignal("SoulShield"):Connect(update)
	player:GetAttributeChangedSignal("SoulGuard"):Connect(update)
	player.CharacterAdded:Connect(update)
	update()
end

function SoulHud.Bind(hud: ScreenGui)
	local skillButton = UiBuild.find(hud, "SoulAbilitiesFrame/SkillButton")
	for slot, name in BUTTONS do
		local button = UiBuild.find(hud, `SoulAbilitiesFrame/{name}`)
		if button and button:IsA("GuiObject") then
			SoulHud.BindButton(button, slot, skillButton)
		end
	end
	UserInputService.InputBegan:Connect(function(input, processed)
		local slot = SLOT_OF_KEY[input.KeyCode]
		if slot and not processed and Players.LocalPlayer:GetAttribute("SoulAbility") ~= nil then
			Remotes.SoulCast:FireServer(slot)
		end
	end)
	Players.PlayerAdded:Connect(watchShield)
	for _, player in Players:GetPlayers() do
		watchShield(player)
	end
end

return SoulHud
