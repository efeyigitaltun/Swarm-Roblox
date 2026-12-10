--!strict
-- Lobi: portallar ve run sunucusuna geçiş. Portala giren oyuncular (1..MaxPlayers) geri sayım
-- bitince tek bir TeleportAsync ile aynı ayrılmış (reserved) sunucuya gider.
-- Değerler başlangıç değeridir.
local Types = require(script.Parent.Parent.Types)

local settings: Types.LobbySettings = {
	Portals = {
		{ Id = "portal_1", Position = Vector3.new(-14, 0, -30) },
		{ Id = "portal_2", Position = Vector3.new(14, 0, -30) },
	},
	PortalRadius = 7,
	MaxPlayers = 4,
	MinPlayers = 1,
	Countdown = 10,
	FullCountdown = 3,
	TeleportRetries = 3,
	RunWaitTime = 20,
	InviteTimeout = 30,
	PartyRequestLimit = 6,
	PartyRequestWindow = 3,
	ResultScreenTime = 10,
	ReviveShieldTime = 3,
}

return settings
