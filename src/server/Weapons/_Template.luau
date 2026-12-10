--!strict
-- ŞABLON: silah davranışı. Kopyalayın, adını silahın ID'si yapın (weapon_xxx.luau).
-- Bekleme süresi, seviye, yükseltme ve evrimi WeaponBase yapar; siz sadece Fire yazarsınız.
-- Kurallar: sayıları `level`/`stats`'tan okuyun, Instance yaratmayın, motora sadece `ctx` ile erişin.
local ServerScriptService = game:GetService("ServerScriptService")

local WeaponBase = require(ServerScriptService.Server.Core.WeaponBase)

return WeaponBase.define({
	Id = "weapon_template",
	Fire = function(weapon, ctx, level, _stats)
		local origin = ctx.GetPlayerPosition(weapon.Owner)
		if origin == nil then
			return false
		end
		local target = ctx.FindNearestMob(origin, level.Range)
		if target == nil then
			return false -- hedef yok: bekleme sıfırlanmaz, sonraki tick tekrar dener
		end
		-- Taban hasarı verin: Damage statı ve krit DealDamage içinde uygulanır, burada çarpmayın.
		ctx.DealDamage(target, level.Damage, weapon.Source)
		return true
	end,
})
