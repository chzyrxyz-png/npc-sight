-- npc-sight: vision and hearing for Roblox NPCs.
-- An NPC sees a character when it is in range, inside the view cone, and nothing solid is in the way.

export type Config = {
	Range: number?, -- how far the NPC sees, in studs
	HalfAngle: number?, -- half the width of the view cone, in degrees
	CloseRange: number?, -- closer than this, the NPC notices you from any direction
	SeeThrough: number?, -- parts at least this transparent do not block sight
	MaxLayers: number?, -- most see-through parts one look can pass; beyond that the view is blocked
	LookOptions: ((character: Model) -> LookOptions?)?, -- per-character options used by update and start
}

export type LookOptions = {
	RangeScale: number?, -- multiplies Range, e.g. 0.6 for a sneaking player or 0.25 in the dark
	Crouched: boolean?, -- aim low, so low cover hides the character
	Ignore: { Instance }?, -- extra things that never block sight, e.g. other players' characters
}

local DEFAULTS = {
	Range = 50,
	HalfAngle = 50,
	CloseRange = 3,
	SeeThrough = 0.5,
	MaxLayers = 10,
}

-- where to look on the target, measured from its HumanoidRootPart
local STANDING = Vector3.new(0, 1.2, 0)
local CROUCHED = Vector3.new(0, -0.7, 0)

local Sight = {}
Sight.__index = Sight

-- rig needs a Head and a HumanoidRootPart. The NPC looks the way its HumanoidRootPart faces.
function Sight.new(rig: Model, config: Config?)
	assert(rig:FindFirstChild("Head"), "npc-sight: the rig needs a Head")
	assert(rig:FindFirstChild("HumanoidRootPart"), "npc-sight: the rig needs a HumanoidRootPart")

	local self = setmetatable({}, Sight)
	self.Rig = rig
	self.Config = setmetatable(table.clone(config or {} :: any), { __index = DEFAULTS })
	self.Seen = {} -- character -> true while it is in view

	self._spotted = Instance.new("BindableEvent")
	self._lost = Instance.new("BindableEvent")
	self.Spotted = self._spotted.Event -- fires with the character when it comes into view
	self.Lost = self._lost.Event -- fires with the character when it leaves view

	self._run = 0
	self._destroyed = false
	return self
end

-- True when the NPC can see this point in the world.
function Sight:canSeePoint(point: Vector3, options: LookOptions?): boolean
	local head = self.Rig:FindFirstChild("Head")
	local root = self.Rig:FindFirstChild("HumanoidRootPart")
	if not head or not root then
		return false
	end

	local config = self.Config
	local opts: LookOptions = options or {}
	local from = head.Position
	local to = point - from

	if to.Magnitude > config.Range * (opts.RangeScale or 1) then
		return false
	end

	-- compare directions on the ground plane, so height never hides anyone
	local flat = Vector3.new(to.X, 0, to.Z)
	if flat.Magnitude > config.CloseRange then
		local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
		if look.Magnitude < 0.001 or look.Unit:Dot(flat.Unit) < math.cos(math.rad(config.HalfAngle)) then
			return false
		end
	end

	local world = self.Rig:FindFirstAncestorWhichIsA("WorldRoot")
	if not world then
		return false -- the rig is not in the world, so there is nothing to see
	end

	local ignore: { Instance } = { self.Rig }
	for _, instance in opts.Ignore or {} do
		table.insert(ignore, instance)
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore

	-- step through windows and fences one at a time until something solid is hit
	for _ = 0, config.MaxLayers do
		local hit = world:Raycast(from, point - from, params)
		if not hit then
			return true
		end
		if hit.Instance.Transparency < config.SeeThrough then
			return false
		end
		table.insert(ignore, hit.Instance)
		params.FilterDescendantsInstances = ignore
		from = hit.Position
	end
	return false
end

-- True when the NPC can see this character.
function Sight:canSee(character: Model, options: LookOptions?): boolean
	local target = character:FindFirstChild("HumanoidRootPart")
	if not target then
		return false
	end
	local opts: LookOptions = if options then table.clone(options) else {}
	opts.Ignore = if opts.Ignore then table.clone(opts.Ignore) else {}
	table.insert(opts.Ignore :: { Instance }, character)
	return self:canSeePoint(target.Position + (if opts.Crouched then CROUCHED else STANDING), opts)
end

-- True when a noise at this position, heard up to radius studs away, reaches the NPC. Walls do not muffle it.
function Sight:canHear(position: Vector3, radius: number): boolean
	local root = self.Rig:FindFirstChild("HumanoidRootPart")
	return root ~= nil and (root.Position - position).Magnitude <= radius
end

-- Look at every character once, and fire Spotted and Lost for whatever changed.
function Sight:update(characters: { Model })
	local lookOptions = self.Config.LookOptions
	local now = {}
	for _, character in characters do
		if self:canSee(character, lookOptions and lookOptions(character)) then
			now[character] = true
		end
	end

	local before = self.Seen
	self.Seen = now
	for character in now do
		if not before[character] then
			self._spotted:Fire(character)
		end
	end
	for character in before do
		if not now[character] then
			self._lost:Fire(character)
		end
	end
end

-- Keep looking until stop or destroy. getCharacters is called before every look.
function Sight:start(getCharacters: () -> { Model }, interval: number?)
	assert(not self._destroyed, "npc-sight: this sight was destroyed")
	self._run += 1
	local run = self._run
	task.spawn(function()
		while self._run == run do
			self:update(getCharacters())
			task.wait(interval or 0.1)
		end
	end)
end

function Sight:stop()
	self._run += 1
end

-- Stops looking and disconnects the events. The rig itself is left alone.
function Sight:destroy()
	if self._destroyed then
		return
	end
	self._destroyed = true
	self:stop()
	self.Seen = {}
	self._spotted:Destroy()
	self._lost:Destroy()
end

return Sight
