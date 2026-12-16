--!strict
-- Stimmen der 25 Figuren (Roblox Text-to-Speech, kostenlos, direkt im Spiel).
-- Jede Figur hat eine eigene Stimme: Grundstimme + Tonhöhe + Tempo.
-- Deutsch: nur 2 Grundstimmen von Roblox (201 Mann, 202 Frau), darum machen
-- Tonhöhe und Tempo den Unterschied. Englisch: 10 Grundstimmen.
-- Die Sprache richtet sich nach der Roblox-Spracheinstellung des Spielers.
--
-- Anomalien: vor der Entscheidung nur minimal anders (sonst wäre es zu leicht),
-- danach (Stehenlassen, Unruhe im Wohnmobil) deutlich unheimlich.
-- Siehe client/Controllers/Voice.luau

export type Profile = {
	de: string, -- VoiceId Deutsch
	en: string, -- VoiceId Englisch
	pitch: number, -- Tonhöhe (0 = normal)
	speed: number, -- Sprechtempo (1 = normal)
}

export type Text = { de: string, en: string }

export type Lines = {
	take: Text, -- Mensch, wird mitgenommen
	leave: Text, -- Mensch, wird stehen gelassen
	aTake: Text, -- Anomalie, wird mitgenommen (klingt noch fast normal)
	aLeave: Text, -- Anomalie, wird stehen gelassen (unheimlich)
}

local M, F = "201", "202"

local function p(de: string, en: string, pitch: number, speed: number): Profile
	return { de = de, en = en, pitch = pitch, speed = speed }
end

local function t(de: string, en: string): Text
	return { de = de, en = en }
end

local Voices = {}

Voices.PROFILES = {
	Mara = p(F, "4", 1.5, 1.05),
	Jonas = p(M, "3", 1.5, 1.1),
	Rosi = p(F, "8", -1, 1.0),
	Lenz = p(M, "1", -1, 0.92),
	Haas = p(F, "6", -2, 0.95),
	Hilde = p(F, "2", 2, 0.8),
	Brandt = p(M, "1", -3, 0.85),
	Kalle = p(M, "7", -4, 0.95),
	Elif = p(F, "2", 0.5, 1.05),
	Tobias = p(M, "5", -1.5, 1.0),
	Greta = p(F, "8", -1.5, 0.9),
	Kowalski = p(M, "7", -2.5, 0.8),
	Ayla = p(F, "4", 0, 1.1),
	Bernd = p(M, "3", -2, 0.95),
	Lena = p(F, "6", 2.5, 1.0),
	Hannes = p(M, "5", 0.5, 1.05),
	Svea = p(F, "8", 1, 1.15),
	Matteo = p(M, "3", 0, 1.15),
	Ines = p(F, "4", -0.5, 0.95),
	Wendt = p(M, "1", -3.5, 0.8),
	Dima = p(M, "7", -2, 1.0),
	Lore = p(F, "2", -2.5, 0.85),
	Rocco = p(M, "5", 1, 1.2),
	Roth = p(F, "6", 1, 1.1),
	Kai = p(M, "3", 2, 1.15),
} :: { [string]: Profile }

Voices.DEFAULT = p(M, "3", 0, 1)

