--!strict
-- Soul yetenek sesi (Config/Sounds AbilitySounds): tanımlı değilse hiçbir şey yapmaz. Bir anın birden çok sesi varsa
-- sırayla çalar. Q ve ultinin kullanılma anını run motoru ve antrenman alanı kendisi çalar (Play); yetenekler sadece
-- sonradan gelen anlarını (iniş, patlama) çalar. Pasif sesleri seyrektir (PassiveSoundGap, PassiveSharedGap).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)

local turns: { [Player]: { [string]: number } } = setmetatable({}, { __mode = "k" }) :: any

local passiveAt: { [Player]: { Any: number, Souls: { [string]: number } } } = setmetatable({}, { __mode = "k" }) :: any

local SoulSound = {}

-- Pasif sesi şimdi çalabilir mi; çalabiliyorsa anı kaydeder.
local function passiveReady(owner: Player, soulId: string): boolean
	local sounds = Config.Sounds
	if sounds.PassiveAlwaysHeard[soulId] then
		return true
	end
	local now = os.clock()
	local last = passiveAt[owner]
	if last == nil then
		last = { Any = -math.huge, Souls = {} }
		passiveAt[owner] = last
	end
	if
		now - last.Any < sounds.PassiveSharedGap
		or now - (last.Souls[soulId] or -math.huge) < sounds.PassiveSoundGap
	then
		return false
	end
	last.Any = now
	last.Souls[soulId] = now
	return true
end

function SoulSound.Play(owner: Player, soulId: string, event: string, ctx: Types.Context)
	local events = Config.Sounds.AbilitySounds[soulId]
	local names = events and events[event]
	if names == nil or #names == 0 then
		return
	end
	if event == "Passive" and not passiveReady(owner, soulId) then
		return
	end
	local mine = turns[owner]
	if mine == nil then
		mine = {}
		turns[owner] = mine
	end
	local key = `{soulId}.{event}`
	local turn = (mine[key] or 0) % #names + 1
	mine[key] = turn
	ctx.PlaySound(owner, names[turn])
end

return SoulSound
