--!strict
-- Profil migration'ları. Migrations[n], n sürümündeki profili n+1 sürümüne taşır.
-- Eski adımlar ASLA silinmez veya değiştirilmez; sadece yenisi eklenir.
-- Her adım idempotent olmalı (iki kez çalışsa da bozmamalı).
local Schema = require(script.Parent.Schema)

type Step = (profile: any) -> ()

local Migrations: { [number]: Step } = {
	-- [1] = function(profile)
	--     profile.YeniAlan = 0
	-- end,
}

-- Profili yerinde günceller. steps/target sadece test içindir (varsayılan: gerçek adımlar ve
-- Schema.SCHEMA_VERSION). Profil hedeften yeniyse (daha yeni bir sunucu sürümü yazmış) hata verir:
-- eski kod yeni veriyi bozmasın.
local function migrate(profile: any, steps: { [number]: Step }?, target: number?): Schema.Profile
	local list = steps or Migrations
	local goal = target or Schema.SCHEMA_VERSION
	local version = profile.SchemaVersion or 1
	assert(version <= goal, `Profil sürümü ({version}) bu sunucudan ({goal}) yeni`)
	while version < goal do
		local step = list[version]
		assert(step, `Eksik migration: {version} -> {version + 1}`)
		step(profile)
		version += 1
		profile.SchemaVersion = version
	end
	return profile :: Schema.Profile
end

return migrate
