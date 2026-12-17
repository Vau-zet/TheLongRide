--!strict
-- Alle Geräusche an einer Stelle. Freie Sounds aus dem Creator Store
-- (meist Pro Sound Effects / APM, von Roblox lizenziert, frei nutzbar).
-- Klingt etwas falsch: hier eine andere Id eintragen.

local function id(n: number): string
	return "rbxassetid://" .. tostring(n)
end

return {
	LightSwitch = id(9125609497), -- Lichtschalter, kurzer Klick
	DoorOpen = id(98899638407022), -- Van-Tür auf
	DoorClose = id(133231702959443), -- Autotür zu
	Cabinet = id(9114747986), -- Holztür auf/zu
	Window = id(9113012617), -- elektrisches Fenster
	Knock = id(9120918417), -- Klopfen an Holztür
	Death = id(9038129814), -- dramatischer Schlussakkord (APM)
	Engine = id(121010689760619), -- Diesel (Lkw-Motor bei 1400 U/min), wird per Tonhöhe angepasst
	Crash = id(132846127748664), -- Blech-Aufprall
	Gunshot = id(127604219525464), -- Pistolenschuss (Verfolger)
	Thunder = id(4961088919), -- Blitzeinschlag, für fernen Donner tiefer abgespielt
	RainOutside = id(9112854854), -- Regen draußen (Schleife)
	RainInside = id(9112853287), -- Regen aufs Dach, von innen (Schleife)
}
