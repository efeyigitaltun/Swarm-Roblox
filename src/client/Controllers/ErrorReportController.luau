--!strict
-- İstemci hatalarını sunucunun hata kaydına (ErrorLogService) gönderir. Her farklı hata oturumda
-- bir kez, toplu ve seyrek gider (Config/ErrorLog Client*). Controller hataları Main.client'ta
-- pcall'la yakalanıp "[Client] ..." uyarısı olur; bu yüzden etiketli ("[" ile başlayan) uyarılar da
-- toplanır. Sadece metin gider; sunucu doğrular ve keser.
local LogService = game:GetService("LogService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ScriptContext = game:GetService("ScriptContext")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)

local SETTINGS = Config.ErrorLog

local ErrorReportController = {}

type Report = { Message: string, Source: string }

local seen: { [string]: boolean } = {}
local sentCount = 0
local queue: { Report } = {}

local function ignored(message: string): boolean
	for _, pattern in SETTINGS.Ignore do
		if string.find(message, pattern, 1, true) then
			return true
		end
	end
	return false
end

local function add(message: string, source: string)
	if ignored(message) or sentCount >= SETTINGS.ClientMaxPerSession then
		return
	end
	local text = string.sub(message, 1, SETTINGS.MaxMessageLength)
	local signature = string.gsub(text, "%d+", "#")
	if seen[signature] then
		return
	end
	seen[signature] = true
	sentCount += 1
	table.insert(queue, { Message = text, Source = string.sub(source, 1, 120) })
end

function ErrorReportController:Init()
	if not SETTINGS.Enabled then
		return
	end
	ScriptContext.Error:Connect(function(message: string, trace: string, script: Instance?)
		add(message, if script then script:GetFullName() else string.match(trace, "^[^\n]*") or "")
	end)
	LogService.MessageOut:Connect(function(message: string, messageType: Enum.MessageType)
		if messageType == Enum.MessageType.MessageWarning and string.sub(message, 1, 1) == "[" then
			add(message, "warn")
		end
	end)
	task.spawn(function()
		while true do
			task.wait(SETTINGS.ClientSendInterval)
			if #queue > 0 then
				local batch = {}
				while #queue > 0 and #batch < SETTINGS.ClientBatch do
					table.insert(batch, table.remove(queue, 1))
				end
				Remotes.ClientErrors:FireServer(batch)
			end
		end
	end)
end

function ErrorReportController:Start() end

return ErrorReportController
