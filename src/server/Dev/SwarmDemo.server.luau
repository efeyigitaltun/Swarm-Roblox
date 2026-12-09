--!strict
-- GEÇİCİ DEMO (sadece Studio'da çalışır). F1-1 içerik modüllerini gerçek motor gelmeden
-- gözle görmek için basit bir sahte motor: küp moblar, kunai mermileri, evrim, Soul yeteneği, boss.
--
-- Bu dosya mimari kuralların istisnasıdır (Instance yaratır, basit döngüler kullanır).
-- Gerçek SwarmService (F1-2..F1-6) gelince silinecek.
-- Kapatmak için: Workspace'e "SwarmDemoOff" adlı bir boolean attribute ekleyip true yapın.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

if not RunService:IsStudio() or workspace:GetAttribute("SwarmDemoOff") == true then
	return
end

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)
local Content = require(ServerScriptService.Server.Core.Content)
local WeaponBase = require(ServerScriptService.Server.Core.WeaponBase)

local TICK = 1 / 15
local MAX_MOBS = 40
local SPAWN_RADIUS = 45
local KILLS_PER_LEVEL = 6
local SOUL_ID = "soul_crow_ninja"
local SOUL_TIER = 3
local BOSS_ID = "boss_stone_golem"
local MOB_COLORS = {
	mob_slime = Color3.fromRGB(90, 200, 90),
	mob_dasher = Color3.fromRGB(220, 70, 70),
}

local function say(text: string)
	print(`[Demo] {text}`)
end

-- Oyuncuyu bekle ------------------------------------------------------------
local player = Players:GetPlayers()[1] or Players.PlayerAdded:Wait()
local character = player.Character or player.CharacterAdded:Wait()
local root = character:WaitForChild("HumanoidRootPart") :: BasePart
local groundY = root.Position.Y - 3

local folder = Instance.new("Folder")
folder.Name = "SwarmDemo"
folder.Parent = workspace

-- Ekrandaki bilgi paneli --------------------------------------------------------
local gui = Instance.new("ScreenGui")
gui.Name = "SwarmDemoGui"
gui.ResetOnSpawn = false
local label = Instance.new("TextLabel")
label.Size = UDim2.fromOffset(360, 130)
label.Position = UDim2.fromOffset(12, 60)
label.BackgroundTransparency = 0.35
label.BackgroundColor3 = Color3.new(0, 0, 0)
label.TextColor3 = Color3.new(1, 1, 1)
label.TextXAlignment = Enum.TextXAlignment.Left
label.TextYAlignment = Enum.TextYAlignment.Top
label.Font = Enum.Font.Code
label.TextSize = 15
label.Parent = gui
gui.Parent = player:WaitForChild("PlayerGui")

-- Görsel yardımcılar -------------------------------------------------------------
local function makePart(size: Vector3, color: Color3, shape: Enum.PartType?): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Size = size
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.Shape = shape or Enum.PartType.Block
	part.Parent = folder
	return part
end

local function flash(position: Vector3, radius: number, color: Color3, duration: number)
	-- Yere düz bir disk: kamerayı kapatmasın diye küre değil.
	local disc = makePart(Vector3.new(0.3, radius * 2, radius * 2), color, Enum.PartType.Cylinder)
	disc.Transparency = 0.5
	disc.CFrame = CFrame.new(position.X, groundY + 0.2, position.Z) * CFrame.Angles(0, 0, math.rad(90))
	task.delay(duration, function()
		disc:Destroy()
	end)
end

-- Sahte motor durumu -----------------------------------------------------------
type DemoMob = Types.Mob & { Part: Part, State: { [string]: any }, IsBoss: boolean }

local mobs: { DemoMob } = {}
local projectiles: {
	{
		Spec: Types.ProjectileSpec,
		Pos: Vector3,
		Travelled: number,
		Pierce: number,
		Hit: { [number]: boolean },
		Source: Types.DamageSource,
		Part: Part,
	}
} =
	{}
