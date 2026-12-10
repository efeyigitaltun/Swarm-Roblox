--!strict
-- Bu sunucu lobi mi, run mı?
--
-- Tek place kullanılır: lobi, portaldan aynı place'in ayrılmış (reserved) sunucusuna teleport eder.
--   * Ayrılmış sunucu (PrivateServerId dolu, sahibi yok)  -> "Run"
--   * Diğer her sunucu (genel sunucu, VIP sunucu)         -> "Lobby"
--   * Studio: Workspace'in "SwarmServerRole" niteliği ("Lobby" / "Run") varsa o; yoksa "Lobby".
--     Studio'da teleport çalışmadığı için lobi, geri sayım bitince run'ı aynı sunucuda başlatır
--     ve rolü Set("Run") ile değiştirir.
--
-- Rol ReplicatedStorage'ın "ServerRole" niteliğinde de yayınlanır (istemci HUD'u buna göre gösterir).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

export type Role = "Lobby" | "Run"

local ServerRole = {}

local function detect(): Role
	if RunService:IsStudio() then
		local override = workspace:GetAttribute("SwarmServerRole")
		return if override == "Run" then "Run" else "Lobby"
	end
	if game.PrivateServerId ~= "" and game.PrivateServerOwnerId == 0 then
		return "Run"
	end
	return "Lobby"
end

local role: Role = detect()
local changed = Instance.new("BindableEvent")
ReplicatedStorage:SetAttribute("ServerRole", role)

function ServerRole.Get(): Role
	return role
end

-- Sadece Studio'daki teleport benzetimi için: lobi sunucusu run'a dönüşür.
function ServerRole.Set(newRole: Role)
	if newRole == role then
		return
	end
	role = newRole
	ReplicatedStorage:SetAttribute("ServerRole", role)
	changed:Fire(role)
end

ServerRole.Changed = changed.Event

return ServerRole
