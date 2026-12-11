--!strict
-- Run ödül defteri: her oyuncunun bu run'da kazandığı ödüller (tür -> miktar).
--
-- Kural (iş planı F2-7): altın ve drop'lar kişiseldir.
--   * Bir ödül (ör. ölen mobun GoldDrop'u) o an run'da olan HER oyuncuya tam olarak yazılır.
--     Kimse ölmezse herkes eşit alır.
--   * Ölen oyuncu öldüğü ana kadar kazandığını korur; ölü kaldığı sürede yazılmaz.
--   * Dirilen oyuncu tekrar yazılmaya başlar: sadece ölü kaldığı aralığı kaybeder.
-- Kimin "run'da" olduğuna çağıran karar verir (MatchService: SwarmService:IsInRun).
-- Saf modül: servis require etmez, Instance yaratmaz; sahte oyuncularla test edilebilir.
export type RewardKind = "Gold" | "Chests"

local RewardLedger = {}
RewardLedger.__index = RewardLedger

type LedgerData = {
	Totals: { [any]: { [string]: number } }, -- oyuncu -> tür -> miktar
}

export type RewardLedger = typeof(setmetatable({} :: LedgerData, RewardLedger))

function RewardLedger.new(): RewardLedger
	return setmetatable({ Totals = {} }, RewardLedger)
end

-- amount kadar kind ödülünü recipients içindeki her oyuncuya yazar.
function RewardLedger.Credit(self: RewardLedger, kind: RewardKind, amount: number, recipients: { Player })
	if amount <= 0 then
		return
	end
	for _, player in recipients do
		local totals = self.Totals[player]
		if totals == nil then
			totals = {}
			self.Totals[player] = totals
		end
		totals[kind] = (totals[kind] or 0) + amount
	end
end

function RewardLedger.Get(self: RewardLedger, player: Player, kind: RewardKind): number
	local totals = self.Totals[player]
	return totals and totals[kind] or 0
end

-- Oyuncunun tüm ödüllerini (tür -> miktar) verir ve defterden siler.
function RewardLedger.Take(self: RewardLedger, player: Player): { [string]: number }
	local totals = self.Totals[player] or {}
	self.Totals[player] = nil
	return totals
end

function RewardLedger.Remove(self: RewardLedger, player: Player)
	self.Totals[player] = nil
end

function RewardLedger.Clear(self: RewardLedger)
	table.clear(self.Totals)
end

return RewardLedger
