--!strict
-- Oyunun dili: oyuncunun Roblox dili (Player.LocaleId; oyun içi dil seçicisi değişince
-- Translator.LocaleId). Desteklenmeyen dil İngilizceye düşer (Text.LANGUAGES).
-- Studio'da denemek için Workspace'e "SwarmLanguage" niteliği ("tr" / "en"); oyun sırasında
-- değiştirilince tüm ekranlar yeniden yazılır.
local LocalizationService = game:GetService("LocalizationService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Text = require(ReplicatedStorage.Shared.Localization.Text)

local MAP_WAIT = 60 -- sn; lobi haritası (run sunucusunda yoktur) bu sürede gelmezse tabelalar çevrilmez

local localPlayer = Players.LocalPlayer
local LanguageController = {}

local translatorLocale: string? = nil

-- Sunucunun herkes için yazdığı dünya yazıları (lobi portalları): sunucu "TextKey" ve "TextArgs"
-- (JSON) niteliklerini yazar, her istemci kendi dilinde çizer. Sunucunun Text'i İngilizce yedektir.
local worldLabels: { [TextLabel]: boolean } = {}

local function renderWorldLabel(label: TextLabel)
	local key = label:GetAttribute("TextKey")
	if type(key) ~= "string" then
		return
	end
	local raw = label:GetAttribute("TextArgs")
	local ok, args = pcall(HttpService.JSONDecode, HttpService, if type(raw) == "string" then raw else "[]")
	local list = if ok and type(args) == "table" then args else {}
	local text = Text.FormatKeyed(key, table.unpack(list))
	if label.Text ~= text then
		label.Text = text
	end
end

-- Lobideki ProximityPrompt'lar (portal "Katıl"): sunucu "ActionKey" / "ObjectKey" yazar.
local worldPrompts: { [ProximityPrompt]: boolean } = {}

local function renderPrompt(prompt: ProximityPrompt)
	local action = prompt:GetAttribute("ActionKey")
	local object = prompt:GetAttribute("ObjectKey")
	if type(action) == "string" then
		prompt.ActionText = Text.Get(action)
	end
	if type(object) == "string" then
		prompt.ObjectText = Text.Get(object)
	end
end

local function watchPrompt(prompt: ProximityPrompt)
	if worldPrompts[prompt] then
		return
	end
	worldPrompts[prompt] = true
	prompt.Destroying:Once(function()
		worldPrompts[prompt] = nil
	end)
	prompt:GetAttributeChangedSignal("ActionKey"):Connect(function()
		renderPrompt(prompt)
	end)
	prompt:GetAttributeChangedSignal("ObjectKey"):Connect(function()
		renderPrompt(prompt)
	end)
	renderPrompt(prompt)
end

local function watchWorldLabel(object: Instance)
	if object:IsA("ProximityPrompt") then
		watchPrompt(object)
		return
	end
	if not object:IsA("TextLabel") or worldLabels[object] then
		return
	end
	worldLabels[object] = true
	object.Destroying:Once(function()
		worldLabels[object] = nil
	end)
	local function render()
		renderWorldLabel(object)
	end
	object:GetAttributeChangedSignal("TextKey"):Connect(render)
	object:GetAttributeChangedSignal("TextArgs"):Connect(render)
	-- Sunucunun İngilizce yedeği sonradan gelirse yeniden çevir.
	object:GetPropertyChangedSignal("Text"):Connect(render)
	render()
end

local function watchLobby(lobby: Instance)
	for _, object in lobby:GetDescendants() do
		watchWorldLabel(object)
	end
	lobby.DescendantAdded:Connect(watchWorldLabel)
end

-- Lobi haritasının içine yazılmış tabelalar (Config.Lobby.MapSigns): anahtarı bu istemcide yazılır,
-- sonrası diğer dünya yazılarıyla aynıdır.
local function watchSign(object: Instance)
	if object:IsA("TextLabel") then
		local key = Config.Lobby.MapSigns[object.Text]
		if key then
			object:SetAttribute("TextKey", key)
			watchWorldLabel(object)
		end
	elseif object:IsA("ProximityPrompt") then
		local key = Config.Lobby.MapSigns[object.ActionText]
		if key then
			object:SetAttribute("ActionKey", key)
			watchPrompt(object)
		end
	end
end

local function watchMap(map: Instance)
	map.DescendantAdded:Connect(watchSign)
	for _, object in map:GetDescendants() do
		watchSign(object)
	end
end

local function update()
	local override = if RunService:IsStudio() then workspace:GetAttribute("SwarmLanguage") else nil
	local locale = if type(override) == "string" and override ~= ""
		then override
		else translatorLocale or localPlayer.LocaleId
	Text.SetLanguage(locale)
	localPlayer:SetAttribute("Language", Text.GetLanguage())
end

function LanguageController:Init()
	update()
	localPlayer:GetPropertyChangedSignal("LocaleId"):Connect(update)
	workspace:GetAttributeChangedSignal("SwarmLanguage"):Connect(update)
	Text.OnChanged(function()
		for label in worldLabels do
			renderWorldLabel(label)
		end
		for prompt in worldPrompts do
			renderPrompt(prompt)
		end
	end)
	-- Lobinin dışındaki istemler (Endless Night çıkış portalı "Çık"): sadece ProximityPrompt'lara bakılır.
	workspace.DescendantAdded:Connect(function(object)
		if object:IsA("ProximityPrompt") and object:GetAttribute("ActionKey") ~= nil then
			watchPrompt(object)
		end
	end)
	task.spawn(function()
		local lobby = workspace:WaitForChild("Lobby", 30)
		if lobby then
			watchLobby(lobby)
		end
	end)
	task.spawn(function()
		local mapName = Config.Lobby.MapModelName
		local map = if mapName then workspace:WaitForChild(mapName, MAP_WAIT) else nil
		if map then
			watchMap(map)
		end
	end)
	-- Translator oyun içi dil seçimini de yansıtır; beklemeden (yield) ayrı iş parçacığında alınır.
	task.spawn(function()
		local ok, translator = pcall(LocalizationService.GetTranslatorForPlayerAsync, LocalizationService, localPlayer)
		if ok and translator then
			local function fromTranslator()
				translatorLocale = translator.LocaleId
				update()
			end
			translator:GetPropertyChangedSignal("LocaleId"):Connect(fromTranslator)
			fromTranslator()
		end
	end)
end

function LanguageController:Start() end

return LanguageController
