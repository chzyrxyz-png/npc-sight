-- A guard that is worse at spotting players who sneak or stand in the dark.
-- Needs a rig called Guard in Workspace. Set these attributes on a player's character from your own scripts:
--   Sneaking (boolean), InDark (boolean)
local Players = game:GetService("Players")
local NpcSight = require(game.ServerScriptService.NpcSight)

local function characters()
	local list = {}
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(list, player.Character)
		end
	end
	return list
end

local sight = NpcSight.new(workspace.Guard, {
	Range = 52,
	HalfAngle = 52,
	LookOptions = function(character)
		local scale = 1
		if character:GetAttribute("Sneaking") then
			scale *= 0.6
		end
		if character:GetAttribute("InDark") then
			scale *= 0.25
		end
		return {
			RangeScale = scale,
			Crouched = character:GetAttribute("Sneaking") == true,
			Ignore = characters(), -- players don't hide behind each other
		}
	end,
})

sight.Spotted:Connect(function(character)
	print("Guard: hey, " .. character.Name .. "!")
end)
sight.Lost:Connect(function(character)
	print("Guard: where did " .. character.Name .. " go?")
end)

sight:start(characters)
