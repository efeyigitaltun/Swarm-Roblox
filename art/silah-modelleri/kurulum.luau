-- Studio komut satırı betiği: içe aktarılan .glb modellerini oyunun beklediği hâle getirir.
-- 1) Projectiles ve Effects klasörlerindeki .glb'leri Studio'da 3D Importer ile içe aktarın (ayarlar ve renk dönüşümü: art/README.md).
-- 2) Bu dosyanın tamamını komut satırına (View > Command Bar) yapıştırıp çalıştırın.
-- 3) ReplicatedStorage.Assets altında oluşan her modeli assets/Projectiles ya da assets/Effects'e <ad>.rbxm olarak kaydedin.
local MODELS = {
	BloodShot = {
		Folder = "Projectiles",
		Size = Vector3.new(2.049, 0.974, 3.789),
		Center = Vector3.new(0.025, 0.099, 0.919),
	},
	EchoArrow = {
		Folder = "Projectiles",
		Size = Vector3.new(1.988, 2.012, 16.24),
		Center = Vector3.new(0.02, 0.008, 5.5),
	},
	Icicle = { Folder = "Projectiles", Size = Vector3.new(1.14, 0.911, 8.7), Center = Vector3.new(0, 0, 1.49) },
	Kunai = { Folder = "Projectiles", Size = Vector3.new(0.598, 0.234, 3.684), Center = Vector3.new(0, 0, 0.618) },
	LavaBall = {
		Folder = "Projectiles",
		Size = Vector3.new(1.99, 1.99, 4.711),
		Center = Vector3.new(-0.01, -0.026, 1.434),
	},
	LavaShard = {
		Folder = "Projectiles",
		Size = Vector3.new(0.738, 0.776, 2.48),
		Center = Vector3.new(-0.039, 0, 0.581),
	},
	QuincyArrow = {
		Folder = "Projectiles",
		Size = Vector3.new(0.506, 1.242, 16.24),
		Center = Vector3.new(0.009, 0, 5.5),
	},
	Shuriken = { Folder = "Projectiles", Size = Vector3.new(2.032, 0.228, 2.281), Center = Vector3.new(0, 0, 0) },
	AquaWave = {
		Folder = "Effects",
		Size = Vector3.new(7.048, 3.163, 4.42),
		Center = Vector3.new(-0.014, 1.595, 1.02),
		Radius = 3.5,
	},
	ArcSlash = {
		Folder = "Effects",
		Size = Vector3.new(13.345, 0.357, 3.846),
		Center = Vector3.new(-0.016, 0, -2.327),
		Radius = 4.25,
		Lift = 2.5,
	},
	ArrowEcho = {
		Folder = "Effects",
		Size = Vector3.new(7.262, 7.262, 0.469),
		Center = Vector3.new(0, 0, 0.055),
		Lift = 3,
	},
	BloodNova = {
		Folder = "Effects",
		Size = Vector3.new(7.92, 4.426, 7.999),
		Center = Vector3.new(0, 2.253, 0),
		Radius = 4,
	},
	BloodStar = {
		Folder = "Effects",
		Size = Vector3.new(4.356, 1.884, 4.356),
		Center = Vector3.new(0, 0.236, 0),
		Radius = 4,
		Lift = 4,
	},
	BlossomBlade = {
		Folder = "Effects",
		-- Yaprak grupları (P01, P02 ...): ayrı mesh'ler; yollarını istemci çizer.
		Parts = {
			Vector3.new(1.948, 3.25, 6.131),
			Vector3.new(5.08, 2.142, 4.913),
			Vector3.new(6.365, 2.992, 1.945),
			Vector3.new(4.322, 3.343, 4.796),
			Vector3.new(1.887, 2.439, 5.962),
			Vector3.new(4.929, 1.842, 5.239),
			Vector3.new(6.671, 2.02, 2.082),
			Vector3.new(4.678, 3.634, 5.14),
			Vector3.new(1.579, 1.871, 5.402),
			Vector3.new(4.574, 1.923, 3.529),
			Vector3.new(5.377, 2.239, 1.505),
			Vector3.new(3.006, 1.639, 4.18),
			Vector3.new(1.872, 2.033, 5.241),
			Vector3.new(4.733, 1.654, 3.535),
			Vector3.new(5.142, 2.864, 1.722),
			Vector3.new(3.401, 3.647, 3.326),
			Vector3.new(2.033, 1.359, 5.991),
			Vector3.new(4.352, 0.732, 5.435),
			Vector3.new(6.731, 0.64, 1.848),
			Vector3.new(5.462, 1.042, 3.489),
			Vector3.new(1.968, 1.156, 5.743),
			Vector3.new(3.983, 0.997, 5.612),
			Vector3.new(6.82, 0.842, 2.147),
			Vector3.new(5.023, 0.874, 3.798),
		},
	},
	FireBurst = {
		Folder = "Effects",
		Size = Vector3.new(2.381, 1.833, 0.977),
		Center = Vector3.new(-0, 0.761, 0),
		Radius = 1,
	},
	FireTrail = {
		Folder = "Effects",
		Size = Vector3.new(1.933, 0.164, 1),
		Center = Vector3.new(-0.017, 0.082, 0),
		Radius = 1,
	},
	IceTrail = { Folder = "Effects", Size = Vector3.new(12, 1.866, 12), Center = Vector3.new(0, 0.947, 0), Radius = 6 },
	LavaBurst = {
		Folder = "Effects",
		Size = Vector3.new(9.584, 6.451, 9.527),
		Center = Vector3.new(0.037, 3.053, 0.047),
		Radius = 4.75,
	},
	LavaPool = {
		Folder = "Effects",
		Size = Vector3.new(9.568, 0.592, 9.518),
		Center = Vector3.new(0.049, 0.329, -0.19),
		Radius = 4.75,
	},
	Lightning = { Folder = "Effects", Size = Vector3.new(4.628, 8.06, 4.208), Center = Vector3.new(0, 4.03, -0.069) },
	MoonSlash = {
		Folder = "Effects",
		Size = Vector3.new(12.6, 0.359, 12.6),
		Center = Vector3.new(0, 0.124, 0),
		Radius = 6.3,
		Lift = 2.5,
	},
	PetalBlade = {
		Folder = "Effects",
		Size = Vector3.new(1.478, 1.467, 4.052),
		Center = Vector3.new(-0.102, 0, -0.051),
		Radius = 2,
	},
	SandTornado = {
		Folder = "Effects",
		Size = Vector3.new(8.159, 8.42, 7.379),
		Center = Vector3.new(0.429, 4.261, -0.334),
		Radius = 4,
	},
	StormCloud = {
		Folder = "Effects",
		Size = Vector3.new(5.203, 3.063, 3.388),
		Center = Vector3.new(-0.021, 0.585, 0.094),
		Radius = 4,
		Lift = 9,
	},
	TsunamiWave = {
		Folder = "Effects",
		Size = Vector3.new(40, 10.598, 12.818),
		Center = Vector3.new(0, 5.323, 2.39),
		Radius = 20,
		Stretch = Vector3.new(1, 0.42, 0.65), -- 40 stud geniş kalır, karakter boyunda (4,5 stud)
	},
	DesertStorm = {
		Folder = "Effects",
		Size = Vector3.new(8.49, 8.42, 8.282),
		Center = Vector3.new(0.264, 4.261, -0.071),
		Radius = 4,
	},
	FireTongues = {
		Folder = "Effects",
		Size = Vector3.new(1.504, 1.113, 0.97),
		Center = Vector3.new(-0.055, 0.504, -0.002),
		Radius = 1,
	},
	LightImpact = {
		Folder = "Effects",
		Size = Vector3.new(5.853, 5.904, 1.267),
		Center = Vector3.new(-0.409, 0.109, 0.074),
		Lift = 3,
	},
	LightCharge = {
		Folder = "Effects",
		Size = Vector3.new(2.296, 2.55, 1.33),
		Center = Vector3.new(0.111, -0.106, 0.135),
	},
	EchoCharge = {
		Folder = "Effects",
		Size = Vector3.new(2.804, 2.55, 1.536),
		Center = Vector3.new(-0.142, -0.106, 0.032),
	},
	LightningArc = {
		Folder = "Effects",
		Size = Vector3.new(0.732, 0.729, 1.076),
		Center = Vector3.new(-0.123, 0.075, 0.011),
		Radius = 1,
		Lift = 2.3,
	},
	LightningContact = {
		Folder = "Effects",
		Size = Vector3.new(2.536, 1.45, 2.242),
		Center = Vector3.new(-0.118, 0.652, 0),
	},
	IceImpact = { Folder = "Effects", Size = Vector3.new(2.767, 2.365, 2.821), Center = Vector3.new(0.063, 1.222, 0) },
	BloodSpark = {
		Folder = "Effects",
		Size = Vector3.new(2.978, 2.579, 0.606),
		Center = Vector3.new(0, 0, 0.399),
		Lift = 2.5,
	},
}
-- Kaynak sahnelerde renkler ışıktan etkilenmez ("FX | Unlit"). Neon aynı işi görür; açık tonlar Bloom'la beyaza
-- patlamasın diye parça rengi kısılır (köşe renkleri bununla çarpılır).
-- Osman'ın render'larıyla oyunda karşılaştırılan değerler: sıcak renkler 0.5'te doğru, soğuklar daha parlak ister.
local DEFAULT_BRIGHTNESS = 0.5
local BRIGHTNESS = {
	Kunai = 0.9,
	QuincyArrow = 1,
	EchoArrow = 1,
	StormCloud = 0.7,
	Shuriken = 0.7,
	Icicle = 0.7,
	LightCharge = 0.7,
	EchoCharge = 0.7,
	BloodShot = 0.65,
	BloodStar = 0.6,
	IceTrail = 0.6,
	AquaWave = 0.6,
	TsunamiWave = 0.6,
}
local assets = game.ReplicatedStorage:FindFirstChild("Assets") or Instance.new("Folder")
assets.Name = "Assets"
assets.Parent = game.ReplicatedStorage
local function setup(part, size, center)
	part.Size = size
	part.CFrame = CFrame.new(center)
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	part.Material = Enum.Material.Neon
end
-- Eksik ya da boyu orantısız mesh'te nil döner.
local function meshOf(source, size, name, label)
	local mesh = source and (if source:IsA("MeshPart") then source else source:FindFirstChildWhichIsA("MeshPart", true))
	if not mesh then
		warn("[silah] içe aktarılmamış: " .. label)
		return nil
	end
	local ratio = mesh.Size / size
	if math.max(ratio.X, ratio.Y, ratio.Z) > 1.05 * math.min(ratio.X, ratio.Y, ratio.Z) then
		warn("[silah] eksenler beklenenden farklı, elle bakın: " .. label)
	end
	local copy = mesh:Clone()
	copy:ClearAllChildren()
	copy.DoubleSided = true
	local bright = BRIGHTNESS[name] or DEFAULT_BRIGHTNESS
	copy.Color = Color3.new(bright, bright, bright)
	return copy
