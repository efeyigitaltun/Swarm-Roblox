--!strict
-- ŞABLON: Soul aktif yeteneği. Sadece Config'te Ability olan Soul'lar için.
-- Kopyalayın, adını Soul'un ID'si yapın (soul_xxx.luau). Bekleme süresini motor yönetir.
local ServerScriptService = game:GetService("ServerScriptService")

local Behaviors = require(ServerScriptService.Server.Core.Behaviors)

return Behaviors.soul({
	Id = "soul_template",
	Activate = function(_owner, _ability, _tier, _ctx, _source)
		-- Yeteneği buraya yazın; parametreleri kullanınca baştaki _ işaretini kaldırın.
	end,
})
