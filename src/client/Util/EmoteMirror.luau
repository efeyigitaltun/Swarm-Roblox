--!strict
-- Oyuncunun attığı Roblox emote'unu sahnedeki kopyasında gösterir (Util/SoulStage). Emote kopyaya yüklenmez: gerçek
-- karakterin eklemleri aynen kopyalanır, böylece satın alınan emote'lar da çalışır.
export type Joints = { [string]: Motor6D | AnimationConstraint }
export type Mirror = {
	Character: Model,
	Animator: Animator,
	Real: Joints,
	Copy: Joints,
	Basic: { [string]: boolean }, -- emote sayılmayan animasyonlar (Animate script'inin temel hareketleri)
	Base: { [string]: CFrame }, -- kopyanın kendi animasyonunun son pozu
	Written: { [string]: CFrame }, -- bizim son yazdığımız
	WatchAt: number,
	Emoting: boolean,
	Weight: number, -- 0 = kopyanın kendi animasyonu, 1 = emote
}

local SPEED = 5 -- emote'a geçiş hızı (1/sn)
local WATCH_EVERY = 0.15 -- sn; emote atılıyor mu diye bakma aralığı
-- Animate script'inin bu klasörleri de emote'tur (/e dance gibi).
local EMOTE_FOLDERS =
	{ wave = true, point = true, dance = true, dance2 = true, dance3 = true, laugh = true, cheer = true }

local EmoteMirror = {}

local function findJoints(model: Model): Joints
	local joints: Joints = {}
	for _, object in model:GetDescendants() do
		if object:IsA("Motor6D") or object:IsA("AnimationConstraint") then
			joints[object.Name] = object
		end
	end
	return joints
end

function EmoteMirror.new(player: Player, copy: Model): Mirror?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
	local animate = character and character:FindFirstChild("Animate")
	if character == nil or animator == nil or animate == nil then
		return nil
	end
	local basic: { [string]: boolean } = {}
	for _, object in animate:GetDescendants() do
		if object:IsA("Animation") and not (object.Parent and EMOTE_FOLDERS[object.Parent.Name]) then
			local id = string.match(object.AnimationId, "%d+")
			if id then
				basic[id] = true
			end
		end
	end
	return {
		Character = character,
		Animator = animator,
		Real = findJoints(character),
		Copy = findJoints(copy),
		Basic = basic,
		Base = {},
		Written = {},
		WatchAt = 0,
		Emoting = false,
		Weight = 0,
	}
end

local function isEmoting(self: Mirror): boolean
	if self.Character.Parent == nil then
		return false
	end
	for _, track in self.Animator:GetPlayingAnimationTracks() do
		local animation = track.Animation
		local id = if animation then string.match(animation.AnimationId, "%d+") else nil
		if id and not self.Basic[id] and track.WeightTarget > 0 then
			return true
		end
	end
	return false
end

-- Animasyondan sonra, fizikten önce (PreSimulation) her karede çağrılır. blocked: sahnede başka animasyon oynuyor.
function EmoteMirror.step(self: Mirror, delta: number, blocked: boolean)
	local now = os.clock()
	if now >= self.WatchAt then
		self.WatchAt = now + WATCH_EVERY
		self.Emoting = isEmoting(self)
	end
	local before = self.Weight
	local goal = if self.Emoting and not blocked then 1 else 0
	self.Weight += math.clamp(goal - before, -delta * SPEED, delta * SPEED)
	if before == 0 and self.Weight == 0 then
		return
	end
	for name, joint in self.Copy do
		local real = self.Real[name]
		if real == nil then
			continue
		end
		-- Animasyon bu eklemi yeniden yazmadıysa kendi yazdığımız poz üst üste binmesin.
		if joint.Transform ~= self.Written[name] then
			self.Base[name] = joint.Transform
		end
		joint.Transform = self.Base[name]:Lerp(real.Transform, self.Weight)
		self.Written[name] = joint.Transform
	end
	if self.Weight == 0 then
		table.clear(self.Written)
	end
end

return EmoteMirror