local nextUid = 0
local demoOver = false
local startTime = os.clock()
local kills = 0
local damageTaken = 0
local boss: DemoMob? = nil
local bossPhase = 1
local stats: Types.Stats = { AttackSpeed = 0, Damage = 0, ProjectileCount = 0 }

local function flat(position: Vector3): Vector3
	return Vector3.new(position.X, 0, position.Z)
end

local function spawnMob(typeId: string, maxHealth: number, size: number, color: Color3, isBoss: boolean): DemoMob
	nextUid += 1
	local angle = math.random() * math.pi * 2
	local center = flat(root.Position)
	local part = makePart(Vector3.one * size, color)
	local mob: DemoMob = {
		Uid = nextUid,
		TypeId = typeId,
		Position = center + Vector3.new(math.cos(angle), 0, math.sin(angle)) * SPAWN_RADIUS,
		Health = maxHealth,
		MaxHealth = maxHealth,
		TargetUserId = nil,
		Alive = true,
		Part = part,
		State = {},
		IsBoss = isBoss,
	}
	table.insert(mobs, mob)
	return mob
end

local function onKilled(mob: DemoMob)
	mob.Alive = false
	mob.Part:Destroy()
	if mob.IsBoss then
		say(`BOSS YENİLDİ: {mob.TypeId}. Demo bitti, Stop ile çıkabilirsin.`)
		boss = nil
		demoOver = true
	else
		kills += 1
	end
end

local ctx: Types.Context
ctx = {
	FindNearestMob = function(position, range)
		local best: Types.Mob? = nil
		local bestDistance = range
		for _, mob in mobs do
			if mob.Alive then
				local d = (mob.Position - position).Magnitude
				if d <= bestDistance then
					best, bestDistance = mob, d
				end
			end
		end
		return best
	end,
	FindMobsInRadius = function(position, radius, out)
		table.clear(out)
		for _, mob in mobs do
			if mob.Alive and (mob.Position - position).Magnitude <= radius then
				table.insert(out, mob)
			end
		end
		return #out
	end,
	DealDamage = function(target, baseDamage, _source)
		local mob = target :: DemoMob
		if not mob.Alive then
			return 0
		end
		mob.Health -= baseDamage
		if mob.Health <= 0 then
			onKilled(mob)
		end
		return baseDamage
	end,
	DamagePlayer = function(_player, baseDamage, source)
		damageTaken += baseDamage
		if source.SourceId == BOSS_ID then
			say(`Boss sana {baseDamage} hasar verdi`)
		end
	end,
	SpawnProjectile = function(spec, source)
		local part = makePart(Vector3.new(0.4, 0.4, 1.6), Color3.fromRGB(255, 220, 60))
		table.insert(projectiles, {
			Spec = spec,
			Pos = spec.Origin,
			Travelled = 0,
			Pierce = spec.Pierce,
			Hit = {},
			Source = source,
			Part = part,
		})
	end,
	GetStats = function(_player)
		return stats
	end,
	GetPlayerPosition = function(_player)
		return flat(root.Position)
	end,
	GetPlayers = function()
		return { player }
	end,
	Now = function()
		return os.clock() - startTime
	end,
}

-- İçerik ------------------------------------------------------------------------------
local weapon = WeaponBase.new("weapon_kunai", player, 1)
local soulConfig = Config.Souls[SOUL_ID]
local soulAbility = soulConfig.Ability :: Types.SoulAbility
local soulCooldown = soulAbility.Cooldown
local bossConfig = Config.Bosses[BOSS_ID]
local bossAttackCooldowns: { [string]: number } = {}
local telegraphing = false

say("Başladı. Yürüyerek moblardan kaç; kunai en yakın moba otomatik atılır.")
say(`Silah: {weapon.Id} seviye {weapon.Level}. Her {KILLS_PER_LEVEL} öldürmede seviye atlar.`)