Voices.LINES = {
	Mara = {
		take = t("Danke! Endlich. Ich setz mich nach hinten.", "Thank you! Finally. I'll sit in the back."),
		leave = t("Echt jetzt? Na super. Dann lauf ich halt.", "Seriously? Great. I'll just walk then."),
		aTake = t("Danke. Danke. Ich hab so lange gewartet.", "Thank you. Thank you. I waited so long."),
		aLeave = t("Ihr kommt hier nochmal vorbei. Alle kommen nochmal vorbei.", "You'll pass by here again. Everyone passes by again."),
	},
	Jonas = {
		take = t("Ihr seid echt meine Rettung. Danke, Leute!", "You guys are literally saving me. Thanks!"),
		leave = t("Okay. Kein Ding. Ich warte dann einfach weiter.", "Okay. No big deal. I'll just keep waiting."),
		aTake = t("Super. Ich erzähl euch unterwegs eine Geschichte.", "Great. I'll tell you a story on the way."),
		aLeave = t("Die Geschichte kennt ihr schon. Ihr seid nur noch nicht am Ende.", "You already know the story. You just haven't reached the end."),
	},
	Rosi = {
		take = t("Gut. Wenn der Motor spinnt, sagt Bescheid.", "Good. If the engine acts up, let me know."),
		leave = t("Euer Motor klingt eh nicht gesund. Viel Glück.", "Your engine doesn't sound healthy anyway. Good luck."),
		aTake = t("Danke. Ich hör mir den Motor mal genauer an.", "Thanks. I'll have a closer listen to that engine."),
		aLeave = t("Euer Motor hält nicht mehr lange. Dafür sorg ich.", "Your engine won't last much longer. I'll make sure of it."),
	},
	Lenz = {
		take = t("Sehr freundlich. Ich bin Arzt, falls jemand Hilfe braucht.", "Very kind. I'm a doctor, if anyone needs help."),
		leave = t("Verstehe. Passen Sie auf sich auf da draußen.", "I understand. Take care of yourselves out there."),
		aTake = t("Sehr freundlich. Ich sehe mir Ihre Wunden später an.", "Very kind. I'll look at your wounds later."),
		aLeave = t("Schade. Sie haben so gesundes Blut.", "A shame. You have such healthy blood."),
	},
	Haas = {
		take = t("Danke. Bleibt auf der Straße, egal was ihr im Wald seht.", "Thanks. Stay on the road, no matter what you see in the woods."),
		leave = t("Dann fahrt vorsichtig. Der Wald schläft heute nicht.", "Then drive carefully. The forest isn't sleeping tonight."),
		aTake = t("Danke. Ich zeig euch eine Abkürzung durch den Wald.", "Thanks. I'll show you a shortcut through the forest."),
		aLeave = t("Folgt den Lichtern. Ihr findet mich schon.", "Follow the lights. You'll find me."),
	},
	Hilde = {
		take = t("Ach, ihr seid lieb. Wartet, meine Knie, so. Danke, Kinder.", "Oh, you're sweet. Wait, my knees, there. Thank you, dears."),
		leave = t("Na gut. Dann geh ich eben langsam weiter. Gott schütze euch.", "Alright. I'll keep walking slowly then. God bless you."),
		aTake = t("Ach, ihr seid lieb. Habt ihr auch was zu essen dabei?", "Oh, you're sweet. Do you have anything to eat?"),
		aLeave = t("Ich hab solchen Hunger. Und ihr seid so frisch.", "I'm so hungry. And you're so fresh."),
	},
	Brandt = {
		take = t("Gott vergelt's euch. Ich bete für eure Reise.", "God bless you. I'll pray for your journey."),
		leave = t("Ich verstehe. Möge der Herr euch begleiten.", "I understand. May the Lord be with you."),
		aTake = t("Gott vergelt's. Ich bleibe bei euch. Für immer.", "God bless you. I'll stay with you. Forever."),
		aLeave = t("Ihr könnt mich nicht stehen lassen. Ich bin schon bei euch.", "You can't leave me behind. I'm already with you."),
	},
	Kalle = {
		take = t("Na endlich. Ich mach kurz die Augen zu, okay?", "About time. I'll just close my eyes for a bit, okay?"),
		leave = t("Pff. Dann eben nicht. Ich hab schon Schlimmeres erlebt.", "Pfft. Fine then. I've had worse nights."),
		aTake = t("Danke. Ich bin so müde. Ich schlaf nur kurz.", "Thanks. I'm so tired. I'll just sleep a little."),
		aLeave = t("Schlaft gut heute Nacht. Ich pass auf euch auf.", "Sleep well tonight. I'll be watching over you."),
	},
	Elif = {
		take = t("Danke! Darf ich unterwegs ein paar Fotos machen?", "Thanks! Mind if I take a few photos on the way?"),
		leave = t("Schade. Ich mach wenigstens ein Foto von euch. Für die Erinnerung.", "Too bad. At least let me take a photo of you. For the memories."),
		aTake = t("Danke. Lächeln. Ich mach ein Foto von jedem von euch.", "Thanks. Smile. I'll take a photo of each of you."),
		aLeave = t("Ich hab schon Fotos von euch. Von gestern. Und von morgen.", "I already have photos of you. From yesterday. And from tomorrow."),
	},
	Tobias = {
		take = t("Danke. Ich dachte schon, ich steh hier bis morgen früh.", "Thanks. I thought I'd be standing here until morning."),
		leave = t("Alles klar. Fahrt vorsichtig, da vorne brennt's manchmal.", "Alright. Drive carefully, things catch fire up ahead sometimes."),
		aTake = t("Danke. Mir ist so kalt. Ich setz mich ans Licht.", "Thanks. I'm so cold. I'll sit near the light."),
		aLeave = t("Seht ihr das Licht da hinten? Kommt zu mir.", "See that light back there? Come to me."),
	},
	Greta = {
		take = t("Danke schön. Ich hab noch Brot dabei, wenn ihr wollt.", "Thank you kindly. I've got some bread if you want it."),
		leave = t("Na dann. Die Kühe warten eh nicht auf mich.", "Well then. The cows won't wait for me anyway."),
		aTake = t("Danke schön. Habt ihr Vorräte an Bord? Viele?", "Thank you kindly. Do you have supplies on board? Lots?"),
		aLeave = t("Meine Tiere sind alle weg. Ich hatte Hunger.", "My animals are all gone. I was hungry."),
	},
	Kowalski = {
		take = t("Hm. Danke. Das Gewehr bleibt auf meinem Schoß.", "Hm. Thanks. The rifle stays on my lap."),
		leave = t("Klug. Traut hier draußen keinem. Auch mir nicht.", "Smart. Don't trust anyone out here. Not even me."),
		aTake = t("Danke. Ich sitz ganz nah bei euch. Ganz nah.", "Thanks. I'll sit real close to you. Real close."),
		aLeave = t("Ich hab schon viel gejagt. Ihr seid langsam.", "I've hunted plenty. You're slow."),
	},
	Ayla = {
		take = t("Danke! Wenn jemand verletzt ist, ich hab Verbandszeug.", "Thanks! If anyone's hurt, I've got bandages."),
		leave = t("Okay, verstanden. Ruft mich, wenn ihr einen Arzt braucht.", "Okay, got it. Call me if you need a medic."),
		aTake = t("Danke. Ich bin nur ein bisschen müde. Weckt mich nicht.", "Thanks. I'm just a little tired. Don't wake me."),
		aLeave = t("Ihr werdet mich noch brauchen. Dann bin ich nicht mehr da.", "You'll need me later. And I won't be there."),
	},
	Bernd = {
		take = t("Na also. Ich kenn jede Tankstelle auf dieser Strecke.", "There we go. I know every gas station on this route."),
		leave = t("Na dann. Aber tankt rechtzeitig, das sag ich euch.", "Fine then. But fill up in time, I'm telling you."),
		aTake = t("Danke. Wie voll ist euer Tank eigentlich?", "Thanks. How full is your tank, anyway?"),
		aLeave = t("Euer Tank ist leerer, als ihr denkt. Viel leerer.", "Your tank is emptier than you think. Much emptier."),
	},
	Lena = {
		take = t("Danke! Ich kann euch was vorsingen, wenn ihr wollt.", "Thanks! I can sing you something if you like."),
		leave = t("Schade. Dann sing ich eben allein weiter.", "Too bad. I'll just keep singing alone then."),
		aTake = t("Danke. Ich sing euch ein Lied. Ein ganz leises.", "Thanks. I'll sing you a song. A very quiet one."),
		aLeave = t("Hört ihr das? Ich sing trotzdem. In euren Köpfen.", "Do you hear that? I'll sing anyway. Inside your heads."),
	},
	Hannes = {
		take = t("Danke! Die Post muss durch, wie man so sagt.", "Thanks! The mail must go through, as they say."),
		leave = t("Kein Problem. Ich hab eh noch einen Brief für euch. Später.", "No problem. I've got a letter for you anyway. Later."),
		aTake = t("Danke. Ich bleib, bis ich euch alles zugestellt hab.", "Thanks. I'll stay until I've delivered everything to you."),
		aLeave = t("Ich steh schon wieder vor eurer Tür. Ich steh immer vor eurer Tür.", "I'm at your door again. I'm always at your door."),
	},
	Svea = {
		take = t("Danke! Meine Beine sind durch. Endlich sitzen.", "Thanks! My legs are done. Finally sitting down."),
		leave = t("Okay! Dann lauf ich halt. Wir sehen uns!", "Okay! I'll run then. See you!"),
		aTake = t("Danke. Ich renne nicht mehr. Ich bleib jetzt hier.", "Thanks. I'm done running. I'm staying here now."),
		aLeave = t("Ich bin schneller als ihr. Ich bin immer vor euch da.", "I'm faster than you. I'll always get there first."),
	},
	Matteo = {
		take = t("Grazie! Wer Hunger hat, ich koche euch was.", "Grazie! If anyone's hungry, I'll cook for you."),
		leave = t("Peccato. Dann esse ich mein Essen eben selbst.", "Peccato. I'll eat my food myself then."),
		aTake = t("Grazie. Was habt ihr denn so in der Küche?", "Grazie. So what do you have in the kitchen?"),
		aLeave = t("Ich hätte so gern für euch gekocht. Mit euch.", "I would have loved to cook for you. With you."),
	},
	Ines = {
		take = t("Danke. Keine Sorge, ich hab schon Schlimmere mitgenommen.", "Thanks. Don't worry, I've given rides to worse."),
		leave = t("Verstehe ich. Ich hätte mich auch nicht mitgenommen.", "I get it. I wouldn't have picked me up either."),
		aTake = t("Danke. Ich hör einfach nur zu. Was ihr so flüstert.", "Thanks. I'll just listen. To what you whisper."),
		aLeave = t("Ich weiß, was ihr über mich gesagt habt. Ich hör alles.", "I know what you said about me. I hear everything."),
	},
	Wendt = {
		take = t("Sehr freundlich. Fragen Sie nicht, was in der Tasche ist.", "Very kind. Don't ask what's in the bag."),
		leave = t("Wie Sie wollen. Wir sehen uns bestimmt wieder.", "As you wish. I'm sure we'll meet again."),
		aTake = t("Sehr freundlich. Ich steige erst aus, wenn Sie aussteigen.", "Very kind. I'll get off only when you do."),
		aLeave = t("Sie werden mich nicht los. Niemand wird mich los.", "You won't get rid of me. Nobody gets rid of me."),
	},
	Dima = {
		take = t("Gut, gut. Nicht in die Kisten schauen, ja?", "Good, good. Don't look in the boxes, yes?"),
		leave = t("Schon gut. Ich kenn andere Wege. Immer.", "It's fine. I know other ways. Always."),
		aTake = t("Gut. Ich kenn den Weg. Den richtigen Weg.", "Good. I know the way. The right way."),
		aLeave = t("Ihr fahrt im Kreis. Ihr merkt es nur noch nicht.", "You're driving in circles. You just haven't noticed yet."),
	},
	Lore = {
		take = t("Ich wusste, dass ihr anhaltet. Die Karten lügen nie.", "I knew you'd stop. The cards never lie."),
		leave = t("Auch das stand in den Karten. Gute Reise. Wenn es eine wird.", "That was in the cards too. Safe travels. If they are."),
		aTake = t("Ich wusste es. Soll ich euch die Zukunft flüstern?", "I knew it. Shall I whisper your future?"),
		aLeave = t("Ich hab eure Karten gesehen. Es war nur eine. Der Tod.", "I saw your cards. There was only one. Death."),
	},
	Rocco = {
		take = t("Ha! Wusste ich's doch. Heute ist mein Glückstag!", "Ha! I knew it. Today's my lucky day!"),
		leave = t("Na toll. Hätte ich mal drauf gewettet.", "Oh great. Should've bet on that."),
		aTake = t("Ha! Wollen wir wetten, wie weit ihr kommt?", "Ha! Wanna bet how far you'll get?"),
		aLeave = t("Ich hab auf euch gewettet. Ihr verliert.", "I bet on you. You lose."),
	},
	Roth = {
		take = t("Wunderbar! Darf ich Ihnen unterwegs etwas zeigen?", "Wonderful! May I show you something on the way?"),
		leave = t("Schade. Sie verpassen ein einmaliges Angebot.", "A pity. You're missing a once-in-a-lifetime offer."),
		aTake = t("Wunderbar. Ich nehme mir nur, was mir zusteht.", "Wonderful. I'll only take what I'm owed."),
		aLeave = t("Jeder bezahlt am Ende. Auch Sie.", "Everyone pays in the end. You too."),
	},
	Kai = {
		take = t("Nice, danke! Das Paket muss heute noch ankommen.", "Nice, thanks! This package has to arrive today."),
		leave = t("Alter, echt? Okay. Dann eben nicht.", "Dude, really? Okay. Whatever."),
		aTake = t("Danke. Ich mach nur kurz die Augen zu. Nur kurz.", "Thanks. I'll just close my eyes. Just for a bit."),
		aLeave = t("Das Paket war für euch. Ihr macht es noch auf.", "The package was for you. You'll open it eventually."),
	},
} :: { [string]: Lines }

local FALLBACK: Lines = {
	take = t("Danke. Wirklich.", "Thank you. Really."),
	leave = t("Schon gut. Dann warte ich auf den Nächsten.", "It's fine. I'll wait for the next one."),
	aTake = t("Danke. Danke.", "Thank you. Thank you."),
	aLeave = t("Wir sehen uns wieder.", "We'll see each other again."),
}
Voices.FALLBACK = FALLBACK

function Voices.profile(id: string?): Profile
	return (id and Voices.PROFILES[id]) or Voices.DEFAULT
end

function Voices.lines(id: string?): Lines
	return (id and Voices.LINES[id]) or FALLBACK
end

return Voices
