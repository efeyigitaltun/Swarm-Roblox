--!strict
-- Soul atılmaları ve sıçramaları (sunucu: Core/PlayerDash). Bitiş noktasını sunucu verir; karakteri istemci yönettiği
-- için hareket burada, akıcı oynatılır. steer > 0 ise (Blast God sıçraması) oyuncu havadayken hareket tuşlarıyla o hızda
-- kayar; duvardan geçmez, zeminsiz yere kaymaz. Sıçramanın eğrisi Util/BlastGodPose'dadır. hold > 0 ise vardığı yerde o kadar sn kıpırdamadan durur.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local BlastGodPose = require(script.Parent.Parent.Util.BlastGodPose)

local WALL_GAP = 2 -- stud; kayarken duvarın bu kadar önünde durur
local GROUND_UP = 4 -- stud; zemin ışını bu kadar yukarıdan başlar
local GROUND_DOWN = Vector3.new(0, -16, 0)
local MOVED_AWAY = 12 -- stud; dururken karakter bundan uzağa taşındıysa (ışınlama) hareket sürdürülmez

local DashController = {
	Name = "DashController",
}

local current: RBXScriptConnection? = nil

local function stop()
	if current then
		current:Disconnect()
		current = nil
	end
end

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.RespectCanCollide = true
params.IgnoreWater = true

local function excludeCharacters()
	local characters: { Instance } = {}
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(characters, player.Character)
		end
	end
	params.FilterDescendantsInstances = characters
end

-- base: oyuncunun altındaki yerde duran kök konumu. Hareket yönünde kaymış halini döner; önü duvarsa ya da
-- altında zemin yoksa base'i döner. rootHeight: kökün zeminden yüksekliği.
local function drift(base: Vector3, move: Vector3, distance: number, rootHeight: number): Vector3
	local flat = Vector3.new(move.X, 0, move.Z)
	if flat.Magnitude < 1e-3 or distance <= 0 then
		return base
	end
	if flat.Magnitude > 1 then
		flat = flat.Unit
	end
	if workspace:Raycast(base, flat.Unit * (distance + WALL_GAP), params) then
		return base
	end
	local point = base + flat * distance
	local ground = workspace:Raycast(point + Vector3.new(0, GROUND_UP, 0), GROUND_DOWN, params)
	if ground == nil then
		return base
	end
	return Vector3.new(point.X, ground.Position.Y + rootHeight, point.Z)
end

function DashController:Init()
	Remotes.PlayerDash.OnClientEvent:Connect(
		function(target: Vector3, duration: number, height: number, steer: number, hold: number, stay: boolean)
			stop()
			local character = Players.LocalPlayer.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			if not (root and root:IsA("BasePart")) then
				return
			end
			local humanoid = (character :: Model):FindFirstChildOfClass("Humanoid")
			local start = root.Position
			if stay then
				-- Sunucunun konumu yürürken geridedir: oyuncu olduğu yerde durur, sadece yüksekliği yere iner.
				target = Vector3.new(start.X, target.Y, start.Z)
			end
			local elapsed = 0
			local last = start -- son konduğu yer
			local steering = steer > 0 and humanoid ~= nil
			local rootHeight = if humanoid then humanoid.HipHeight + root.Size.Y / 2 else 0
			if steering then
				excludeCharacters()
			end
			current = RunService.PreSimulation:Connect(function(dt)
				if root.Parent == nil or (root.Position - last).Magnitude > MOVED_AWAY then
					stop()
					return
				end
				-- Oyun durduysa (kart ekranı, sinematik) kök sabitlenir: hareket bekler, oyun sürünce kaldığı yerden devam eder.
				if root.Anchored then
					return
				end
				elapsed += dt
				local alpha = math.min(elapsed / math.max(duration, 1 / 60), 1)
				if steering and humanoid then
					-- Yatayda ikisi birlikte kayar; yükseklik iniş noktasının zeminine göre (zıplarken basılınca da doğru).
					local here = start:Lerp(target, alpha)
					local base = Vector3.new(here.X, target.Y, here.Z)
					local moved = drift(base, humanoid.MoveDirection, steer * dt, rootHeight) - base
					start += Vector3.new(moved.X, 0, moved.Z)
					target += moved
				end
				local lift = Vector3.new(0, height * BlastGodPose.Height(alpha), 0)
				last = start:Lerp(target, alpha) + lift
				root.CFrame = CFrame.new(last) * root.CFrame.Rotation
				root.AssemblyLinearVelocity = Vector3.zero
				if elapsed >= duration + hold then
					stop()
				end
			end)
		end
	)
end

function DashController:Start() end

return DashController
