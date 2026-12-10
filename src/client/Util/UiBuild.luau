--!strict
-- Kodla kurulan basit UI için küçük yardımcılar (Kişi 3'ün ekranları gelene kadar yer tutucu UI).
-- Sadece kurulumda çağrılır; her karede UI yaratılmaz.
local UiBuild = {}

UiBuild.PANEL = Color3.fromRGB(25, 25, 35)
UiBuild.BUTTON = Color3.fromRGB(60, 60, 85)
UiBuild.ACCENT = Color3.fromRGB(110, 80, 230)

function UiBuild.make<T>(className: string, props: { [string]: any }, parent: Instance?): T
	local instance = Instance.new(className :: any)
	for key, value in props do
		(instance :: any)[key] = value
	end
	if parent then
		instance.Parent = parent
	end
	return (instance :: any) :: T
end

function UiBuild.label(name: string, parent: Instance, props: { [string]: any }): TextLabel
	local base: { [string]: any } = {
		Name = name,
		BackgroundTransparency = 1,
		TextColor3 = Color3.new(1, 1, 1),
		Font = Enum.Font.GothamBold,
		TextScaled = true,
	}
	for key, value in props do
		base[key] = value
	end
	return UiBuild.make("TextLabel", base, parent)
end

function UiBuild.button(name: string, parent: Instance, text: string, props: { [string]: any }): TextButton
	local base: { [string]: any } = {
		Name = name,
		BackgroundColor3 = UiBuild.BUTTON,
		BorderSizePixel = 0,
		TextColor3 = Color3.new(1, 1, 1),
		Font = Enum.Font.GothamBold,
		TextScaled = true,
		Text = text,
		AutoButtonColor = true,
	}
	for key, value in props do
		base[key] = value
	end
	local button = UiBuild.make("TextButton", base, parent) :: TextButton
	UiBuild.make("UICorner", { CornerRadius = UDim.new(0, 6) }, button)
	return button
end

return UiBuild
