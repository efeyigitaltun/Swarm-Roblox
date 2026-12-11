--!strict
-- Çeviriler: dil kodu -> (anahtar -> metin). Ana dil İngilizce (Strings/); her ikinci dil burada
-- kendi klasöründe, Strings/ ile aynı dosya adlarıyla durur (tr/UI.luau = Strings/UI.luau'nun Türkçesi).
-- Yeni dil: klasör ekleyin ve Text.LANGUAGES'a yazın. Eksik/fazla anahtar ve {n} yer tutucu
-- uyuşmazlığını tools/check_localization.py (CI) yakalar; oyunda eksik anahtar İngilizceye düşer.
local translations: { [string]: { [string]: string } } = {}

for _, folder in script:GetChildren() do
	if folder:IsA("Folder") then
		local merged: { [string]: string } = {}
		local children = folder:GetChildren()
		table.sort(children, function(a, b)
			return a.Name < b.Name
		end)
		for _, child in children do
			if child:IsA("ModuleScript") then
				local part = (require :: any)(child) :: { [string]: string }
				for key, text in part do
					if merged[key] then
						error(`[Strings] {folder.Name}: "{key}" iki dosyada`, 0)
					end
					merged[key] = text
				end
			end
		end
		translations[folder.Name] = merged
	end
end

return translations
