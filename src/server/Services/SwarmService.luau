--!strict
-- Mob spawn, 15 Hz sunucu döngüsü, uzamsal ızgara ve mob ağ paketleri.
local SwarmService = {
	Name = "SwarmService",
}

function SwarmService:Init()
	-- Diğer servislere bağlanmadan önceki kurulum (Remote oluşturma, Config okuma).
end

function SwarmService:Start()
	-- Tüm servisler Init olduktan sonra çalışır. Döngüler ve bağlantılar burada başlar.
end

return SwarmService
