--!strict
-- Server-Seite der Remotes: legt alle RemoteEvents an und bietet
-- einfache Rate-Limits fuer eingehende Anfragen.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local Remotes = require(ReplicatedStorage.Shared.Remotes)

local Net = {}

local folder = Instance.new("Folder")
folder.Name = Remotes.FolderName

local events: { [string]: RemoteEvent } = {}
for _, name in Remotes.Names do
	local ev = Instance.new("RemoteEvent")
	ev.Name = name
	ev.Parent = folder
	events[name] = ev
end
folder.Parent = ReplicatedStorage

function Net.event(name: Remotes.RemoteName): RemoteEvent
	return events[name]
end

function Net.fire(player: Player, name: Remotes.RemoteName, ...: any)
	events[name]:FireClient(player, ...)
end

function Net.fireAll(name: Remotes.RemoteName, ...: any)
	events[name]:FireAllClients(...)
end

-- Verbindet einen Handler mit Rate-Limit (min. Abstand pro Spieler in Sekunden).
local lastCall: { [Player]: { [string]: number } } = {}
function Net.on(name: Remotes.RemoteName, minInterval: number, handler: (Player, ...any) -> ())
	events[name].OnServerEvent:Connect(function(player: Player, ...)
		local now = os.clock()
		local perPlayer = lastCall[player]
		if not perPlayer then
			perPlayer = {}
			lastCall[player] = perPlayer
		end
		if perPlayer[name] and now - perPlayer[name] < minInterval then
			return
		end
		perPlayer[name] = now
		handler(player, ...)
	end)
end

Players.PlayerRemoving:Connect(function(player)
	lastCall[player] = nil
end)

return Net
