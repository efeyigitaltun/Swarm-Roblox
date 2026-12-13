--!strict
-- Mobların üstünde uçan hasar sayıları. Sadece görsel ayar; hasar ve krit sunucuda hesaplanır.
-- Performans: sunucu oyuncu başına tick'te en fazla MaxPerTick sayı gönderir (kritler önce),
-- istemci en fazla MaxVisible sayı çizer (havuz; dolunca en eski sayı yeniden kullanılır).
local Types = require(script.Parent.Parent.Types)

local settings: Types.DamageNumberSettings = {
	Enabled = true,
	ShowTeammates = false,
	MaxPerTick = 6,
	MaxVisible = 30,
	Lifetime = 0.8,
	RiseHeight = 3,
	HeightOffset = 1,
	Spread = 1.2,
	TextSize = 22,
	CritTextSize = 32,
	Color = Color3.fromRGB(255, 255, 255),
	CritColor = Color3.fromRGB(255, 190, 30),
	TeammateColor = Color3.fromRGB(190, 190, 190),
	StrokeColor = Color3.fromRGB(20, 12, 10),
}

return settings
