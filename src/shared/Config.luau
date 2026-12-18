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
-- Gefahren wird auf dem Client des Fahrers (Controllers/DriveController),
-- der Server misst Strecke und Benzin. Einheiten: Studs, Sekunden.
-- Kraefte in "g" sind Anteile der Gewichtskraft (Masse * workspace.Gravity),
-- damit sich das Fahrgefuehl nicht aendert, wenn das Modell schwerer wird.
Config.Vehicle = {
	MaxSpeed = 55, -- Studs/s (ca. 85 km/h), Hoechstgeschwindigkeit im 4. Gang
	MaxReverseSpeed = 15,
	-- Beschleunigung in Studs/s² bei Vollgas aus dem Stand (wird zur Hoechstgeschwindigkeit
	-- hin immer kleiner). 0 auf 85 km/h dauert so etwa 18 s, wie bei einem schweren Wohnmobil.
	Accel = 5.5,
	AccelMinFactor = 0.25, -- auch kurz vor der Hoechstgeschwindigkeit noch etwas Zug
	WheelRadius = 2.2,

	-- Lenkung
	MaxSteerAngle = 32, -- Grad im Stand
	SteerAtSpeed = 0.4, -- bei Hoechstgeschwindigkeit 40 % weniger Lenkeinschlag
	SteerSpeed = 3.8, -- wie schnell das Lenkrad eingeschlagen wird (Einschlag pro Sekunde)
	SteerReturnSpeed = 5, -- wie schnell es zurueckdreht
	-- Falls Lenken oder Gas falsch herum wirkt: auf -1 setzen (siehe BUGS_AND_TASKS.md)
	SteerSign = 1,
	DriveSign = 1,

	-- Motor und Automatikgetriebe
	Engine = {
		IdleRPM = 800,
		PeakRPM = 2400, -- groesstes Drehmoment
		RedlineRPM = 4200,
		UpshiftRPM = 3700,
		DownshiftRPM = 1500,
		AccelG = 0.1, -- Zugkraft im 1. Gang bei vollem Drehmoment
		EngineBrakeG = 0.015, -- Motorbremse beim Gaswegnehmen
	},
	Gears = { 3.4, 2.1, 1.4, 1.0 },
	ReverseGear = 3.6,
	FinalDrive = 11.4, -- 4. Gang bei Drehzahlgrenze = 85 Studs/s
	ShiftTime = 0.35, -- Sekunden ohne Zugkraft beim Schalten
	ThrottleRise = 2.5, -- Gaspedal: Anstieg pro Sekunde
	ThrottleFall = 5,

	-- Bremsen und Rollwiderstand
	BrakeG = 0.2,
	BrakeFront = 0.6, -- Anteil vorne
	HandbrakeG = 0.18, -- nur Hinterraeder
	RollingG = 0.008,

	-- Stabilisator gegen Wanken (Wohnmobile sind hoch)
	-- Nicht zu hoch: der Wert wird einmal pro Bild gesetzt, die Physik rechnet oefter.
	AntiRoll = 15, -- Rueckstellmoment pro Radiant in Masse * g * Studs
	AntiRollDamping = 0.5,

	FuelPerStud = 0.003, -- Liter pro gefahrenem Stud (60 L = 20000 Studs = ca. 6 Min. Vollgas; vorher 0.012 = nur 90 s)
	SuspensionTravel = 1.8, -- Studs Federweg nach oben/unten
	ClimbLiftG = 0.55, -- Kletterhilfe: Anheben der Front, wenn der Wagen mit Gas festhaengt
	ClimbPushG = 0.12,
	TireFriction = 1.3, -- wie RVBuilder wheelProps
	RainGripLoss = 0.4, -- bei Starkregen 40 % weniger Haftung und Bremskraft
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
	HostileGameOverDelay = 6, -- Sekunden: so lange Zeit, den Angreifer rauszuwerfen, sonst Spielende
	DespawnAfterLeaving = 20, -- Sekunden
	PerkFuelLiters = 20, -- Mechaniker fuellt beim Aussteigen nach
	PerkHealAmount = 20, -- Sanitaeter heilt alle im Wohnmobil ...
	PerkHealInterval = 20, -- ... alle so viele Sekunden
	CanisterPrice = 25, -- Reservekanister in der Werkstatt
	CanisterLiters = 20,
}

