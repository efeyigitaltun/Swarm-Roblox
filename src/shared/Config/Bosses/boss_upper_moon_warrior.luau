--!strict
-- F2-1 ara boss: Upper Moon Warrior (yakın dövüşçü). Her saldırıdan önce yerde okunabilir uyarı (0.6-1 sn).
--   shockwave: etrafında büyüyen halka, sonra şok dalgası.
--   combo: önündeki koniye 3'lü yumruk (ilk vuruş 0.6 sn uyarıdan sonra, sonra 0.35 sn arayla).
--   dash: hedefe doğru kırmızı şerit, sonra şerit boyunca gerçekten koşarak atılır.
-- %50 canın altında hızlanır: hareket ×1.3, bekleme süreleri ×0.75 (uyarı süreleri aynı kalır).
-- Hedef: 4 kişide 60-90 sn'de ölmesi (oyuncu sayısı çarpanı Config.Swarm.PlayerScaling.BossHealth).
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.BossConfig = {
	Id = "boss_upper_moon_warrior",
	DisplayNameKey = "Boss.UpperMoonWarrior.Name",
	ModelName = "UpperMoonWarrior",
	Kind = "MidBoss",
	MaxHealth = 3000,
	MoveSpeed = 8,
	ContactDamage = 15,
	HitboxRadius = 4,
	XpDrop = 60,
	GoldDrop = 30,
	ChestDrops = 2,
	Attacks = {
		{ Id = "shockwave", Cooldown = 10, Damage = 25, Range = 16, Telegraph = 1.0, Shape = "Circle" },
		{
			Id = "combo",
			Cooldown = 5,
			Damage = 12, -- vuruş başına
			Range = 10,
			Telegraph = 0.6,
			Shape = "Cone",
			Angle = 90,
			Hits = 3,
			HitInterval = 0.35,
		},
		{
			Id = "dash",
			Cooldown = 8,
			Damage = 30,
			Range = 40, -- şerit boyu = koşu mesafesi
			Telegraph = 0.8,
			Shape = "Line",
			Width = 6,
			DashSpeed = 60, -- 40 stud ~0.67 sn'de
		},
	},
	-- Faz listesindeki sıra önceliktir: menzildeyse önce şok dalgası, sonra kombo, sonra atılma.
	Phases = {
		{ HealthPercent = 1, MoveSpeedMultiplier = 1, Attacks = { "shockwave", "combo", "dash" } },
		{
			HealthPercent = 0.5,
			MoveSpeedMultiplier = 1.3,
			CooldownMultiplier = 0.75,
			Attacks = { "shockwave", "combo", "dash" },
		},
	},
}

return config
