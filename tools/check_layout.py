"""Prueft das Streckenlayout (Regionen, Orte, Abstaende, Tankreichweite). Aufruf: python tools/check_layout.py"""
import re, sys
from pathlib import Path

root = Path(__file__).resolve().parent.parent
reg = (root / "src/shared/Regions.luau").read_text(encoding="utf8")
wor = (root / "src/server/Systems/World.luau").read_text(encoding="utf8")
shp = (root / "src/server/Systems/RoadShape.luau").read_text(encoding="utf8")
cfg = (root / "src/shared/Config.luau").read_text(encoding="utf8")
errors: list[str] = []

def nums(s): return [int(x) for x in re.findall(r"-?\d+", s)]
def table(name):
    m = re.search(name + r"\s*=\s*\{([^}]*)\}", wor)
    return nums(m.group(1)) if m else []

starts = [int(x) for x in re.findall(r"startZ = (-?\d+)", reg)]
ends = [int(x) for x in re.findall(r"endZ = (-?\d+)", reg)]
endless = int(re.search(r"ENDLESS_START = (-?\d+)", reg).group(1))
fixed_end = int(re.search(r"FIXED_END = (-?\d+)", shp).group(1))
if starts[1:] != ends[:-1]: errors.append("Regionen nicht lueckenlos")
if ends[-1] != endless: errors.append("ENDLESS_START != letzte Region")
if fixed_end != endless: errors.append("RoadShape.FIXED_END != ENDLESS_START")

rest = table(r"World\.REST_STOPS"); work = table(r"World\.WORKSHOPS"); rivers = table(r"World\.RIVERS")
camp = nums(re.search(r"World\.CAMP_Z = (-?\d+)", wor).group(0))[-1]
hunt = nums(re.search(r"World\.HUNTING_STAND_Z = (-?\d+)", wor).group(0))[-1]
lake = int(re.search(r"World\.LAKE_Z = (-?\d+)", wor).group(1)); town = int(re.search(r"World\.TOWN_Z = (-?\d+)", wor).group(1))
bus = [int(x) for x in re.findall(r'\{ z = (-?\d+), kind = "BusStop" \}', wor)]
fill = [(int(z), k) for z, k in re.findall(r'\{ z = (-?\d+), kind = "(Farm|Pond|Landmark)", side', wor)]

pois = [("Tankstelle", z) for z in rest] + [("Werkstatt", z) for z in work] + [("Camp", camp), ("Hochsitz", hunt)] \
     + [("Fluss", z) for z in rivers] + [("See", lake), ("Dorf", town)] + [("Bus", z) for z in bus]
radius = {"Tankstelle": 130, "Werkstatt": 90, "Camp": 80, "Hochsitz": 70, "Fluss": 60, "See": 360, "Dorf": 290, "Bus": 80}
pois.sort(key=lambda p: -p[1])
for (a, za), (b, zb) in zip(pois, pois[1:]):
    gap = za - zb - radius[a] - radius[b]
    if gap < 250: errors.append(f"{a} {za} und {b} {zb} zu nah (frei {gap})")
for (a, za), (b, zb) in zip(bus, bus[1:]) and []: pass
bs = sorted(bus, reverse=True)
for a, b in zip(bs, bs[1:]):
    if a - b < 3000: errors.append(f"Haltestellen {a}/{b} unter 3000 Studs")
    between = [p for p in pois if b < p[1] < a and p[0] != "Fluss"]
    if len(between) > 3: errors.append(f"zwischen Haltestellen {a}/{b}: {len(between)} Orte")
if bs and bs[0] < -2000: errors.append("erste Haltestelle zu weit")
if bs[-1] - endless < 0: errors.append("Haltestelle hinter Strecke")
for z, k in fill:
    for n, pz in pois:
        if n in ("Tankstelle", "Werkstatt", "Bus", "Fluss") and abs(z - pz) < 400 and k != "Pond":
            errors.append(f"{k} {z} zu nah an {n} {pz}")
        if n in ("See", "Dorf") and abs(z - pz) < radius[n] + 150:
            errors.append(f"{k} {z} zu nah an {n}")
    if not (endless < z < 0): errors.append(f"{k} {z} ausserhalb")

# Tankstellen: Luecke vs. Reichweite
fuel_max = float(re.search(r"FuelMax = ([\d.]+)", cfg).group(1)); per = float(re.search(r"FuelPerStud = ([\d.]+)", cfg).group(1))
rng = fuel_max / per
stops = sorted(rest, reverse=True)
gaps = [0 - stops[0]] + [a - b for a, b in zip(stops, stops[1:])] + [stops[-1] - endless]
if max(gaps) > rng * 0.5: errors.append(f"Tankluecke {max(gaps)} > halbe Reichweite {rng:.0f}")
# Endlos: Tankstelle alle 5 Chunks (n%5==3), Werkstatt n%7==5, Bus n%3==1
chunk = int(re.search(r"CHUNK = (\d+)", reg).group(1))
if 5 * chunk > rng * 0.5: errors.append("Endlos-Tankluecke zu gross")
# Bodenteile
gm = int(re.search(r"GROUND_MAX = (\d+)", wor).group(1))
if gm > 2000: errors.append("GROUND_MAX > 2000")

print(f"Strecke {starts[0]}..{endless} = {starts[0]-endless} Studs | Tankreichweite {rng:.0f} | groesste Tankluecke {max(gaps)}")
print("Haltestellen:", bs, "| Abstaende", [a - b for a, b in zip(bs, bs[1:])])
print("Fuellorte:", fill)
for e in errors: print("FEHLER:", e)
print("OK" if not errors else f"{len(errors)} Fehler")
sys.exit(1 if errors else 0)
