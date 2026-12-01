-- Apply the gameplay zoom limit to the live Player, not just the
-- StarterPlayer defaults in default.project.json (which may not be
-- refreshed by an existing Studio/Rojo session).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local player = Players.LocalPlayer
local MAX_ZOOM_DISTANCE = 40

local function applyZoomLimit()
	if player.CameraMinZoomDistance > MAX_ZOOM_DISTANCE then
		player.CameraMinZoomDistance = MAX_ZOOM_DISTANCE
	end
	if player.CameraMaxZoomDistance ~= MAX_ZOOM_DISTANCE then
		player.CameraMaxZoomDistance = MAX_ZOOM_DISTANCE
	end
end

applyZoomLimit()
player:GetPropertyChangedSignal("CameraMaxZoomDistance"):Connect(applyZoomLimit)
player.CharacterAdded:Connect(applyZoomLimit)

if RunService:IsStudio() then
	print("[CameraZoomLimit] Applied player maximum zoom:", player.CameraMaxZoomDistance)
end
