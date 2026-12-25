--!strict
-- Soul'un yetenek satırları: P (pasif), Q (yetenek), R (ulti); sarı harf kutusu, başlık, bekleme süresi ve açıklama.
-- Mağazanın oran penceresi ve Soul Rehberi kullanır. Metinler: `<DescriptionKey>.Passive / .Skill / .Ultimate`.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Text = require(ReplicatedStorage.Shared.Localization.Text)
local DesignKit = require(script.Parent.DesignKit)
local UiBuild = require(script.Parent.UiBuild)

export type Row = { Frame: Frame, Icon: ImageLabel, Title: TextLabel, Wait: TextLabel, Body: TextLabel }

local SoulDetail = {}

local PARTS =
	{ { Letter = "P", Part = "Passive" }, { Letter = "Q", Part = "Skill" }, { Letter = "R", Part = "Ultimate" } }

-- h: satırın yüksekliği; textSize: açıklamanın boyu (iki satır sığar).
function SoulDetail.build(
	kit: DesignKit.Kit,
	parent: Instance,
	x: number,
	y: number,
	w: number,
	h: number,
	textSize: number
): { Row }
	local rows: { Row } = {}
	local box = h * 0.64
	for index, part in PARTS do
		local row = kit.slate(parent, `{part.Part}Row`, x, y + (index - 1) * (h + 12), w, h, 18)
		local key = DesignKit.frame(row, "KeyFrame", 16, (h - box) / 2, box, box)
		key.BackgroundColor3 = Color3.new(1, 1, 1)
		key.BackgroundTransparency = 0
		UiBuild.make("UICorner", { CornerRadius = UDim.new(0, box * 0.26) }, key)
		UiBuild.make("UIGradient", {
			Color = ColorSequence.new(Color3.fromRGB(255, 240, 122), Color3.fromRGB(255, 194, 31)),
			Rotation = 90,
		}, key)
		local letter = kit.text(key, "KeyLabel", box / 2, box / 2, box * 0.5, {
			Width = box,
			Color = Color3.fromRGB(90, 42, 0),
			Clean = true,
		})
		letter.Text = part.Letter
		-- Yeteneğin ikonu harfin yerine geçer (koyu zemin; ikonlar koyu zemine göre çizildi).
		local icon = DesignKit.icon(key, 0, 0, box)
		icon.BackgroundColor3 = Color3.fromRGB(20, 12, 42)
		icon.BackgroundTransparency = 0
		icon.ZIndex = 3
		icon.Visible = false
		UiBuild.make("UICorner", { CornerRadius = UDim.new(0, box * 0.26) }, icon)
		local left = 32 + box
		local titles = DesignKit.frame(row, "TitlesFrame", left, h * 0.12, w - left - 16, textSize * 1.2)
		UiBuild.make("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 12),
		}, titles)
		local title = kit.text(titles, "TitleLabel", 0, 0, textSize * 0.84, {
			Flow = true,
			Clean = true,
			Color = DesignKit.YELLOW,
		})
		local wait = kit.text(titles, "WaitLabel", 0, 0, textSize * 0.84, {
			Flow = true,
			Plain = true,
			Color = DesignKit.LILAC,
		})
		wait.LayoutOrder = 2
		local body = kit.text(row, "BodyLabel", left, h * 0.62, textSize, {
			Align = "Left",
			Width = w - left - 14,
			Plain = true,
			Lines = 2,
		})
		body.TextYAlignment = Enum.TextYAlignment.Center
		rows[index] = { Frame = row, Icon = icon, Title = title, Wait = wait, Body = body }
	end
	return rows
end

function SoulDetail.set(rows: { Row }, soulId: string)
	local soul = Config.Souls[soulId]
	for index, part in PARTS do
		local row = rows[index]
		local ability = if part.Part == "Skill"
			then soul.Skill
			elseif part.Part == "Ultimate" then soul.Ultimate
			else nil
		row.Frame.Visible = part.Part == "Passive" or ability ~= nil
		if row.Frame.Visible then
			local iconId = ability and ability.IconAssetId
			row.Icon.Visible = iconId ~= nil
			row.Icon.Image = iconId or ""
			row.Title.Text = Text.Get(`UI.Soul.Part.{part.Part}`)
			row.Wait.Text = if ability == nil
				then ""
				elseif ability.OncePerRun then Text.Get("UI.Soul.OncePerRun")
				else Text.Format("UI.Soul.Cooldown", ability.Cooldown)
			row.Body.Text = Text.Get(`{soul.DescriptionKey}.{part.Part}`)
		end
	end
end

return SoulDetail
