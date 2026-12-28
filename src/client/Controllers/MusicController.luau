--!strict
-- Oyun müzikleri: lobi, run'ın aşamaları, bosslar ve Endless Night (Config/Music). Sunucunun zaten yazdığı
-- niteliklerden (ServerRole, RunTime, BossId, EndlessWave) hangi müziğin çalacağını seçer ve yumuşak geçer.
-- Müzik başına bir AudioPlayer bir kez kurulur; hepsi tek bir AudioFader'dan hoparlöre gider. Dosyalar
-- sadece gerektiği yerde yüklenir (lobide lobi müzikleri, run'da run müzikleri).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Maps = require(ReplicatedStorage.Shared.Progression.Maps)
local SettingsStore = require(script.Parent.Parent.Util.SettingsStore)

local SETTINGS = Config.Music
local PLAYLIST_CHECK = 0.5 -- sn; listede sıradaki müziğe geçme zamanı bu aralıkla denetlenir
local BOSS_FADE_IN = 0.05 -- boss müziği vuruşla başlar, yavaşça açılmaz

type Scene = {
	Tracks: { string }, -- boş: müzik yok
	Boss: boolean,
}

local MusicController = {
	Name = "MusicController",
}

local localPlayer = Players.LocalPlayer :: Player
local fader: AudioFader
local players: { [string]: AudioPlayer } = {}
local fades: { [string]: Tween } = {}
local duckTween: Tween? = nil
local scene: Scene = { Tracks = {}, Boss = false }
local current: string? = nil
local quietUntil = 0 -- os.clock; ana boss ölünce zafer jingle'ı bitene kadar müzik yok
local switchToken = 0 -- bekleyen başlatma (boss sessizliği) eskidiyse iptal olur

local function wire(source: Instance, target: Instance)
	local link = Instance.new("Wire")
	link.SourceInstance = source
	link.TargetInstance = target
	link.Parent = source
end

local function build()
	local folder = Instance.new("Folder")
	folder.Name = "SwarmMusic"
	local output = Instance.new("AudioDeviceOutput")
	output.Parent = folder
	fader = Instance.new("AudioFader")
	fader.Name = "MusicFader"
	fader.Volume = SETTINGS.Volume
	fader.Parent = folder
	wire(fader, output)
	for name, track in SETTINGS.Tracks do
		if track.Id ~= "" then
			local player = Instance.new("AudioPlayer")
			player.Name = name
			player.Looping = true
			player.Volume = 0
			player.Parent = folder
			wire(player, fader)
			players[name] = player
		end
	end
	folder.Parent = SoundService
end

local function load(names: { string })
	for _, name in names do
		local player = players[name]
		if player and player.Asset == "" then
			player.Asset = SETTINGS.Tracks[name].Id
		end
	end
end

local function fade(name: string, volume: number, duration: number): Tween
	local old = fades[name]
	if old then
		old:Cancel()
	end
	local tween = TweenService:Create(
		players[name],
		TweenInfo.new(duration, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut),
		{ Volume = volume }
	)
	fades[name] = tween
	tween:Play()
	return tween
end

local function stopTrack(name: string, duration: number)
	local player = players[name]
	fade(name, 0, duration).Completed:Once(function(state)
		-- Kısılırken yeniden başlatıldıysa tween iptal olmuştur.
		if state == Enum.PlaybackState.Completed then
			player:Stop()
		end
	end)
end

local function startTrack(name: string, duration: number)
	load({ name })
	local player = players[name]
	-- Hâlâ kısılmakta olan müzik kaldığı yerden geri açılır; duran müzik baştan başlar.
	if not player.IsPlaying then
		player.Volume = 0
		player.TimePosition = 0
		player:Play()
	end
	fade(name, SETTINGS.Tracks[name].Volume, duration)
end

-- Çalanı kısar, delay sn sonra yenisini açar (0: ikisi üst üste geçer).
local function switchTo(name: string?, fadeOut: number, fadeIn: number, delay: number)
	switchToken += 1
	local token = switchToken
	local old = current
	current = name
	if old and old ~= name then
		stopTrack(old, fadeOut)
	end
	if name == nil then
		return
	end
	if delay <= 0 then
		startTrack(name, fadeIn)
	else
		task.delay(delay, function()
			if token == switchToken then
				startTrack(name, fadeIn)
			end
		end)
	end
end

-- Hangi müzik ---------------------------------------------------------------------------------
-- ID'si girilmemiş müzikler listeden çıkar.
local function available(names: { string }): { string }
	local list = {}
	for _, name in names do
		if players[name] then
			table.insert(list, name)
		end
	end
	return list
end

local function mainBossTime(): number?
	local mapId = ReplicatedStorage:GetAttribute("Map")
	local map = Maps.Resolve(if type(mapId) == "string" then mapId else nil)
	for _, entry in Config.Waves[map.WaveSet].Bosses or {} do
		if Config.Bosses[entry.BossId].Kind == "MainBoss" then
			return entry.Time
		end
	end
	return nil
end

local function stageTrack(): string
	local total = mainBossTime()
	local time = tonumber(ReplicatedStorage:GetAttribute("RunTime")) or 0
	local progress = if total and total > 0 then time / total else 0
	local track = SETTINGS.Stages[1].Track
	for _, stage in SETTINGS.Stages do
		if progress >= stage.From then
			track = stage.Track
		end
	end
	return track
end

local function pickScene(): Scene
	if ReplicatedStorage:GetAttribute("ServerRole") ~= "Run" then
		return { Tracks = available(SETTINGS.Lobby), Boss = false }
	end
	if localPlayer:GetAttribute("RunOverlay") == "Result" or os.clock() < quietUntil then
		return { Tracks = {}, Boss = false } -- zafer / yenilgi jingle'ı yalnız duyulsun
	end
	local bossId = ReplicatedStorage:GetAttribute("BossId")
	local boss = if type(bossId) == "string" then Config.Bosses[bossId] else nil
	if boss then
		local track = SETTINGS.Bosses[boss.Id]
			or (if boss.Kind == "MainBoss" then SETTINGS.MainBoss else SETTINGS.MidBoss)
		return { Tracks = available({ track }), Boss = true }
	end
	if type(ReplicatedStorage:GetAttribute("EndlessWave")) == "number" then
		return { Tracks = available(SETTINGS.Endless), Boss = false }
	end
	return { Tracks = available({ stageTrack() }), Boss = false }
end

local function update()
	local previous = scene
	scene = pickScene()
	if current and table.find(scene.Tracks, current) then
		return -- çalan müzik yeni durumda da geçerli
	end
	if #scene.Tracks == 0 then
		if current then
			switchTo(nil, SETTINGS.BossFadeOut, 0, 0)
			-- Hâlâ yavaşça kısılmakta olan (ör. az önce ölen boss'un) müziği de hemen biter.
			for name, player in players do
				if player.IsPlaying then
					stopTrack(name, SETTINGS.BossFadeOut)
				end
			end
		end
	elseif scene.Boss then
		switchTo(scene.Tracks[1], SETTINGS.BossFadeOut, BOSS_FADE_IN, SETTINGS.BossGap)
	else
		-- Lobi her girişte rastgele biriyle başlar; Endless Night listenin başından.
		local lobby = ReplicatedStorage:GetAttribute("ServerRole") ~= "Run"
		local first = scene.Tracks[if lobby then math.random(#scene.Tracks) else 1]
		-- Boss ölünce önce onun müziği biter, sonra kale müziği açılır; diğerlerinde ikisi üst üste geçer.
		switchTo(first, SETTINGS.FadeOut, SETTINGS.FadeIn, if previous.Boss then SETTINGS.FadeOut else 0)
	end
end

-- Listede (lobi, Endless Night) çalan müziğin sonu yaklaşınca sıradakine geçer.
local function stepPlaylist()
	local name = current
	if name == nil or #scene.Tracks < 2 then
		return
	end
	local player = players[name]
	local length = player.TimeLength
	if player.IsPlaying and length > 0 and player.TimePosition >= length - SETTINGS.Crossfade then
		local index = table.find(scene.Tracks, name) or 0
		switchTo(scene.Tracks[index % #scene.Tracks + 1], SETTINGS.Crossfade, SETTINGS.Crossfade, 0)
	end
end

-- Genel yükseklik: Config x oyuncunun ayarı, kart seçerken ve düşünce kısık.
local function faderVolume(): number
	local ducked = localPlayer:GetAttribute("CardPickOpen") == true or localPlayer:GetAttribute("RunOverlay") == "Down"
	return SETTINGS.Volume * SettingsStore.Volume("Music") * (if ducked then SETTINGS.DuckVolume else 1)
end

local function updateDuck()
	local tween = TweenService:Create(fader, TweenInfo.new(SETTINGS.DuckTime), { Volume = faderVolume() })
	duckTween = tween
	tween:Play()
end

-- Ayar çubuğu sürüklenirken ses hemen değişir.
local function onVolumeSetting()
	if duckTween then
		duckTween:Cancel()
	end
	fader.Volume = faderVolume()
end

local function preload()
	if ReplicatedStorage:GetAttribute("ServerRole") ~= "Run" then
		load(SETTINGS.Lobby)
		return
	end
	-- Boss müziği tam vuruşta girsin: run müziklerinin hepsi baştan yüklenir.
	for _, stage in SETTINGS.Stages do
		load({ stage.Track })
	end
	load(SETTINGS.Endless)
	load({ SETTINGS.MidBoss, SETTINGS.MainBoss })
	for _, track in SETTINGS.Bosses do
		load({ track })
	end
end

-- Test için: şu an seçili müzik ve bütün müziklerin durumu.
function MusicController.GetState(_self: typeof(MusicController)): { [string]: any }
	local tracks = {}
	for name, player in players do
		tracks[name] = {
			Playing = player.IsPlaying,
			Volume = player.Volume,
			Position = player.TimePosition,
			Length = player.TimeLength,
			Ready = player.IsReady,
		}
	end
	return { Current = current, Fader = fader.Volume, Tracks = tracks }
end

function MusicController:Init()
	build()
end

function MusicController:Start()
	if not SETTINGS.Enabled then
		return
	end
	preload()
	-- Endless Night ana boss ölünce başlar ve o an zafer jingle'ı çalar (UIController / RunController).
	local wasEndless = ReplicatedStorage:GetAttribute("EndlessWave") ~= nil
	ReplicatedStorage:GetAttributeChangedSignal("EndlessWave"):Connect(function()
		local endless = ReplicatedStorage:GetAttribute("EndlessWave") ~= nil
		if endless and not wasEndless then
			quietUntil = os.clock() + SETTINGS.VictoryQuiet
			task.delay(SETTINGS.VictoryQuiet, update)
		elseif not endless then
			quietUntil = 0
		end
		wasEndless = endless
		update()
	end)
	for _, attribute in { "RunTime", "BossId", "Map" } do
		ReplicatedStorage:GetAttributeChangedSignal(attribute):Connect(update)
	end
	ReplicatedStorage:GetAttributeChangedSignal("ServerRole"):Connect(function()
		preload()
		update()
	end)
	localPlayer:GetAttributeChangedSignal("RunOverlay"):Connect(function()
		update()
		updateDuck()
	end)
	localPlayer:GetAttributeChangedSignal("CardPickOpen"):Connect(updateDuck)
	SettingsStore.Observe("Music", onVolumeSetting)
	update()
	updateDuck()
	while true do
		task.wait(PLAYLIST_CHECK)
		stepPlaylist()
	end
end

return MusicController
