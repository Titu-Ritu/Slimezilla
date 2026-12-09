-- Spring — a damped spring for bouncy, never-snapping animation.
-- Speed = how fast it moves (higher = snappier). Damping < 1 = wobbly overshoot.

local Spring = {}
Spring.__index = Spring

function Spring.new(initial: number, speed: number?, damping: number?)
	return setmetatable({
		Position = initial,
		Velocity = 0,
		Target = initial,
		Speed = speed or 20,
		Damping = damping or 0.5,
	}, Spring)
end

function Spring:Impulse(velocity: number)
	self.Velocity += velocity
end

function Spring:Snap(value: number)
	self.Position = value
	self.Target = value
	self.Velocity = 0
end

function Spring:Update(dt: number): number
	dt = math.min(dt, 0.1) -- a frame hitch shouldn't fling the spring
	-- Sub-step so stiff springs stay stable at low frame rates (mobile)
	local steps = math.max(1, math.ceil(dt / (1 / 120)))
	local h = dt / steps
	local k = self.Speed * self.Speed
	local c = 2 * self.Damping * self.Speed
	for _ = 1, steps do
		local accel = k * (self.Target - self.Position) - c * self.Velocity
		self.Velocity += accel * h
		self.Position += self.Velocity * h
	end
	return self.Position
end

return Spring
