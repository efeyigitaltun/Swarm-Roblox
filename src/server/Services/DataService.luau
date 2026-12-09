--!strict
-- ProfileStore ile oyuncu profili: yükleme, kayıt, şema migration'ı.
local DataService = {
	Name = "DataService",
}

function DataService:Init()
	-- Diğer servislere bağlanmadan önceki kurulum (Remote oluşturma, Config okuma).
end

function DataService:Start()
	-- Tüm servisler Init olduktan sonra çalışır. Döngüler ve bağlantılar burada başlar.
end

return DataService