end
for name, spec in MODELS do
	local source = workspace:FindFirstChild(name)
	local model = Instance.new("Model")
	model.Name = name
	local root
	if spec.Parts then
		local missing = false
		for i, size in spec.Parts do
			local label = string.format("P%02d", i)
			local part = meshOf(source and source:FindFirstChild(label, true), size, name, name .. "." .. label)
			if part then
				part.Name = label
				setup(part, size, Vector3.zero)
				part.Parent = model
			else
				missing = true
			end
		end
		if missing then
			continue
		end
		root = Instance.new("Part")
		root.Transparency = 1
		setup(root, Vector3.one * 0.2, Vector3.zero)
	else
		root = meshOf(source, spec.Size, name, name)
		if not root then
			continue
		end
		local stretch = spec.Stretch or Vector3.one
		setup(root, spec.Size * stretch, spec.Center * stretch)
		root.PivotOffset = CFrame.new(-spec.Center * stretch)
	end
	local folder = assets:FindFirstChild(spec.Folder) or Instance.new("Folder")
	folder.Name = spec.Folder
	folder.Parent = assets
	local old = folder:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	root.Name = "Root"
	root.Parent = model
	model.PrimaryPart = root
	model:SetAttribute("Radius", spec.Radius)
	model:SetAttribute("Lift", spec.Lift)
	model.Parent = folder
	source:Destroy()
end
print("[silah] bitti")
