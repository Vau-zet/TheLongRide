--!strict
-- Automatisch erzeugt von tools/blender/build_wildlife.py (nicht von Hand aendern).
-- Gelenke und Teile-Mittelpunkte des Rehs im Modellraum (Hufe auf y=0, vorne = -Z).

return {
	body = "Fur_Deer_Body",
	centers = {
		Antler_HeadHorns = Vector3.new(-0, 6.5176, -3.3936),
		Eye_Dark_HeadEyes = Vector3.new(-0, 5.7, -3.544),
		Eye_Dark_HeadNose = Vector3.new(-0, 5.25, -4.2544),
		Fur_Dark_HeadCheek = Vector3.new(-0, 5.5, -3.655),
		Fur_Deer_Body = Vector3.new(0.001, 4.459, -0.1877),
		Fur_Deer_Head = Vector3.new(-0, 5.5776, -3.6836),
		Fur_Deer_HeadEars = Vector3.new(-0, 5.95, -3.15),
		Fur_Deer_LegBLUp = Vector3.new(-0.45, 3.0597, 1.6122),
		Fur_Deer_LegBRUp = Vector3.new(0.45, 3.0597, 1.6122),
		Fur_Deer_LegFLUp = Vector3.new(-0.45, 2.8637, -1.2226),
		Fur_Deer_LegFRUp = Vector3.new(0.45, 2.8637, -1.2226),
		Fur_Deer_Tail = Vector3.new(0, 4.1564, 2.7597),
		Fur_Leg_LegBLLow = Vector3.new(-0.45, 1.2347, 1.9696),
		Fur_Leg_LegBRLow = Vector3.new(0.45, 1.2347, 1.9696),
		Fur_Leg_LegFLLow = Vector3.new(-0.45, 1.1941, -1.2367),
		Fur_Leg_LegFRLow = Vector3.new(0.45, 1.1941, -1.2367),
		Fur_Light_HeadBrow = Vector3.new(-0, 5.86, -3.5144),
		Fur_Light_HeadEarIn = Vector3.new(-0, 5.95, -3.17),
		Fur_Light_HeadMuzzle = Vector3.new(-0, 5.08, -4.1508),
		Hoof_LegBLLow = Vector3.new(-0.45, 0.3025, 1.795),
		Hoof_LegBRLow = Vector3.new(0.45, 0.3025, 1.795),
		Hoof_LegFLLow = Vector3.new(-0.45, 0.3025, -1.265),
		Hoof_LegFRLow = Vector3.new(0.45, 0.3025, -1.265),
	},
	joints = {
		head = Vector3.new(0, 5.4, -2.95),
		hipBL = Vector3.new(-0.45, 3.75, 1.55),
		hipBR = Vector3.new(0.45, 3.75, 1.55),
		hipFL = Vector3.new(-0.45, 3.5, -1.25),
		hipFR = Vector3.new(0.45, 3.5, -1.25),
		kneeBL = Vector3.new(-0.45, 2, 2.1),
		kneeBR = Vector3.new(0.45, 2, 2.1),
		kneeFL = Vector3.new(-0.45, 1.9, -1.2),
		kneeFR = Vector3.new(0.45, 1.9, -1.2),
		tail = Vector3.new(0, 4.35, 2.7),
	},
}
