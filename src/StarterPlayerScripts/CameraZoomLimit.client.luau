-- Keep the default Roblox camera and controls. Set the live player's zoom
-- bounds and seed a closer starting distance on initial join only.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local player = Players.LocalPlayer
local MAX_ZOOM_DISTANCE = 40
local INITIAL_ZOOM_DISTANCE = 16
local initializingZoom = true

local function applyZoomLimit()
	if initializingZoom then return end
	if player.CameraMinZoomDistance > MAX_ZOOM_DISTANCE then
		player.CameraMinZoomDistance = MAX_ZOOM_DISTANCE
	end
	if player.CameraMaxZoomDistance ~= MAX_ZOOM_DISTANCE then
		player.CameraMaxZoomDistance = MAX_ZOOM_DISTANCE
	end
end

player:GetPropertyChangedSignal("CameraMaxZoomDistance"):Connect(applyZoomLimit)
player.CharacterAdded:Connect(applyZoomLimit)

-- Wait until the normal camera follows the first character. Temporarily
-- clamp both bounds to the starting distance, allow the default camera to
-- consume the change, then restore free zoom. No custom camera replacement.
local character = player.Character or player.CharacterAdded:Wait()
local humanoid = character:WaitForChild("Humanoid", 10)
local deadline = os.clock() + 10
while os.clock() < deadline do
	local camera = Workspace.CurrentCamera
	if camera and camera.CameraType == Enum.CameraType.Custom
		and humanoid and camera.CameraSubject == humanoid then
		break
	end
	RunService.RenderStepped:Wait()
end
local originalMin = math.min(player.CameraMinZoomDistance, INITIAL_ZOOM_DISTANCE)
player.CameraMaxZoomDistance = INITIAL_ZOOM_DISTANCE
player.CameraMinZoomDistance = INITIAL_ZOOM_DISTANCE
-- Leave the clamp in place through multiple normal camera updates.
for _ = 1, 4 do
	RunService.RenderStepped:Wait()
end
player.CameraMaxZoomDistance = MAX_ZOOM_DISTANCE
player.CameraMinZoomDistance = originalMin
initializingZoom = false
applyZoomLimit()

if RunService:IsStudio() then
	print("[CameraZoomLimit] Initial zoom:", INITIAL_ZOOM_DISTANCE,
		"maximum zoom:", player.CameraMaxZoomDistance)
end
