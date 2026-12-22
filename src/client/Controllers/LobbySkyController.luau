--!strict
-- Lobinin gökyüzü süsleri: gündüz 3D Fire Force güneşi, gece ay; ikisinden de ışık huzmeleri iner (Kişi 3).
-- Ayın kendisi Lighting.Sky'dadır (Config/Skies). Güneş ise mesh'tir (Assets.Lobby.LobiGunesi, yüzü -Z):
-- SUN_DIRECTION yönünde durur ve kamerayı biraz geriden izler, yürüyünce burnu ve dişleri derinlikli görünür.
-- Gerçek ışık (Lighting) bilerek başka yerden, soldan ve yüksekten gelir: güneşin durduğu yerden gelse oyuncunun
-- gördüğü yüzler ve zemin karanlık kalıyordu.
-- Huzmeler ay ya da güneş yönüne paralel Beam'lerdir, bu yüzden bakınca hepsi oradan çıkar gibi görünür.
-- Sadece istemcide ve lobi haritası Workspace'teyken çalışır.
local ContentProvider = game:GetService("ContentProvider")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)

local MAP_WAIT = 30 -- sn
local DAY_START, DAY_END = 6, 18 -- saat

-- Doğma noktasından bakınca Fuji'nin 33 derece solunda, 35 derece yüksekte.
local SUN_DIRECTION = (CFrame.Angles(0, math.rad(33), 0) * CFrame.Angles(math.rad(35), 0, 0)).LookVector
local SUN_DISTANCE = 400 -- stud; daha uzakta Atmosphere sisi güneşi soldurur
local SUN_SCALE = 29 -- stud; gövdenin yarıçapı (model 1 stud yarıçapla durur)
local SUN_TURN = CFrame.Angles(math.rad(8), math.rad(18), 0) -- yüz oyuncunun biraz yanına ve üstüne bakar
local SUN_PARALLAX = 0.3 -- 0: güneş kamerayla birebir gider, 1: dünyada sabit durur

-- Dokunun kenarları tamamen erir, içindeki ince ışık telleri boyuna yavaşça akar (TextureSpeed).
local RAY_TEXTURES = { "rbxassetid://124010709298228", "rbxassetid://132651088530244" }
type RayStyle = { Color: Color3, Glow: { { number } } }
local RAY_LENGTH = 1100 -- stud; uzun olunca huzme gökyüzünde kesilmez, güneşin ya da ayın dibine kadar çıkar
local RAY_TAPER = 0.8 -- üst genişlik / alt genişlik
local RAY_SEGMENTS = 40
-- Glow: { boyuna yer (0 zemin, 1 gökyüzü), parlaklık }. İki uç da sıfıra iner: ne yerde ne gökte kesik görünür.
local MOON_RAYS: RayStyle = {
	Color = Color3.fromRGB(240, 232, 205),
	Glow = { { 0, 0 }, { 0.025, 0.36 }, { 0.075, 0.52 }, { 0.2, 0.5 }, { 0.5, 0.24 }, { 1, 0 } },
}
local SUN_RAYS: RayStyle = {
	Color = Color3.fromRGB(255, 222, 150),
	Glow = { { 0, 0 }, { 0.025, 0.6 }, { 0.075, 0.9 }, { 0.2, 0.85 }, { 0.5, 0.4 }, { 1, 0 } },
}
-- Huzmenin yere değdiği yer (X, Z), genişliği ve parlaklık çarpanı. Bilerek düzensiz: birkaç güçlü huzme, aralarında
-- geniş ve silik olanlar. Eşit aralıklı ve aynı parlaklıkta olunca çizgi gibi duruyordu.
local RAYS = {
	{ X = -34, Z = 20, Width = 72, Power = 1 },
	{ X = -20, Z = -8, Width = 32, Power = 0.8 },
	{ X = 8, Z = -50, Width = 112, Power = 0.5 },
	{ X = 38, Z = 6, Width = 55, Power = 0.9 },
	{ X = 49, Z = -22, Width = 30, Power = 0.6 },
	{ X = 92, Z = -70, Width = 125, Power = 0.6 },
	{ X = 112, Z = 30, Width = 50, Power = 0.7 },
	{ X = -84, Z = -36, Width = 105, Power = 0.6 },
	{ X = -104, Z = 34, Width = 45, Power = 0.8 },
	{ X = -58, Z = -110, Width = 88, Power = 0.7 },
}
local RAY_DRIFT = 0.012 -- doku boyu / sn

local LobbySkyController = {
	Name = "LobbySkyController",
}

