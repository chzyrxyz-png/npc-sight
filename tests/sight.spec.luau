-- Returns a function that takes the npc-sight module, runs every test and returns a report.
-- Each test builds its own WorldModel in ServerStorage and removes it afterwards. It has to be in the
-- game: raycasts find nothing in a WorldModel without a parent.
return function(Sight)
	local lines, failed = {}, 0

	local function part(world, name, position, size, transparency)
		local p = Instance.new("Part")
		p.Name, p.Anchored, p.Size, p.Position = name, true, size, position
		p.Transparency = transparency or 0
		p.Parent = world
		return p
	end

	local function rig(world, position)
		local model = Instance.new("Model")
		model.Parent = world
		part(model, "HumanoidRootPart", position, Vector3.new(2, 2, 1)) -- faces -Z
		part(model, "Head", position + Vector3.new(0, 1.5, 0), Vector3.new(1, 1, 1))
		return model
	end

	local function test(name, fn)
		local world = Instance.new("WorldModel")
		world.Name = "npc-sight test"
		world.Parent = game:GetService("ServerStorage")
		local ok, err = pcall(fn, world, rig(world, Vector3.new(0, 3, 0)))
		world:Destroy()
		if not ok then
			failed += 1
		end
		table.insert(lines, (if ok then "ok    " else "FAIL  ") .. name .. (if ok then "" else ": " .. tostring(err)))
	end

	local AHEAD = Vector3.new(0, 3, -20)
	local WALL = Vector3.new(20, 20, 1)

	test("sees a character straight ahead", function(world, npc)
		assert(Sight.new(npc):canSee(rig(world, AHEAD)))
	end)
	test("does not see behind itself", function(world, npc)
		assert(not Sight.new(npc):canSee(rig(world, Vector3.new(0, 3, 20))))
	end)
	test("notices someone right behind it", function(world, npc)
		assert(Sight.new(npc):canSee(rig(world, Vector3.new(0, 3, 2.5))))
	end)
	test("respects the width of the cone", function(world, npc)
		local target = rig(world, Vector3.new(20, 3, -20)) -- 45 degrees to the side
		assert(Sight.new(npc, { HalfAngle = 50 }):canSee(target))
		assert(not Sight.new(npc, { HalfAngle = 40 }):canSee(target))
	end)
	test("respects range and RangeScale", function(world, npc)
		local target = rig(world, AHEAD)
		assert(not Sight.new(npc, { Range = 15 }):canSee(target))
		assert(not Sight.new(npc, { Range = 30 }):canSee(target, { RangeScale = 0.5 }))
	end)
	test("a wall blocks sight", function(world, npc)
		local target = rig(world, AHEAD)
		part(world, "Wall", Vector3.new(0, 5, -10), WALL)
		assert(not Sight.new(npc):canSee(target))
	end)
	test("a window does not block sight, but a wall behind it does", function(world, npc)
		local target = rig(world, AHEAD)
		part(world, "Window", Vector3.new(0, 5, -8), WALL, 0.7)
		assert(Sight.new(npc):canSee(target))
		part(world, "Wall", Vector3.new(0, 5, -12), WALL)
		assert(not Sight.new(npc):canSee(target))
	end)
	test("MaxLayers limits how many windows it sees through", function(world, npc)
		local target = rig(world, AHEAD)
		for i = 1, 3 do
			part(world, "Window", Vector3.new(0, 5, -4 * i), WALL, 0.7)
		end
		assert(Sight.new(npc, { MaxLayers = 3 }):canSee(target))
		assert(not Sight.new(npc, { MaxLayers = 2 }):canSee(target))
	end)
	test("low cover hides a crouched character only", function(world, npc)
		local target = rig(world, AHEAD)
		part(world, "Crate", Vector3.new(0, 1.5, -18), Vector3.new(6, 3, 1))
		assert(Sight.new(npc):canSee(target))
		assert(not Sight.new(npc):canSee(target, { Crouched = true }))
	end)
	test("Ignore lets it see past other characters", function(world, npc)
		local target, other = rig(world, AHEAD), rig(world, Vector3.new(0, 3, -10))
		part(other, "Hat", Vector3.new(0, 4.4, -10), Vector3.new(4, 4, 1))
		assert(not Sight.new(npc):canSee(target))
		assert(Sight.new(npc):canSee(target, { Ignore = { other } }))
	end)
	test("does not change the options table it is given", function(world, npc)
		local options = { Ignore = {} }
		Sight.new(npc):canSee(rig(world, AHEAD), options)
		assert(#options.Ignore == 0)
	end)
	test("hears within the radius only", function(_, npc)
		local sight = Sight.new(npc)
		assert(sight:canHear(Vector3.new(0, 3, 20), 25))
		assert(not sight:canHear(Vector3.new(0, 3, 20), 15))
	end)
	test("fires Spotted once and Lost once", function(world, npc)
		local sight, target = Sight.new(npc), rig(world, AHEAD)
		local spotted, lost = 0, 0
		sight.Spotted:Connect(function() spotted += 1 end)
		sight.Lost:Connect(function() lost += 1 end)
		sight:update({ target })
		sight:update({ target })
		task.wait()
		assert(spotted == 1 and lost == 0 and sight.Seen[target])
		sight:update({}) -- the player left
		task.wait()
		assert(spotted == 1 and lost == 1 and not sight.Seen[target])
	end)
	test("start keeps looking and stop ends it", function(world, npc)
		local sight, target, looks = Sight.new(npc), rig(world, AHEAD), 0
		sight:start(function()
			looks += 1
			return { target }
		end, 0.02)
		task.wait(0.3)
		assert(looks > 1 and sight.Seen[target])
		sight:stop()
		local after = looks
		task.wait(0.2)
		assert(looks == after)
	end)
	test("can be destroyed from inside its own event, and twice", function(world, npc)
		local sight, target, looks = Sight.new(npc), rig(world, AHEAD), 0
		sight.Spotted:Connect(function() sight:destroy() end)
		sight:start(function()
			looks += 1
			return { target }
		end, 0.02)
		task.wait(0.2)
		local after = looks
		task.wait(0.2)
		assert(looks == after)
		sight:destroy()
	end)

	table.insert(lines, ("%d passed, %d failed"):format(#lines - failed, failed))
	return table.concat(lines, "\n"), failed
end
