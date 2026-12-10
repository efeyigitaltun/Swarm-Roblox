--!strict
-- İstemcinin tek giriş noktası. Controller'lar sabit sırayla başlatılır.
local Controllers = script.Parent:WaitForChild("Controllers")

local CONTROLLER_ORDER = {
	"MobSyncController", -- önce ağ: diğerleri mob verisini okur
	"UIController",
	"PartyController",
	"RunController",
	"MobRenderer",
	"ProjectileRenderer",
	"OrbRenderer",
}

local loaded = {}
for _, name in CONTROLLER_ORDER do
	local module = Controllers:WaitForChild(name)
	local controller = (require :: any)(module)
	controller:Init()
	table.insert(loaded, controller)
end

for _, controller in loaded do
	task.spawn(function()
		controller:Start()
	end)
end

print("[Client] Tüm controller'lar hazır")
