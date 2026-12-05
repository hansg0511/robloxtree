-- Wait for the existing base shell, then add the source-controlled forest corridor.
local Workspace = game:GetService("Workspace")
local WorldLayoutService = require(script.Parent.WorldLayoutService)

-- Runtime World 1 lighting pass: lift shadowed faces without increasing
-- direct sunlight or exposure. Leave the Studio reference assets, lighting
-- style, sky and optional Dev Gallery preview controls untouched.
local Lighting = game:GetService("Lighting")
Lighting.Ambient = Color3.fromRGB(155, 155, 155)
Lighting.OutdoorAmbient = Color3.fromRGB(170, 170, 170)
Lighting.GlobalShadows = true
Lighting.ShadowSoftness = 0.5

Workspace:WaitForChild("BaseGround")
WorldLayoutService.Build()
