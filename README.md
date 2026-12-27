# npc-sight

Vision and hearing for Roblox NPCs. Use it for guards, monsters, cameras, or anything else that needs to notice players.

An NPC sees a character when it is in range, inside the view cone, and nothing solid is in the way. It also handles:

- **Windows and fences:** see-through parts don't block sight.
- **Crouching:** low cover hides a crouched player but not a standing one.
- **Darkness and sneaking:** shrink an NPC's range for each player, whenever you like.
- **Events:** `Spotted` and `Lost` fire once each time a player comes into or leaves view.

It is one ModuleScript with no dependencies. It started as the guard code in a Roblox stealth game.

## Install

**In Studio:** create a ModuleScript called `NpcSight` in ServerScriptService and paste in [`src/init.luau`](src/init.luau).

**With Rojo:** copy `src` into your project, or add this repository as a submodule. `default.project.json` is included.

## Quick start

```lua
local Players = game:GetService("Players")
local NpcSight = require(game.ServerScriptService.NpcSight)

local sight = NpcSight.new(workspace.Guard, { Range = 50, HalfAngle = 50 })

sight.Spotted:Connect(function(character)
	print("Guard sees", character.Name)
end)
sight.Lost:Connect(function(character)
	print("Guard lost", character.Name)
end)

sight:start(function()
	local characters = {}
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(characters, player.Character)
		end
	end
	return characters
end)
```

The rig needs a `Head` and a `HumanoidRootPart`. It looks the way its `HumanoidRootPart` faces. Run it on the server, so players can't tamper with it.

[`examples/Guard.server.luau`](examples/Guard.server.luau) adds sneaking and darkness.

## API

### `NpcSight.new(rig, config?)`

| Config | Default | Meaning |
|---|---|---|
| `Range` | `50` | How far the NPC sees, in studs |
| `HalfAngle` | `50` | Half the width of the view cone, in degrees |
| `CloseRange` | `3` | Closer than this, it notices you from any direction |
| `SeeThrough` | `0.5` | Parts at least this transparent don't block sight |
| `MaxLayers` | `10` | Most see-through parts one look can pass |
| `LookOptions` | none | `function(character)` returning look options, used by `update` and `start` |

### Methods

| Method | What it does |
|---|---|
| `sight:start(getCharacters, interval?)` | Looks every `interval` seconds (default `0.1`) and fires the events |
| `sight:stop()` | Stops looking |
| `sight:update(characters)` | Looks once and fires the events, if you'd rather run your own loop |
| `sight:canSee(character, options?)` | Returns whether the NPC can see a character right now |
| `sight:canSeePoint(point, options?)` | Same, for a position |
| `sight:canHear(position, radius)` | Returns whether a noise that carries `radius` studs reaches the NPC. Walls don't muffle it |
| `sight:destroy()` | Stops looking and disconnects the events. The rig stays |

`sight.Seen[character]` is `true` while a character is in view.

### Look options

| Option | Meaning |
|---|---|
| `RangeScale` | Multiplies `Range`, such as `0.6` for sneaking |
| `Crouched` | Aims low, so low cover hides the character |
| `Ignore` | List of instances that never block sight, such as other players' characters |

## Good to know

- Each look aims at one point on the body, so a player with only an arm showing isn't seen.
- The view cone is measured on the ground. A player high above an NPC is still seen if they are in front of it and in range.
- Other characters block sight unless you pass them in `Ignore`.

## Tests

Put `src/init.luau` and `tests/sight.spec.luau` in Studio as ModuleScripts called `NpcSight` and `Spec` in ServerScriptService. Then run this in the command bar:

```lua
print((require(game.ServerScriptService.Spec)(require(game.ServerScriptService.NpcSight))))
```

## Contributing

Bug reports and pull requests are welcome. Please add a test for anything you change.

## License

[MIT](LICENSE)