local function updateLabel()
	label.Text = table.concat({
		" SWARM F1-1 DEMO",
		` Silah: {weapon.Id}  Lv {weapon.Level}`,
		` Öldürülen: {kills}   Canlı mob: {#mobs}`,
		` Soul: {SOUL_ID} (Tier {SOUL_TIER})  {string.format("%.0f", math.max(soulCooldown, 0))} sn`,
		` Alınan hasar: {damageTaken}`,
		boss
				and ` BOSS: {math.max(math.floor((boss :: DemoMob).Health), 0)} / {(boss :: DemoMob).MaxHealth}  Faz {bossPhase}`
			or " Boss: evrimden sonra gelir",
	}, "\n")
end

local function chase(mob: DemoMob, speed: number, dt: number, stopDistance: number)
	local delta = flat(root.Position) - mob.Position
	local distance = delta.Magnitude - stopDistance
	if distance > 1e-3 then
		mob.Position += delta.Unit * math.min(speed * dt, distance)
	end
end

local function bossAttack(attack: Types.BossAttack)
	local current = boss
	if current == nil then
		return
	end
	telegraphing = true
	say(`Boss "{attack.Id}" saldırısını hazırlıyor ({attack.Telegraph} sn uyarı)`)
	local ring = makePart(
		Vector3.new(0.2, attack.Range * 2, attack.Range * 2),
		Color3.fromRGB(255, 60, 60),
		Enum.PartType.Cylinder
	)
	ring.Transparency = 0.6
	ring.CFrame = CFrame.new(current.Position.X, groundY + 0.1, current.Position.Z) * CFrame.Angles(0, 0, math.rad(90))
	task.delay(attack.Telegraph, function()
		ring:Destroy()
		telegraphing = false
		if boss == nil or not current.Alive then
			return
		end
		local definition = Content.Bosses[BOSS_ID]
		definition.Attacks[attack.Id](current, attack, player, ctx, { Owner = nil, SourceId = BOSS_ID })
		flash(current.Position, attack.Id == "slam" and attack.Range or 6, Color3.fromRGB(255, 120, 40), 0.3)
	end)
end

