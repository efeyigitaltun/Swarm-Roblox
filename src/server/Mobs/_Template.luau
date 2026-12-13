--!strict
-- ŞABLON: mob davranışı (isteğe bağlı). Sadece düz kovalamadan farklı davranan moblar için.
-- Mermi atan moblar mesafeyi Core/RangedMovement ile korur (en uzak atış mesafesinde kalır; örnek: mob_cannon_demon).
-- Kopyalayın, adını mob'un ID'si yapın (mob_xxx.luau). Tam örnek: mob_dasher.luau
local ServerScriptService = game:GetService("ServerScriptService")

local Behaviors = require(ServerScriptService.Server.Core.Behaviors)

return Behaviors.mob({
	Id = "mob_template",
	Tick = function(_mob, _state, _config, _ctx, _dt)
		-- Davranışı buraya yazın; parametreleri kullanınca baştaki _ işaretini kaldırın.
	end,
})
