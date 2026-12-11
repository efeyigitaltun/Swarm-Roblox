--!strict
-- Pasif ağaç (iş planı F3-6): lobide altınla açılan kalıcı düğümler. Kişi 2 düzenler.
-- Yeni düğüm eklemek için Nodes'a bir satır ekleyin; ağaç ekranı onu Column/Row konumunda çizer.
--   Id        "node_" ile başlar, yayınlandıktan sonra asla değişmez (profilde tutulur)
--   NameKey   görünen ad (Localization/Strings/PassiveTree)
--   Cost      altın
--   Requires  önce açılması gereken düğümler; listede bu düğümden ÖNCE yazılmış olmalı
--   Column, Row  ekrandaki yer (0'dan başlar; Row aşağı doğru)
--   Stats     kalıcı stat bonusu (her run'da geçerli)
--   WeaponSlots / SoulSlots  ek yuva (silah: run'da taşınabilen silah; Soul: Soul slotu)
-- Silah yuvası: oyuncu 1 ile başlar, her "Silah Yuvası" düğümü +1 (II = 2 ... VI = 6), hepsi altınla.
-- Sayılar başlangıç değeridir.
local Types = require(script.Parent.Parent.Types)

local settings: Types.PassiveTreeSettings = {
	Nodes = {
		{
			Id = "node_vigor",
			NameKey = "Tree.Vigor.Name",
			Cost = 200,
			Requires = {},
			Column = 2,
			Row = 0,
			Stats = { MaxHealth = 10 },
		},
		{
			Id = "node_power",
			NameKey = "Tree.Power.Name",
			Cost = 400,
			Requires = { "node_vigor" },
			Column = 0,
			Row = 1,
			Stats = { Damage = 0.05 },
		},
		{
			Id = "node_weapon_slot_2",
			NameKey = "Tree.WeaponSlot2.Name",
			Cost = 500,
			Requires = { "node_vigor" },
			Column = 1,
			Row = 1,
			WeaponSlots = 1,
		},
		{
			Id = "node_weapon_slot_3",
			NameKey = "Tree.WeaponSlot3.Name",
			Cost = 1000,
			Requires = { "node_weapon_slot_2" },
			Column = 1,
			Row = 2,
			WeaponSlots = 1,
		},
		{
			Id = "node_weapon_slot_4",
			NameKey = "Tree.WeaponSlot4.Name",
			Cost = 2000,
			Requires = { "node_weapon_slot_3" },
			Column = 1,
			Row = 3,
			WeaponSlots = 1,
		},
		{
			Id = "node_weapon_slot_5",
			NameKey = "Tree.WeaponSlot5.Name",
			Cost = 3500,
			Requires = { "node_weapon_slot_4" },
			Column = 1,
			Row = 4,
			WeaponSlots = 1,
		},
		{
			Id = "node_weapon_slot_6",
			NameKey = "Tree.WeaponSlot6.Name",
			Cost = 5000,
			Requires = { "node_weapon_slot_5" },
			Column = 1,
			Row = 5,
			WeaponSlots = 1,
		},
		{
			Id = "node_soul_slot_1",
			NameKey = "Tree.SoulSlot1.Name",
			Cost = 1000,
			Requires = { "node_vigor" },
			Column = 3,
			Row = 1,
			SoulSlots = 1,
		},
		{
			Id = "node_swift",
			NameKey = "Tree.Swift.Name",
			Cost = 400,
			Requires = { "node_vigor" },
			Column = 4,
			Row = 1,
			Stats = { MoveSpeed = 0.03 },
		},
		{
			Id = "node_sharp_eye",
			NameKey = "Tree.SharpEye.Name",
			Cost = 1500,
			Requires = { "node_power" },
			Column = 0,
			Row = 2,
			Stats = { Damage = 0.05, CritChance = 0.02 },
		},
		{
			Id = "node_soul_slot_2",
			NameKey = "Tree.SoulSlot2.Name",
			Cost = 2500,
			Requires = { "node_soul_slot_1" },
			Column = 3,
			Row = 2,
			SoulSlots = 1,
		},
		{
			Id = "node_fortune",
			NameKey = "Tree.Fortune.Name",
			Cost = 800,
			Requires = { "node_swift" },
			Column = 4,
			Row = 2,
			Stats = { Luck = 0.1, PickupRange = 2 },
		},
	},
	-- Yuva tavanları (ağaç + satın alma toplamı bunu geçemez). Silah tavanı Progression.MaxWeapons.
	MaxSoulSlots = 5,
}

return settings
