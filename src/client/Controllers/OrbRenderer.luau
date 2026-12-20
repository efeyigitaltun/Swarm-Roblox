--!strict
-- XP orb'u görselleri. Sadece görsel: orb'u sunucu toplar ve XP'yi sunucu yazar.
--
--   * Yerdeki orb'lar havuzdan; doğduğu an bir kez yerleştirilir, sonra her karede dokunulmaz.
--   * Toplanan orb, toplayan oyuncuya doğru kısa bir uçuşla kaybolur.
--   * Model: ReplicatedStorage.Assets.Pickups.XpOrb (kök parça "Root"); yoksa yer tutucu top.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local OrbProtocol = require(ReplicatedStorage.Shared.Net.OrbProtocol)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local ModelTemplate = require(script.Parent.Parent.Util.ModelTemplate)
local Sfx = require(script.Parent.Parent.Util.Sfx)

type Orb = {
	Id: number,
	Root: BasePart,
	Position: Vector3,
	-- toplanma uçuşu
	Flying: boolean,
	FlyIndex: number,
	FlyStart: number,
	Target: Player?,
}

-- Görsel sabitler (denge değil).
local PARK = CFrame.new(0, 5200, 0)
local ROOT_HEIGHT = 3 -- sunucudaki Y oyuncu kök parçası yüksekliği
local HOVER = 0.7 -- orb'un yerden yüksekliği
local FLY_TIME = 0.2
-- Değere göre yer tutucu boyu ve rengi: { en az değer, boy, renk }
local TIERS = {
	{ 20, 1.3, Color3.fromRGB(190, 90, 255) },
	{ 5, 0.9, Color3.fromRGB(80, 230, 120) },
	{ 0, 0.6, Color3.fromRGB(80, 180, 255) },
}

local OrbRenderer = {
	Name = "OrbRenderer",
}

local free: { BasePart } = {}
local freeCount = 0
local placeholder = true
local offset = CFrame.identity
local orbs: { [number]: Orb } = {} -- id -> orb
local records: { Orb } = {}
local flying: { Orb } = {}
local flyingCount = 0

local moveParts: { BasePart } = {}
local moveCFrames: { CFrame } = {}
local lastMoveCount = 0
local queued = 0 -- bu karede taşınacak parça sayısı (moveParts'ın başı)

local function queue(part: BasePart, cframe: CFrame)
	queued += 1
	moveParts[queued] = part
	moveCFrames[queued] = cframe
end

local function release(orb: Orb)
	if orbs[orb.Id] == orb then
		orbs[orb.Id] = nil
	end
	freeCount += 1
	free[freeCount] = orb.Root
	queue(orb.Root, PARK)
	orb.Flying = false
	orb.Target = nil
	table.insert(records, orb)
end

local function stopFlying(orb: Orb)
	local last = flying[flyingCount]
	flying[orb.FlyIndex] = last
	last.FlyIndex = orb.FlyIndex
	flying[flyingCount] = nil
	flyingCount -= 1
end

local handlers: OrbProtocol.Handlers = {
	Spawn = function(id, value, x, y, z)
		local previous = orbs[id]
		if previous then
			if previous.Flying then
				stopFlying(previous)
			end
			release(previous)
		end
		if freeCount == 0 then
			return
		end
		local root = free[freeCount]
		free[freeCount] = nil
		freeCount -= 1

		local orb = table.remove(records)
		if orb == nil then
			orb = { Id = 0, Root = root, Position = Vector3.zero, Flying = false, FlyIndex = 0, FlyStart = 0 }
		end
		local o = orb :: Orb
		o.Id, o.Root, o.Flying, o.Target = id, root, false, nil
		o.Position = Vector3.new(x, y - ROOT_HEIGHT + HOVER, z)
		orbs[id] = o

		if placeholder then
			-- Sadece doğumda bir kez özellik yazılır.
			for _, tier in TIERS do
				if value >= tier[1] then
					root.Size = Vector3.one * tier[2]
					root.Color = tier[3]
					break
				end
			end
		end
		queue(root, CFrame.new(o.Position) * offset)
	end,
	Collect = function(id, userId)
		local orb = orbs[id]
		if orb == nil or orb.Flying then
			return
		end
		orb.Target = Players:GetPlayerByUserId(userId)
		if orb.Target == Players.LocalPlayer then
			Sfx.Play("XpPickup")
		end
		orb.Flying = true
		orb.FlyStart = os.clock()
		flyingCount += 1
		orb.FlyIndex = flyingCount
		flying[flyingCount] = orb
	end,
	Clear = function()
		for _, orb in orbs do
			if orb.Flying then
				stopFlying(orb)
			end
			release(orb)
		end
	end,
}

local function render()
	local now = os.clock()
	local i = flyingCount
	while i >= 1 do
		local orb = flying[i]
		i -= 1
		local alpha = (now - orb.FlyStart) / FLY_TIME
		local target = orb.Target
		local character = target and target.Character
		local root = character and character.PrimaryPart
		if alpha >= 1 or root == nil then
			stopFlying(orb)
			release(orb)
		else
			queue(orb.Root, CFrame.new(orb.Position:Lerp(root.Position, alpha)) * offset)
		end
	end

	for k = queued + 1, lastMoveCount do
		moveParts[k] = nil
		moveCFrames[k] = nil
	end
	lastMoveCount = queued
	if queued > 0 then
		workspace:BulkMoveTo(moveParts, moveCFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end
	queued = 0
end

-- Herkese açık API -------------------------------------------------------------------------

function OrbRenderer.GetStats(_self: typeof(OrbRenderer))
	local onGround = 0
	for _ in orbs do
		onGround += 1
	end
	return { Orbs = onGround, Flying = flyingCount, Free = freeCount }
end

function OrbRenderer:Init()
	local model, _, modelOffset = ModelTemplate.FromAssets("Pickups", "XpOrb", "OrbRenderer")
	local template: Instance
	if model then
		template, offset, placeholder = model, modelOffset, false
	else
		local part = Instance.new("Part")
		part.Name = "Root"
		part.Shape = Enum.PartType.Ball
		part.Size = Vector3.one * 0.6
		part.Material = Enum.Material.Neon
		part.Anchored = true
		ModelTemplate.QuietPart(part)
		template = part
	end

	local folder = Instance.new("Folder")
	folder.Name = "OrbModels"
	for i = 1, Config.Progression.MaxOrbs do
		local copy, root = ModelTemplate.CloneWithRoot(template)
		copy.Name = `XpOrb_{i}`
		if copy:IsA("Model") then
			copy:PivotTo(PARK)
		else
			root.CFrame = PARK
		end
		copy.Parent = folder
		freeCount += 1
		free[freeCount] = root
	end
	folder.Parent = workspace

	Remotes.OrbEvents.OnClientEvent:Connect(function(packet: buffer)
		if typeof(packet) ~= "buffer" then
			return
		end
		OrbProtocol.Decode(packet, handlers)
	end)
end

function OrbRenderer:Start()
	RunService.PreRender:Connect(function()
		debug.profilebegin("Swarm.OrbRenderer")
		render()
		debug.profileend()
	end)
end

return OrbRenderer
