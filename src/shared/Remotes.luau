--!strict
-- Alle RemoteEvents an einer Stelle. Der Server erstellt sie beim Start,
-- der Client wartet nur darauf. Neues Remote = neue Zeile hier.

export type RemoteName =
	"PassengerDialog" -- Server -> Client: Dialog anzeigen / schliessen
	| "PassengerDecision" -- Client -> Server: "take" | "decline"
	| "Notify" -- Server -> Client: kurze Meldung
	| "GameOver" -- Server -> Client: Rundenende mit Statistik
	| "RequestNewRound" -- Client -> Server: bereit fuer neue Runde
	| "VehicleControl" -- Client -> Server: Fahrer schaltet Licht ("lights")
	| "UseSupply" -- Client -> Server: "food" | "water"
	| "Voice" -- Server -> Client: Figur spricht (Text-to-Speech, siehe Voices.luau)

local Remotes = {}

Remotes.FolderName = "Remotes"

Remotes.Names = {
	"PassengerDialog",
	"PassengerDecision",
	"Notify",
	"GameOver",
	"RequestNewRound",
	"VehicleControl",
	"UseSupply",
	"Voice",
} :: { RemoteName }

-- Client-Seite: liefert ein RemoteEvent, sobald der Server es angelegt hat.
function Remotes.get(name: RemoteName): RemoteEvent
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local folder = ReplicatedStorage:WaitForChild(Remotes.FolderName)
	return folder:WaitForChild(name) :: RemoteEvent
end

return Remotes
