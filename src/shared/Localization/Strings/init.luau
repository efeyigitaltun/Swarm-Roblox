--!strict
-- Görünen metinler: anahtar -> İngilizce metin (ana dil). Kod metni gömmez, anahtarla okur
-- (Text.Get). Diğer diller Translations/<dil>/ altında aynı dosya adlarıyla durur.
-- Metinler türe göre bu klasördeki dosyalarda durur (aynı dosyada çok kişi çalışınca çakışma
-- olmasın diye): Weapons, Passives, Souls, Bosses (Kişi 2), Game, UI. Yeni dosya eklemek de olur;
-- hepsi burada birleştirilir. Aynı anahtar iki dosyada olursa açılışta hata verir.
-- Format: Tip.Ad.Alan (Weapon.Kunai.Name). {0}, {1} yer tutucuları Text.Format ile doldurulur.
-- Roblox LocalizationTable (Creator Hub) için CSV: python tools/export_localization.py
local strings: { [string]: string } = {}
local sources: { [string]: string } = {}

local children = script:GetChildren()
table.sort(children, function(a, b)
	return a.Name < b.Name
end)
for _, child in children do
	if child:IsA("ModuleScript") then
		local part = (require :: any)(child) :: { [string]: string }
		for key, text in part do
			if sources[key] then
				error(`[Strings] "{key}" hem {sources[key]} hem {child.Name} dosyasında`, 0)
			end
			strings[key] = text
			sources[key] = child.Name
		end
	end
end

return strings
