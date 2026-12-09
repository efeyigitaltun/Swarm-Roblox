--!strict
-- Ortak tipler. Sunucu ve istemci aynı tipleri kullanır.
-- Yeni içerik tipi eklerken önce burayı güncelleyin.

export type Rarity = "Common" | "Rare" | "Epic" | "Legendary" | "Mythic"

-- Oyuncu statları. Son değer = taban + kart + ekipman + Soul, sonra tavanla sınırlanır.
export type Stats = {
	MaxHealth: number,
	Damage: number, -- çarpan, 1 = %100
	AttackSpeed: number, -- çarpan
	MoveSpeed: number, -- çarpan
	CritChance: number, -- 0..1
	CritDamage: number, -- çarpan
	DamageReduction: number, -- 0..1
	PickupRange: number, -- stud
	Luck: number, -- çarpan
}

-- Silahın seviye başına denge verisi (Config'te durur).
export type WeaponLevel = {
	Damage: number,
	Cooldown: number, -- saniye
	Projectiles: number,
	Range: number, -- stud
}

export type WeaponConfig = {
	Id: string, -- "weapon_kunai"
	DisplayNameKey: string, -- lokalizasyon anahtarı
	ModelName: string, -- ReplicatedStorage.Assets altındaki model adı
	IconAssetId: string,
	MaxLevel: number,
	Levels: { WeaponLevel },
	EvolvesWith: string?, -- evrim için gereken pasif kart ID'si
	EvolvesInto: string?, -- evrimleşmiş silahın ID'si
}

export type SoulConfig = {
	Id: string, -- "soul_crow_ninja"
	DisplayNameKey: string,
	ModelName: string,
	IconAssetId: string,
	Rarity: Rarity,
	-- Tier başına stat bonusları (eklenir, çarpılmaz).
	Tiers: { { [string]: number } },
	ShardCostPerTier: { number },
}

export type MobConfig = {
	Id: string, -- "mob_slime"
	ModelName: string,
	MaxHealth: number,
	MoveSpeed: number, -- stud/sn
	ContactDamage: number,
	HitboxRadius: number, -- stud
	XpDrop: number,
	GoldDrop: number,
	IsBoss: boolean,
}

-- Sunucuda bir mob: Instance değil, düz tablo.
export type Mob = {
	Uid: number,
	TypeId: string,
	Position: Vector3,
	Health: number,
	TargetUserId: number?,
	Alive: boolean,
}

-- Silah davranış modülünün arayüzü (src/server/Weapons/*).
export type Weapon = {
	Id: string,
	Level: number,
	Tick: (self: Weapon, dt: number) -> (),
	Upgrade: (self: Weapon) -> (),
	Evolve: (self: Weapon) -> (),
}

-- Servis arayüzü: Main.server.luau önce tüm Init'leri, sonra tüm Start'ları çağırır.
export type Service = {
	Name: string,
	Init: (self: any) -> (),
	Start: (self: any) -> (),
}

return nil
