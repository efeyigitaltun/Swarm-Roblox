--!strict
-- Kuşanılan item'ların karakterde görünen modelleri (Kişi 3): ReplicatedStorage.Assets.Items.<ModelName>.
-- Model, vücut parçası adlı (Head, UpperTorso, LeftHand ...) alt Model'lerden oluşur. Her birinin "Root" parçası o vücut
-- parçasının yerini ve boyunu gösterir (görünmez kılavuz, karaktere takılmaz); gerisi ona göre ölçeklenip kaynaklanır.
-- "Skin" adlı parça (açık parmak ucu) vücudun ten rengini alır. Model'de HidesHair niteliği varsa (tam kapalı miğfer) saç ve şapka gizlenir.
-- Sunucu oyuncunun karakterini, istemci envanter sahnesindeki kopyayı giydirir. Modeli olmayan ya da nadirliği düşük (Config/Equipment VisibleRarities) item görünmez.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(script.Parent.Config)

local FOLDER_NAME = "ItemLook"
local SKIN_NAME = "Skin"
local HIDES_HAIR = "HidesHair"
local HIDDEN_BY_HELMET = "HiddenByHelmet" -- saçın miğferden önceki saydamlığı
local HAIR_TYPES = { [Enum.AccessoryType.Hair] = true, [Enum.AccessoryType.Hat] = true }

local ItemLook = {}

local function attach(piece: Model, body: BasePart, parent: Instance)
	local guide = piece:FindFirstChild("Root")
	if guide == nil or not guide:IsA("BasePart") then
		warn(`[ItemLook] "{piece:GetFullName()}" içinde "Root" parçası yok`)
		return
	end
	local copy = piece:Clone()
	-- Avatarın boyuna uyar: üç eksenin ortalama oranı.
	local ratio = body.Size / guide.Size
	copy:ScaleTo(copy:GetScale() * (ratio.X + ratio.Y + ratio.Z) / 3)
	local root = copy:FindFirstChild("Root") :: BasePart
	for _, object in copy:GetDescendants() do
		if object:IsA("BasePart") and object ~= root then
			local offset = root.CFrame:ToObjectSpace(object.CFrame)
			object.Anchored = false
			object.CanCollide = false
			object.CanQuery = false
			object.CanTouch = false
			object.Massless = true
			object.CFrame = body.CFrame * offset
			if object.Name == SKIN_NAME then
				object.Color = body.Color
			end
			local weld = Instance.new("Weld")
			weld.Part0 = body
			weld.Part1 = object
			weld.C0 = offset
			weld.Parent = object
		end
	end
	root:Destroy()
	copy.Parent = parent
end

-- Tam kapalı miğferde saç ve şapkayı gizler, miğfer çıkınca eski hâline döndürür.
local function setHairHidden(character: Model, hidden: boolean)
	for _, accessory in character:GetChildren() do
		local handle = accessory:IsA("Accessory") and accessory:FindFirstChild("Handle")
		if not handle or not handle:IsA("BasePart") then
			continue
		end
		local before = handle:GetAttribute(HIDDEN_BY_HELMET)
		if hidden and before == nil and HAIR_TYPES[(accessory :: Accessory).AccessoryType] then
			handle:SetAttribute(HIDDEN_BY_HELMET, handle.Transparency)
			handle.Transparency = 1
		elseif not hidden and type(before) == "number" then
			handle.Transparency = before
			handle:SetAttribute(HIDDEN_BY_HELMET, nil)
		end
	end
end

-- Bu item kuşanılınca karakterde görünür mü: yuvası ve nadirliği Config/Equipment'ta görünür olmalı.
function ItemLook.IsVisible(itemId: string): boolean
	local config = Config.Items[itemId]
	if config == nil or config.ModelName == nil or config.Rarity == nil then
		return false
	end
	return Config.Equipment.VisibleRarities[config.Rarity] == true
end

-- Karakteri verilen item'larla giydirir; önceki görünümün yerine geçer.
function ItemLook.Dress(character: Model, itemIds: { string })
	local old = character:FindFirstChild(FOLDER_NAME)
	if old then
		old:Destroy()
	end
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local models = assets and assets:FindFirstChild("Items")
	if models == nil then
		return
	end
	local hidesHair = false
	local folder = Instance.new("Folder")
	folder.Name = FOLDER_NAME
	for _, id in itemIds do
		local config = Config.Items[id]
		local model = if ItemLook.IsVisible(id) then models:FindFirstChild(config.ModelName :: string) else nil
		if model then
			hidesHair = hidesHair or model:GetAttribute(HIDES_HAIR) == true
			for _, piece in model:GetChildren() do
				local body = character:FindFirstChild(piece.Name)
				if piece:IsA("Model") and body and body:IsA("BasePart") then
					attach(piece, body, folder)
				end
			end
		end
	end
	folder.Parent = character
	setHairHidden(character, hidesHair)
end

return ItemLook
