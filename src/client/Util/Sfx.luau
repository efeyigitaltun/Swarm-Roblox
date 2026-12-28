--!strict
-- Arayüz ve silah seslerini çalar: Sfx.Play("LevelUp"), Sfx.PlayWeapon("KunaiThrow", kendi silahım mı).
-- Ses listesi ve ayarlar Config/Sounds'ta.
-- Her sesin AudioPlayer kopyaları bir kez kurulur (oyun sırasında Instance yaratılmaz); hepsi tek bir
-- AudioFader üzerinden oyuncunun hoparlörüne gider. Sadece bu istemcide duyulur.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local SettingsStore = require(script.Parent.SettingsStore)

type Channel = {
	Players: { AudioPlayer },
	Next: number,
	LastPlayed: number,
	Count: number, -- kaç kez çaldı (test için)
}

local SETTINGS = Config.Sounds
local FADE_TIME = 0.6 -- sn; EndAt verilen sesin sonundaki kısılma (sesin FadeTime'ı yoksa)

local Sfx = {}

local channels: { [string]: Channel } = {}
local lastReplacing = -math.huge
local playIds: { [AudioPlayer]: number } = {} -- ses yeniden çaldıysa eski kısılma iptal olur
local fades: { [AudioPlayer]: Tween } = {}
-- Silah sesleri (Config/Sounds WeaponSounds'ta geçenler): aynı anda çalan sayısı MaxWeaponSounds ile sınırlı.
local weaponSoundNames: { [string]: boolean } = {}
for _, events in SETTINGS.WeaponSounds do
	for _, names in events do
		for _, name in names do
			weaponSoundNames[name] = true
		end
	end
end
-- Soul yetenek sesleri (AbilitySounds'ta geçenler): silah sesi sınırına girmez, silah sesleri onları kesmez.
local abilitySoundNames: { [string]: boolean } = {}
for _, events in SETTINGS.AbilitySounds do
	for _, names in events do
		for _, name in names do
			abilitySoundNames[name] = true
		end
	end
end
-- Boss saldırı sesleri (BossSounds'ta geçenler): sahibi yoktur, takımdaki herkes duyar.
local bossSoundNames: { [string]: boolean } = {}
for _, sounds in { SETTINGS.BossSounds, SETTINGS.BossLayers } do
	for _, attacks in sounds do
		for _, names in attacks do
			for _, name in names do
				bossSoundNames[name] = true
			end
		end
	end
end
local weaponPlayers: { AudioPlayer } = {}
local teammatePlayer: { [AudioPlayer]: boolean } = {} -- son çalışı takım arkadaşının silahından mı
local startedAt: { [AudioPlayer]: number } = {}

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
	SettingsStore.Observe("Sfx", function()
		fader.Volume = SETTINGS.MasterVolume * SettingsStore.Volume("Sfx")
	end)
	fader.Parent = folder
	wire(fader, output)
	-- Silah sesleri ortak ekolayzırdan geçer (tizler WeaponTreble kadar); Bass'lı sesin ayrıca kendi ekolayzırı var.
	local weaponEq = Instance.new("AudioEqualizer")
	weaponEq.Name = "WeaponEq"
	weaponEq.LowGain = 0
	weaponEq.MidGain = 0
	weaponEq.HighGain = SETTINGS.WeaponTreble
	weaponEq.Parent = folder
	wire(weaponEq, fader)
	for name, config in SETTINGS.Sounds do
		local channel: Channel = { Players = {}, Next = 1, LastPlayed = -math.huge, Count = 0 }
		channels[name] = channel
		if config.Id ~= "" then
			local target: Instance = if weaponSoundNames[name] then weaponEq else fader
			if config.Bass then
				local eq = Instance.new("AudioEqualizer")
				eq.Name = `{name}_Eq`
				eq.LowGain = config.Bass
				eq.MidGain = 0
				eq.HighGain = 0
				eq.Parent = folder
				wire(eq, target)
				target = eq
			end
			for i = 1, config.Voices or 1 do
				local player = Instance.new("AudioPlayer")
				player.Name = `{name}_{i}`
				player.Asset = config.Id
				player.Volume = config.Volume
				player.Parent = folder
				wire(player, target)
				channel.Players[i] = player
				if weaponSoundNames[name] then
					table.insert(weaponPlayers, player)
				end
				if config.EndAt then
					fades[player] =
						TweenService:Create(player, TweenInfo.new(config.FadeTime or FADE_TIME), { Volume = 0 })
				end
			end
		end
	end
	folder.Parent = SoundService
end

-- Sesi duration sn sonra bitecek şekilde kısar.
local function fadeOut(player: AudioPlayer, duration: number, fadeTime: number)
	local id = (playIds[player] or 0) + 1
	playIds[player] = id
	task.delay(math.max(duration - fadeTime, 0), function()
		if playIds[player] ~= id then
			return
		end
		fades[player]:Play()
		task.wait(fadeTime)
		if playIds[player] == id then
			player:Stop()
		end
	end)
end

-- Sesi çalar; çalan AudioPlayer'ı döner (bekleme süresi dolmadıysa ya da Id boşsa nil).
local function play(name: string, volumeScale: number?): AudioPlayer?
	local config = SETTINGS.Sounds[name]
	local channel = channels[name]
	if config == nil or channel == nil then
		warn(`[Sfx] Bilinmeyen ses: {name}`)
		return nil
	end
	local player = channel.Players[channel.Next]
	local now = os.clock()
	if now - channel.LastPlayed < (config.MinInterval or 0) then
		return nil
	end
	channel.LastPlayed = now
	channel.Count += 1
	if config.ReplacesClick then
		lastReplacing = now
	end
	if player == nil then
		return nil -- Id henüz boş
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
		fadeOut(player, (config.EndAt - startAt) / speed, config.FadeTime or FADE_TIME)
	end
	player.Volume = volume
	player.TimePosition = startAt
	player:Play()
	return player
end

function Sfx.Play(name: string, volumeScale: number?)
	play(name, volumeScale)
end

-- Oyundan gelen ses: boss sesini herkes duyar; Soul yeteneğiyse sadece kendi yeteneğin duyulur, değilse silah sesidir.
function Sfx.PlayCombat(name: string, own: boolean)
	if bossSoundNames[name] then
		play(name, SETTINGS.BossVolume)
	elseif not abilitySoundNames[name] then
		Sfx.PlayWeapon(name, own)
	elseif own then
		play(name, SETTINGS.AbilityVolume)
	end
end

-- Silah sesi: kendi silahın tam, takım arkadaşınınki TeammateVolume kadar. Aynı anda MaxWeaponSounds'tan
-- fazla silah sesi çalmaz. Doluysa takım arkadaşının yeni sesi atlanır; kendi yeni sesin önce takım
-- arkadaşının, o yoksa kendinin en eski sesini keser (uzun kuyruklar yeni atışı susturmasın).
function Sfx.PlayWeapon(name: string, own: boolean)
	if not own and SETTINGS.TeammateVolume <= 0 then
		return -- takım arkadaşının silah sesleri kapalı
	end
	local playing = 0
	local oldestMate: AudioPlayer? = nil
	local oldestOwn: AudioPlayer? = nil
	local mateAt, ownAt = math.huge, math.huge
	for _, player in weaponPlayers do
		if player.IsPlaying then
			playing += 1
			local at = startedAt[player] or 0
			if teammatePlayer[player] then
				if at < mateAt then
					oldestMate, mateAt = player, at
				end
			elseif at < ownAt then
				oldestOwn, ownAt = player, at
			end
		end
	end
	if playing >= SETTINGS.MaxWeaponSounds then
		if not own then
			return
		end
		local victim = oldestMate or oldestOwn
		if victim then
			playIds[victim] = (playIds[victim] or 0) + 1 -- bekleyen kısılma iptal
			victim:Stop()
		end
	end
	local player = play(name, SETTINGS.WeaponVolume * (if own then 1 else SETTINGS.TeammateVolume))
	if player then
		teammatePlayer[player] = not own
		startedAt[player] = os.clock()
	end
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
