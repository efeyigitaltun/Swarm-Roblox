--!strict
-- Havuzlanacak görsel modellerin hazırlanması (sadece Init sırasında kullanılır).
-- Kişi 3 sözleşmesi: ReplicatedStorage.Assets.<Kategori>.<Ad>, kök parça "Root", pivot taban hizasında.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ModelTemplate = {}

-- Çarpışma, sorgu, dokunma ve gölge kapalı: sadece görsel.
function ModelTemplate.QuietPart(part: BasePart)
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
end

-- Assets/<category>/<name> modelini havuz için hazırlar: Root sabit (Anchored), diğer parçalar ona
-- kaynaklı. Böylece sadece Root taşınır (BulkMoveTo). Model yoksa ya da Root yoksa nil döner.
-- Dönüş: şablon, şablonun Root'u, pivot -> Root ofseti.
function ModelTemplate.FromAssets(category: string, name: string, logTag: string): (Instance?, BasePart?, CFrame)
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local folder = assets and assets:FindFirstChild(category)
	local source = folder and folder:FindFirstChild(name)
	if source == nil or not source:IsA("Model") then
		return nil, nil, CFrame.identity
	end
	if not (source:FindFirstChild("Root") and (source :: any).Root:IsA("BasePart")) then
		warn(`[{logTag}] "{category}/{name}" modelinde "Root" parçası yok, yer tutucu kullanılıyor`)
		return nil, nil, CFrame.identity
	end
	local model = source:Clone()
	local root = model:FindFirstChild("Root") :: BasePart
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			ModelTemplate.QuietPart(d)
			d.Anchored = d == root
			if d ~= root then
				local weld = Instance.new("WeldConstraint")
				weld.Part0 = root
				weld.Part1 = d
				weld.Parent = d
			end
		end
	end
	model.PrimaryPart = root
	return model, root, model:GetPivot():ToObjectSpace(root.CFrame)
end

-- Şablonun bir kopyası ve kopyanın Root'u.
function ModelTemplate.CloneWithRoot(template: Instance): (Instance, BasePart)
	local copy = template:Clone()
	local root = if copy:IsA("BasePart") then copy else copy:FindFirstChild("Root") :: BasePart
	return copy, root
end

-- Basit, ayırt edilebilir yer tutucu rengi (ad -> renk tonu).
function ModelTemplate.PlaceholderColor(name: string): Color3
	local hash = 0
	for i = 1, #name do
		hash = (hash * 31 + string.byte(name, i)) % 1000
	end
	return Color3.fromHSV(hash / 1000, 0.65, 0.9)
end

return ModelTemplate
