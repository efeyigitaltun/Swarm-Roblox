--!strict
-- Görünen metinler: anahtar -> Türkçe metin. Kod metni gömmez, anahtarla buradan okur.
-- İleride Roblox LocalizationTable'a taşınacak; anahtarlar aynı kalır.
-- Format: Tip.Ad.Alan (Weapon.Kunai.Name). {0}, {1} yer tutucuları Text.Format ile doldurulur.
local strings: { [string]: string } = {
	-- Silahlar
	["Weapon.Kunai.Name"] = "Kunai",
	["Weapon.Kunai.Desc"] = "En yakın düşmana kunai fırlatır.",
	["Weapon.KunaiStorm.Name"] = "Kunai Storm",
	["Weapon.KunaiStorm.Desc"] = "Etrafına her yöne kunai yağdırır.",
	["Weapon.SpiritPulse.Name"] = "Ruh Dalgası",
	["Weapon.SpiritPulse.Desc"] = "Etrafındaki tüm düşmanlara ruh enerjisi dalgası.",
	["Weapon.Katana.Name"] = "Katana",
	["Weapon.Katana.Desc"] = "Cuts a wide arc in the direction you face, slicing every enemy in front of you.",
	["Weapon.MoonSlash.Name"] = "Moon Slash",
	["Weapon.MoonSlash.Desc"] = "Spins in a full circle, slashing enemies in every direction.",
	-- Pasif kartlar
	["Passive.SwiftFeet.Name"] = "Çevik Adımlar",
	["Passive.SwiftFeet.Desc"] = "Hareket ve saldırı hızı artar.",
	["Passive.SharpMind.Name"] = "Keskin Zihin",
	["Passive.SharpMind.Desc"] = "Tüm hasar artar.",
	-- Bosslar
	["Boss.StoneGolem.Name"] = "Taş Golem",
	["Boss.AncientGolem.Name"] = "Kadim Golem",
	-- Nadirlik
	["Rarity.Common"] = "Sıradan",
	["Rarity.Rare"] = "Nadir",
	["Rarity.Epic"] = "Epik",
	["Rarity.Legendary"] = "Efsanevi",
	["Rarity.Mythic"] = "Mitik",
	-- Kart türleri
	["Card.NewWeapon"] = "Yeni silah",
	["Card.UpgradeWeapon"] = "Seviye {0}",
	["Card.Evolve"] = "EVRİM",
	["Card.Passive"] = "Seviye {0}",
	-- Arayüz
	["UI.Hud.Level"] = "Seviye {0}",
	["UI.CardPick.Title"] = "Seviye atladınız! Bir kart seçin",
	["UI.CardPick.Timer"] = "{0} sn",
	["UI.CardPick.Waiting"] = "Diğer oyuncular seçiyor...",
	["UI.Lobby.PortalIdle"] = "Run'a başlamak için gir\n{0}/{1}",
	["UI.Lobby.PortalCountdown"] = "{0}/{1} oyuncu\n{2} sn",
	["UI.Lobby.PortalTeleporting"] = "Run'a gidiliyor...",
	["UI.Lobby.TeleportFailed"] = "Run sunucusuna gidilemedi, tekrar deneyin.",
	["UI.Run.WaitingPlayers"] = "Takım bekleniyor... {0}/{1}",
	["UI.Run.Victory"] = "Zafer!",
	["UI.Run.Defeat"] = "Takım düştü",
	["UI.Run.Time"] = "Süre: {0}",
	["UI.Run.Kills"] = "Öldürülen: {0}",
	["UI.Run.Level"] = "Seviye: {0}",
	["UI.Run.Gold"] = "Altın: +{0}",
	["UI.Run.Returning"] = "{0} sn içinde lobiye dönülüyor",
	["UI.Party.Title"] = "Parti",
	["UI.Party.Solo"] = "Tek başınasın",
	["UI.Party.Leader"] = "{0} (lider)",
	["UI.Party.Invite"] = "Davet et",
	["UI.Party.InviteFriends"] = "Arkadaş çağır",
	["UI.Party.Leave"] = "Ayrıl",
	["UI.Party.Kick"] = "At",
	["UI.Party.QuickJoin"] = "Hızlı katıl",
	["UI.Party.InviteReceived"] = "{0} seni partisine çağırıyor",
	["UI.Party.Accept"] = "Kabul",
	["UI.Party.Decline"] = "Reddet",
	["UI.Party.NoPlayers"] = "Sunucuda davet edilecek kimse yok",
	["UI.Party.FollowLeader"] = "Lider portala girince birlikte gidersiniz",
	["UI.Data.LoadFailed"] = "Profilin yüklenemedi. Lütfen tekrar katıl.",
	["UI.Data.SessionEnded"] = "Profilin başka bir sunucuda açıldı.",
	["UI.Data.NewerVersion"] = "Oyun güncellendi, lütfen tekrar katıl.",
}

return strings
