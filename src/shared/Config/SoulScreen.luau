--!strict
-- Soul çağırma ekranı (GachaGui): görseller, renkler, sahne yeri ve animasyon süreleri. Sadece görüntü; oranlar ve
-- fiyatlar Config/Gacha'da, görsel ID'leri Config/UiImages'ta.
local Images = require(script.Parent.UiImages)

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
	Images = Images,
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
