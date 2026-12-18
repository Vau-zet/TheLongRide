--!strict
-- Holt die Blender-Modelle beim Serverstart nach ServerStorage.Assets, wenn sie
-- dort noch nicht liegen. Die IDs stehen in Shared/ModelIds.luau (erzeugt von
-- tools/roblox/upload_assets.py). Von Hand in Studio importierte Modelle haben
-- Vorrang und werden nicht ersetzt.
--
-- Hinweis: InsertService:LoadAsset darf nur Assets laden, die dem Ersteller des
-- Spiels gehoeren (oder mit ihm geteilt sind). Fehlschlaege werden gemeldet; das
-- Spiel faellt dann auf die einfachen Grauboxen zurueck.

local InsertService = game:GetService("InsertService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local ModelIds = require(ReplicatedStorage.Shared.ModelIds)

local AssetLoader = {}

local function folder(parent: Instance, name: string): Instance
	local f = parent:FindFirstChild(name)
	if not f then
		f = Instance.new("Folder")
		f.Name = name
		f.Parent = parent
	end
	return f
end

-- Laedt alles Fehlende (parallel). Wartet, bis alle fertig oder fehlgeschlagen sind.
function AssetLoader.ensure()
	local assets = folder(ServerStorage, "Assets")
	local pending, loaded, failed = 0, 0, {}

	for name, entry in ModelIds do
		local parent = if entry.group == "" then assets else folder(assets, entry.group)
		if parent:FindFirstChild(name) then
			continue
		end
		pending += 1
		task.spawn(function()
			local ok, container = pcall(InsertService.LoadAsset, InsertService, entry.id)
			if ok and container then
				-- LoadAsset liefert einen Behaelter; das eigentliche Modell ist darin
				local model = container:FindFirstChildWhichIsA("Model") or container
				model.Name = name
				model.Parent = parent
				loaded += 1
			else
				table.insert(failed, name .. " (" .. tostring(container) .. ")")
			end
			pending -= 1
		end)
	end

	local waited = 0
	while pending > 0 and waited < 60 do
		task.wait(0.25)
		waited += 0.25
	end
	if loaded > 0 then
		print(string.format("[AssetLoader] %d Blender-Modelle aus Roblox geladen", loaded))
	end
	if #failed > 0 then
		warn("[AssetLoader] Nicht geladen: " .. table.concat(failed, "; "))
	end
	if pending > 0 then
		warn("[AssetLoader] Zeitueberschreitung, " .. pending .. " Modelle fehlen")
	end
end

return AssetLoader
