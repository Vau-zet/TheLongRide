--!strict
-- Die 25 Figuren am Strassenrand. Jede Figur gibt es zweimal:
--   als Mensch (Friendly oder Suspicious) und
--   als Anomalie, die genau gleich aussieht und gleich heisst.
-- Welche von beiden dort steht, wuerfelt der Server (Config.Anomaly.Chance,
-- nachts haeufiger). Die Spieler muessen es an Merkmalen erkennen
-- (server/Anomalies/Tells.luau), was passiert, regelt die Gestalt
-- (server/Anomalies/Gestalten.luau). Ausfuehrlich: docs/ANOMALIES.md
--
-- Menschen:
--   Friendly    brauchen Hilfe, bezahlen oder helfen unterwegs (Perk).
--   Suspicious  Menschen mit Hintergedanken (stehlen Geld oder Sprit).
-- Anomalien bezahlen nie und steigen nie von selbst aus.
--
-- Die Zuordnung kennt nur der Server; der Client bekommt Text und Aussehen.

export type PassengerKind = "Friendly" | "Suspicious"

export type Gestalt = "Doppelgaenger" | "Zehrer" | "Schlaefer" | "Klette" | "Irrlicht" | "Saboteur" | "Blutsauger" | "Fluesterer"

-- Festes Aussehen: Mensch und Anomalie sehen genau gleich aus
export type Look = {
	skin: number, -- 1..5 (hell bis dunkel)
	pants: number, -- 1..5
	shirt: Color3,
	longSleeves: boolean?,
	hat: string?, -- "None" | "Beanie" | "Cap"
	hatColor: Color3?,
	hair: Color3?,
	glasses: boolean?,
	scarf: Color3?,
	beard: Color3?,
	backpack: boolean?,
	height: number?,
	-- Skin: Frisur, Outfit, Zubehoer (siehe server/Builders/Characters.luau)
	hairStyle: string?,
	outfit: string?,
	outfitColor: Color3?,
	extras: { string }?,
	boots: boolean?,
}

export type AnomalyVariant = {
	Gestalt: Gestalt,
	Signature: { string }?, -- weiche Merkmale, die diese Anomalie immer hat (Tells.SOFT)
	CameraTells: { string }, -- Auswahl fuer die Tuerkamera (Characters.Tell), 1–2 werden genommen
	Greetings: { string }?, -- nil = genau wie der Mensch
	Requests: { string }?, -- nil = genau wie der Mensch
	RideLines: { string },
	WarningLines: { string }?, -- Stufe 1 "Unruhe"
	EffectLines: { string }?, -- Stufe 2 "Wirkung"
	DeclineLines: { string }?, -- Antwort beim Stehenlassen
	UnrestDelay: number?, -- eigene Zeiten statt der Standardwerte der Gestalt
	EffectDelay: number?,
	OutbreakDelay: number?,
}