-- Ana döngü (15 Hz) ----------------------------------------------------------------
local evolved = false
while folder.Parent and not demoOver do
	local dt = TICK
	task.wait(TICK)

	-- Mob spawn
	local alive = 0
	for _, mob in mobs do
		if mob.Alive and not mob.IsBoss then
			alive += 1
		end
	end
	-- Boss gelince yeni mob doğmaz, kalanlar temizlenince boss dövüşü başlar.
	if boss == nil and not evolved and alive < MAX_MOBS and math.random() < 0.5 then
		local typeId = math.random() < 0.75 and "mob_slime" or "mob_dasher"
		local mobConfig = Config.Mobs[typeId]
		spawnMob(typeId, mobConfig.MaxHealth, mobConfig.HitboxRadius * 2, MOB_COLORS[typeId], false)
	end

	-- Mob hareketi ve temas hasarı
	for _, mob in mobs do
		if mob.Alive then
			if mob.IsBoss then
				local phase = bossConfig.Phases[bossPhase]
				chase(mob, bossConfig.MoveSpeed * phase.MoveSpeedMultiplier, dt, bossConfig.HitboxRadius + 3)
			else
				local mobConfig = Config.Mobs[mob.TypeId]
				local behavior = Content.Mobs[mob.TypeId]
				if behavior then
					behavior.Tick(mob, mob.State, mobConfig, ctx, dt)
				else
					chase(mob, mobConfig.MoveSpeed, dt, 0)
				end
				if (mob.Position - flat(root.Position)).Magnitude < mobConfig.HitboxRadius + 1.5 then
					local now = ctx.Now()
					if (mob.State.NextContact or 0) <= now then
						mob.State.NextContact = now + 1
						ctx.DamagePlayer(player, mobConfig.ContactDamage, { Owner = nil, SourceId = mob.TypeId })
					end
				end
			end
			local half = mob.Part.Size.Y / 2
			mob.Part.Position = Vector3.new(mob.Position.X, groundY + half, mob.Position.Z)
		end
	end

	-- Silah
	weapon:Tick(dt, ctx)

	-- Mermiler (sunucuda simüle edilir; burada görsel de sunucuda, gerçekte istemcide olur)
	for i = #projectiles, 1, -1 do
		local p = projectiles[i]
		local step = p.Spec.Speed * dt
		p.Pos += p.Spec.Direction * step
		p.Travelled += step
		for _, mob in mobs do
			if mob.Alive and not p.Hit[mob.Uid] then
				local radius = mob.IsBoss and bossConfig.HitboxRadius or Config.Mobs[mob.TypeId].HitboxRadius
				if (mob.Position - p.Pos).Magnitude <= radius + p.Spec.HitRadius then
					p.Hit[mob.Uid] = true
					ctx.DealDamage(mob, p.Spec.Damage, p.Source)
					p.Pierce -= 1
					if p.Pierce <= 0 then
						break
					end
				end
			end
		end
		if p.Pierce <= 0 or p.Travelled >= p.Spec.Range then
			p.Part:Destroy()
			table.remove(projectiles, i)
		else
			p.Part.CFrame = CFrame.lookAt(
				Vector3.new(p.Pos.X, groundY + 2, p.Pos.Z),
				Vector3.new(p.Pos.X + p.Spec.Direction.X, groundY + 2, p.Pos.Z + p.Spec.Direction.Z)
			)
		end
	end

	-- Ölü mobları listeden çıkar
	for i = #mobs, 1, -1 do
		if not mobs[i].Alive then
			table.remove(mobs, i)
		end
	end

	-- Seviye atlama ve evrim
	if not evolved and kills >= weapon.Level * KILLS_PER_LEVEL then
		if not weapon:IsMaxLevel() then
			weapon:Upgrade()
			say(`Seviye atladı: {weapon.Id} Lv {weapon.Level} ({#weapon:GetConfig().Levels} seviyeden)`)
		elseif weapon:CanEvolve({ passive_swift_feet = 1 }) then
			weapon:Evolve()
			evolved = true
			say(`EVRİM: weapon_kunai + passive_swift_feet -> {weapon.Id}. Artık her yöne atıyor.`)
			local bossMob = spawnMob(
				BOSS_ID,
				bossConfig.MaxHealth,
				bossConfig.HitboxRadius * 2,
				Color3.fromRGB(130, 130, 140),
				true
			)
			boss = bossMob
			say(`BOSS GELDİ: {BOSS_ID} ({bossConfig.MaxHealth} can, {#bossConfig.Phases} faz)`)
		end
	end

	-- Soul yeteneği
	soulCooldown -= dt
	if soulCooldown <= 0 then
		soulCooldown = soulAbility.Cooldown
		local before = kills
		Content.Souls[SOUL_ID].Activate(player, soulAbility, SOUL_TIER, ctx, { Owner = player, SourceId = SOUL_ID })
		flash(flat(root.Position), soulAbility.Range, Color3.fromRGB(80, 80, 255), 0.4)
		say(`Soul yeteneği: tüy fırtınası, {kills - before} mob öldü`)
	end

	-- Boss fazları ve saldırıları
	local currentBoss = boss
	if currentBoss and currentBoss.Alive then
		local nextPhase = bossConfig.Phases[bossPhase + 1]
		if nextPhase and currentBoss.Health / currentBoss.MaxHealth <= nextPhase.HealthPercent then
			bossPhase += 1
			say(`Boss faz {bossPhase}: hızlandı, yeni saldırılar: {table.concat(nextPhase.Attacks, ", ")}`)
		end
		if not telegraphing then
			for _, attackId in bossConfig.Phases[bossPhase].Attacks do
				local remaining = (bossAttackCooldowns[attackId] or 2) - dt
				bossAttackCooldowns[attackId] = remaining
				if remaining <= 0 then
					for _, attack in bossConfig.Attacks do
						if attack.Id == attackId then
							bossAttackCooldowns[attackId] = attack.Cooldown
							bossAttack(attack)
						end
					end
					break
				end
			end
		end
	end

	updateLabel()
end
