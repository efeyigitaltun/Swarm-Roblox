--!strict
-- Profil migration'ları. Migrations[n], n sürümündeki profili n+1 sürümüne taşır.
-- Eski adımlar ASLA silinmez veya değiştirilmez; sadece yenisi eklenir.
local Schema = require(script.Parent.Schema)

local Migrations: { [number]: (profile: any) -> () } = {
	-- [1] = function(profile)
	--     profile.YeniAlan = 0
	-- end,
}

local function migrate(profile: any): Schema.Profile
	local version = profile.SchemaVersion or 1
	while version < Schema.SCHEMA_VERSION do
		local step = Migrations[version]
		assert(step, `Eksik migration: {version} -> {version + 1}`)
		step(profile)
		version += 1
		profile.SchemaVersion = version
	end
	return profile :: Schema.Profile
end

return migrate
