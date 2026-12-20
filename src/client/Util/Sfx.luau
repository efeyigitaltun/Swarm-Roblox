--!strict
-- Arayüz seslerini çalar: Sfx.Play("LevelUp"). Ses listesi ve ayarlar Config/Sounds'ta.
-- Her sesin AudioPlayer kopyaları bir kez kurulur (oyun sırasında Instance yaratılmaz); hepsi tek bir
-- AudioFader üzerinden oyuncunun hoparlörüne gider. Sadece bu istemcide duyulur.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Config = require(ReplicatedStorage.Shared.Config)

type Channel = {
	Players: { AudioPlayer },
	Next: number,
	LastPlayed: number,
	Count: number, -- kaç kez çaldı (test için)
}

local SETTINGS = Config.Sounds

local Sfx = {}

local channels: { [string]: Channel } = {}
local lastReplacing = -math.huge

local function wire(source: Instance, target: Instance)
	local link = Instance.new("Wire")
	link.SourceInstance = source
	link.TargetInstance = target
	link.Parent = source
end

local function build()
	local folder = Instance.new("Folder")
	folder.Name = "SwarmUiSounds"
	local output = Instance.new("AudioDeviceOutput")
	output.Parent = folder
	local fader = Instance.new("AudioFader")
	fader.Name = "MasterFader"
	fader.Volume = SETTINGS.MasterVolume
	fader.Parent = folder
	wire(fader, output)
	for name, config in SETTINGS.Sounds do
		local channel: Channel = { Players = {}, Next = 1, LastPlayed = -math.huge, Count = 0 }
		channels[name] = channel
		if config.Id ~= "" then
			for i = 1, config.Voices or 1 do
				local player = Instance.new("AudioPlayer")
				player.Name = `{name}_{i}`
				player.Asset = config.Id
				player.Volume = config.Volume
				player.Parent = folder
				wire(player, fader)
				channel.Players[i] = player
			end
		end
	end
	folder.Parent = SoundService
end

function Sfx.Play(name: string)
	local config = SETTINGS.Sounds[name]
	local channel = channels[name]
	if config == nil or channel == nil then
		warn(`[Sfx] Bilinmeyen ses: {name}`)
		return
	end
	local player = channel.Players[channel.Next]
	local now = os.clock()
	if now - channel.LastPlayed < (config.MinInterval or 0) then
		return
	end
	channel.LastPlayed = now
	channel.Count += 1
	if config.ReplacesClick then
		lastReplacing = now
	end
	if player == nil then
		return -- Id henüz boş
	end
	channel.Next = channel.Next % #channel.Players + 1
	local variance = config.PitchVariance
	if variance then
		player.PlaybackSpeed = 1 + (math.random() * 2 - 1) * variance
	end
	player.TimePosition = 0
	player:Play()
end

function Sfx.Stop(name: string)
	local channel = channels[name]
	if channel then
		for _, player in channel.Players do
			player:Stop()
		end
	end
end

-- Az önce tıklamanın yerini tutan bir ses (panel, kart) çaldı mı.
function Sfx.ClickReplaced(): boolean
	return os.clock() - lastReplacing < 0.05
end

-- Test için: ses -> kaç kez çaldı.
function Sfx.GetCounts(): { [string]: number }
	local counts = {}
	for name, channel in channels do
		if channel.Count > 0 then
			counts[name] = channel.Count
		end
	end
	return counts
end

build()

return Sfx
