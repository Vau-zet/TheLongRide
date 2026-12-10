--!strict
-- Daten fuer Passagiere. Verhalten steckt im Server-System
-- (server/Systems/Passengers.luau), hier stehen nur Texte und Zahlen.
--
-- Drei Arten:
--   Friendly    Menschen, die Hilfe brauchen. Bezahlen oder helfen unterwegs.
--   Suspicious  Menschen mit Hintergedanken (Diebe, Schmuggler).
--   Dangerous   Wesen, die nur wie Menschen aussehen. Greifen nach einer Weile an.
--
-- Erkennen kann man sie an
--   - kleinen Hinweisen im Gespraech,
--   - am Aussehen (blasse Haut, kein Gepaeck),
--   - vor allem an der Tuerkamera: Dort sehen gefaehrliche Wesen anders aus als
--     durchs Fenster (CameraTells, siehe server/Builders/Characters.luau).
-- Die Zuordnung kennt nur der Server; der Client bekommt Text und Aussehen.

export type PassengerKind = "Friendly" | "Suspicious" | "Dangerous"

export type PassengerType = {
	Id: string,
	Kind: PassengerKind,
	Weight: number, -- Haeufigkeit bei der Zufallsauswahl
	Names: { string },
	Greetings: { string },
	Requests: { string },
	RideLines: { string }, -- Saetze waehrend der Fahrt
	Payment: number, -- Bezahlung bei Ankunft (0 = keine)
	RideDistance: { number }, -- min/max Studs bis zum Aussteigen
	-- Aussehen (Wahrscheinlichkeiten 0..1)
	Pale: number?,
	Backpack: number?,
	Hats: { string }?,
	-- Hilfe unterwegs (nur Friendly)
	Perk: ("Fuel" | "Heal")?,
	-- Nur Suspicious
	StealChance: number?,
	StealFuel: number?, -- Liter, die beim Aussteigen fehlen
	-- Nur Dangerous
	CameraTells: { string }?, -- so sieht das Wesen auf der Tuerkamera aus
	TellChance: number?, -- Wahrscheinlichkeit, dass die Kamera es verraet (Standard 0.9)
	WarningLines: { string }?, -- Vorwarnung vor dem Angriff (faire Reaktionszeit)
	WarningDelay: number?, -- Sekunden Mitfahrt bis zur Vorwarnung
	AttackDelay: number?, -- Sekunden von Vorwarnung bis Angriff
}

