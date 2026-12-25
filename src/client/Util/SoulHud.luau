--!strict
-- Soul yetenekleri: Q (Skill) ve R (Ultimate) tuşları, HUD düğmeleri ve kalkanın görünümü.
-- Sunucuya sadece "hangi yetenek" gider; bekleme, kullanım hakkı ve etki sunucuda.
-- Okunan oyuncu nitelikleri (SwarmService yazar): SoulAbility (Soul ID'si), SoulSkillCooldown ve
-- SoulUltimateCooldown (kalan sn; 0 hazır, -1 bu run'da kullanıldı), SoulShield (kalan kalkan; herkeste görünür),
-- SoulGuard (true: gelen ilk darbeyi engelleyen küre hazır; Core/SoulRuntime yazar, herkeste görünür).
-- HudGui > SoulAbilitiesFrame > PassiveFrame, SkillButton, UltiButton (Util/HudView.ability).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local HudView = require(script.Parent.HudView)
local SoulInfo = require(script.Parent.SoulInfo)
local UiBuild = require(script.Parent.UiBuild)

type Slot = "Skill" | "Ultimate"

local BUTTONS: { [Slot]: string } = { Skill = "SkillButton", Ultimate = "UltiButton" }
local GLYPHS: { [Slot]: string } = { Skill = "ui_run_skill", Ultimate = "ui_run_ulti" } -- ikonu olmayan yetenek
local SLOT_OF_KEY: { [Enum.KeyCode]: Slot } = {
	[Enum.KeyCode.Q] = "Skill",
	[Enum.KeyCode.R] = "Ultimate",
}
local READY = TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out) -- hazır olunca büyüyüp yerine oturur
local SHIELD_COLOR = Color3.fromRGB(255, 200, 90)
local GUARD_COLOR = Color3.fromRGB(190, 120, 60) -- gelen ilk darbeyi engelleyen küre

local SoulHud = {}

-- Bir yetenek düğmesini bağlar (run HUD'ı ve antrenman ekranı). Soul'da o yetenek yoksa düğme gizlenir.
function SoulHud.BindButton(button: GuiObject, slot: Slot)
	local player = Players.LocalPlayer
	local cooldownLabel = button:FindFirstChild("CooldownLabel") :: TextLabel
	local icon = button:FindFirstChild("IconImage") :: ImageLabel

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

	local scale = button:FindFirstChildOfClass("UIScale")
	local shownSoul: string? = nil -- ikon sadece Soul değişince yazılır
	local total, before = 0, 0 -- beklemenin tamamı: örtünün ne kadarının açılacağı
	local function update()
		local soulId = player:GetAttribute("SoulAbility")
		local soul = if type(soulId) == "string" then Config.Souls[soulId] else nil
		local ability = soul and (if slot == "Skill" then soul.Skill else soul.Ultimate)
		button.Visible = ability ~= nil
		if soul == nil or ability == nil then
			return
		end
		if shownSoul ~= soul.Id then
			shownSoul = soul.Id
			HudView.setAbilityIcon(button, ability.IconAssetId, GLYPHS[slot])
		end
		local remaining = tonumber(player:GetAttribute(`Soul{slot}Cooldown`)) or 0
		total = if remaining > 0 then math.max(total, remaining) else 0
		-- Beklerken örtü açılır ve kalan saniye yazar; bu run'da kullanılmışsa hep kapalı kalır.
		cooldownLabel.Text = if remaining > 0 then tostring(math.ceil(remaining)) else ""
		icon.ImageTransparency = if remaining < 0 then 0.5 else 0
		HudView.setCooldown(button, if remaining < 0 then 1 elseif total > 0 then remaining / total else 0)
		if remaining == 0 and before > 0 and scale then
			scale.Scale = 1.2
			TweenService:Create(scale, READY, { Scale = 1 }):Play()
		end
		before = remaining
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

-- Pasif kendiliğinden çalışır: sadece kuşanılan Soul'un ikonu ve açıklaması.
local function bindPassive(passive: GuiObject)
	local player = Players.LocalPlayer
	local function soulId(): string?
		local id = player:GetAttribute("SoulAbility")
		return if type(id) == "string" and Config.Souls[id] then id else nil
	end
	local hit = UiBuild.make("TextButton", {
		Name = "HitButton",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Text = "",
		ZIndex = 10,
	}, passive) :: TextButton
	SoulInfo.BindAbility(hit, soulId)
	local function update()
		local id = soulId()
		passive.Visible = id ~= nil
		UiBuild.setIcon(passive, id and Config.Souls[id].IconAssetId)
	end
	player:GetAttributeChangedSignal("SoulAbility"):Connect(update)
	update()
end

function SoulHud.Bind(hud: ScreenGui)
	for slot, name in BUTTONS do
		local button = UiBuild.find(hud, `SoulAbilitiesFrame/{name}`)
		if button and button:IsA("GuiObject") then
			SoulHud.BindButton(button, slot)
		end
	end
	local passive = UiBuild.find(hud, "SoulAbilitiesFrame/PassiveFrame")
	if passive and passive:IsA("GuiObject") then
		bindPassive(passive)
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