export type PassengerType = {
	Id: string,
	Kind: PassengerKind,
	Weight: number, -- Haeufigkeit bei der Zufallsauswahl
	Name: string,
	Greetings: { string },
	Requests: { string },
	RideLines: { string }, -- Saetze waehrend der Fahrt
	Payment: number, -- Bezahlung beim Aussteigen (0 = keine)
	RideDistance: { number }, -- min/max Studs bis zum Aussteigen
	Perk: ("Fuel" | "Heal" | "Food")?, -- Hilfe (nur Friendly)
	StealChance: number?, -- nur Suspicious
	StealFuel: number?, -- Liter, die beim Aussteigen fehlen (sonst Geld)
	Look: Look,
	Anomaly: AnomalyVariant,
}

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local PassengerTypes: { PassengerType } = {
	------------------------------------------------------------------------------
	-- 1 Mara, Anhalterin
	{
		Id = "Mara",
		Kind = "Friendly",
		Weight = 1,
		Name = "Mara",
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
			"An der Tankstelle hat einer erzaehlt, manche steigen immer wieder ein. Egal, wie oft man sie rauswirft.",
		},
		Payment = 40,
		RideDistance = { 350, 650 },
		Look = { skin = 1, pants = 1, shirt = rgb(170, 60, 60), hat = "Beanie", hatColor = rgb(200, 180, 60), backpack = true, height = 0.95, hair = rgb(120, 70, 40), hairStyle = "Ponytail", outfit = "Hoodie", extras = { "Wristbands" } },
		Anomaly = {
			Gestalt = "Doppelgaenger",
			Signature = { "HeadTwitch" },
			CameraTells = { "Eyes", "Grin", "NoHead" },
			RideLines = {
				"Schoenes Wohnmobil. Schoenes, schoenes Wohnmobil.",
				"Habt ihr auch die Lichter im Wald gesehen? Das war ich.",
				"Danke nochmal. Danke nochmal. Danke.",
			},
			WarningLines = { "*Mara sitzt ganz still. Ihr Kopf zuckt, als wuerde sie etwas abschuetteln.*" },
		},
	},
	------------------------------------------------------------------------------
	-- 2 Jonas, Student
	{
		Id = "Jonas",
		Kind = "Friendly",
		Weight = 1,
		Name = "Jonas",
		Greetings = {
			"Hey! Ihr seid meine Rettung. Mein Handy hat keinen Empfang.",
			"Sorry, dass ich euch anhalte. Ich muss zur Uni, das Semester faengt an.",
		},
		Requests = {
			"Nehmt ihr mich mit? Ich hab nicht viel, aber 35 Dollar gehen.",
			"Nur ein Stueck. Ich setz mich auch ganz nach hinten.",
		},
		RideLines = {
			"Ich schreib meine Arbeit ueber alte Sagen aus der Gegend. Klingt dumm, oder?",
			"In den Sagen heisst es: Die Falschen werfen keinen Schatten. Lustig, oder?",
			"Mein Professor meint, man soll nie jemanden mitnehmen, der deinen Namen kennt.",
		},
		Payment = 35,
		RideDistance = { 300, 600 },
		Look = { skin = 3, pants = 1, shirt = rgb(60, 90, 140), hat = "None", hair = rgb(60, 40, 25), glasses = true, backpack = true, hairStyle = "Messy", outfit = "Hoodie", extras = { "Headphones" } },
		Anomaly = {
			Gestalt = "Fluesterer",
			Signature = { "Echo" },
			CameraTells = { "Faceless", "TwitchHead", "BlackEyes" },
			RideLines = {
				"Ich schreib meine Arbeit ueber euch. Ueber jeden einzelnen.",
				"Wisst ihr, was die anderen ueber euch sagen? Ich schon.",
				"Ich setz mich ganz nach hinten. Ganz nach hinten. Hinter euch.",
			},
			WarningLines = { "*Jonas lehnt sich vor und fluestert jemandem etwas ins Ohr. Er hat sich nicht bewegt.*" },
		},
	},
	------------------------------------------------------------------------------
	-- 3 Rosi, Mechanikerin
	{
		Id = "Rosi",
		Kind = "Friendly",
		Weight = 1,
		Name = "Rosi",
		Greetings = {
			"Na, das klingt aber nach einem durstigen Motor.",
			"Ich bin Mechanikerin. War. Die Werkstatt hat zugemacht.",
		},
		Requests = {
			"Nehmt mich mit, dann fuell ich euch meinen Kanister in den Tank.",
			"Ich hab noch Sprit dabei. Den kriegt ihr, wenn ich mitfahren darf.",
		},
		RideLines = {
			"Der Keilriemen quietscht. Haltet ihn im Auge.",
			"Die Dinger hier draussen moegen kein Licht. Lasst die Scheinwerfer an.",
			"Die Dinger stehen da wie Pfosten und drehen sich nach euch um. Kein Mensch macht das.",
		},
		Payment = 10,
		RideDistance = { 300, 500 },
		Perk = "Fuel",
		Look = { skin = 2, pants = 3, shirt = rgb(70, 90, 120), longSleeves = true, hat = "Cap", hatColor = rgb(160, 40, 30), height = 1.0, hair = rgb(90, 50, 30), hairStyle = "Ponytail", outfit = "Overalls", outfitColor = rgb(55, 75, 105), extras = { "Toolbelt", "Gloves" }, boots = true },
		Anomaly = {
			Gestalt = "Saboteur",
			Signature = { "Staring" },
			CameraTells = { "LongArms", "Eyes" },
			RideLines = {
				"Der Keilriemen quietscht. Ich weiss es. Ich hab ihn angeschnitten.",
				"Lasst die Scheinwerfer ruhig aus. Im Dunkeln repariert es sich besser.",
				"Schoene Bremsleitungen habt ihr. Noch.",
			},
			WarningLines = { "*Rosi hat Oel an den Fingern. Sie war die ganze Zeit hier drin.*" },
		},
	},
	------------------------------------------------------------------------------
	-- 4 Dr. Lenz, Arzt
	{
		Id = "Lenz",
		Kind = "Friendly",
		Weight = 1,
		Name = "Dr. Lenz",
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
			"Wenn euer Kuehlschrank leer wird, obwohl keiner isst: Schaut, wer mitfaehrt.",
			"Ich hatte einen Patienten ohne Puls. Er hat trotzdem geredet. Fahrt nie mit so jemandem.",
		},
		Payment = 20,
		RideDistance = { 400, 700 },
		Perk = "Heal",
		Look = { skin = 1, pants = 2, shirt = rgb(225, 225, 220), longSleeves = true, hat = "None", hair = rgb(150, 150, 150), glasses = true, beard = rgb(140, 140, 140), height = 1.05, hairStyle = "Parted", outfit = "Labcoat", outfitColor = rgb(235, 235, 230), extras = { "Stethoscope", "Tie" } },
		Anomaly = {
			Gestalt = "Blutsauger",
			Signature = { "NoBreath" },
			CameraTells = { "BloodTears", "Grin" },
			RideLines = {
				"Haltet still. Es tut nur kurz weh.",
				"Ihr habt so schoene Adern. Ganz blau.",
				"Ich nehme nur ein bisschen. Fuer die Untersuchung.",
			},
			WarningLines = { "*Dr. Lenz zaehlt leise. Er zaehlt eure Herzschlaege.*" },
			EffectLines = { "*Am Arm von jemandem ist ein Pflaster, das vorher nicht da war.*" },
		},
	},
	------------------------------------------------------------------------------
	-- 5 Foersterin Haas
	{
		Id = "Haas",
		Kind = "Friendly",
		Weight = 1,
		Name = "Foersterin Haas",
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
			"Ein komisches Detail ist Zufall. Zwei sind keiner.",
			"Echte Leute werfen einen Schatten. Schaut hin, wenn Licht auf sie faellt.",
			"Nachts sieht man den Atem der Leute. Nur nicht bei allen.",
		},
		Payment = 60,
		RideDistance = { 450, 750 },
		Look = { skin = 2, pants = 4, shirt = rgb(70, 95, 55), longSleeves = true, hat = "Beanie", hatColor = rgb(60, 80, 45), scarf = rgb(120, 90, 60), height = 1.0, hair = rgb(110, 70, 40), hairStyle = "Braid", outfit = "Jacket", extras = { "Binoculars" }, boots = true },
		Anomaly = {
			Gestalt = "Irrlicht",
			Signature = { "Flicker" },
			CameraTells = { "Floating", "Silhouette" },
			Requests = {
				"Bringt mich bis zum Moor. Ins Moor. Ganz tief hinein.",
				"Ich kenne eine Abkuerzung. Sie fuehrt im Kreis, aber sie ist schoen.",
			},
			RideLines = {
				"Links. Nein, rechts. Nein... geradeaus. Immer geradeaus.",
				"Seht ihr das Licht da hinten? Das sind wir.",
				"Ich kenne den Wald hier seit vierhundert Jahren.",
			},
		},
	},
	------------------------------------------------------------------------------
	-- 6 Oma Hilde
	{
		Id = "Hilde",
		Kind = "Friendly",
		Weight = 1,
		Name = "Oma Hilde",
		Greetings = {
			"Ach, ihr seid aber nett, dass ihr anhaltet, Kinder.",
			"Mein Enkel wollte mich abholen. Er ist nicht gekommen.",
		},
		Requests = {
			"Nehmt eine alte Frau mit? Ich hab Brote im Korb, die koennt ihr haben.",
			"Bis ins naechste Dorf, bitte. Ich hab euch auch was eingepackt.",
		},
		RideLines = {
			"Esst, Kinder. Ihr seht ganz duenn aus.",
			"Frueher hat man hier nachts nie angehalten. Nie.",
			"Mein Mann hat immer gesagt: Wer nicht atmet, wenn's kalt ist, der lebt nicht.",
		},
		Payment = 15,
		RideDistance = { 300, 550 },
		Perk = "Food",
		Look = { skin = 1, pants = 3, shirt = rgb(120, 80, 110), longSleeves = true, hat = "None", hair = rgb(220, 220, 220), glasses = true, scarf = rgb(170, 140, 90), height = 0.88, hairStyle = "Bun", outfit = "Cardigan", outfitColor = rgb(95, 60, 90), extras = { "Cane" } },
		Anomaly = {
			Gestalt = "Zehrer",
			Signature = { "WrongTime" },
			CameraTells = { "Grin", "LongArms", "BlackEyes" },
			Requests = {
				"Nehmt eine alte Frau mit? Ich hab so einen Hunger. So einen Hunger.",
				"Bis ins naechste Dorf, bitte. Was habt ihr denn so im Kuehlschrank?",
			},
			RideLines = {
				"Esst, Kinder. Esst schnell. Bevor ich es tue.",
				"Ihr seht ganz duenn aus. Bald.",
				"Der Korb ist leer. Er war schon immer leer.",
			},
			WarningLines = { "*Oma Hilde starrt auf den Kuehlschrank. Sie hat seit der Abfahrt nicht geblinzelt.*" },
		},
	},
	------------------------------------------------------------------------------
	-- 7 Pfarrer Brandt
	{
		Id = "Brandt",
		Kind = "Friendly",
		Weight = 1,
		Name = "Pfarrer Brandt",
		Greetings = {
			"Gott segne euch. Die Kirche in Alt-Hollen ist leer, ich suche meine Gemeinde.",
			"Guten Abend. Ich bete schon den ganzen Tag, dass jemand vorbeikommt.",
		},
		Requests = {
			"Nehmt ihr mich mit? Die Kollekte ist mager, aber ein bisschen hab ich.",
			"Bringt mich ein Stueck weiter. Ich bete fuer eure Reise.",
		},
		RideLines = {
			"Meine Gemeinde ist einfach verschwunden. Alle auf einmal.",
			"Wenn einer nicht mehr gehen will, bringt ihn zu einem hellen Ort. Licht vertreibt so manches.",
			"Ich hab schon Dinge gesehen, die in keinem Buch stehen.",
		},
		Payment = 25,
		RideDistance = { 350, 650 },
		Look = { skin = 1, pants = 5, shirt = rgb(25, 25, 28), longSleeves = true, hat = "None", hair = rgb(90, 70, 50), glasses = true, height = 1.02, hairStyle = "Parted", outfit = "Cassock", outfitColor = rgb(24, 24, 27), extras = { "Cross" } },
		Anomaly = {
			Gestalt = "Klette",
			Signature = { "Returns" },
			CameraTells = { "HeadBackwards", "Silhouette" },
			RideLines = {
				"Meine Gemeinde ist nicht verschwunden. Sie ist bei mir.",
				"Ich bleibe. Fuer immer. Amen.",
				"Ihr koennt mich nicht wegschicken. Niemand konnte das.",
			},
			WarningLines = { "*Pfarrer Brandt betet. Rueckwaerts.*" },
			DeclineLines = { "Ich bete fuer euch. Wir sehen uns wieder. Bald." },
		},
	},
	------------------------------------------------------------------------------
	-- 8 Kalle, Lkw-Fahrer
	{
		Id = "Kalle",
		Kind = "Friendly",
		Weight = 1,
		Name = "Kalle",
		Greetings = {
			"Mein Laster ist liegen geblieben. Drei Kilometer hinter euch.",
			"N'Abend. Ich fahr seit drei Tagen ohne Pause. Jetzt ist der Diesel alle.",
		},
		Requests = {
			"Nehmt mich mit bis zur naechsten Tankstelle. Ich zahl auch gut.",
			"Ein Stueck nur. Ich leg mich auch nicht hin, versprochen.",
		},
		RideLines = {
			"Wenn ihr muede seid: Haltet an der Tankstelle. Nirgends sonst.",
			"Ich hab mal einen mitgenommen, der hat nie geschlafen. Nie. Ich hab dann ihn schlafen lassen. Draussen.",
			"Trinkt genug. Hier draussen merkt man den Durst zu spaet.",
		},
		Payment = 50,
		RideDistance = { 400, 700 },
		Look = { skin = 3, pants = 1, shirt = rgb(140, 40, 40), hat = "Cap", hatColor = rgb(40, 60, 120), beard = rgb(70, 50, 35), height = 1.1, hair = rgb(70, 50, 35), outfit = "Flannel", outfitColor = rgb(60, 20, 20), extras = { "BeltBuckle" }, boots = true },
		Anomaly = {
			Gestalt = "Schlaefer",
			Signature = { "GlowEyes" },
			CameraTells = { "Eyes", "Tall" },
			RideLines = {
				"Legt euch ruhig hin. Ich bin seit drei Tagen wach. Ich bleib es auch.",
				"Schlaft. Ich fahre dann.",
				"Ich hab mal einen mitgenommen. Der schlaeft jetzt. Fuer immer.",
			},
		},
	},
	------------------------------------------------------------------------------
	-- 9 Elif, Fotografin
	{
		Id = "Elif",
		Kind = "Friendly",
		Weight = 1,
		Name = "Elif",
		Greetings = {
			"Hi! Ich fotografiere verlassene Orte. Hier gibt's verdammt viele.",
			"Hallo! Sorry, ich hab die Zeit vergessen. Jetzt ist es dunkel.",
		},
		Requests = {
			"Nehmt ihr mich mit? Ich zahl 35 Dollar und zeig euch die besten Bilder.",
			"Bis zum naechsten Ort reicht mir. Ich lad euch auch zum Kaffee ein.",
		},
		RideLines = {
			"Auf meinen Fotos war neulich jemand, der beim Fotografieren nicht da war.",
			"Kameras luegen nicht. Augen schon.",
			"Schaut mal, das Geisterdorf. Da wohnt keiner mehr seit 1987.",
		},
		Payment = 35,
		RideDistance = { 300, 600 },
		Look = { skin = 3, pants = 5, shirt = rgb(200, 150, 60), hat = "None", hair = rgb(25, 20, 18), scarf = rgb(60, 120, 110), backpack = true, height = 0.97, hairStyle = "Wavy", outfit = "Jacket", extras = { "Camera" } },
		Anomaly = {
			Gestalt = "Doppelgaenger",
			Signature = { "HeadTwitch", "WrongName" },
			CameraTells = { "Stranger", "Jitter" },
			RideLines = {
				"Auf meinen Fotos seid ihr alle schon drauf. Auch die, die noch nicht passiert sind.",
				"Kameras luegen nicht. Deshalb mag ich sie nicht.",
				"Laechelt mal. Ich will mir eure Gesichter merken. Ganz genau.",
			},
		},
	},
	------------------------------------------------------------------------------
	-- 10 Tobias, Feuerwehrmann
	{
		Id = "Tobias",
		Kind = "Friendly",
		Weight = 1,
		Name = "Tobias",
		Greetings = {
			"Freiwillige Feuerwehr. Das Brandgebiet da hinten, das war kein normales Feuer.",
			"Hey. Mein Trupp ist weitergefahren. Ohne mich.",
		},
		Requests = {
			"Ich muss zur Wache. Nehmt ihr mich mit? Ich zahl euch was.",
			"Nur ein Stueck. Ich kenn mich mit Notfaellen aus, falls was ist.",
		},
		RideLines = {
			"Im Brandgebiet hab ich Leute gesehen. Mitten im Feuer. Ganz ruhig.",
			"Wenn das Licht flackert, ohne dass Wind geht: Raus da.",
			"Riecht ihr Rauch? Nein? Gut.",
		},
		Payment = 45,
		RideDistance = { 350, 650 },
		Look = { skin = 2, pants = 2, shirt = rgb(190, 120, 30), longSleeves = true, hat = "None", hair = rgb(110, 70, 40), beard = rgb(110, 70, 40), height = 1.08, hairStyle = "Buzz", outfit = "Hivis", extras = { "Gloves" }, boots = true },
		Anomaly = {
			Gestalt = "Irrlicht",
			Signature = { "Flicker", "Flies" },
			CameraTells = { "Silhouette", "NoArm" },
			RideLines = {
				"Im Brandgebiet hab ich Leute gesehen. Ich hab sie angezuendet.",
				"Riecht ihr Rauch? Das bin ich.",
				"Feuer ist auch nur Licht. Und Licht zeigt immer den falschen Weg.",
			},
		},
	},
	------------------------------------------------------------------------------
	-- 11 Greta, Baeuerin
	{
		Id = "Greta",
		Kind = "Friendly",
		Weight = 1,
		Name = "Greta",
		Greetings = {
			"Unser Hof ist da hinten. Die Tiere sind alle weg. Einfach weg.",
			"Guten Abend. Ich hab den Traktor im Graben, ich komm nicht weiter.",
		},
		Requests = {
			"Nehmt mich mit ins Dorf. Ich hab Eier und Milch dabei, die kriegt ihr.",
			"Bitte. Ich geb euch alles, was im Korb ist.",
		},
		RideLines = {
			"Die Kuehe haben die ganze Nacht in den Wald gestarrt.",
			"Die Vogelscheuchen auf unserem Feld stehen jeden Morgen woanders.",
			"Was nicht atmet, das friert nicht. Hat mein Vater gesagt.",
		},
		Payment = 15,
		RideDistance = { 300, 550 },
		Perk = "Food",
		Look = { skin = 2, pants = 3, shirt = rgb(150, 110, 70), hat = "None", hair = rgb(200, 160, 80), scarf = rgb(180, 60, 60), height = 0.98, hairStyle = "Braid", outfit = "Apron", outfitColor = rgb(96, 110, 70), boots = true },
		Anomaly = {
			Gestalt = "Zehrer",
			Signature = { "Flies" },
			CameraTells = { "Grin", "Eyes" },
			RideLines = {
				"Die Tiere sind nicht weg. Ich hab sie gegessen.",
				"Die Vogelscheuche war ich. Jede Nacht ein Stueck naeher.",
				"Riecht ihr das Essen? Ich rieche euch.",
			},
		},
	},
	------------------------------------------------------------------------------
	-- 12 Herr Kowalski, Jaeger
	{
		Id = "Kowalski",
		Kind = "Friendly",
		Weight = 1,
		Name = "Herr Kowalski",
		Greetings = {
			"Jagdpacht Kowalski. Ich hab hier was gejagt. Jetzt jagt es mich.",
			"Gut, dass ihr kommt. Mein Gewehr ist leer und es wird dunkel.",
		},
		Requests = {
			"Nehmt mich mit. 40 Dollar, bar.",
			"Nur bis zum Hochsitz-Weg. Ich zahl euch gut.",
		},
		RideLines = {
			"Die Spuren im Schnee hoeren einfach auf. Als waere es weggeflogen.",
			"Augen, die im Dunkeln leuchten, gehoeren zu Tieren. Meistens.",
			"Was steif dasteht und euch anstarrt, ist kein Reh.",
		},
		Payment = 40,
		RideDistance = { 400, 700 },
		Look = { skin = 1, pants = 4, shirt = rgb(90, 100, 60), longSleeves = true, hat = "Cap", hatColor = rgb(200, 90, 30), beard = rgb(170, 170, 160), height = 1.04, hair = rgb(170, 170, 160), outfit = "Vest", outfitColor = rgb(210, 95, 30), extras = { "Binoculars", "Bandolier" }, boots = true },
		Anomaly = {
			Gestalt = "Blutsauger",
			Signature = { "GlowEyes", "Staring" },
			CameraTells = { "Eyes", "Floating" },
			RideLines = {
				"Ich hab hier was gejagt. Euch.",
				"Augen, die im Dunkeln leuchten. Wie meine.",
				"Blut ist warm. Das ist das Schoene daran.",
			},
		},
	},
	------------------------------------------------------------------------------
	-- 13 Ayla, Sanitaeterin
	{
		Id = "Ayla",
		Kind = "Friendly",
		Weight = 1,
		Name = "Ayla",
		Greetings = {
			"Rettungsdienst. Unser Wagen ist liegen geblieben, mein Kollege holt Hilfe.",
			"Hallo! Seid ihr in Ordnung? Ihr seht blass aus.",
		},
		Requests = {
			"Nehmt mich mit, ich kann euch unterwegs verarzten.",
			"Ich hab die Notfalltasche dabei. Nehmt mich mit, dann hilft sie euch.",
		},
		RideLines = {
			"Bleibt wach, wenn ihr einen Fremden an Bord habt. Ich mein's ernst.",
			"Wer sich ausruht, den sollte jemand im Blick behalten.",
			"Mein Kollege ist seit zwei Stunden weg. Er wollte nur kurz zum Wald.",
		},
		Payment = 20,
		RideDistance = { 400, 700 },
		Perk = "Heal",
		Look = { skin = 4, pants = 2, shirt = rgb(200, 60, 40), hat = "None", hair = rgb(30, 22, 18), height = 0.96, hairStyle = "Bun", outfit = "Hivis", extras = { "Medkit", "Stethoscope" } },
		Anomaly = {
			Gestalt = "Schlaefer",
			Signature = { "NoBreath" },
			CameraTells = { "BlackEyes", "TwitchHead" },
			RideLines = {
				"Ruht euch aus. Ich passe auf euch auf. Ganz genau.",
				"Mein Kollege schlaeft jetzt. Im Wald. Er war so muede.",
				"Schlaf ist die beste Medizin. Der lange Schlaf am besten.",
			},
		},
	},
	------------------------------------------------------------------------------
	-- 14 Bernd, Tankwart
	{
		Id = "Bernd",
		Kind = "Friendly",
		Weight = 1,
		Name = "Bernd",
		Greetings = {
			"Ich hab die Tankstelle zugesperrt. Da hat einer die ganze Nacht an die Scheibe geklopft.",
			"N'Abend. Feierabend, endlich. Aber mein Auto springt nicht an.",
		},
		Requests = {
			"Nehmt mich mit, ich hab noch einen vollen Kanister dabei.",
			"Ein Stueck mit euch, und ihr kriegt meinen Reservesprit.",
		},
		RideLines = {
			"An der Tankstelle ist's hell. Da trauen sie sich nicht hin.",
			"Manche Kunden zahlen nie. Die kommen auch nie rein. Die stehen nur draussen.",
			"Lasst nie den Tank unter ein Viertel fallen. Nie.",
		},
		Payment = 10,
		RideDistance = { 300, 500 },
		Perk = "Fuel",
		Look = { skin = 2, pants = 1, shirt = rgb(40, 80, 160), hat = "Cap", hatColor = rgb(220, 200, 40), height = 1.06, hair = rgb(90, 60, 40), outfit = "Overalls", outfitColor = rgb(35, 65, 135), extras = { "Badge" } },
		Anomaly = {
			Gestalt = "Saboteur",
			Signature = { "WrongTime" },
			CameraTells = { "NoHead", "Jitter" },
			RideLines = {
				"Der Kanister ist leer. Ich hab ihn in euren Tank geleert. Mit Wasser.",
				"Manche Kunden kommen nie an. Ich sorge dafuer.",
				"Hoert ihr das Klappern? Das ist eine Schraube weniger.",
			},
		},
	},
	------------------------------------------------------------------------------
	-- 15 Lena, Musikerin
	{
		Id = "Lena",
		Kind = "Friendly",
		Weight = 1,
		Name = "Lena",
		Greetings = {
			"Hi! Ich hatte einen Auftritt in Alt-Hollen. Es kam niemand.",
			"Hallo! Ich spiel euch was vor, wenn ihr mich mitnehmt.",
		},
		Requests = {
			"Nehmt mich mit? Die Gage war mies, aber 30 Dollar hab ich.",
			"Nur bis zur Tankstelle. Ich sing auch nicht, versprochen.",
		},
		RideLines = {
			"Im Wald hat jemand mein Lied nachgesungen. Einen Takt zu spaet.",
			"Manche Leute wiederholen alles. Das ist kein Echo, das ist was anderes.",
			"Wollt ihr was hoeren? Nein? Auch gut.",
		},
		Payment = 30,
		RideDistance = { 300, 600 },
		Look = { skin = 1, pants = 5, shirt = rgb(110, 50, 130), hat = "Beanie", hatColor = rgb(30, 30, 30), height = 0.97, hair = rgb(200, 120, 160), hairStyle = "Long", outfit = "Bomber", outfitColor = rgb(35, 35, 40), extras = { "Guitar" } },
		Anomaly = {
			Gestalt = "Fluesterer",
			Signature = { "Echo", "HeadTwitch" },
			CameraTells = { "Grin", "Faceless" },
			RideLines = {
				"Ich sing euch was vor. Ganz leise. Nur fuer einen von euch.",
				"Im Wald hat jemand mein Lied gesungen. Das war ich. Ich war das.",
				"Hoert ihr die Melodie? Sie ist in euren Koepfen.",
			},
		},
	},
	------------------------------------------------------------------------------
	-- 16 Hannes, Postbote
	{
		Id = "Hannes",
		Kind = "Friendly",
		Weight = 1,
		Name = "Hannes",
		Greetings = {
			"Post fuer Alt-Hollen. Seit Wochen. Keiner holt sie ab.",
			"N'Abend! Mein Rad hat einen Platten, der Weg ist noch weit.",
		},
		Requests = {
			"Nehmt mich mit, ich zahl euch aus der Portokasse.",
			"Bis zum naechsten Briefkasten. Ich gebe euch was dazu.",
		},
		RideLines = {
			"Hier ist ein Brief, der an euch adressiert ist. Komisch, oder? Ich hab ihn mal lieber nicht geoeffnet.",
			"Manche Briefkaesten hier sind voll mit Briefen, die nie jemand geschrieben hat.",
			"Wer euren Namen kennt, ohne dass ihr ihn sagt, den hat man euch nicht vorgestellt. Den hat jemand anderes geschickt.",
		},
		Payment = 35,
		RideDistance = { 300, 600 },
		Look = { skin = 3, pants = 1, shirt = rgb(230, 190, 40), hat = "Cap", hatColor = rgb(40, 40, 120), height = 1.0, hair = rgb(80, 55, 35), outfit = "Uniform", extras = { "Satchel" } },
		Anomaly = {
			Gestalt = "Klette",
			Signature = { "Staring" },
			CameraTells = { "LongArms", "Turned" },
			RideLines = {
				"Hier ist ein Brief an euch. Er ist von mir. Er sagt: Ich bleibe.",
				"Ich stell immer zu. Immer. Auch, wenn keiner aufmacht.",
				"Rauswerfen? Ich komm wieder. Die Post kommt immer wieder.",
			},
			DeclineLines = { "Unzustellbar? Wir versuchen es spaeter noch einmal." },
		},
	},
	------------------------------------------------------------------------------
	-- 17 Svea, Laeuferin
	{
		Id = "Svea",
		Kind = "Friendly",
		Weight = 1,
		Name = "Svea",
		Greetings = {
			"Ich bin beim Joggen falsch abgebogen. Jetzt find ich nicht mehr raus.",
			"Hallo! Ich renn seit einer Stunde. Irgendwas hat mich verfolgt.",
		},
		Requests = {
			"Bitte nehmt mich mit. Ich hab 25 Dollar in der Schuhsohle.",
			"Nur weg hier. Egal wohin.",
		},
		RideLines = {
			"Es war schneller als ich. Aber es hat nie aufgeholt. Es wollte, dass ich renne.",
			"Danke. Ehrlich. Ich dachte, ich komm hier nie weg.",
			"Habt ihr Wasser? Ich hab seit Stunden nichts getrunken.",
		},
		Payment = 25,
		RideDistance = { 300, 550 },
		Look = { skin = 4, pants = 5, shirt = rgb(60, 180, 160), hat = "None", hair = rgb(30, 20, 15), height = 0.99, hairStyle = "Ponytail", outfit = "Runner", outfitColor = rgb(240, 240, 235), extras = { "Headband", "Wristbands" } },
		Anomaly = {
			Gestalt = "Doppelgaenger",
			Signature = { "NoBreath" },
			CameraTells = { "Turned", "Eyes" },
			RideLines = {
				"Es war schneller als ich. Dann war es ich.",
				"Ich renne nicht mehr. Jetzt rennt sie.",
				"Habt ihr Wasser? Ich brauche keins. Ich frag nur.",
			},
		},
	},
	------------------------------------------------------------------------------
	-- 18 Matteo, Koch
	{
		Id = "Matteo",
		Kind = "Friendly",
		Weight = 1,
		Name = "Matteo",
		Greetings = {
			"Buonasera! Mein Imbiss am See hat dichtgemacht. Keine Gaeste mehr.",
			"Hallo! Ich hab noch Essen uebrig. Viel Essen.",
		},
		Requests = {
			"Nehmt mich mit, dann koch ich euch was. Die Vorraete bring ich mit.",
			"Ein Stueck nur. Ich lass euch Proviant da, versprochen.",
		},
		RideLines = {
			"Wer nicht isst, faellt um. Wer zu viel isst, auch. Haltet die Balance.",
			"Meine letzten Gaeste haben nichts gegessen. Gar nichts. Sie haben nur zugeschaut.",
			"Ein Gast, der immer hungrig ist, ist kein Gast.",
		},
		Payment = 20,
		RideDistance = { 350, 600 },
		Perk = "Food",
		Look = { skin = 2, pants = 2, shirt = rgb(235, 235, 235), hat = "None", hair = rgb(30, 25, 20), beard = rgb(30, 25, 20), height = 1.03, outfit = "Apron", outfitColor = rgb(245, 245, 240), extras = { "ChefHat" } },
		Anomaly = {
			Gestalt = "Zehrer",
			Signature = { "Staring" },
			CameraTells = { "Grin", "BloodTears" },
			RideLines = {
				"Ich koch euch was. Aus dem, was im Kuehlschrank ist. Und dann aus euch.",
				"Meine Gaeste haben zugeschaut, wie ich esse. Jetzt schaut ihr zu.",
				"Buonasera. Buonasera. Ich hab Hunger.",
			},
		},
	},
	------------------------------------------------------------------------------
	-- 19 Ines, Polizistin ausser Dienst
	{
		Id = "Ines",
		Kind = "Friendly",
		Weight = 1,
		Name = "Ines",
		Greetings = {
			"Polizei, ausser Dienst. Mein Streifenwagen steht verlassen da hinten. Mit offener Tuer.",
			"Ruhig bleiben, alles in Ordnung. Ich brauch nur eine Mitfahrgelegenheit.",
		},
		Requests = {
			"Bringt mich zur naechsten Wache. Ich zahl euch die Fahrt.",
			"Nehmt mich mit, ich sorg dafuer, dass euch keiner was tut.",
		},
		RideLines = {
			"Die schwarzen Autos hinter euch: Gebt Gas, haltet nicht an.",
			"Ich hab eine Vermisstenakte mit vierzig Namen. Alle hier auf der Strasse.",
			"Wenn einer an der Tuer klopft und ihr seht ihn nicht auf der Kamera: Nicht aufmachen.",
		},
		Payment = 50,
		RideDistance = { 400, 700 },
		Look = { skin = 3, pants = 1, shirt = rgb(40, 60, 90), longSleeves = true, hat = "Cap", hatColor = rgb(30, 40, 70), height = 1.01, hair = rgb(60, 40, 30), hairStyle = "Ponytail", outfit = "Jacket", extras = { "Badge", "Holster" } },
		Anomaly = {
			Gestalt = "Fluesterer",
			Signature = { "WrongName" },
			CameraTells = { "Stranger", "HeadBackwards" },
			RideLines = {
				"Ich hab eine Akte ueber jeden von euch. Wollt ihr wissen, was die anderen getan haben?",
				"Einer von euch luegt. Ich sage nicht, wer.",
				"Vierzig Namen. Bald vierundvierzig.",
			},
		},
	},
	------------------------------------------------------------------------------
	-- 20 Herr Wendt, Mann im Mantel (zwielichtig)
	{
		Id = "Wendt",
		Kind = "Suspicious",
		Weight = 0.8,
		Name = "Herr Wendt",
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
		Look = { skin = 1, pants = 5, shirt = rgb(55, 50, 45), longSleeves = true, hat = "None", hair = rgb(40, 35, 30), scarf = rgb(30, 30, 30), height = 1.08, hairStyle = "Slick", outfit = "Coat", outfitColor = rgb(52, 48, 44), extras = { "Gloves" } },
		Anomaly = {
			Gestalt = "Klette",
			Signature = { "GlowEyes" },
			CameraTells = { "Silhouette", "Tall" },
			RideLines = {
				"Zaehlt euer Geld ruhig nach. Es wird weniger. Jeden Tag ein bisschen.",
				"Ich steige nie aus. Nicht hier. Nicht dort. Nirgends.",
				"Wie viele seid ihr? Es werden weniger.",
			},
		},
	},
	------------------------------------------------------------------------------
	-- 21 Dima, Schmuggler (zwielichtig)
	{
		Id = "Dima",
		Kind = "Suspicious",
		Weight = 0.8,
		Name = "Dima",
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
		Look = { skin = 2, pants = 2, shirt = rgb(30, 30, 30), hat = "Beanie", hatColor = rgb(20, 20, 20), backpack = true, height = 1.0, hair = rgb(40, 30, 25), outfit = "Hoodie", extras = { "Chain" } },
		Anomaly = {
			Gestalt = "Irrlicht",
			Signature = { "Echo" },
			CameraTells = { "Jitter", "NoArm" },
			RideLines = {
				"Schoener grosser Tank. Bald leer. Bald ganz leer.",
				"Ihr habt mich nie gesehen. Ihr seht mich auch jetzt nicht richtig.",
				"Die Strasse ist laenger, als ihr denkt. Viel laenger.",
			},
		},
	},
	------------------------------------------------------------------------------
	-- 22 Lore, Wahrsagerin (zwielichtig)
	{
		Id = "Lore",
		Kind = "Suspicious",
		Weight = 0.8,
		Name = "Lore",
		Greetings = {
			"Ich wusste, dass ihr kommt. Die Karten haben es mir gesagt.",
			"Ein Wohnmobil, vier Seelen. Oder weniger? Die Karten sind unklar.",
		},
		Requests = {
			"Nehmt mich mit, und ich sag euch eure Zukunft. Fuer einen kleinen Preis.",
			"Ich zahle in Gold. Oder in Wahrheiten. Was euch lieber ist.",
		},
		RideLines = {
			"Die Karten sagen: Einer von euch nimmt den Falschen mit.",
			"Zieht eine Karte. ...Hm. Lieber nicht.",
			"Eure Kasse ist schwer. Das macht so muede, so viel Geld zu tragen.",
		},
		Payment = 30,
		RideDistance = { 300, 550 },
		StealChance = 0.45,
		Look = { skin = 3, pants = 3, shirt = rgb(130, 30, 80), longSleeves = true, hat = "None", hair = rgb(20, 15, 15), scarf = rgb(200, 150, 40), height = 0.94, hairStyle = "Wavy", outfit = "Skirt", outfitColor = rgb(80, 20, 55), extras = { "Earrings", "Necklace" } },
		Anomaly = {
			Gestalt = "Fluesterer",
			Signature = { "WrongTime" },
			CameraTells = { "Eyes", "Floating" },
			RideLines = {
				"Die Karten sagen: Einer von euch luegt. Fragt ihn mal.",
				"Ich hab eure Zukunft gesehen. Sie ist kurz.",
				"Zieht eine Karte. Es ist immer dieselbe.",
			},
		},
	},
	------------------------------------------------------------------------------
	-- 23 Rocco, Zocker (zwielichtig)
	{
		Id = "Rocco",
		Kind = "Suspicious",
		Weight = 0.8,
		Name = "Rocco",
		Greetings = {
			"Ey, wollt ihr 'ne Runde Karten spielen? Um Sprit vielleicht?",
			"Mein Glueck hat mich verlassen. Mein Auto auch.",
		},
		Requests = {
			"Ich zahl euch 70 Dollar. Okay, 40. Okay, ich zahl spaeter.",
			"Nehmt mich mit, ich verdoppel euer Geld. Ehrenwort.",
		},
		RideLines = {
			"Wollt ihr wetten, wer als Naechstes einsteigt?",
			"Ich zaehl nur mal kurz euer Geld. Aus Gewohnheit.",
			"Mein Gefuehl sagt mir: Der Naechste ist falsch. Mein Gefuehl irrt sich aber oft.",
		},
		Payment = 40,
		RideDistance = { 250, 500 },
		StealChance = 0.55,
		Look = { skin = 2, pants = 1, shirt = rgb(180, 160, 60), hat = "Cap", hatColor = rgb(20, 20, 20), glasses = true, height = 1.0, hair = rgb(60, 45, 30), outfit = "Bomber", outfitColor = rgb(40, 40, 45), extras = { "Headphones" } },
		Anomaly = {
			Gestalt = "Saboteur",
			Signature = { "HeadTwitch" },
			CameraTells = { "Grin", "TwitchHead" },
			RideLines = {
				"Ich wette, euer Motor haelt keine zehn Kilometer mehr.",
				"Ich hab schon gewonnen. Ihr wisst es nur noch nicht.",
				"Hoert ihr das Zischen? Ich hab auf den linken Hinterreifen gesetzt.",
			},
		},
	},
	------------------------------------------------------------------------------
	-- 24 Frau Roth, Vertreterin (zwielichtig)
	{
		Id = "Roth",
		Kind = "Suspicious",
		Weight = 0.8,
		Name = "Frau Roth",
		Greetings = {
			"Guten Abend! Darf ich Ihnen unsere neuen Staubsauger zeigen?",
			"Oh, Kundschaft! Ich meine: Hallo, ich brauche eine Mitfahrgelegenheit.",
		},
		Requests = {
			"Nehmen Sie mich mit, ich mache Ihnen einen Sonderpreis.",
			"Nur bis zur Tankstelle. Ich bezahle selbstverstaendlich.",
		},
		RideLines = {
			"Ihr Tank ist ja riesig. Den koennte man gut... ach, nichts.",
			"Ich habe noch nie einen Staubsauger verkauft. Aber ich habe Spass dabei.",
			"Was kostet so ein Wohnmobil eigentlich? Nur so.",
		},
		Payment = 50,
		RideDistance = { 250, 450 },
		StealChance = 0.5,
		StealFuel = 12,
		Look = { skin = 1, pants = 2, shirt = rgb(160, 40, 50), longSleeves = true, hat = "None", hair = rgb(180, 120, 60), glasses = true, height = 0.95, hairStyle = "Bob", outfit = "Blazer", outfitColor = rgb(235, 232, 225), extras = { "Briefcase" } },
		Anomaly = {
			Gestalt = "Blutsauger",
			Signature = { "Echo", "Staring" },
			CameraTells = { "BlackEyes", "LongArms" },
			RideLines = {
				"Darf ich Ihnen etwas zeigen? Es saugt sehr gut.",
				"Sonderpreis. Nur ein paar Tropfen. Sonderpreis.",
				"Sie sehen so frisch aus. Noch.",
			},
		},
	},
	------------------------------------------------------------------------------
	-- 25 Kai, Kurier (zwielichtig)
	{
		Id = "Kai",
		Kind = "Suspicious",
		Weight = 0.8,
		Name = "Kai",
		Greetings = {
			"Kurierdienst. Ich hab ein Paket, das dringend wegmuss. Fragt nicht, was drin ist.",
			"Yo. Mein Roller ist geklaut. Hier, mitten im Wald.",
		},
		Requests = {
			"Nehmt mich mit, das Paket bezahlt gut.",
			"Nur ein Stueck. Ich steig auch schnell wieder aus.",
		},
		RideLines = {
			"Nicht anfassen. Das Paket. Ernsthaft.",
			"Hat sich das Paket gerade bewegt? Nein. Nein, hat es nicht.",
			"Wenn wir halten, schau ich mal kurz in eure Kasse. Nur Spass.",
		},
		Payment = 45,
		RideDistance = { 250, 450 },
		StealChance = 0.5,
		Look = { skin = 5, pants = 1, shirt = rgb(220, 90, 30), hat = "Cap", hatColor = rgb(220, 90, 30), height = 1.02, hair = rgb(25, 20, 18), outfit = "Hivis", extras = { "DeliveryBox", "Headphones" } },
		Anomaly = {
			Gestalt = "Schlaefer",
			Signature = { "Flicker" },
			CameraTells = { "NoHead", "Eyes" },
			RideLines = {
				"Das Paket ist fuer den, der als Erstes einschlaeft.",
				"Macht ruhig die Augen zu. Ich liefere leise.",
				"Das Paket hat sich bewegt. Es ist hungrig. Es ist muede.",
			},
		},
	},
}

return PassengerTypes
