-- Sortiert die importierten Blender-Modelle an die richtigen Stellen.
--
-- Benutzung (einmal nach dem Import):
--   1. In Studio: Home -> Import 3D, ALLE .fbx aus assets/ auf einmal auswaehlen
--      (assets/RV.fbx, assets/Trees/*.fbx, assets/Props/*.fbx), Import klicken.
--   2. Ansicht -> Command Bar oeffnen, diesen ganzen Text hineinkopieren, Enter.
--   3. Im Output steht, was verschoben wurde und was fehlt.
--
-- Das Skript sucht im Workspace (nur oberste Ebene) nach Modellen mit den Namen der
-- Dateien. Es loescht nichts. Schon vorhandene gleichnamige Modelle in
-- ServerStorage.Assets werden nicht ueberschrieben, das neue bleibt dann im Workspace.

local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local TREES = {
	"Birch_A",
	"Birch_B",
	"Birch_C",
	"Burnt_A",
	"Burnt_B",
	"Burnt_C",
	"Bush_A",
	"Bush_B",
	"Bush_C",
	"Dead_A",
	"Dead_B",
	"Fir_A",
	"Fir_B",
	"Fir_C",
	"Log_A",
	"Log_B",
	"Maple_A",
	"Maple_B",
	"Oak_A",
	"Oak_B",
	"Pine_A",
	"Pine_B",
	"Pine_C",
	"Poplar_A",
	"Poplar_B",
	"Rock_A",
	"Rock_B",
	"Rock_C",
	"Spruce_A",
	"Spruce_B",
	"Spruce_C",
	"Willow_A",
	"Willow_B",
}
local PROPS = {
	"BusStop",
	"Camp",
	"Canister",
	"GasPump",
	"HuntingStand",
	"PhoneBooth",
	"PowerPole",
	"Sedan",
	"Trailer",
	"Workshop",
	"Wreck",
}

local function folder(parent: Instance, name: string): Instance
	local f = parent:FindFirstChild(name)
	if not f then
		f = Instance.new("Folder")
		f.Name = name
		f.Parent = parent
	end
	return f
end

local assets = folder(ServerStorage, "Assets")
local targets: { [string]: Instance } = { RV = assets }
for _, n in TREES do
	targets[n] = folder(assets, "Trees")
end
for _, n in PROPS do
	targets[n] = folder(assets, "Props")
end

local moved, skipped = 0, {}
for _, inst in Workspace:GetChildren() do
	local target = targets[inst.Name]
	if target and (inst:IsA("Model") or inst:IsA("MeshPart")) then
		if target:FindFirstChild(inst.Name) then
			table.insert(skipped, inst.Name)
		else
			inst.Parent = target
			moved += 1
		end
	end
end

local missing = {}
for name, target in targets do
	if not target:FindFirstChild(name) then
		table.insert(missing, name)
	end
end
table.sort(missing)
print(string.format("[OrganizeImports] %d Modelle verschoben.", moved))
if #skipped > 0 then
	warn("[OrganizeImports] Schon vorhanden, nicht verschoben: " .. table.concat(skipped, ", "))
end
if #missing > 0 then
	warn("[OrganizeImports] Fehlt noch (nicht importiert oder anders benannt): " .. table.concat(missing, ", "))
else
	print("[OrganizeImports] Alles da. Jetzt Play druecken: im Output muss 'Blender-Modell: true' stehen.")
end
