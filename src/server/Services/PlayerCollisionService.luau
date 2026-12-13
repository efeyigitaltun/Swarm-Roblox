--!strict
-- Oyuncular birbirinin içinden geçer (lobi ve run). Karakterin bütün parçaları "Players" çarpışma
-- grubuna alınır; grup kendisiyle çarpışmaz, haritayla (Default grubu) çarpışmaya devam eder.
-- Moblar ve bosslar fiziksel değildir (sunucuda düz tablo), onlar bundan etkilenmez.
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")

local GROUP = "Players"

local PlayerCollisionService = {
	Name = "PlayerCollisionService",
}

local function setGroup(instance: Instance)
	if instance:IsA("BasePart") then
		instance.CollisionGroup = GROUP
	end
end

local function onCharacter(character: Model)
	for _, descendant in character:GetDescendants() do
		setGroup(descendant)
	end
	-- Aksesuarlar ve araçlar karakter kurulduktan sonra da eklenebilir.
	character.DescendantAdded:Connect(setGroup)
end

local function watch(player: Player)
	player.CharacterAdded:Connect(onCharacter)
	if player.Character then
		onCharacter(player.Character)
	end
end

function PlayerCollisionService:Init()
	if not PhysicsService:IsCollisionGroupRegistered(GROUP) then
		PhysicsService:RegisterCollisionGroup(GROUP)
	end
	PhysicsService:CollisionGroupSetCollidable(GROUP, GROUP, false)
end

function PlayerCollisionService:Start()
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
end

return PlayerCollisionService
