--!strict
-- Günlük ekranının "Kodlar" sekmesi: solda ödül kodu, sağda topluluk (Roblox grubu) ödülü.
--   CodesPage > CodeTile (CodeBox, RedeemButton, ResultLabel), GroupTile (RewardLabel, GroupButton, ResultLabel)
-- Roblox kuralı: oyun içinde Discord ya da başka bir site adı / adresi yazılmaz.
-- İstemci sadece istek gönderir (CommunityRequest); kodu, üyeliği ve ödülü sunucu kontrol eder.
local GroupService = game:GetService("GroupService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local Text = require(ReplicatedStorage.Shared.Localization.Text)
local Types = require(ReplicatedStorage.Shared.Types)
local DesignKit = require(script.Parent.DesignKit)
local Sfx = require(script.Parent.Sfx)
local UiBuild = require(script.Parent.UiBuild)

export type View = { Page: Frame, Render: () -> () }
type Message = { Key: string, Reward: Types.DailyReward?, Good: boolean }

local CodesView = {}

local localPlayer = Players.LocalPlayer :: Player

-- Görsel sabitler (tasarım pikseli).
local WHITE = Color3.new(1, 1, 1)
local TILE_Y, TILE_W, TILE_H = 250, 840, 600
local LEFT_X, RIGHT_X = 90, 990
local PAD = 50
local INNER_W = TILE_W - PAD * 2
local RESULT_Y = 540
local GOOD = Color3.fromRGB(255, 243, 107)

local function rewardLine(reward: Types.DailyReward): string
	local words = {}
	for _, part in DesignKit.rewardParts(reward) do
		local word = DesignKit.rewardText(part)
		table.insert(words, if part.Image == "ui_i_gold" then `{word} {Text.Get("UI.Run.Gold")}` else word)
	end
	return table.concat(words, " + ")
end

local function show(label: TextLabel, message: Message?)
	if message == nil then
		label.Text = ""
		return
	end
	local key = `UI.Codes.Result.{message.Key}`
	label.Text = if message.Reward then Text.Format(key, rewardLine(message.Reward)) else Text.Get(key)
	label.TextColor3 = if message.Good then GOOD else WHITE
end

function CodesView.new(kit: DesignKit.Kit, panel: Instance): View
	local text = kit.text
	local page = DesignKit.frame(panel, "CodesPage", 0, 0, 1920, 1080)

	-- Ödül kodu.
	local codeTile = kit.tile(page, "CodeTile", "Purple", LEFT_X, TILE_Y, TILE_W, TILE_H).Frame
	local codeInk = DesignKit.TILE_COLORS.Purple.Ink
	local codeTitle = text(codeTile, "TitleLabel", PAD, 76, 46, { Align = "Left", Width = INNER_W, Ink = codeInk })
	local codeHint =
		text(codeTile, "HintLabel", PAD, 180, 30, { Align = "Left", Width = INNER_W, Lines = 2, Ink = codeInk })
	local well = kit.slate(codeTile, "CodeFrame", PAD, 266, INNER_W, 96, 24)
	well.ZIndex = 4
	kit.border(well, codeInk, 5, 24)
	local box = UiBuild.make("TextBox", {
		Name = "CodeBox",
		BackgroundTransparency = 1,
		ClearTextOnFocus = false,
		FontFace = DesignKit.HEAVY,
		PlaceholderColor3 = DesignKit.LILAC,
		Position = UDim2.fromOffset(24, 0),
		Size = UDim2.new(1, -48, 1, 0),
		Text = "",
		TextColor3 = WHITE,
		TextSize = 42,
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 5,
	}, well) :: TextBox
	local redeem = kit.gloss(codeTile, "RedeemButton", "Green", PAD, 392, INNER_W, 92, 40)
	redeem.ZIndex = 4
	local codeResult =
		text(codeTile, "ResultLabel", TILE_W / 2, RESULT_Y, 30, { Width = INNER_W, Lines = 2, Ink = codeInk })

	-- Topluluk ödülü.
	local groupTile = kit.tile(page, "GroupTile", "Blue", RIGHT_X, TILE_Y, TILE_W, TILE_H).Frame
	local groupInk = DesignKit.TILE_COLORS.Blue.Ink
	local groupTitle = text(groupTile, "TitleLabel", PAD, 76, 46, { Align = "Left", Width = INNER_W, Ink = groupInk })
	local groupHint =
		text(groupTile, "HintLabel", PAD, 180, 30, { Align = "Left", Width = INNER_W, Lines = 2, Ink = groupInk })
	local parts = DesignKit.rewardParts(Config.Community.GroupReward)
	for index, part in parts do
		local glyph = DesignKit.image(groupTile, part.Image, PAD + (index - 1) * 110, 262, 100)
		glyph.BackgroundTransparency = 1
		glyph.ScaleType = Enum.ScaleType.Fit
		glyph.ZIndex = 3
	end
	local rewardX = PAD + #parts * 110 + 14
	local groupReward = text(
		groupTile,
		"RewardLabel",
		rewardX,
		314,
		34,
		{ Align = "Left", Width = TILE_W - PAD - rewardX, Color = GOOD, Ink = groupInk }
	)
	local join = kit.gloss(groupTile, "GroupButton", "Green", PAD, 392, INNER_W, 92, 40, "ui_g_check", true)
	join.ZIndex = 4
	local groupResult =
		text(groupTile, "ResultLabel", TILE_W / 2, RESULT_Y, 30, { Width = INNER_W, Lines = 2, Ink = groupInk })

	local groupClaimed = false
	local waiting = false -- katılma penceresi açık
	local codeMessage: Message? = nil
	local groupMessage: Message? = nil

	local function render()
		codeTitle.Text = Text.Get("UI.Codes.Title")
		codeHint.Text = Text.Get("UI.Codes.Hint")
		box.PlaceholderText = Text.Get("UI.Codes.Placeholder")
		redeem.Text = Text.Get("UI.Codes.Redeem")
		groupTitle.Text = Text.Get("UI.Codes.GroupTitle")
		groupHint.Text = Text.Get("UI.Codes.GroupHint")
		groupReward.Text = rewardLine(Config.Community.GroupReward)
		join.Text = Text.Get(if groupClaimed then "UI.Daily.Claimed" else "UI.Codes.GroupClaim")
		DesignKit.setClaim(join, groupClaimed)
		show(codeResult, codeMessage)
		show(groupResult, groupMessage)
	end

	local function submit()
		if string.match(box.Text, "%S") then
			Remotes.CommunityRequest:FireServer("Redeem", box.Text)
		end
	end
	redeem.Activated:Connect(submit)
	box.FocusLost:Connect(function(enterPressed)
		if enterPressed then
			submit()
		end
	end)
	box:GetPropertyChangedSignal("Text"):Connect(function()
		local limit = Config.Community.MaxCodeLength
		if #box.Text > limit then
			box.Text = string.sub(box.Text, 1, limit)
		end
	end)

	-- Üye değilse önce Roblox'un katılma penceresi; üye olunca ödül sunucudan istenir.
	join.Activated:Connect(function()
		if groupClaimed or waiting then
			return
		end
		waiting = true
		local groupId = Config.Community.GroupId
		local ok, member = pcall(localPlayer.IsInGroupAsync, localPlayer, groupId)
		local status: Enum.GroupMembershipStatus? = nil
		if ok and not member then
			local prompted, answer = pcall(GroupService.PromptJoinAsync, GroupService, groupId)
			ok = prompted
			status = if prompted then answer else nil
		end
		waiting = false
		if not ok then
			groupMessage = { Key = "Unavailable", Good = false }
		elseif status == Enum.GroupMembershipStatus.JoinRequestPending then
			groupMessage = { Key = "GroupPending", Good = false }
		elseif
			member
			or status == Enum.GroupMembershipStatus.Joined
			or status == Enum.GroupMembershipStatus.AlreadyMember
		then
			groupMessage = nil
			Remotes.CommunityRequest:FireServer("ClaimGroup")
		else
			groupMessage = nil -- pencereyi kapattı
		end
		render()
	end)

	Remotes.CommunityState.OnClientEvent:Connect(function(payload: any)
		if type(payload) ~= "table" then
			return
		end
		groupClaimed = payload.GroupClaimed == true
		local result = payload.Result
		if type(result) == "string" then
			local good = result == "Redeemed" or result == "GroupClaimed"
			local message: Message = { Key = result, Reward = payload.Reward, Good = good }
			if payload.Action == "ClaimGroup" then
				groupMessage = message
			else
				codeMessage = message
			end
			if result == "Redeemed" then
				box.Text = ""
			end
			if good then
				Sfx.Play("DailyReward")
			end
		end
		render()
	end)
	render()
	return { Page = page, Render = render }
end

return CodesView
