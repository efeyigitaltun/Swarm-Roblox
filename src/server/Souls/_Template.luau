--!strict
-- ŞABLON: Soul davranışı. Sadece Config'te Passive, Skill ya da Ultimate olan Soul'lar için; olmayanı silin.
-- Kopyalayın, adını Soul'un ID'si yapın (soul_xxx.luau). Bekleme süresini motor yönetir.
local ServerScriptService = game:GetService("ServerScriptService")

local Behaviors = require(ServerScriptService.Server.Core.Behaviors)

return Behaviors.soul({
	Id = "soul_template",
	Skill = function(_owner, _ability, _tier, _ctx, _source)
		-- Yeteneği buraya yazın; parametreleri kullanınca baştaki _ işaretini kaldırın.
		return true -- false: yetenek harcanmaz
	end,
})
