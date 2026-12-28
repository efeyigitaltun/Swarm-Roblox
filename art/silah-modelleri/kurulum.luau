-- Studio komut satırı betiği: içe aktarılan .glb modellerini oyunun beklediği hâle getirir.
-- 1) Projectiles ve Effects klasörlerindeki .glb'leri Studio'da 3D Importer ile içe aktarın (ayarlar ve renk dönüşümü: art/README.md).
-- 2) Bu dosyanın tamamını komut satırına (View > Command Bar) yapıştırıp çalıştırın.
-- 3) ReplicatedStorage.Assets altında oluşan her modeli assets/Projectiles ya da assets/Effects'e <ad>.rbxm olarak kaydedin.
local MODELS = {
	BloodShot = { Folder = "Projectiles", Size = Vector3.new(2.049, 0.974, 3.789), Center = Vector3.new(0.025, 0.099, 0.919) },
	EchoArrow = { Folder = "Projectiles", Size = Vector3.new(1.988, 2.012, 5.24), Center = Vector3.new(0.02, 0.008, -0) },
	Icicle = { Folder = "Projectiles", Size = Vector3.new(1.14, 0.911, 8.7), Center = Vector3.new(0, 0, 1.49) },
	Kunai = { Folder = "Projectiles", Size = Vector3.new(0.598, 0.234, 3.684), Center = Vector3.new(0, 0, 0.618) },
	LavaBall = { Folder = "Projectiles", Size = Vector3.new(1.99, 1.99, 4.711), Center = Vector3.new(-0.01, -0.026, 1.434) },
	LavaShard = { Folder = "Projectiles", Size = Vector3.new(0.738, 0.776, 2.48), Center = Vector3.new(-0.039, 0, 0.581) },
	QuincyArrow = { Folder = "Projectiles", Size = Vector3.new(0.506, 1.242, 5.24), Center = Vector3.new(0.009, 0, -0) },
	Shuriken = { Folder = "Projectiles", Size = Vector3.new(2.032, 0.228, 2.281), Center = Vector3.new(0, 0, 0) },
	AquaWave = { Folder = "Effects", Size = Vector3.new(7.048, 3.163, 4.42), Center = Vector3.new(-0.014, 1.595, 1.02), Radius = 3.5 },
	ArcSlash = { Folder = "Effects", Size = Vector3.new(13.345, 0.357, 3.846), Center = Vector3.new(-0.016, 0, -2.327), Radius = 4.25, Lift = 2.5 },
	ArrowEcho = { Folder = "Effects", Size = Vector3.new(7.262, 7.262, 0.469), Center = Vector3.new(0, 0, 0.055), Lift = 3 },
	BloodNova = { Folder = "Effects", Size = Vector3.new(7.92, 4.426, 7.999), Center = Vector3.new(0, 2.253, 0), Radius = 4 },
	BloodStar = { Folder = "Effects", Size = Vector3.new(4.356, 1.884, 4.356), Center = Vector3.new(0, 0.236, 0), Radius = 4, Lift = 2.5 },
	BlossomBlade = { Folder = "Effects", Size = Vector3.new(22.374, 2.826, 20.98), Center = Vector3.new(0.48, -0.264, -0.261) },
	FireBurst = { Folder = "Effects", Size = Vector3.new(2.381, 1.833, 0.977), Center = Vector3.new(-0, 0.761, 0), Radius = 1 },
	FireTrail = { Folder = "Effects", Size = Vector3.new(1.933, 0.164, 1), Center = Vector3.new(-0.017, 0.082, 0), Radius = 1 },
	IceTrail = { Folder = "Effects", Size = Vector3.new(12, 1.866, 12), Center = Vector3.new(0, 0.947, 0), Radius = 6 },
	LavaBurst = { Folder = "Effects", Size = Vector3.new(9.584, 6.451, 9.527), Center = Vector3.new(0.037, 3.053, 0.047), Radius = 4.75 },
	LavaPool = { Folder = "Effects", Size = Vector3.new(9.568, 0.592, 9.518), Center = Vector3.new(0.049, 0.329, -0.19), Radius = 4.75 },
	Lightning = { Folder = "Effects", Size = Vector3.new(4.628, 8.06, 4.208), Center = Vector3.new(0, 4.03, -0.069) },
	MoonSlash = { Folder = "Effects", Size = Vector3.new(12.6, 0.359, 12.6), Center = Vector3.new(0, 0.124, 0), Radius = 6.3, Lift = 2.5 },
	PetalBlade = { Folder = "Effects", Size = Vector3.new(1.478, 1.467, 4.052), Center = Vector3.new(-0.102, 0, -0.051), Radius = 2 },
	SandTornado = { Folder = "Effects", Size = Vector3.new(8.159, 8.42, 7.379), Center = Vector3.new(0.429, 4.261, -0.334), Radius = 4 },
	StormCloud = { Folder = "Effects", Size = Vector3.new(5.203, 3.063, 3.388), Center = Vector3.new(-0.021, 0.585, 0.094), Radius = 4, Lift = 9 },
	TsunamiWave = { Folder = "Effects", Size = Vector3.new(40, 10.598, 12.818), Center = Vector3.new(0, 5.323, 2.39), Radius = 20 },
}
local assets = game.ReplicatedStorage:FindFirstChild("Assets") or Instance.new("Folder")
assets.Name = "Assets"
assets.Parent = game.ReplicatedStorage
for name, spec in MODELS do
	local source = workspace:FindFirstChild(name)
	local mesh = source and (if source:IsA("MeshPart") then source else source:FindFirstChildWhichIsA("MeshPart", true))
	if not mesh then
		warn("[silah] içe aktarılmamış: " .. name)
		continue
	end
	local ratio = mesh.Size / spec.Size
	if math.max(ratio.X, ratio.Y, ratio.Z) > 1.05 * math.min(ratio.X, ratio.Y, ratio.Z) then
		warn("[silah] eksenler beklenenden farklı, elle bakın: " .. name)
	end
	local folder = assets:FindFirstChild(spec.Folder) or Instance.new("Folder")
	folder.Name = spec.Folder
	folder.Parent = assets
	local old = folder:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	local model = Instance.new("Model")
	model.Name = name
	local root = mesh:Clone()
	root:ClearAllChildren()
	root.Name = "Root"
	root.Size = spec.Size
	root.CFrame = CFrame.new(spec.Center)
	root.Anchored = true
	root.CanCollide, root.CanQuery, root.CanTouch, root.CastShadow = false, false, false, false
	root.DoubleSided = true
	root.Color = Color3.new(1, 1, 1) -- köşe renkleri parça rengiyle çarpılır
	root.Material = Enum.Material.SmoothPlastic
	root.Parent = model
	model.PrimaryPart = root
	root.PivotOffset = CFrame.new(-spec.Center)
	model:SetAttribute("Radius", spec.Radius)
	model:SetAttribute("Lift", spec.Lift)
	model.Parent = folder
	source:Destroy()
end
print("[silah] bitti")
