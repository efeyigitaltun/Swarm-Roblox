-- Kızıl Gelgit haritasını Studio'da kurar (komut satırı ya da Studio MCP; Play'de değil).
-- Önce: CrimsonTide.glb'yi 3D Importer ile içe aktarın ve KG_*.png dokularını yükleyin (Hidora Games grubu).
-- İçe aktarılan MeshPart'lar SOURCE'un altında, adları KG_<ad> olmalı. Script onları kopyalar, manifest.json'daki
-- yere ve boya koyar, çarpışmasız yapar; zemin, sınır duvarı, doğma noktaları ve köz parçasını ekler.
-- Yer: glTF ekseni = Roblox ekseni, su yüzeyi Y = 0, tapınak (0, 0, 0), arena merkezi (0, 0, 132).
-- Sonra: Workspace.CrimsonTide'a sağ tık > Save to File > maps/CrimsonTide.rbxm.
local SOURCE = workspace -- içe aktarılan modelin üstü
local TEXTURES = { -- yüklenen dokuların ID'leri
	KG_Govde = "rbxassetid://0",
	KG_Cati = "rbxassetid://0",
	KG_Kiyi = "rbxassetid://0",
	KG_Yansima = "rbxassetid://0",
	KG_Su1 = "rbxassetid://0",
	KG_Su2 = "rbxassetid://0",
}
-- Tapınağın dünyadaki yeri (arena merkezi 3000, 0, 3000). ±4096 studun dışına taşımayın: mob konumları ağda oraya
-- kadar sığar (Net/MobProtocol), dışında moblar ve bosslar başka yerde çizilir.
local ORIGIN = Vector3.new(3000, 0, 2868)
local ARENA = Vector3.new(0, 0, 132)
local RADIUS = 72
local WALLS, WALL_HEIGHT = 48, 90

-- ad, doku, boy, merkez (manifest.json)
local PARTS = {
	{ "Govde", "KG_Govde", { 55.0, 31.505, 38.7 }, { 0.0, 15.4575, 2.25 } },
	{ "Ceneler", "KG_Govde", { 52.2849, 23.7148, 17.8779 }, { 0.0, 15.1611, 1.1487 } },
	{ "Cati", "KG_Cati", { 64.665, 14.6891, 32.2693 }, { -0.0, 42.2346, -0.0077 } },
	{ "Sacak", "KG_Cati", { 64.5405, 23.5469, 32.8148 }, { -0.0041, 34.3435, 0.0075 } },
	{ "Boynuzlar", "KG_Cati", { 54.7117, 23.5566, 9.0015 }, { -0.0085, 45.1797, -1.9359 } },
	{ "Dugumler", "KG_Cati", { 38.9242, 4.7019, 3.6506 }, { 0.0019, 23.8557, 12.4397 } },
	{ "Kayalar", "KG_Kiyi", { 76.2669, 6.169, 34.5786 }, { -0.4578, 1.4389, 6.2992 } },
	{ "Kemikler", "KG_Kiyi", { 58.9015, 6.3875, 9.5919 }, { 0.0599, 4.5688, 17.2532 } },
	{ "Figur", "KG_Kiyi", { 4.8072, 8.7999, 2.6836 }, { 0.0104, 9.0699, 11.5906 } },
	{ "Yansima", "KG_Yansima", { 75.3714, 57.6566, 40.7548 }, { -0.3695, -28.138, 3.2774 } },
	{ "YansimaFigur", "KG_Yansima", { 4.7395, 8.7979, 2.7157 }, { 0.0728, -9.0689, 11.6066 } },
	{ "Muhur", nil, { 152.0643, 0.0, 152.0644 }, { 0.0, 0.0, 132.0 } },
	{ "Hatlar", nil, { 142.3704, 0.0, 142.3704 }, { 0.0, 0.0, 132.0 } },
	{ "Su1", "KG_Su1", { 2048.0, 900.0, 2048.0 }, { 0.0, -450.0, 132.0 } },
	{ "Su2", "KG_Su2", { 2048.0, 900.0, 2048.0 }, { 0.0, -450.0, 132.0 } },
	{ "Halka", nil, { 2.0, 0.0, 2.0 }, { 0.0, 0.0, -0.0 } },
}
-- Yükseklik (stud) ve görünüş; yazılmayanlar olduğu yerde, mat ve dokulu.
local LOOK = {
	Su1 = { Lift = -0.12, Folder = "Deniz", Transparency = 0.55 },
	Su2 = { Lift = -0.35, Folder = "Deniz", Transparency = 0.6 },
	Yansima = { Lift = -0.12, Folder = "Deniz" },
	Muhur = { Lift = 0.04, Folder = "Muhur", Color = Color3.fromRGB(190, 26, 20), Transparency = 0.5, Neon = true },
	Hatlar = { Lift = 0.03, Folder = "Muhur", Color = Color3.fromRGB(120, 22, 20), Transparency = 0.6, Neon = true },
	Halka = { Folder = "Muhur", Color = Color3.fromRGB(120, 205, 215), Transparency = 1, Neon = true },
	-- Uzak plan figürü ve sudaki yansıması ayrı klasörde: klasör silinirse harita bozulmaz.
	Figur = { Folder = "Figur" },
	YansimaFigur = { Lift = -0.12, Folder = "Figur" },
}

