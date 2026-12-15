--!strict
-- Automatisch erzeugt von tools/blender/build_wildlife.py (nicht von Hand aendern).
-- Gelenke und Teile-Mittelpunkte des Rehs im Modellraum (Hufe auf y=0, vorne = -Z).

return {
	body = "Fur_Deer_Body",
	centers = {
		Antler_Head = Vector3.new(-0, 6.211, -1.669),
		Eye_Dark_Head = Vector3.new(0.1589, 4.8932, -2.6378),
		Fur_Dark_Body = Vector3.new(-0.5319, 3.2265, 0.0324),
		Fur_Dark_Head = Vector3.new(0.5331, 5.19, -1.91),
		Fur_Dark_LegBLLow = Vector3.new(-0.52, 1, 1.36),
		Fur_Dark_LegBRLow = Vector3.new(0.52, 1, 1.36),
		Fur_Dark_LegFLLow = Vector3.new(-0.5, 1.01, -1.1),
		Fur_Dark_LegFRLow = Vector3.new(0.5, 1.01, -1.1),
		Fur_Deer_Body = Vector3.new(-0, 3.735, -0.155),
		Fur_Deer_Head = Vector3.new(0.1448, 4.9589, -1.939),
		Fur_Deer_LegBLUp = Vector3.new(-0.5, 2.22, 1.25),
		Fur_Deer_LegBRUp = Vector3.new(0.5, 2.22, 1.25),
		Fur_Deer_LegFLUp = Vector3.new(-0.48, 2.24, -1.02),
		Fur_Deer_LegFRUp = Vector3.new(0.48, 2.24, -1.02),
		Fur_Deer_Tail = Vector3.new(-0, 3.18, 2.01),
		Fur_Light_Body = Vector3.new(-0.106, 3.3046, 0.2137),
		Fur_Light_Head = Vector3.new(0, 4.66, -2.58),
		Fur_Light_HeadGlint = Vector3.new(0.502, 5.14, -2.31),
		Hoof_LegBLLow = Vector3.new(-0.52, 0.19, 1.31),
		Hoof_LegBRLow = Vector3.new(0.52, 0.19, 1.31),
		Hoof_LegFLLow = Vector3.new(-0.5, 0.19, -1.19),
		Hoof_LegFRLow = Vector3.new(0.5, 0.19, -1.19),
	},
	joints = {
		head = Vector3.new(0, 4.6, -1.636),
		hipBL = Vector3.new(-0.5, 2.8483, 1.25),
		hipBR = Vector3.new(0.5, 2.8483, 1.25),
		hipFL = Vector3.new(-0.48, 2.8594, -1.02),
		hipFR = Vector3.new(0.48, 2.8594, -1.02),
		kneeBL = Vector3.new(-0.5, 1.6234, 1.36),
		kneeBR = Vector3.new(0.5, 1.6234, 1.36),
		kneeFL = Vector3.new(-0.48, 1.6433, -1.1),
		kneeFR = Vector3.new(0.48, 1.6433, -1.1),
		tail = Vector3.new(0, 3.4547, 2.2966),
	},
}
