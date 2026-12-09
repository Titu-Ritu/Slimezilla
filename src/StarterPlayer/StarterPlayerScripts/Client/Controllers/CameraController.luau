--[[
	CameraController (client) — keeps the camera framing your slime at any size,
	and provides screen shake.

	Growing pushes the camera back smoothly (we tween the minimum zoom outward,
	then release it so players can still zoom in themselves). Shrinking (spitting
	toys out) pulls it back in the same way, using the max zoom.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local LocalPlayer = Players.LocalPlayer
local Camera = workspace.CurrentCamera

local CameraController = {}

local zoomTween: Tween?
local lastSize = 0

local shakeAmp, shakeTime, shakeDuration = 0, 0, 0

local function framingFor(d: number)
	return math.max(10, d * 4.2), math.max(0.5, d * 1.6), math.max(60, d * 16) -- default, min, max
end

local function onSizeChanged(character: Model, instant: boolean)
	local d = character:GetAttribute("PhysicalSize")
	if not d then
		return
	end
	local desired, minZoom, maxZoom = framingFor(d)

	if zoomTween then
		zoomTween:Cancel()
		zoomTween = nil
	end
	local dist = (Camera.CFrame.Position - Camera.Focus.Position).Magnitude
	if d < lastSize and not instant and dist > desired * 1.05 then
		-- shrank (spat toys out): pull the camera back in smoothly by lowering the
		-- max zoom to the framing distance, then let go so players can zoom out again
		LocalPlayer.CameraMinZoomDistance = minZoom
		LocalPlayer.CameraMaxZoomDistance = math.max(dist, desired)
		zoomTween = TweenService:Create(LocalPlayer, TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			CameraMaxZoomDistance = desired,
		})
		zoomTween.Completed:Connect(function(state)
			if state == Enum.PlaybackState.Completed then
				LocalPlayer.CameraMaxZoomDistance = maxZoom
			end
		end)
		zoomTween:Play()
		lastSize = d
		return
	end
	LocalPlayer.CameraMaxZoomDistance = maxZoom

	if d > lastSize or instant then
		-- push out: raise the min zoom to the framing distance, then let go
		if instant then
			LocalPlayer.CameraMinZoomDistance = desired
			task.delay(0.1, function()
				LocalPlayer.CameraMinZoomDistance = minZoom
			end)
		else
			zoomTween = TweenService:Create(LocalPlayer, TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				CameraMinZoomDistance = desired,
			})
			zoomTween.Completed:Connect(function(state)
				if state == Enum.PlaybackState.Completed then
					LocalPlayer.CameraMinZoomDistance = minZoom
				end
			end)
			zoomTween:Play()
		end
	else
		LocalPlayer.CameraMinZoomDistance = minZoom
	end
	lastSize = d
end

-- amplitude in studs-ish (scaled by slime size internally), duration in seconds
function CameraController.Shake(amplitude: number, duration: number)
	if amplitude >= shakeAmp * (1 - shakeTime / math.max(shakeDuration, 0.01)) then
		shakeAmp, shakeTime, shakeDuration = amplitude, 0, duration
	end
end

-- Quick FOV kick for big moments (GULP!)
function CameraController.Punch(amount: number)
	Camera.FieldOfView = 72 + amount
	TweenService:Create(Camera, TweenInfo.new(0.5, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { FieldOfView = 72 }):Play()
end

function CameraController.Init() end

function CameraController.Start()
	Camera.FieldOfView = 72

	local function onCharacter(character: Model)
		lastSize = 0
		character:GetAttributeChangedSignal("PhysicalSize"):Connect(function()
			onSizeChanged(character, false)
		end)
		if character:GetAttribute("PhysicalSize") then
			onSizeChanged(character, true)
		end
	end
	LocalPlayer.CharacterAdded:Connect(onCharacter)
	if LocalPlayer.Character then
		onCharacter(LocalPlayer.Character)
	end

	-- After a teleport (Home, portals), swing the camera in behind the slime
	local lastPos: Vector3? = nil
	RunService.Heartbeat:Connect(function()
		local character = LocalPlayer.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root then
			lastPos = nil
			return
		end
		local pos = root.Position
		if lastPos and (pos - lastPos).Magnitude > 60 then
			local dist = math.max(8, (Camera.CFrame.Position - Camera.Focus.Position).Magnitude)
			local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
			if look.Magnitude > 0.01 then
				look = look.Unit
				Camera.CFrame = CFrame.lookAt(pos - look * dist + Vector3.new(0, dist * 0.4, 0), pos)
			end
		end
		lastPos = pos
	end)

	-- Shake runs right after Roblox's camera update so we never fight it
	RunService:BindToRenderStep("SlimeCameraShake", Enum.RenderPriority.Camera.Value + 1, function(dt)
		if shakeAmp <= 0 then
			return
		end
		shakeTime += dt
		local k = 1 - shakeTime / shakeDuration
		if k <= 0 then
			shakeAmp = 0
			return
		end
		local a = shakeAmp * k * k
		local t = shakeTime * 40
		local offset = Vector3.new(math.noise(t, 0, 0), math.noise(0, t, 0), 0) * a
		local roll = math.noise(0, 0, t) * a * 0.02
		Camera.CFrame = Camera.CFrame * CFrame.new(offset) * CFrame.Angles(0, 0, roll)
	end)
end

return CameraController
