--!strict
-- Soul çağırma ekranı (GachaGui): görseller, renkler, sahne yeri ve animasyon süreleri. Sadece görüntü; oranlar ve
-- fiyatlar Config/Gacha'da. Kaynak PNG'ler: art/ui/lobi-envanter-soul/parcalar/. Hidora Games grubuna yüklenir.
-- Boş ID = henüz yüklenmedi ya da reddedildi; istemci o parçayı düz renkle çizer.

export type SoulScreenSettings = {
	Images: { [string]: string },
	RarityColors: { [string]: Color3 },
	RarityInk: { [string]: Color3 },
	Stage: {
		Position: Vector3,
		Yaw: number,
		FieldOfView: number,
		CharacterShare: number,
		SlideTime: number,
		BlurFar: number,
	},
	ReelTime: number,
	AutoReelTime: number,
	AutoResultTime: number,
	SwallowTime: number,
	ResponseTimeout: number,
}

local settings: SoulScreenSettings = {
	Images = {
		btn_exit = "",
		card_common = "",
		card_epic = "",
		card_legendary = "",
		card_mythic = "",
		card_rare = "",
		fx_flash = "",
		fx_glow = "",
		fx_portal_epic_core = "",
		fx_portal_epic_ring = "",
		fx_portal_idle_core = "",
		fx_portal_idle_ring = "",
		fx_portal_mythic_core = "",
		fx_portal_mythic_ring = "",
		fx_ray = "",
		fx_spark = "",
		i_bag = "",
		i_equip = "",
		i_gold = "",
		i_soul = "",
		soul_bar_money = "",
		soul_card_uncommon = "",
		soul_chain_a = "",
		soul_chain_b = "",
		soul_gem_common = "",
		soul_gem_epic = "",
		soul_gem_legendary = "",
		soul_gem_mythic = "",
		soul_gem_rare = "",
		soul_gem_uncommon = "",
		soul_i_robux = "",
		soul_i_ticket = "",
		soul_new = "",
		soul_plate_name = "",
		soul_pointer = "",
		soul_rates_panel = "",
		soul_roll_blue_wide = "",
		soul_roll_green = "",
		soul_roll_purple_wide = "",
		soul_row_common = "",
		soul_row_epic = "",
		soul_row_legendary = "",
		soul_row_mythic = "",
		soul_row_rare = "",
		soul_row_uncommon = "",
		soul_shard_bar_fill = "",
		soul_shard_bar_track = "",
		soul_shard_cell = "",
		soul_shard_cell_on = "",
		soul_shard_common = "",
		soul_shard_epic = "",
		soul_shard_legendary = "",
		soul_shard_mythic = "",
		soul_shard_rare = "",
		soul_shard_strip = "",
		soul_shard_uncommon = "",
		soul_slot_chained = "",
		soul_slot_empty = "",
		soul_slot_gold = "",
		soul_slot_on_epic = "",
		soul_slot_on_mythic = "",
		soul_slot_panel = "",
		soul_tab_idle = "",
		soul_tab_on_equip = "",
		soul_tab_on_soul = "",
		soul_tag_copy = "",
	},
	-- Yazı ve parıltı rengi.
	RarityColors = {
		Common = Color3.fromRGB(213, 218, 234),
		Uncommon = Color3.fromRGB(157, 240, 138),
		Rare = Color3.fromRGB(154, 212, 255),
		Epic = Color3.fromRGB(217, 176, 255),
		Legendary = Color3.fromRGB(255, 211, 90),
		Mythic = Color3.fromRGB(255, 154, 159),
	},
	-- Yazının koyu kenarı.
	RarityInk = {
		Common = Color3.fromRGB(18, 10, 44),
		Uncommon = Color3.fromRGB(4, 44, 22),
		Rare = Color3.fromRGB(8, 26, 74),
		Epic = Color3.fromRGB(28, 7, 69),
		Legendary = Color3.fromRGB(63, 31, 2),
		Mythic = Color3.fromRGB(54, 3, 18),
	},
	Stage = {
		-- Oyuncunun kopyası burada, lobinin üstünde durur; sadece ekranı açan oyuncu görür.
		Position = Vector3.new(0, 34, 70),
		Yaw = 0, -- derece; 0 = kamera kuzeye (Run kapısına) bakar
		FieldOfView = 30,
		CharacterShare = 0.55, -- karakterin boyu ekran yüksekliğinin bu kadarı
		SlideTime = 0.7, -- sn; açılınca karakterin ortadan sola kayması
		BlurFar = 1, -- arkadaki lobinin bulanıklığı (0..1)
	},
	ReelTime = 3, -- sn; Soul şeridinin dönmesi
	AutoReelTime = 0.9, -- otomatik çağırmada
	AutoResultTime = 1.2, -- otomatik çağırmada sonuç ekranda bu kadar kalır
	SwallowTime = 2.8, -- sn; Soul'un ele gelmesi, yutulması ve parıldama
	ResponseTimeout = 4, -- sn; sunucu cevap vermezse düğmeler geri açılır
}

return settings
