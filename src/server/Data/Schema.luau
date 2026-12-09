--!strict
-- Oyuncu profil şeması. Bu dosyayı değiştiren HER değişiklikte:
-- 1) SCHEMA_VERSION'ı 1 artırın, 2) Migrations.luau'ya bir adım ekleyin,
-- 3) Default'u güncelleyin. Ayrıntı: .claude/skills/veri-semasi
local Schema = {}

Schema.SCHEMA_VERSION = 1

-- Item kısa formatı: ID + nadirlik + seviye + stat tohumu (statlar tohumdan yeniden üretilir).
export type Item = {
	Id: string,
	Rarity: string,
	Level: number,
	Seed: number,
}

export type Profile = {
	SchemaVersion: number,
	Gold: number,
	AccountLevel: number,
	AccountXp: number,
	OwnedWeapons: { string },
	Souls: { [string]: { Tier: number } },
	Shards: { [string]: number }, -- nadirlik -> adet
	EquippedSoul: string?,
	Equipment: { Item },
	UnlockedSlots: { Weapon: number, Soul: number },
	ProcessedPurchases: { [string]: boolean }, -- PurchaseId -> true (idempotent)
	Pity: { [string]: number },
}

function Schema.Default(): Profile
	return {
		SchemaVersion = Schema.SCHEMA_VERSION,
		Gold = 0,
		AccountLevel = 1,
		AccountXp = 0,
		OwnedWeapons = {},
		Souls = {},
		Shards = {},
		EquippedSoul = nil,
		Equipment = {},
		UnlockedSlots = { Weapon = 1, Soul = 1 },
		ProcessedPurchases = {},
		Pity = {},
	}
end

return Schema
