--!strict
-- Ücretli rastgele ürün kuralı (iş planı F3-2, CLAUDE.md kural 7).
-- PolicyService.ArePaidRandomItemsRestricted true olan oyuncuya ücretli roll ve chest gösterilmez
-- ve sunucu da kabul etmez. Değer oyuncunun "PaidRandomItemsRestricted" niteliğiyle istemciye gider.
--   * Ücretli = Robux ile alınan şeyle (roll bileti, ileride Mythic chest) yapılan rastgele çekiliş.
--   * PolicyService cevap veremezse oyuncu kısıtlı sayılır (güvenli taraf).
--   * Studio'da test: Workspace'e SwarmPaidRandomRestricted = true / false (yoksa gerçek cevap).
local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService")
local RunService = game:GetService("RunService")

local ComplianceService = {
	Name = "ComplianceService",
}

local RETRIES = 3
local restricted: { [Player]: boolean } = {}

local function fetch(player: Player): boolean
	if RunService:IsStudio() then
		local override = workspace:GetAttribute("SwarmPaidRandomRestricted")
		if type(override) == "boolean" then
			return override
		end
	end
	for attempt = 1, RETRIES do
		local ok, info = pcall(function()
			return PolicyService:GetPolicyInfoForPlayerAsync(player)
		end)
		if ok and type(info) == "table" then
			return info.ArePaidRandomItemsRestricted == true
		end
		if player.Parent ~= Players then
			break
		end
		task.wait(attempt)
	end
	warn(`[Compliance] {player.Name}: PolicyService cevap vermedi, ücretli rastgele ürünler kapalı`)
	return true
end

local function load(player: Player)
	local value = fetch(player)
	if player.Parent ~= Players then
		return
	end
	restricted[player] = value
	player:SetAttribute("PaidRandomItemsRestricted", value)
end

-- Oyuncuya ücretli rastgele ürün (roll bileti, Mythic chest) gösterilemez/satılamaz mı?
-- Politika henüz yüklenmediyse true.
function ComplianceService.ArePaidRandomItemsRestricted(_self: typeof(ComplianceService), player: Player): boolean
	local value = restricted[player]
	return if value == nil then true else value
end

function ComplianceService:Init() end

function ComplianceService:Start()
	Players.PlayerAdded:Connect(load)
	for _, player in Players:GetPlayers() do
		task.spawn(load, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		restricted[player] = nil
	end)
end

return ComplianceService