local function buildSun(): Model?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local folder = assets and assets:FindFirstChild("Lobby")
	local template = folder and folder:FindFirstChild("LobiGunesi")
	if template == nil or not template:IsA("Model") then
		warn("[LobbySkyController] Assets.Lobby.LobiGunesi yok, güneş çizilmeyecek")
		return nil
	end
	local sun = template:Clone()
	sun:ScaleTo(SUN_SCALE)
	return sun
end

local function buildRays(): Part
	local part = Instance.new("Part")
	part.Name = "LobiHuzmeleri"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = Vector3.one
	part.CFrame = CFrame.identity
	for index, ray in RAYS do
		local ground = Instance.new("Attachment")
		ground.Name = "Yer"
		ground.Position = Vector3.new(ray.X, -1, ray.Z)
		ground.Parent = part
		local top = Instance.new("Attachment")
		top.Name = "Gok"
		top.Parent = part
		local beam = Instance.new("Beam")
		beam.Attachment0 = ground
		beam.Attachment1 = top
		beam.FaceCamera = true
		beam.Segments = RAY_SEGMENTS
		beam.Width0 = ray.Width
		beam.LightEmission = 1
		beam.LightInfluence = 0
		beam.Texture = RAY_TEXTURES[index % #RAY_TEXTURES + 1]
		beam.TextureMode = Enum.TextureMode.Stretch
		beam.TextureSpeed = RAY_DRIFT * (1 + index % 3 * 0.4)
		beam:SetAttribute("Power", ray.Power)
		beam.Parent = part
	end
	return part
end

local function glowSequence(glow: { { number } }, power: number): NumberSequence
	local keypoints = {}
	for _, point in glow do
		table.insert(keypoints, NumberSequenceKeypoint.new(point[1], 1 - point[2] * power))
	end
	return NumberSequence.new(keypoints)
end

local function aimRays(part: Part, direction: Vector3, style: RayStyle)
	for _, beam in part:GetChildren() do
		if beam:IsA("Beam") and beam.Attachment0 and beam.Attachment1 then
			beam.Attachment1.Position = beam.Attachment0.Position + direction * RAY_LENGTH
			beam.Width1 = beam.Width0 * RAY_TAPER
			beam.Color = ColorSequence.new(style.Color)
			beam.Transparency = glowSequence(style.Glow, beam:GetAttribute("Power") :: number)
		end
	end
end

local function run()
	local mapName = Config.Lobby.MapModelName
	if mapName == nil or ReplicatedStorage:GetAttribute("ServerRole") == "Run" then
		return
	end
	local map = workspace:WaitForChild(mapName, MAP_WAIT)
	if map == nil then
		return
	end
	local sun, rays = buildSun(), buildRays()
	-- Dokusu gelmemiş Beam düz beyaz şerit, mesh gri görünür: önce yüklensinler.
	ContentProvider:PreloadAsync(if sun then { rays, sun } else { rays })
	local follow: RBXScriptConnection? = nil

	local function update()
		local active = map.Parent == workspace and ReplicatedStorage:GetAttribute("ServerRole") ~= "Run"
		local day = Lighting.ClockTime >= DAY_START and Lighting.ClockTime < DAY_END
		if follow then
			follow:Disconnect()
			follow = nil
		end
		if active and day then
			aimRays(rays, SUN_DIRECTION, SUN_RAYS)
			if sun then
				local anchor = Config.Lobby.SpawnPosition
				local facing = CFrame.lookAt(Vector3.zero, -SUN_DIRECTION) * SUN_TURN
				follow = RunService.PreRender:Connect(function()
					local camera = workspace.CurrentCamera
					if camera then
						local center = camera.CFrame.Position:Lerp(anchor, SUN_PARALLAX)
						sun:PivotTo(facing + center + SUN_DIRECTION * SUN_DISTANCE)
					end
				end)
			end
		elseif active then
			aimRays(rays, Lighting:GetMoonDirection(), MOON_RAYS)
		end
		if sun then
			sun.Parent = if active and day then workspace else nil
		end
		rays.Parent = if active then workspace else nil
	end

	update()
	map.AncestryChanged:Connect(update)
	Lighting:GetPropertyChangedSignal("ClockTime"):Connect(update)
	Lighting:GetPropertyChangedSignal("GeographicLatitude"):Connect(update)
	ReplicatedStorage:GetAttributeChangedSignal("ServerRole"):Connect(update)
end

function LobbySkyController:Init() end

function LobbySkyController:Start()
	task.spawn(run)
end

return LobbySkyController
