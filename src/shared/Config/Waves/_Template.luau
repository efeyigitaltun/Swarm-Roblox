--!strict
-- ŞABLON: bir haritanın dalga tablosu. Kopyalayın, adını ID yapın (waves_xxx.luau).
-- Zaman çizelgesi run başından saniye cinsinden. Aynı anda birden fazla dalga aktif olabilir.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.WaveSetConfig = {
	Id = "waves_template",
	Waves = {
		{
			StartTime = 0,
			EndTime = 60,
			SpawnsPerSecond = 2,
			MaxAlive = 40,
			Mobs = { { MobId = "mob_slime", Weight = 1 } },
		},
	},
}

return config
