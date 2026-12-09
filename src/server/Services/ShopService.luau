--!strict
-- MarketplaceService.ProcessReceipt: idempotent satın alma işleme.
local ShopService = {
	Name = "ShopService",
}

function ShopService:Init()
	-- Diğer servislere bağlanmadan önceki kurulum (Remote oluşturma, Config okuma).
end

function ShopService:Start()
	-- Tüm servisler Init olduktan sonra çalışır. Döngüler ve bağlantılar burada başlar.
end

return ShopService
