-- Automated tracking of player state in storage.

local events = require("lib.core.event")

local pairs = pairs

local lib = {}

---@class Core.StorageWithPlayerState
---@field players table<int, Core.PlayerStateClass> Player states keyed by index.
local storage = storage --[[@as Core.StorageWithPlayerState]]

---@class Core.PlayerStateClass
---@field new fun(self: Core.PlayerStateClass, player: LuaPlayer): Core.PlayerStateClass
---@field destroy fun(self: Core.PlayerStateClass)

---@type Core.PlayerStateClass?
local PlayerStateClass = nil

---Initialize the player state library. The given class will be used as the
---player state class created when a new player is encountered.
---
---Player objects will be generated using `clazz:new(lua_player)`
---which must
---produce objects with a *registered* metatable, because
---the objects will be placed in `storage`.
function lib.bootstrap_player_state(clazz) PlayerStateClass = clazz end

---@param player_index int32
---@return Core.PlayerStateClass?
function lib.get_or_create_player_state(player_index)
	local extant = storage.players[player_index]
	if extant then return extant end

	if not PlayerStateClass then
		return error(
			"Player state system not initialized; consuming mods must call `bootstrap_player_state` at top of control phase."
		)
	end

	local lua_player = game.get_player(player_index)
	if not lua_player then return nil end

	local player_obj = PlayerStateClass:new(lua_player)
	storage.players[player_index] = player_obj
	return player_obj
end

---@param player_index int32
---@return Core.PlayerStateClass?
function lib.get_player_state(player_index) return storage.players[player_index] end

local function destroy_player_state(player_index)
	local player_state = storage.players[player_index]
	if player_state then
		player_state:destroy()
		storage.players[player_index] = nil
	end
end

events.bind(defines.events.on_player_removed, function(event)
	---@cast event EventData.on_player_removed
	local player_index = event.player_index
	if player_index then destroy_player_state(player_index) end
end)

events.bind(defines.events.on_player_created, function(event)
	---@cast event EventData.on_player_created
	local player_index = event.player_index
	if player_index then lib.get_or_create_player_state(player_index) end
end)

events.bind("on_init", function()
	for _, player in pairs(game.players) do
		lib.get_or_create_player_state(player.index)
	end
end)

return lib
