--!strict
-- Oyuncuyu kısa sürede bir noktaya taşır (Soul atılmaları ve sıçramaları). Bitiş noktasını sunucu seçer: duvardan
-- geçmez, zeminsiz yere bırakmaz. Karakteri istemci yönettiği için hareketi DashController oynatır (Remotes.PlayerDash).
-- Run motoru (SwarmService) ve antrenman alanı (TrainingService) kullanır; içerik modülleri ctx.DashPlayer çağırır.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local SecurityService = require(ServerScriptService.Server.Services.SecurityService)

local WALL_GAP = 2 -- stud; duvarın bu kadar önünde durur
local GROUND_UP = 4 -- stud; zemin ışını bitiş noktasının bu kadar üstünden başlar
local GROUND_DOWN = Vector3.new(0, -16, 0)
local STEPS = 6 -- zemin yoksa mesafe bu kadar parçada kısalır

local PlayerDash = {}

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.RespectCanCollide = true
params.IgnoreWater = true

-- from: oyuncunun yerde duran kök konumu (ctx.GetPlayerPosition). confine: noktayı oyun alanına kırpar.
-- height: yay çizen sıçramanın tepe yüksekliği. steer: oyuncu havadayken hareket tuşlarıyla bu hızda (stud/sn) kayar
-- (istemci oynatır; yürüme hızını aşmaz, hız kontrolü aynen işler). Dönüş: bitiş noktası (taşınamadıysa from; steer
-- kaymasını içermez). distance 0 ve steer 0 ise oyuncu istemcideki kendi yerinde durur: sunucunun bildiği konum yürürken
-- biraz geridedir, oraya çekilmez. hold: vardığı yerde bu kadar sn kıpırdamadan durur (istemci tutar; sersemleme sayılmaz).
function PlayerDash.Move(
	player: Player,
	from: Vector3,
	direction: Vector3,
	distance: number,
	duration: number,
	height: number,
	steer: number,
	hold: number,
	confine: (Vector3) -> Vector3
): Vector3
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not (root and root:IsA("BasePart") and humanoid) or humanoid.Health <= 0 then
		return from
	end
	local characters: { Instance } = {}
	for _, other in Players:GetPlayers() do
		if other.Character then
			table.insert(characters, other.Character)
		end
	end
	params.FilterDescendantsInstances = characters

	local stay = distance <= 0 and steer <= 0
	local flat = Vector3.new(direction.X, 0, direction.Z)
	local target = from
	if flat.Magnitude > 1e-3 and distance > 0 then
		flat = flat.Unit
		local wall = workspace:Raycast(from, flat * (distance + WALL_GAP), params)
		if wall then
			distance = math.max(wall.Distance - WALL_GAP, 0)
		end
		local rootHeight = humanoid.HipHeight + root.Size.Y / 2
		for step = STEPS, 1, -1 do
			local point = confine(from + flat * (distance * step / STEPS))
			local ground = workspace:Raycast(point + Vector3.new(0, GROUND_UP, 0), GROUND_DOWN, params)
			if ground then
				target = Vector3.new(point.X, ground.Position.Y + rootHeight, point.Z)
				break
			end
		end
	end
	SecurityService:AllowTeleport(player, target)
	Remotes.PlayerDash:FireClient(player, target, duration, height, math.min(steer, humanoid.WalkSpeed), hold, stay)
	return target
end

return PlayerDash
