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
	MultiReelTime: number,
	MultiPause: number,
	AutoResultTime: number,
	SwallowTime: number,
	ResponseTimeout: number,
}

local settings: SoulScreenSettings = {
	Images = {
		ui_btn_exit = "rbxassetid://130590510516754",
		ui_card_common = "rbxassetid://122994966853459",
		ui_card_epic = "rbxassetid://88024619437659",
		ui_card_legendary = "rbxassetid://125707702584412",
		ui_card_mythic = "rbxassetid://78505479871718",
		ui_card_rare = "rbxassetid://89491654025942",
		ui_fx_flash = "rbxassetid://127674364402005",
		ui_fx_glow = "rbxassetid://110365900628412",
		ui_fx_portal_epic_core = "rbxassetid://80975281551265",
		ui_fx_portal_epic_ring = "rbxassetid://114335836929933",
		ui_fx_portal_idle_core = "rbxassetid://111622660306919",
		ui_fx_portal_idle_ring = "rbxassetid://114231152660744",
		ui_fx_portal_mythic_core = "rbxassetid://137495585508674",
		ui_fx_portal_mythic_ring = "rbxassetid://86862002927904",
		ui_fx_ray = "rbxassetid://120012795387405",
		ui_fx_spark = "rbxassetid://80687655367974",
		ui_i_bag = "rbxassetid://101937899968842",
		ui_i_equip = "rbxassetid://109582479266084",
		ui_i_gold = "rbxassetid://101602222547658",
		ui_i_soul = "rbxassetid://121897705118327",
		ui_soul_bar_money = "rbxassetid://124060463146265",
		ui_soul_card_uncommon = "rbxassetid://92231160671748",
		ui_soul_chain_a = "rbxassetid://92163825998057",
		ui_soul_chain_b = "rbxassetid://94029320607863",
		ui_soul_gem_common = "rbxassetid://124356075379360",
		ui_soul_gem_epic = "rbxassetid://94954810757004",
		ui_soul_gem_legendary = "rbxassetid://123544395046503",
		ui_soul_gem_mythic = "rbxassetid://86037323560829",
		ui_soul_gem_rare = "rbxassetid://120551647695060",
		ui_soul_gem_uncommon = "rbxassetid://122316289882731",
		ui_soul_i_robux = "rbxassetid://83451283794995",
		ui_soul_i_ticket = "rbxassetid://90141143330610",
		ui_soul_new = "rbxassetid://84003061297035",
		ui_soul_plate_name = "rbxassetid://132485915991365",
		ui_soul_pointer = "rbxassetid://100046305501133",
		ui_soul_rates_panel = "rbxassetid://81854830785674",
		ui_soul_roll_blue_wide = "rbxassetid://136633810556507",
		ui_soul_roll_green = "rbxassetid://128698089089608",
		ui_soul_roll_purple_wide = "rbxassetid://76266506418178",
		ui_soul_row_common = "rbxassetid://117162547562168",
		ui_soul_row_epic = "rbxassetid://116599494322599",
		ui_soul_row_legendary = "rbxassetid://72843640875884",
		ui_soul_row_mythic = "rbxassetid://100245241185670",
		ui_soul_row_rare = "rbxassetid://121740010542969",
		ui_soul_row_uncommon = "rbxassetid://87453728605235",
		ui_soul_shard_bar_fill = "rbxassetid://118186225038896",
		ui_soul_shard_bar_track = "rbxassetid://132561128548556",
		ui_soul_shard_cell = "rbxassetid://82569985118041",
		ui_soul_shard_cell_on = "rbxassetid://101702850909515",
		ui_soul_shard_common = "rbxassetid://96213187368913",
		ui_soul_shard_epic = "rbxassetid://71173014960387",
		ui_soul_shard_legendary = "rbxassetid://83850826537039",
		ui_soul_shard_mythic = "rbxassetid://86473939266124",
		ui_soul_shard_rare = "rbxassetid://92362320650158",
		ui_soul_shard_strip = "rbxassetid://123172036750377",
		ui_soul_shard_uncommon = "rbxassetid://125800249039420",
		ui_soul_slot_chained = "rbxassetid://83655729420760",
		ui_soul_slot_empty = "rbxassetid://121129579932414",
		ui_soul_slot_gold = "rbxassetid://96193973625255",
		ui_soul_slot_on_epic = "rbxassetid://132900458701728",
		ui_soul_slot_on_mythic = "rbxassetid://86407889585353",
		ui_soul_slot_panel = "rbxassetid://139816184957834",
		ui_soul_tab_idle = "rbxassetid://108812240145394",
		ui_soul_tab_on_equip = "rbxassetid://94843864506723",
		ui_soul_tab_on_soul = "rbxassetid://86146897481368",
		ui_soul_tag_copy = "rbxassetid://94355757832959",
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
	MultiReelTime = 1, -- 10 bilet atınca her biletin dönüşü
	MultiPause = 0.4, -- sn; çıkan Soul bir sonraki bilete kadar ortada durur
	AutoResultTime = 1.2, -- otomatik çağırmada sonuç ekranda bu kadar kalır
	SwallowTime = 2.8, -- sn; Soul'un ele gelmesi, yutulması ve parıldama
	ResponseTimeout = 4, -- sn; sunucu cevap vermezse düğmeler geri açılır
}

return settings
