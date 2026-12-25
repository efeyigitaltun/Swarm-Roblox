--!strict
-- Soul yetenek sesi (Config/Sounds AbilitySounds): tanımlı değilse hiçbir şey yapmaz. Bir anın birden çok sesi varsa
-- sırayla çalar. Q ve ultinin kullanılma anını run motoru ve antrenman alanı kendisi çalar (Play); yetenekler sadece
-- sonradan gelen anlarını (iniş, patlama) çalar.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)

local turns: { [Player]: { [string]: number } } = setmetatable({}, { __mode = "k" }) :: any

local SoulSound = {}

function SoulSound.Play(owner: Player, soulId: string, event: string, ctx: Types.Context)
	local events = Config.Sounds.AbilitySounds[soulId]
	local names = events and events[event]
	if names == nil or #names == 0 then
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
