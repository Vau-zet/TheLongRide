--!strict
-- Zentrale Spielwerte. Achtung: Diese Datei liegt in ReplicatedStorage und ist
-- fuer Clients lesbar. Der Server prueft trotzdem alles selbst.

local Config = {}

Config.MaxPlayers = 4

-- Rundenstart
Config.StartMoney = 50
Config.StartFuel = 60 -- Liter
Config.FuelMax = 80 -- Liter

-- Fahrzeug
Config.Vehicle = {
	MaxSpeed = 55, -- Studs pro Sekunde vorwaerts
	MaxReverseSpeed = 15,
	WheelRadius = 2.2,
	MaxSteerAngle = 30, -- Grad
	SteerSpeed = 3, -- Rad/s, wie schnell die Vorderraeder einlenken
	FuelPerStud = 0.012, -- Liter pro gefahrenem Stud
	-- Falls das Wohnmobil beim Gasgeben rueckwaerts faehrt: auf -1 setzen.
	-- (Nicht in Studio getestet, siehe BUGS_AND_TASKS.md)
	DriveSign = 1,
	SuspensionTravel = 1.2, -- Studs Federweg nach oben/unten
	SuspensionSag = 0.5, -- Einfederung im Stand
	MaxSpeedForThrowOut = 6, -- Passagiere nur bei (fast) Stillstand rauswerfen
}

-- Tankstelle
Config.FuelPricePerLiter = 1

-- Passagiere
Config.Passenger = {
	TalkDistance = 14,
	DialogAudienceDistance = 35,
	HostileDamage = 15,
	HostileAttackCooldown = 1.5,
	HostileAttackRange = 4.5,
	HostileWalkSpeed = 14,
	DespawnAfterLeaving = 20, -- Sekunden
}

-- Atmosphaere
Config.DayLengthMinutes = 16 -- Dauer eines kompletten Tag-Nacht-Zyklus
Config.StartClockTime = 18.2

-- Kamera
Config.Camera = {
	ThirdPersonMinZoom = 6,
	ThirdPersonMaxZoom = 12,
	ToggleKey = Enum.KeyCode.V,
}

return Config
