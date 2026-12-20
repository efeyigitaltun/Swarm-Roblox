--!strict
-- Mağaza (iş planı F3-7): Developer Product'lar ve Game Pass'ler. Fiyatlar Roblox'ta, ürün ayarında
-- belirlenir; burada sadece ürünün ID'si ve ne verdiği durur. ID'si 0 olan ürün henüz Roblox'ta
-- oluşturulmamıştır: mağazada "Yakında" görünür, satın alınamaz.
--   Key        kayıtta (Purchases) tutulur, asla değişmez
--   Grant      ne verir: Tickets (roll bileti), Chests (tip -> adet), ReviveStones, SoulSlots
--   Limit      bir hesabın en fazla kaç kez alabileceği (nil = sınırsız)
--   Requires   önce alınması gereken ürün (Key)
--   PaidRandom ücretli rastgele ürün: oranlar gösterilir; PolicyService kısıtlı oyuncuya gösterilmez
--   IconAssetId mağaza kartındaki ikon (512x512, grup hesabına yüklü); "rbxassetid://0" = henüz yok, ikon gizli.
--              Sandık veren üründe boş bırakılırsa sandığın ikonu (Config/Chests) görünür.
--   BlockedByPass bu Game Pass'e sahip olan alamaz (ve bu ürünü alan o pass'i alamaz: ikisi aynı yuvayı verir)
-- Game Pass etkileri: GoldBonus (run altınına oran), SoulSlots (ek Soul slotu), AutoRoll (otomatik roll)
local Types = require(script.Parent.Parent.Types)

local settings: Types.ShopSettings = {
	ReviveProduct = "revive_stone",
	Products = {
		{
			Key = "tickets_1",
			IconAssetId = "rbxassetid://100150892526196",
			ProductId = 3747289603,
			NameKey = "Shop.Tickets1.Name",
			DescKey = "Shop.Tickets.Desc",
			Grant = { Tickets = 1 },
			PaidRandom = true,
		},
		{
			Key = "tickets_10",
			IconAssetId = "rbxassetid://98319581641512",
			ProductId = 3747289758,
			NameKey = "Shop.Tickets10.Name",
			DescKey = "Shop.Tickets.Desc",
			Grant = { Tickets = 10 },
			PaidRandom = true,
		},
		{
			Key = "chest_mythic",
			ProductId = 3747289843,
			NameKey = "Shop.ChestMythic.Name",
			DescKey = "Shop.ChestMythic.Desc",
			Grant = { Chests = { chest_mythic = 1 } },
			PaidRandom = true,
		},
		{
			Key = "revive_stone",
			IconAssetId = "rbxassetid://88357792160733",
			ProductId = 3747289999,
			NameKey = "Shop.ReviveStone.Name",
			DescKey = "Shop.ReviveStone.Desc",
			Grant = { ReviveStones = 1 },
		},
		{
			Key = "soul_slot_4",
			IconAssetId = "rbxassetid://139046961326018",
			ProductId = 3747290081,
			NameKey = "Shop.SoulSlot4.Name",
			DescKey = "Shop.SoulSlot.Desc",
			Grant = { SoulSlots = 1 },
			Limit = 1,
			BlockedByPass = "soul_slots",
		},
		{
			Key = "soul_slot_5",
			IconAssetId = "rbxassetid://105581101165952",
			ProductId = 3747290177,
			NameKey = "Shop.SoulSlot5.Name",
			DescKey = "Shop.SoulSlot.Desc",
			Grant = { SoulSlots = 1 },
			Limit = 1,
			Requires = "soul_slot_4",
			BlockedByPass = "soul_slots",
		},
	},
	GamePasses = {
		{
			Key = "vip",
			GamePassId = 2130620321,
			NameKey = "Shop.Vip.Name",
			DescKey = "Shop.Vip.Desc",
			GoldBonus = 0.2,
			IconAssetId = "rbxassetid://137220890309788",
		},
		{
			Key = "soul_slots",
			IconAssetId = "rbxassetid://94704773864230",
			GamePassId = 2130032341,
			NameKey = "Shop.SoulSlotPass.Name",
			DescKey = "Shop.SoulSlotPass.Desc",
			SoulSlots = 2,
		},
		{
			Key = "auto_roll",
			IconAssetId = "rbxassetid://94846799979181",
			GamePassId = 2129628366,
			NameKey = "Shop.AutoRoll.Name",
			DescKey = "Shop.AutoRoll.Desc",
			AutoRoll = true,
		},
	},
}

return settings
