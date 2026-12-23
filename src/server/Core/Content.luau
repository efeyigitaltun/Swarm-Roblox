--!strict
-- Sunucu içerik kayıt defteri: src/server/{Weapons,Mobs,Bosses,Souls} altındaki davranış
-- modüllerini yükler ve Config ile eşleştirir. Eksik veya fazla modül açılışta hata verir.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local Behaviors = require(script.Parent.Behaviors)
local WeaponBase = require(script.Parent.WeaponBase)

local Server = ServerScriptService.Server

local function fail(id: string, message: string): never
	error(`[Content] {id}: {message}`, 0)
end

local function loadFolder(folder: Instance, configs: { [string]: any }, kind: string): { [string]: any }
	local loaded: { [string]: any } = {}
	for _, child in folder:GetChildren() do
		if child:IsA("ModuleScript") and string.sub(child.Name, 1, 1) ~= "_" then
			local definition = (require :: any)(child)
			if definition.Id ~= child.Name then
				fail(child.Name, `Id ("{definition.Id}") dosya adıyla aynı olmalı`)
			end
			if configs[definition.Id] == nil then
				fail(definition.Id, `{kind} davranışı var ama Config'i yok`)
			end
			loaded[definition.Id] = definition
		end
	end
	return loaded
end

local weapons = loadFolder(Server.Weapons, Config.Weapons, "Silah")
local mobs = loadFolder(Server.Mobs, Config.Mobs, "Mob") :: { [string]: Behaviors.MobDefinition }
local bosses = loadFolder(Server.Bosses, Config.Bosses, "Boss") :: { [string]: Behaviors.BossDefinition }
local souls = loadFolder(Server.Souls, Config.Souls, "Soul") :: { [string]: Behaviors.SoulDefinition }

-- Her silah Config'inin bir davranışı olmalı.
for id in Config.Weapons do
	local definition = weapons[id]
	if definition == nil then
		fail(id, "silah Config'i var ama src/server/Weapons altında davranışı yok")
	end
	if type(definition.Fire) ~= "function" then
		fail(id, "silah davranışı Fire fonksiyonu döndürmeli")
	end
	WeaponBase.register(definition)
end

-- Her boss Config'inin davranışı olmalı ve her saldırısı tanımlı olmalı.
for id, config in Config.Bosses do
	local definition = bosses[id]
	if definition == nil then
		fail(id, "boss Config'i var ama src/server/Bosses altında davranışı yok")
	end
	for _, attack in config.Attacks do
		if type(definition.Attacks[attack.Id]) ~= "function" then
			fail(id, `"{attack.Id}" saldırısının fonksiyonu yok`)
		end
	end
end

-- Soul'un Config'teki Q'su ve ultisi davranış modülündeki fonksiyonlarla birebir eşleşmeli; Config'te Passive varsa
-- modülde en az bir pasif kancası olmalı (sadece stat veren pasif Tiers ile verilir, modül istemez).
local PASSIVE_HOOKS = {
	"Passive",
	"Tick",
	"DamageDealt",
	"DamageTaken",
	"CritDealt",
	"DodgeChance",
	"OnDodge",
	"BlocksHit",
	"SurvivesLethal",
	"OnHit",
	"OnHurt",
	"OnKill",
}
for id, config in Config.Souls do
	local definition = souls[id] :: any
	for _, part in { "Skill", "Ultimate" } do
		if ((config :: any)[part] ~= nil) ~= (definition ~= nil and definition[part] ~= nil) then
			fail(id, `{part} Config'te ve src/server/Souls altındaki davranışta birlikte olmalı`)
		end
	end
	local hooked = false
	for _, hook in PASSIVE_HOOKS do
		hooked = hooked or (definition ~= nil and definition[hook] ~= nil)
	end
	if config.Passive and not hooked then
		fail(id, "Config'te Passive var ama src/server/Souls altındaki davranışta pasif kancası yok")
	end
	if definition and not (config.Passive or config.Skill or config.Ultimate) then
		fail(id, "davranış modülü var ama Config'te Passive, Skill ya da Ultimate yok")
	end
end

local Content = {
	Mobs = mobs, -- davranışı olmayan mob düz kovalar
	Bosses = bosses,
	Souls = souls,
}

return table.freeze(Content)
