--!strict
-- Görünen metinler: anahtar -> İngilizce metin (oyunun dili İngilizce). Kod metni gömmez, anahtarla buradan okur.
-- İleride Roblox LocalizationTable'a taşınacak; anahtarlar aynı kalır.
-- Format: Tip.Ad.Alan (Weapon.Kunai.Name). {0}, {1} yer tutucuları Text.Format ile doldurulur.
local strings: { [string]: string } = {
	-- Silahlar
	["Weapon.Kunai.Name"] = "Kunai",
	["Weapon.Kunai.Desc"] = "Throws kunai at the nearest enemy.",
	["Weapon.KunaiStorm.Name"] = "Kunai Storm",
	["Weapon.KunaiStorm.Desc"] = "Rains kunai in every direction around you.",
	["Weapon.SpiritPulse.Name"] = "Spirit Pulse",
	["Weapon.SpiritPulse.Desc"] = "Releases a wave of spirit energy that hits all nearby enemies.",
	-- Pasif kartlar
	["Passive.SwiftFeet.Name"] = "Swift Feet",
	["Passive.SwiftFeet.Desc"] = "Increases movement and attack speed.",
	["Passive.SharpMind.Name"] = "Sharp Mind",
	["Passive.SharpMind.Desc"] = "Increases all damage.",
	-- Bosslar
	["Boss.StoneGolem.Name"] = "Stone Golem",
	["Boss.AncientGolem.Name"] = "Ancient Golem",
	-- Nadirlik
	["Rarity.Common"] = "Common",
	["Rarity.Rare"] = "Rare",
	["Rarity.Epic"] = "Epic",
	["Rarity.Legendary"] = "Legendary",
	["Rarity.Mythic"] = "Mythic",
	-- Kart türleri
	["Card.NewWeapon"] = "New weapon",
	["Card.UpgradeWeapon"] = "Level {0}",
	["Card.Evolve"] = "EVOLUTION",
	["Card.Passive"] = "Level {0}",
	-- Arayüz
	["UI.Hud.Level"] = "Level {0}",
	["UI.CardPick.Title"] = "Level up! Choose a card",
	["UI.CardPick.Timer"] = "{0}s",
	["UI.CardPick.Waiting"] = "Waiting for other players...",
	["UI.Lobby.PortalIdle"] = "Step in to start a run\n{0}/{1}",
	["UI.Lobby.PortalCountdown"] = "{0}/{1} players\n{2}s",
	["UI.Lobby.PortalTeleporting"] = "Heading to the run...",
	["UI.Lobby.TeleportFailed"] = "Couldn't reach the run server. Please try again.",
	["UI.Run.WaitingPlayers"] = "Waiting for the team... {0}/{1}",
	["UI.Run.Victory"] = "Victory!",
	["UI.Run.Defeat"] = "Your team has fallen",
	["UI.Run.Time"] = "Time: {0}",
	["UI.Run.Kills"] = "Kills: {0}",
	["UI.Run.Level"] = "Level: {0}",
	["UI.Run.Gold"] = "Gold: +{0}",
	["UI.Run.Returning"] = "Returning to the lobby in {0}s",
	["UI.Party.Title"] = "Party",
	["UI.Party.Solo"] = "You're on your own",
	["UI.Party.Leader"] = "{0} (leader)",
	["UI.Party.Invite"] = "Invite",
	["UI.Party.InviteFriends"] = "Invite friends",
	["UI.Party.Leave"] = "Leave",
	["UI.Party.Kick"] = "Kick",
	["UI.Party.QuickJoin"] = "Quick join",
	["UI.Party.InviteReceived"] = "{0} invited you to their party",
	["UI.Party.Accept"] = "Accept",
	["UI.Party.Decline"] = "Decline",
	["UI.Party.NoPlayers"] = "No one on this server to invite",
	["UI.Party.FollowLeader"] = "When the leader enters a portal, you'll go together",
	["UI.Data.LoadFailed"] = "Your profile couldn't be loaded. Please rejoin.",
	["UI.Data.SessionEnded"] = "Your profile was opened on another server.",
	["UI.Data.NewerVersion"] = "The game was updated. Please rejoin.",
}

return strings
