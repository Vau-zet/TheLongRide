--!strict
-- Streckenverlauf: Kurven (seitlicher Versatz) und Huegel (Hoehe) der festen Welt.
--
-- Sinn statt Zufall: An allen Orten (Tankstellen, Werkstaetten, Bruecken, Haltestellen,
-- See, Dorf, Start) bleibt die Strasse auf einem geraden, flachen "Plateau", die Orte
-- wandern nur als Ganzes seitlich mit. Dazwischen schlaengelt sich die Strasse in
-- sanften S-Kurven und rollt ueber Huegel (Steigung hoechstens ca. 12 %).
-- Ab Regions.ENDLESS_START (endlose Strecke) bleibt alles gerade.
-- Reine Mathematik, deterministisch (immer dieselbe Strecke).

local RoadShape = {}

RoadShape.FIXED_END = -17800 -- = Regions.ENDLESS_START (tools/check_layout.luau prueft das)
RoadShape.RIDGE_HALF = 70 -- flache Breite des Huegelruecken (ab Strassenmitte)
RoadShape.SLOPE_WIDTH = 70 -- danach faellt das Gelaende auf Normalhoehe ab
local MAX_OFFS = 14

type Pt = { z: number, x: number, y: number }
local pts: { Pt } = {}
-- Abschnitte zwischen den Plateaus (fuer Warnschilder): hi = Anfang (groesseres z)
RoadShape.gaps = {} :: { { hi: number, lo: number, curvy: boolean, hilly: boolean } }

local function smooth(t: number): number
	return t * t * (3 - 2 * t)
end

-- keys: { { z, Radius } }; start/ende werden automatisch auf Versatz 0 gesetzt
function RoadShape.configure(keys: { { number } })
	local rng = Random.new(20261215)
	table.clear(pts)
	table.clear(RoadShape.gaps)
	local list: { { hi: number, lo: number, zero: boolean } } = {}
	table.insert(list, { hi = 200, lo = -330, zero = true }) -- Start
	for _, k in keys do
		table.insert(list, { hi = k[1] + k[2], lo = k[1] - k[2], zero = false })
	end
	table.insert(list, { hi = RoadShape.FIXED_END + 150, lo = RoadShape.FIXED_END - 5000, zero = true })
	table.sort(list, function(a, b)
		return a.hi > b.hi
	end)
	-- Ueberlappende oder fast beruehrende Plateaus zusammenfassen
	local merged: { { hi: number, lo: number, zero: boolean, offs: number } } = {}
	for _, p in list do
		local last = merged[#merged]
		if last and p.hi >= last.lo - 40 then
			last.lo = math.min(last.lo, p.lo)
			last.zero = last.zero or p.zero
		else
			table.insert(merged, { hi = p.hi, lo = p.lo, zero = p.zero, offs = 0 })
		end
	end
	-- Versaetze: abwechselnd links/rechts, Steigung der Kurve begrenzen
	local sign = 1
	for i, p in merged do
		if p.zero then
			p.offs = 0
		else
			local prev = merged[i - 1]
			local gap = prev.lo - p.hi
			sign = -sign
			local target = sign * rng:NextNumber(5, MAX_OFFS)
			local maxDiff = 0.08 * gap
			p.offs = math.clamp(target, prev.offs - maxDiff, prev.offs + maxDiff)
			if gap < 120 then
				p.offs = prev.offs
			end
		end
		-- vor dem naechsten Plateau darf der Versatz nicht zu steil zurueck muessen
		local nxt = merged[i + 1]
		if nxt and nxt.zero and not p.zero then
			local gap2 = p.lo - nxt.hi
			local maxBack = 0.08 * gap2
			p.offs = math.clamp(p.offs, -maxBack, maxBack)
		end
	end
	for i, p in merged do
		if i > 1 then
			local prev = merged[i - 1]
			local gap = prev.lo - p.hi
			-- Zwischenpunkte in langen Abschnitten: weitere Kurven und Huegel
			local n = if gap >= 700 then math.floor(gap / 400) - 1 elseif gap >= 400 then 1 else 0
			local spacing = gap / (n + 1)
			local a, b = prev.offs, p.offs
			local lastX = a
			local gapEntry = nil
			if gap >= 150 then
				gapEntry = { hi = prev.lo, lo = p.hi, curvy = math.abs(b - a) > 6 or n > 0, hilly = false }
				table.insert(RoadShape.gaps, gapEntry)
			end
			local curSign = if a >= 0 then -1 else 1
			for j = 1, n do
				local t = j / (n + 1)
				local base = a + (b - a) * t
				curSign = -curSign
				local x = math.clamp(base + curSign * rng:NextNumber(4, 9), -MAX_OFFS, MAX_OFFS)
				x = math.clamp(x, lastX - 0.08 * spacing, lastX + 0.08 * spacing)
				if j == n then
					x = math.clamp(x, b - 0.08 * spacing, b + 0.08 * spacing)
				end
				lastX = x
				local h = if rng:NextNumber() < 0.4 then math.min(rng:NextNumber(2, 4), 0.04 * spacing) else 0
				if h > 0 and gapEntry then
					gapEntry.hilly = true
				end
				table.insert(pts, { z = prev.lo - gap * t, x = x, y = h })
			end
		end
		table.insert(pts, { z = p.hi, x = p.offs, y = 0 })
		table.insert(pts, { z = p.lo, x = p.offs, y = 0 })
	end
	table.sort(pts, function(a, b)
		return a.z > b.z
	end)
	-- Reihenfolge fuer Zwischenpunkte stimmt erst nach dem Sortieren; Plateau-Enden bleiben
end

local function eval(z: number): (number, number)
	local n = #pts
	if n == 0 or z <= RoadShape.FIXED_END then
		return 0, 0
	end
	if z >= pts[1].z then
		return pts[1].x, pts[1].y
	end
	for i = 1, n - 1 do
		local a, b = pts[i], pts[i + 1]
		if z <= a.z and z > b.z then
			local t = smooth((a.z - z) / (a.z - b.z))
			return a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t
		end
	end
	return pts[n].x, pts[n].y
end

function RoadShape.x(z: number): number
	local x = eval(z)
	return x
end

function RoadShape.y(z: number): number
	local _, y = eval(z)
	return y
end

-- Ist die Strasse zwischen zA und zB (irgendwo) nicht gerade/flach?
function RoadShape.active(zA: number, zB: number): boolean
	local hi, lo = math.max(zA, zB), math.min(zA, zB)
	local z = hi
	while z >= lo do
		local x, y = eval(z)
		if math.abs(x) > 0.01 or y > 0.01 then
			return true
		end
		z -= 8
	end
	return false
end

-- Hoehenfaktor des Gelaendes in x-Abstand ax von der Strassenmitte (1 = auf dem Ruecken)
function RoadShape.profile(ax: number): number
	if ax <= RoadShape.RIDGE_HALF then
		return 1
	end
	return math.max(0, 1 - (ax - RoadShape.RIDGE_HALF) / RoadShape.SLOPE_WIDTH)
end

-- Drehung der Fahrbahn bei z (Gefaelle/Kurvenrichtung), Blick Richtung -Z
function RoadShape.tilt(z: number): CFrame
	local x0, y0 = eval(z + 4)
	local x1, y1 = eval(z - 4)
	local dir = Vector3.new(x1 - x0, y1 - y0, -8)
	return CFrame.lookAt(Vector3.zero, dir.Unit)
end

return RoadShape