local old = workspace:FindFirstChild("CrimsonTide")
if old then
	old.Name = "CrimsonTide_Eski"
	old.Parent = game:GetService("ServerStorage")
end

local model = Instance.new("Model")
model.Name = "CrimsonTide"
model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent

local function folder(name)
	local found = model:FindFirstChild(name)
	if not found then
		found = Instance.new("Folder")
		found.Name = name
		found.Parent = model
	end
	return found
end

local function decor(part)
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
end

for _, row in PARTS do
	local name, texture, size, center = row[1], row[2], row[3], row[4]
	local look = LOOK[name] or {}
	local source = SOURCE:FindFirstChild("KG_" .. name, true)
	assert(source and source:IsA("MeshPart"), "KG_" .. name .. " MeshPart'ı bulunamadı")
	local part = source:Clone()
	part:ClearAllChildren()
	part.Name = name
	decor(part)
	part.Size = Vector3.new(size[1], math.max(size[2], 0.001), size[3])
	part.CFrame = CFrame.new(ORIGIN + Vector3.new(center[1], center[2] + (look.Lift or 0), center[3]))
	part.Material = if look.Neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
	part.Color = look.Color or Color3.new(1, 1, 1)
	part.Transparency = look.Transparency or 0
	part.TextureID = if texture then TEXTURES[texture] else ""
	part.DoubleSided = false
	part.Parent = folder(look.Folder or "Tapinak")
end

local function block(name, parent, size, cframe)
	local part = Instance.new("Part")
	part.Name = name
	decor(part)
	part.Transparency = 1
	part.Size = size
	part.CFrame = cframe
	part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	part.Parent = folder(parent)
	return part
end

local center = ORIGIN + ARENA
-- Zemin: üstü tam su yüzeyinde duran disk. Duvarın dışında zemin yok: dirilme ve atılma oraya yer seçmez.
local floor = block(
	"Zemin",
	"Carpisma",
	Vector3.new(4, (RADIUS + 2) * 2, (RADIUS + 2) * 2),
	CFrame.new(center - Vector3.new(0, 2, 0)) * CFrame.Angles(0, 0, math.pi / 2)
)
floor.Shape = Enum.PartType.Cylinder
floor.CanCollide, floor.CanQuery = true, true
for i = 1, WALLS do
	local wall = block(
		"Duvar",
		"Carpisma",
		Vector3.new(2, WALL_HEIGHT, 2 * (RADIUS + 2) * math.tan(math.pi / WALLS)),
		CFrame.new(center)
			* CFrame.Angles(0, i * 2 * math.pi / WALLS, 0)
			* CFrame.new(RADIUS + 1, WALL_HEIGHT / 2 - 2, 0)
	)
	wall.CanCollide, wall.CanQuery = true, true
end

block("PlayerSpawn", "Noktalar", Vector3.new(12, 1, 12), CFrame.new(center + Vector3.new(0, 0.5, 0)))
block("BossSpawn", "Noktalar", Vector3.new(2, 0.2, 2), CFrame.new(center + Vector3.new(0, 0.1, -46)))
for i = 1, 24 do
	local angle = i * 2 * math.pi / 24
	block(
		"MobSpawn",
		"Noktalar",
		Vector3.new(2, 0.2, 2),
		CFrame.new(center + Vector3.new(math.cos(angle) * 66, 0.1, math.sin(angle) * 66))
	)
end
local area = block("MobArea", "Noktalar", Vector3.new(RADIUS * 2, 1, RADIUS * 2), CFrame.new(center))
area:SetAttribute("Round", true)

local ember = block("Kor", "Deniz", Vector3.new(230, 1, 230), CFrame.new(center + Vector3.new(0, 1, 0)))
local emitter = Instance.new("ParticleEmitter")
emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
emitter.Color = ColorSequence.new(Color3.fromRGB(255, 96, 40), Color3.fromRGB(200, 20, 10))
emitter.LightEmission = 1
emitter.Brightness = 3
emitter.Size = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.05),
	NumberSequenceKeypoint.new(0.3, 0.32),
	NumberSequenceKeypoint.new(1, 0),
})
emitter.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.15, 0.1),
	NumberSequenceKeypoint.new(1, 1),
})
emitter.Lifetime = NumberRange.new(7, 11)
emitter.Rate = 14
emitter.Speed = NumberRange.new(2, 5)
emitter.SpreadAngle = Vector2.new(35, 35)
emitter.Acceleration = Vector3.new(0.5, 0.2, 0)
emitter.EmissionDirection = Enum.NormalId.Top
emitter.Parent = ember

model.WorldPivot = CFrame.new(center)
model.Parent = workspace
-- Ölçü kontrolü
local temple = model.Tapinak.Govde.Position
print(
	("[Kurulum] arena merkezi %s, tapınağa uzaklık %.1f, sınır çapı %d"):format(
		tostring(center),
		(Vector3.new(ORIGIN.X, 0, ORIGIN.Z) - Vector3.new(center.X, 0, center.Z)).Magnitude,
		RADIUS * 2
	),
	temple
)
