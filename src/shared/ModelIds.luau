--!strict
-- Von tools/roblox/upload_assets.py erzeugt. Nicht von Hand aendern.
-- Asset-IDs der hochgeladenen Blender-Modelle. Der Server laedt sie beim Start
-- (server/Builders/AssetLoader.luau), wenn sie nicht schon in ServerStorage liegen.
-- Solange nichts hochgeladen wurde, ist die Liste leer.

local ModelIds: { [string]: { group: string, id: number } } = {}

return ModelIds
