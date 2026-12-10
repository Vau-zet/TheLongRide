--!strict
-- Daten fuer Passagiertypen. Verhalten steckt im Server-System
-- (server/Systems/Passengers.luau), hier stehen nur Texte und Zahlen.
--
-- Wichtig fuer das Spielgefuehl: Gefaehrliche Passagiere sollen NICHT sofort
-- erkennbar sein. Ihre Saetze klingen fast normal, enthalten aber kleine
-- Hinweise. Die Zuordnung kennt nur der Server; der Client bekommt nur Text.

export type PassengerKind = "Friendly" | "Suspicious" | "Dangerous"

export type PassengerType = {
	Kind: PassengerKind,
	Weight: number, -- Haeufigkeit bei der Zufallsauswahl
	Names: { string },
	Greetings: { string },
	Requests: { string },
	RideLines: { string }, -- Saetze waehrend der Fahrt
	Payment: number, -- Bezahlung bei Ankunft (0 = keine)
	RideDistance: { number }, -- min/max Studs bis zum Aussteigen
	-- Nur Dangerous:
	WarningLines: { string }?, -- Vorwarnung vor dem Angriff (faire Reaktionszeit)
	WarningDelay: number?, -- Sekunden Mitfahrt bis zur Vorwarnung
	AttackDelay: number?, -- Sekunden von Vorwarnung bis Angriff
	-- Nur Suspicious:
	StealChance: number?,
}

local PassengerTypes: { PassengerType } = {
	{
		Kind = "Friendly",
		Weight = 5,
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
	},
	{
		Kind = "Suspicious",
		Weight = 3,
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
		WarningLines = {
			"*Der Passagier atmet schwer und starrt den Fahrer an.*",
			"*Ein Kratzen. Der Passagier summt ein Lied, das niemand kennt.*",
		},
		WarningDelay = 35,
		AttackDelay = 15,
	},
}

return PassengerTypes