-- Anomalien: Wesen, die wie Passagiere aussehen (Merkmale und Gestalten,
-- siehe docs/ANOMALIES.md, server/Anomalies/*)
Config.Anomaly = {
	NightWeightBonus = 1.6, -- nachts ist Chance so viel hoeher
	SecondSoftChance = 0.45, -- Chance auf ein drittes Merkmal (zwei weiche statt einem)
	AnomalyAmbiguousChance = 0.25, -- Anomalie bekommt zusaetzlich eine harmlose Eigenart
	HumanQuirkChance = 0.35, -- Mensch bekommt eine harmlose Eigenart (falsche Faehrte)
	ReturnChance = 0.75, -- abgelehnter Wiedergaenger steht an einem spaeteren Haltepunkt
	FlickerRadius = 45,
	-- Zehrer
	ZehrerDrain = 1.0, -- zusaetzlicher Hunger/Durst (1 = doppelt so schnell)
	ZehrerSupplyInterval = 35, -- Sekunden: so oft verschwindet ein Vorrat
	-- Schlaefer
	SleeperRestTime = 4, -- Sekunden Ausruhen, bis er zuschlaegt
	SleeperEnergyDrain = 6, -- zusaetzliche Muedigkeit pro Minute im Wohnmobil
	-- Klette
	LeechReturnDelay = 10, -- Sekunden, bis sie nach dem Rauswurf wieder dasitzt
	LeechSafeRadius = 120, -- so nah an einer Tankstelle kann man sie loswerden
	LeechMoneyInterval = 30,
	LeechMoney = 5,
	-- Irrlicht
	WispInterval = 30,
	WispFuel = 8, -- Liter
	WispDistance = 250, -- Studs, die die Strecke zurueckspringt
	-- Saboteur
	SaboteurInterval = 35,
	SaboteurEngine = 12, -- Prozent Motorschaden je Sabotage
	-- Blutsauger
	BloodInterval = 25,
	BloodDamage = 12,
	-- Fluesterer
	WhisperInterval = 30,
	-- Wie oft eine Anomalie statt des Menschen am Strassenrand steht (je Figur)
	Chance = 0.3,
}

-- Motorschaden (0..100, gemeinsam)
Config.Engine = {
	WearPerStud = 0.002, -- normaler Verschleiss
	CrashMinSpeedDrop = 30, -- Studs/s Geschwindigkeitsverlust in einem Frame = Unfall
	CrashDamagePerStudPerSec = 1.2,
	RepairPrice = 30,
	RepairAmount = 60,
}

-- Reifen
Config.Tires = {
	StartSpares = 1,
	SparePrice = 35,
	PuncturePerStud = 1 / 4500, -- Wahrscheinlichkeit pro Stud fuer einen Platten (passt zum Werkstatt-Abstand)
	CrashFlatChance = 0.5,
	ChangeMaxSpeed = 2, -- Wechseln nur im Stand
	DriveLossPerFlat = 0.2, -- weniger Antriebskraft pro Platten
	RollingPerFlat = 2.0, -- mehr Rollwiderstand pro Platten
	SteerPullPerFlat = 0.03, -- Wagen zieht zur Seite
}

-- Grundbeduerfnisse (0..100 pro Spieler)
-- Nachts belagern Wesen das stehende Wohnmobil (Systems/Siege)
-- Verfolger: Autos, die dem Wohnmobil folgen und schiessen. Langsamer als das
-- Wohnmobil; gefaehrlich wird es nur bei Halt, Panne, Regen, Motorschaden.
Config.Pursuit = {
	StartDelay = 60, -- Sekunden nach Rundenstart bis zum ersten Verfolger
	ExtraEvery = 240, -- alle so viele Sekunden ein weiterer (bis Max)
	Max = 3,
	Speed = 33, -- Studs/s (Wohnmobil: 85)
	SpawnGap = 2200, -- erscheinen so weit hinter dem Wohnmobil
	MaxGap = 2600, -- weiter zurueck fallen sie nie (holen auf, sobald man haelt)
	ShootRange = 160,
	ShootInterval = 2.2,
	EngineDamage = 2, -- pro Treffer am Wohnmobil (Prozent)
	PlayerDamage = 18, -- Treffer auf Spieler ausserhalb
	CatchDistance = 45, -- so nah dran = sie zerschiessen alles
	RampageInterval = 0.15, -- Schussfolge aus der Naehe
	RampageTime = 7, -- so lange aus der Naehe beschossen = Spielende
}

Config.Siege = {
	NightFrom = 20.5, -- Uhrzeit
	NightTo = 5,
	StartAfter = 25, -- Sekunden Stillstand bis zum ersten Wesen
	SpawnInterval = 9,
	MaxCreatures = 4,
	SpawnDistance = 85,
	Speed = 9, -- Studs/s
	FleeSpeed = 26,
	AttackRange = 13,
	AttackInterval = 3,
	DamageInside = 10, -- erst nach BreakInTime an der Tuer
	DamageOutside = 25,
	BreakInTime = 9,
	SafeRadius = 160, -- um Tankstellen und Werkstaetten
	LightScare = 0.5, -- Scheinwerfer an: Wesen vorn sind halb so schnell
}

Config.Needs = {
	HungerPerMinute = 4,
	ThirstPerMinute = 6,
	EnergyPerMinute = 3,
	EnergyRestPerMinute = 15, -- auf einem Beifahrersitz
	StarveDamagePerSecond = 1, -- je leerem Wert
	FoodRestore = 40,
	WaterRestore = 45,
	StartFood = 3,
	StartWater = 3,
	SupplyPrice = 10, -- 1 Essen + 1 Wasser
	UseRange = 40, -- Abstand zum Wohnmobil fuer Vorraete
	CarryMax = 5, -- Inventar: hoechstens so viel Essen bzw. Wasser, Rest in die Schraenke
}

-- Stauraum im Wohnmobil (src/server/Systems/Storage.luau)
Config.Storage = {
	CabinetMax = 12, -- je Essen und Wasser in den Schraenken
	RoofTires = 4, -- Ersatzreifen auf dem Dachtraeger
	RoofCans = 3, -- Reservekanister auf dem Dachtraeger
}

-- Wildwechsel: Tiere queren die Strasse vor dem fahrenden Wohnmobil
Config.Wildlife = {
	FirstDelay = 40, -- Sekunden Fahrt bis zum ersten Tier
	IntervalMin = 55, -- danach alle ... bis ... Sekunden Fahrt
	IntervalMax = 105,
	MinSpeed = 14, -- nur wenn das Wohnmobil wirklich faehrt
	SpawnAhead = 150, -- so weit voraus beginnt das Tier am Strassenrand
	RunSpeed = 13, -- Studs/s beim Queren
	SafeRadius = 170, -- nicht in der Naehe von Rastplaetzen, Werkstaetten, Fluessen
	EngineDamage = 12, -- Prozent Motorschaden bei Kollision
	TireChance = 0.25,
}

-- Atmosphaere
Config.DayLengthMinutes = 16 -- Dauer eines kompletten Tag-Nacht-Zyklus
Config.StartClockTime = 15 -- heller Nachmittag, nach rund 3 Minuten dunkel

-- Gewissen: Wer Menschen stehen laesst (oder an ihnen vorbeifaehrt), verliert einen
-- Punkt. Bei 0 holt euch etwas aus dem Wald (Runde vorbei). Anomalien stehen lassen
-- kostet nichts, das war ja richtig. Wer einen Menschen sicher absetzt, bekommt einen
-- Punkt zurueck.
Config.Conscience = {
	Max = 5,
	PassBehind = 90, -- so weit muss das Wohnmobil vorbeigefahren sein (Studs)
	SeenWithin = 160, -- ... nachdem es so nah dran war
	DoomDelay = 6, -- Sekunden zwischen Warnung und Ende
}

return Config
