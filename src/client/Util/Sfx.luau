--!strict
-- Arayüz ve silah seslerini çalar: Sfx.Play("LevelUp"), Sfx.Play("KunaiThrow", 0.35) (ikinci değer
-- yükseklik çarpanı, takım arkadaşının silahı için). Ses listesi ve ayarlar Config/Sounds'ta.
-- Her sesin AudioPlayer kopyaları bir kez kurulur (oyun sırasında Instance yaratılmaz); hepsi tek bir
-- AudioFader üzerinden oyuncunun hoparlörüne gider. Sadece bu istemcide duyulur.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)

type Channel = {
	Players: { AudioPlayer },
	Next: number,
	LastPlayed: number,
	Count: number, -- kaç kez çaldı (test için)
}

local SETTINGS = Config.Sounds
local FADE_TIME = 0.6 -- sn; EndAt verilen sesin sonundaki kısılma

local Sfx = {}

local channels: { [string]: Channel } = {}
local lastReplacing = -math.huge
local playIds: { [AudioPlayer]: number } = {} -- ses yeniden çaldıysa eski kısılma iptal olur
local fades: { [AudioPlayer]: Tween } = {}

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
				if config.EndAt then
					fades[player] = TweenService:Create(player, TweenInfo.new(FADE_TIME), { Volume = 0 })
				end
			end
		end
	end
	folder.Parent = SoundService
end

-- Sesi duration sn sonra bitecek şekilde kısar.
local function fadeOut(player: AudioPlayer, duration: number)
	local id = (playIds[player] or 0) + 1
	playIds[player] = id
	task.delay(math.max(duration - FADE_TIME, 0), function()
		if playIds[player] ~= id then
			return
		end
		fades[player]:Play()
		task.wait(FADE_TIME)
		if playIds[player] == id then
			player:Stop()
		end
	end)
end

function Sfx.Play(name: string, volumeScale: number?)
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
	local speed = config.Speed or 1
	local variance = config.PitchVariance
	if variance then
		speed *= 1 + (math.random() * 2 - 1) * variance
	end
	player.PlaybackSpeed = speed
	local startAt = config.StartAt or 0
	local volume = config.Volume * (volumeScale or 1)
	if config.EndAt then
		fades[player]:Cancel()
		fadeOut(player, (config.EndAt - startAt) / speed)
	end
	player.Volume = volume
	player.TimePosition = startAt
	player:Play()
end

-- Sesi hemen keser (ör. dirilince ölüm sesi yarıda kalır); bekleyen kısılma da iptal olur.
function Sfx.Stop(name: string)
	local channel = channels[name]
	if channel then
		for _, player in channel.Players do
			playIds[player] = (playIds[player] or 0) + 1
			local fade = fades[player]
			if fade then
				fade:Cancel()
			end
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