local PassengerTypes: { PassengerType } = {
	-- Gute ----------------------------------------------------------------------
	{
		Id = "Hitchhiker",
		Kind = "Friendly",
		Weight = 4,
		Names = { "Mara", "Jonas", "Elif", "Tobias", "Greta" },
		Greetings = {
			"Oh, endlich ein Auto! Ich stehe hier schon seit Stunden.",
			"Hallo! Gut, dass ihr anhaltet. Der Bus kommt hier nicht mehr vorbei.",
		},
		Requests = {
			"Koennt ihr mich ein Stueck mitnehmen? Ich zahle auch dafuer.",
			"Bis zur naechsten Tankstelle wuerde mir schon reichen. Ich gebe euch was dazu.",
		},
		RideLines = {
			"Schoenes Wohnmobil. Ein bisschen alt, aber gemuetlich.",
			"Habt ihr auch die Lichter im Wald gesehen? Bestimmt nur Jaeger.",
			"Danke nochmal. Ich haette die Nacht da draussen nicht verbringen wollen.",
		},
		Payment = 40,
		RideDistance = { 350, 650 },
		Backpack = 0.8,
	},
	{
		Id = "Mechanic",
		Kind = "Friendly",
		Weight = 2,
		Names = { "Rosi", "Kalle", "Bernd" },
		Greetings = {
			"Na, das klingt aber nach einem durstigen Motor.",
			"Ich bin Mechaniker. War. Die Werkstatt hat zugemacht.",
		},
		Requests = {
			"Nehmt mich mit, dann fuell ich euch meinen Kanister in den Tank.",
			"Ich hab noch Sprit dabei. Den kriegt ihr, wenn ich mitfahren darf.",
		},
		RideLines = {
			"Der Keilriemen quietscht. Haltet ihn im Auge.",
			"Die Dinger hier draussen moegen kein Licht. Lasst die Scheinwerfer an.",
			"Wer seine Kamera nicht anschaut, ist selbst schuld. Glaubt mir.",
		},
		Payment = 10,
		RideDistance = { 300, 500 },
		Perk = "Fuel",
		Hats = { "Cap", "Cap", "None" },
	},
	{
		Id = "Medic",
		Kind = "Friendly",
		Weight = 2,
		Names = { "Dr. Lenz", "Ayla", "Schwester Ines" },
		Greetings = {
			"Gott sei Dank. Ist jemand von euch verletzt?",
			"Ich komme vom Krankenhaus in der Stadt. Da ist niemand mehr.",
		},
		Requests = {
			"Nehmt mich mit. Ich kann eure Wunden versorgen.",
			"Ich habe Verbandszeug. Ich helfe euch, wenn ihr mir helft.",
		},
		RideLines = {
			"Haltet still, das ist nur Jod.",
			"Wenn einer von euch sich komisch fuehlt, sagt es sofort.",
			"Seht nicht zu lange in den Wald. Das macht muede.",
		},
		Payment = 20,
		RideDistance = { 400, 700 },
		Perk = "Heal",
		Backpack = 0.5,
	},
	{
		Id = "Ranger",
		Kind = "Friendly",
		Weight = 2,
		Names = { "Foersterin Haas", "Herr Kowalski" },
		Greetings = {
			"Ihr fahrt die Nordstrasse? Dann passt gut auf.",
			"Ich kenne den Wald hier seit vierzig Jahren. So still war er nie.",
		},
		Requests = {
			"Bringt mich bis zum Moor. Ich bezahle gut.",
			"Ein Stueck mit euch, dann bin ich zu Hause. Hier, fuer den Sprit.",
		},
		RideLines = {
			"Wer auf der Tuerkamera anders aussieht als im Fenster, ist kein Mensch. Merkt euch das.",
			"Die echten Leute hier haben Gepaeck. Die anderen brauchen keins.",
			"Ich habe einen gesehen, dem fehlte ein Arm. Nur auf dem Bildschirm.",
		},
		Payment = 60,
		RideDistance = { 450, 750 },
		Hats = { "Beanie", "Cap" },
		Backpack = 0.6,
	},
	-- Zwielichtige --------------------------------------------------------------
	{
		Id = "Coat",
		Kind = "Suspicious",
		Weight = 2,
		Names = { "Herr Wendt", "Lore", "Der Mann im Mantel" },
		Greetings = {
			"...Ihr seid spaet unterwegs. Das ist gut. Fuer mich.",
			"Ich habe euch schon von weitem gehoert. Das Wohnmobil klingt muede.",
		},
		Requests = {
			"Nehmt mich mit. Wohin, ist egal. Hauptsache weg von hier.",
			"Ich habe Geld. Viel Geld. Fragt nicht, woher.",
		},
		RideLines = {
			"Zaehlt ihr euer Geld eigentlich oft nach?",
			"Ihr solltet nachts nicht anhalten. Niemals.",
			"Wie viele seid ihr eigentlich? ...Nur damit ich es weiss.",
		},
		Payment = 25,
		RideDistance = { 300, 550 },
		StealChance = 0.5,
	},
	{
		Id = "Smuggler",
		Kind = "Suspicious",
		Weight = 2,
		Names = { "Dima", "Frau Roth", "Der Junge mit der Tasche" },
		Greetings = {
			"Keine Fragen, dann gibt's auch keine Probleme. Abgemacht?",
			"Ihr habt nicht zufaellig einen vollen Tank?",
		},
		Requests = {
			"Ich zahl euch das Doppelte. Fahrt einfach.",
			"Nur bis zur naechsten Tankstelle. Ich hab's eilig.",
		},
		RideLines = {
			"Schoener grosser Tank habt ihr da.",
			"Hoert ihr das? Nein? Gut.",
			"Wenn euch jemand fragt: Ihr habt mich nie gesehen.",
		},
		Payment = 60,
		RideDistance = { 250, 450 },
		StealChance = 0.6,
		StealFuel = 15,
		Backpack = 0.3,
	},
	-- Gefaehrliche --------------------------------------------------------------
	{
		Id = "Wanderer",
		Kind = "Dangerous",
		Weight = 2,
		Names = { "Sanne", "Paul", "Ein freundlicher Wanderer" },
		Greetings = {
			"Hallo! Was fuer ein Glueck, dass ihr vorbeikommt!",
			"Guten Abend. Ihr seht aus, als koenntet ihr Gesellschaft gebrauchen.",
		},
		Requests = {
			-- Hinweise: Kein Gepaeck, keine Eile, merkwuerdige Wortwahl.
			"Nehmt ihr mich mit? Ich habe kein Gepaeck. Ich brauche keins mehr.",
			"Ich muss nirgendwo hin. Ich will nur... bei euch sein. Fuer eine Weile.",
		},
		RideLines = {
			"Ihr riecht nach Benzin und Angst. Das mag ich.",
			"Schlaft ihr eigentlich alle gleichzeitig?",
		},
		Payment = 0,
		RideDistance = { 99999, 99999 },
		Pale = 0.6,
		CameraTells = { "NoArm", "Eyes", "HeadBackwards" },
		WarningLines = {
			"*Der Passagier atmet schwer und starrt den Fahrer an.*",
			"*Ein Kratzen. Der Passagier summt ein Lied, das niemand kennt.*",
		},
		WarningDelay = 35,
		AttackDelay = 15,
	},
	{
		Id = "Neighbor",
		Kind = "Dangerous",
		Weight = 1,
		Names = { "Frau Kessler", "Herr Albers" },
		Greetings = {
			"Ach, da seid ihr ja endlich. Ich habe auf euch gewartet.",
			"Kennt ihr mich nicht mehr? Ich wohne doch gleich nebenan.",
		},
		Requests = {
			"Nehmt mich mit nach Hause. Bitte. Es ist so kalt hier.",
			"Ich habe mich verlaufen. Ihr bringt mich doch heim, oder?",
		},
		RideLines = {
			"Ihr seid alle so... warm.",
			"Meine Kinder haben auch immer so viel geredet. Frueher.",
		},
		Payment = 0,
		RideDistance = { 99999, 99999 },
		Pale = 0.3,
		Hats = { "None", "Beanie" },
		CameraTells = { "Silhouette", "Floating", "LongArms" },
		WarningLines = {
			"*Die Stimme des Passagiers klingt ploetzlich wie die eines anderen.*",
			"*Die Fingernaegel des Passagiers kratzen langsam ueber den Sitz.*",
		},
		WarningDelay = 25,
		AttackDelay = 15,
	},
	{
		Id = "Twin",
		Kind = "Dangerous",
		Weight = 1,
		Names = { "Mara", "Jonas", "Greta" }, -- dieselben Namen wie echte Anhalter
		Greetings = {
			"Oh, endlich ein Auto! Ich stehe hier schon seit Stunden.",
			"Hallo! Gut, dass ihr anhaltet. Der Bus kommt hier nicht mehr vorbei.",
		},
		Requests = {
			"Koennt ihr mich ein Stueck mitnehmen? Ich zahle auch dafuer.",
			"Bis zur naechsten Tankstelle wuerde mir schon reichen.",
		},
		RideLines = {
			"Schoenes Wohnmobil. Schoenes, schoenes Wohnmobil.",
			"Danke nochmal. Danke nochmal. Danke.",
		},
		Payment = 0,
		RideDistance = { 99999, 99999 },
		Backpack = 0.5, -- der Doppelgaenger kopiert sogar das Gepaeck
		CameraTells = { "NoHead", "Grin", "Stranger" },
		TellChance = 1,
		WarningLines = {
			"*Der Passagier wiederholt fluesternd alles, was ihr sagt.*",
		},
		WarningDelay = 40,
		AttackDelay = 12,
	},
}

return PassengerTypes
