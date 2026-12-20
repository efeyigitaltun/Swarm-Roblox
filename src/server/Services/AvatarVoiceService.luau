--!strict
-- Oyuncunun hasar sesini Roblox karakterine göre seçer (Config/Sounds HurtVoices). Roblox cinsiyet
-- bilgisi vermez; karakterin gövdesi, uzuvları, yüzü, saçı ve kıyafetlerinin katalog adlarına bakılır
-- ("Woman Torso", "Man Left Arm", "ROBLOX Girl - Hair"). İpucu yoksa ya da eşitse Config'teki HurtVoice.
-- Sonuç oyuncunun "HurtVoice" niteliğine yazılır; istemci (SoundController) okur. Sadece ses seçimi içindir:
-- kayda yazılmaz. Adlar sunucuda okunur, çünkü istemcide oyuncunun diline çevrilmiş gelir.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local TORSO_WEIGHT = 3 -- karakterin tipini en iyi gövde belli eder
local CLOTHES = { "Shirt", "Pants", "GraphicTShirt" }

local AvatarVoiceService = {
	Name = "AvatarVoiceService",
}

-- Ad -> kelimeler. Türkçe harfler (ASCII dışı baytlar) kelimenin parçasıdır; tam kelime aranır ki
-- "woman" içindeki "man" ya da "Kızıl" içindeki "kız" sayılmasın.
local function voiceOf(name: string): string?
	for word in string.gmatch(string.lower(name), "[%a\128-\255]+") do
		for voice, words in Config.Sounds.HurtVoiceWords do
			if table.find(words, word) then
				return voice
			end
		end
	end
	return nil
end

-- Karakterin parçaları: asset ID -> ağırlık.
local function assetsOf(description: HumanoidDescription): { [number]: number }
	local assets: { [number]: number } = {}
	for _, child in description:GetChildren() do
		if child:IsA("BodyPartDescription") then
			assets[child.AssetId] = if child.BodyPart == Enum.BodyPart.Torso then TORSO_WEIGHT else 1
		elseif child:IsA("AccessoryDescription") then
			assets[child.AssetId] = 1
		end
	end
	for _, property in CLOTHES do
		assets[(description :: any)[property]] = 1
	end
	assets[0] = nil -- boş yuva
	return assets
end

-- Bekler (katalog istekleri). Dönüş: HurtVoices anahtarı.
function AvatarVoiceService.Detect(_self: typeof(AvatarVoiceService), userId: number): string
	local fallback = Config.Sounds.HurtVoice
	local ok, description = pcall(Players.GetHumanoidDescriptionFromUserIdAsync, Players, userId)
	if not ok then
		return fallback -- Studio test oyuncusu ya da Roblox'a ulaşılamadı
	end
	local scores: { [string]: number } = {}
	local waiting = 0
	local thread = coroutine.running()
	local assets = assetsOf(description)
	for _ in assets do
		waiting += 1
	end
	if waiting == 0 then
		return fallback
	end
	-- Aynı anda istenir: motor bunları tek istekte toplar.
	for assetId, weight in assets do
		task.defer(function()
			local found, info = pcall(MarketplaceService.GetProductInfoAsync, MarketplaceService, assetId)
			local voice = if found and type(info.Name) == "string" then voiceOf(info.Name) else nil
			if voice then
				scores[voice] = (scores[voice] or 0) + weight
			end
			waiting -= 1
			if waiting == 0 then
				task.spawn(thread)
			end
		end)
	end
	coroutine.yield()

	local best, bestScore, tied = fallback, 0, false
	for voice, score in scores do
		if score > bestScore then
			best, bestScore, tied = voice, score, false
		elseif score == bestScore then
			tied = true
		end
	end
	return if tied then fallback else best
end

local function onPlayer(player: Player)
	local voice = AvatarVoiceService:Detect(player.UserId)
	if player.Parent then
		player:SetAttribute("HurtVoice", voice)
	end
end

function AvatarVoiceService:Init() end

function AvatarVoiceService:Start()
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayer, player)
	end
end

return AvatarVoiceService
