import json, sys
from collections import deque
OUT = sys.argv[1]

LEGEND = {
 "#": {"name":"ground","build":True,"walk":False,"hero":True,"beam":"pass"},
 ".": {"name":"path","build":False,"walk":True,"hero":True,"beam":"pass"},
 "S": {"name":"spawn","build":False,"walk":True,"hero":False,"beam":"pass","note":"several allowed; numbered left-to-right, top-to-bottom"},
 "E": {"name":"exit / village gate","build":False,"walk":True,"hero":True,"beam":"pass"},
 "~": {"name":"rock","build":False,"walk":False,"hero":False,"beam":"block"},
 "L": {"name":"landmark","build":False,"walk":False,"hero":False,"beam":"block","note":"big set-piece art; see map.landmark"},
 "w": {"name":"water","build":False,"walk":False,"hero":False,"beam":"shine","note":"beams crossing water light it +1 level and continue; Glimmerkoi swim here"},
 "=": {"name":"boardwalk / bridge","build":False,"walk":True,"hero":True,"beam":"pass","note":"path over water; can be part of a moving lane"},
 "m": {"name":"mirror","build":False,"walk":False,"hero":False,"beam":"bend90","note":"fixed map mirror; the hero can rotate it 90 deg in the build phase"},
 "x": {"name":"crystal","build":False,"walk":False,"hero":False,"beam":"split","note":"splits a beam into two at +-45 deg, each 60% damage"},
 "c": {"name":"chasm","build":False,"walk":False,"hero":False,"beam":"pass","note":"ground creatures and the hero can't cross; beams and flyers can"},
 "f": {"name":"fog well","build":False,"walk":False,"hero":True,"beam":"pass","note":"refills fog to density 3 in radius 2 each wave; cap it with light (see terrain.json)"},
 "h": {"name":"shrine","build":False,"walk":False,"hero":True,"beam":"pass","note":"hero-activated; effect per region"},
 "t": {"name":"emberwood tree","build":False,"walk":False,"hero":False,"beam":"ignite","note":"red/amber beam ignites it into a light source that burns out"},
 "b": {"name":"bell","build":False,"walk":False,"hero":True,"beam":"ring","note":"rings when hit by a beam or the hero: slow pulse"},
 "i": {"name":"ice path","build":False,"walk":True,"hero":True,"beam":"pass","note":"ground creatures +40% speed; red/amber light melts it to slush (-25% speed) for the wave"},
 "l": {"name":"ruined lamp","build":False,"walk":False,"hero":True,"beam":"pass","note":"repair for gold into a fixed gold light"},
 "g": {"name":"moving-lane tile","build":False,"walk":"scheduled","hero":"scheduled","beam":"pass","note":"walkable only while its lane is open; schedule in map.movingLanes"},
 "a": {"name":"ash clearing","build":True,"walk":False,"hero":True,"beam":"pass","note":"appears where a tree burned out; buildable, +10% range for towers on it"},
}
WALK = set(".SE=ig")

def grid(w,h,ch="#"): return [[ch]*w for _ in range(h)]
def line(g,pts,ch=".",width=1):
    for (x0,y0),(x1,y1) in zip(pts,pts[1:]):
        dx=(x1>x0)-(x1<x0); dy=(y1>y0)-(y1<y0); x,y=x0,y0
        while True:
            for k in range(width):
                xx,yy=(x,y+k) if dx else (x+k,y)
                if 0<=yy<len(g) and 0<=xx<len(g[0]): g[yy][xx]=ch
            if (x,y)==(x1,y1): break
            x+=dx;y+=dy
def put(g,cells,ch):
    for x,y in cells: g[y][x]=ch
def rect(g,x0,y0,x1,y1,ch):
    for y in range(y0,y1+1):
        for x in range(x0,x1+1): g[y][x]=ch
def rows(g): return ["".join(r) for r in g]

def check(m):
    r=m["rows"]; h=len(r); w=len(r[0])
    assert all(len(x)==w for x in r), m["id"]
    ex=[(x,y) for y in range(h) for x in range(w) if r[y][x]=="E"]
    sp=[(x,y) for y in range(h) for x in range(w) if r[y][x]=="S"]
    assert len(ex)==1 and sp, m["id"]
    def reach(closed):
        seen={ex[0]};q=deque([ex[0]])
        while q:
            x,y=q.popleft()
            for nx,ny in((x,y-1),(x+1,y),(x,y+1),(x-1,y)):
                if 0<=nx<w and 0<=ny<h and (nx,ny) not in seen:
                    c=r[ny][nx]
                    if c in WALK and not (c=="g" and (nx,ny) in closed):
                        seen.add((nx,ny));q.append((nx,ny))
        return all(s in seen for s in sp)
    allg={(x,y) for y in range(h) for x in range(w) if r[y][x]=="g"}
    assert reach(allg), m["id"]+" unreachable with moving lanes closed"
    m["width"]=w;m["height"]=h;m["spawns"]=[list(s) for s in sp];m["exit"]=list(ex[0])
    return m

maps=[]
# ---------- R1 Hollow Hills: Standing Stones
g=grid(24,13)
line(g,[(0,6),(4,6)]); line(g,[(4,6),(4,2),(19,2),(19,6)],width=2)
line(g,[(4,6),(4,10),(19,10),(19,6)]); line(g,[(19,6),(23,6)])
rect(g,8,5,15,7,"L"); put(g,[(11,4),(12,8),(16,6)],"h")
put(g,[(1,1),(22,0),(0,12),(23,12),(9,12),(14,0),(2,9)],"~")
g[6][0]="S"; g[6][23]="E"
maps.append({"id":"hollow-hills-3","region":1,"name":"Standing Stones",
 "landmark":"Barrow Hill: a grassy mound ringed by three Aurelan standing stones carved with sun-whales",
 "gimmick":"Two equal routes around Barrow Hill. Shrines (standing stones) light up while the hero stands on one; light herds creatures onto the other route. Teaches herding.",
 "rows":rows(g),"movingLanes":[],
 "shrine":{"id":"standingStone","effect":"while the hero stands on it 40 ticks+, it lights radius 2 at level 2 (gold); 2 lit stones at once = Old Song: towers +10% damage"},
 "waveThemes":["mistling","skitter","shellback","murkwing","wickthief"],"hollowbeast":"oldCragmaw","starChallenge":"Win with creatures never using the north route after wave 5"})

# ---------- R2 Glasswater Marsh: Reedmother's Mere (Dusk Lord map)
g=grid(26,14)
rect(g,6,3,19,10,"w")
line(g,[(0,2),(5,2),(5,11),(20,11),(20,7),(25,7)])          # shore route (long)
line(g,[(5,2),(21,2),(21,7)])                                  # north shore
line(g,[(6,5),(20,5)],"g"); line(g,[(6,8),(19,8)],"g")        # two lift boardwalks
put(g,[(9,4),(16,9),(12,6)],"f"); put(g,[(8,7),(17,4)],"m")
put(g,[(13,6)],"L")
put(g,[(2,13),(24,0),(0,9)],"~")
g[2][0]="S"; g[7][25]="E"
maps.append({"id":"glasswater-marsh-5","region":2,"name":"Reedmother's Mere",
 "landmark":"A drowned stilt-village in the mere's centre; Nerissa's reed throne rises from it in the boss wave",
 "gimmick":"Two lift-boardwalks cross the mere. In each build phase the hero can raise or lower one (free); raised = closed. Beams over water make it shine (+1 light) so Glimmerkoi surface. Reed-mirrors bend beams across the water.",
 "rows":rows(g),
 "movingLanes":[{"id":"northWalk","tiles":"row 5, x 6-20","control":"player","default":"open"},{"id":"southWalk","tiles":"row 8, x 6-19","control":"player","default":"closed","rule":"at least the shore route is always open"}],
 "waveThemes":["mistling","glimmerkoi","reedwraith","twinnie","lullmother"],"hollowbeast":"oldGulp","duskLord":"nerissa",
 "starChallenge":"Never raise a boardwalk during a wave"})

# ---------- R3 Cinderpine Woods: The Kindling Grove
g=grid(24,13)
line(g,[(0,1),(20,1),(20,5),(3,5),(3,9),(21,9),(21,11),(23,11)],width=2)
for x in range(1,23,3):
    if g[3][x]=="#": g[3][x]="t"
    if g[7][x+1]=="#": g[7][x+1]="t"
put(g,[(1,3),(22,7)],"t"); put(g,[(10,12),(16,12)],"t")
put(g,[(12,3),(12,7)],"f")
rect(g,0,11,1,12,"L")
g[1][0]="S";g[2][0]="S"; g[11][23]="E"; g[12][23]="#"
put(g,[(23,12)],"~")
maps.append({"id":"cinderpine-woods-2","region":3,"name":"The Kindling Grove",
 "landmark":"The Old Charcoal Kiln, a huge mossy brick dome in the SW corner, smoking gently",
 "gimmick":"Rows of emberwood trees line a 2-wide switchback. A red or amber beam ignites a tree: light level 2, radius 1.5, for 2 waves, then it burns out into an ash clearing (new build spot, +10% range). Burning trees smoke: beams through a smoke tile lose 30%. Hollow-stump fog wells sit in the middle of each row.",
 "rows":rows(g),"movingLanes":[],
 "waveThemes":["skitter","ashgrub","smoulderkin","gnawler","veiler"],"hollowbeast":"sootmother",
 "starChallenge":"Burn every tree before wave 12"})

# ---------- R4 Frostbell Peaks: Bellwalk Pass
g=grid(24,14)
line(g,[(0,1),(21,1),(21,5),(2,5),(2,9),(21,9),(21,12),(23,12)],"i")
line(g,[(0,1),(3,1)]); line(g,[(19,12),(23,12)])
rect(g,4,3,19,3,"c"); rect(g,4,7,19,7,"c")
put(g,[(22,3),(1,7),(22,10)],"b"); put(g,[(10,10),(14,10)],"b")
line(g,[(12,2),(12,4)],"g")   # avalanche chute shortcut
put(g,[(12,3)],"g")
rect(g,0,12,3,13,"L")
put(g,[(23,0),(0,4),(23,8)],"~")
g[1][0]="S"; g[12][23]="E"
maps.append({"id":"frostbell-peaks-4","region":4,"name":"Bellwalk Pass",
 "landmark":"The Grandsire Bell, a cracked bronze bell the size of a house, hung in the gate arch",
 "gimmick":"An icy switchback road; chasms separate the switchbacks, so towers on a ledge hit two lanes while creatures must walk the whole way. Bells at the bends ring when a beam or the hero hits them (40% slow, r2, 10 s cooldown). Red or amber light melts ice to slush. The Avalanche Chute (moving lane) opens at wave 8 and closes at wave 12, shown a wave ahead.",
 "rows":rows(g),
 "movingLanes":[{"id":"avalancheChute","tiles":"column 12, y 2-4","control":"schedule","openWaves":[8,9,10,11],"telegraph":"cracks and falling snow one wave ahead"}],
 "waveThemes":["skitter","rimeskater","bellhusher","shellback","bulwark"],"hollowbeast":"whitehorn",
 "starChallenge":"Ring every bell in one wave"})

# ---------- R5 Sunken Aurelan: Drowned Causeway
g=grid(26,14)
rect(g,0,0,25,13,"w")
rect(g,0,0,25,2,"#"); rect(g,0,11,25,13,"#")
rect(g,3,5,22,8,"#")
line(g,[(0,1),(24,1),(24,6),(25,6)])                # high road (north, long)
line(g,[(0,12),(24,12),(24,7),(25,7)])               # high road (south)
line(g,[(1,2),(1,4),(23,4),(23,5)],"g")              # low causeway north (tide)
line(g,[(1,11),(1,9),(23,9),(23,8)],"g")             # low causeway south (tide)
put(g,[(6,6),(12,6),(18,6),(9,7),(15,7)],"l")
put(g,[(3,3),(22,10)],"m")
rect(g,11,6,14,7,"L"); put(g,[(12,6)],"l")
g[1][0]="S"; g[12][0]="S"; g[6][25]="E"; g[7][25]="E"; 
g[7][25]="."
maps.append({"id":"sunken-aurelan-1","region":5,"name":"The Drowned Causeway",
 "landmark":"The toppled statue of Castor the Gilded lying across the central island, its lantern hand still raised",
 "gimmick":"The tide rises on even waves and floods the low causeways (moving lanes), so creatures take the long high roads; on odd waves the short causeways open. Ruined Aurelan lamps on the island can be repaired (40 gold) into fixed gold lights that herd and burn fog. Gilded mirrors at the corners bend beams onto the causeways.",
 "rows":rows(g),
 "movingLanes":[{"id":"tideNorth","tiles":"causeway y=4","control":"schedule","openWaves":"odd","telegraph":"water line marks on the pillars"},{"id":"tideSouth","tiles":"causeway y=9","control":"schedule","openWaves":"odd"}],
 "waveThemes":["shellback","gildling","lampwight","slipshade","hushmender"],"hollowbeast":"tollshell",
 "starChallenge":"Repair all 6 lamps"})

# ---------- R6 Starfall Crater: The Splintered Bowl
g=grid(25,15)
import math
for y in range(15):
    for x in range(25):
        if (x-12)**2/1.0+(y-7)**2*2.6>150: g[y][x]="~"
line(g,[(0,7),(5,7),(5,3),(12,3),(12,5)])
line(g,[(24,7),(19,7),(19,11),(12,11),(12,9)])
line(g,[(12,0),(12,2)]); line(g,[(12,14),(12,12)])
line(g,[(12,0),(12,1)])
rect(g,8,5,16,9,"c"); rect(g,10,6,14,8,"#")
line(g,[(12,5),(12,6)]); line(g,[(12,9),(12,8)])
put(g,[(11,6),(13,8)],".")
g[7][12]="E"
put(g,[(7,5),(17,9),(9,10),(15,4)],"x")
put(g,[(3,8),(21,6)],"f")
g[7][0]="S"; g[7][24]="S"; g[0][12]="S"; g[14][12]="S"
maps.append({"id":"starfall-crater-3","region":6,"name":"The Splintered Bowl",
 "landmark":"The Starfall Observatory on the crater rim; the Beacon you defend sits on the crater's central island",
 "gimmick":"The village is in the middle: four rim gates spiral inward and cross a fissure ring (chasm) only by two stone necks. Crystals split beams in two. Every 5th wave a falling star lands on a marked tile (shown a wave ahead) and becomes a new crystal, or crushes a tower there if you leave it.",
 "rows":rows(g),"movingLanes":[],
 "events":[{"id":"starfall","everyWaves":5,"effect":"marked buildable tile becomes a crystal; a tower on it is returned to hand at full value"}],
 "waveThemes":["murkwing","prismite","starlingEcho","slipshade","sootflock"],"hollowbeast":"gloamcarapace",
 "starChallenge":"Kill 30 creatures with split beams"})

# ---------- R7 Hushlands: The Drift (endless)
g=grid(26,14)
rect(g,0,0,25,13,"w")
for (x0,y0,x1,y1) in [(2,1,6,4),(9,2,14,5),(18,1,23,4),(3,9,8,12),(11,8,16,11),(19,9,23,12)]:
    rect(g,x0,y0,x1,y1,"#")
line(g,[(0,6),(25,6)])
line(g,[(7,5),(7,2),(17,2),(17,5)],"g"); line(g,[(9,7),(9,11),(18,11),(18,7)],"g")
put(g,[(4,2),(12,4),(21,2),(5,11),(13,9),(21,11)],"f")
g[6][0]="S"; g[6][25]="E"
maps.append({"id":"hushlands-1","region":7,"name":"The Drift",
 "landmark":"Morrow's sunken eye glows far below the fog sea, pulsing like a slow heartbeat",
 "gimmick":"Islands of rock in an open fog sea. The straight Drift Lane always exists; two looping drift lanes (moving lanes) open and close each wave on the seeded schedule, shown a wave ahead, so your kill zones must be rebuilt as the fog moves. Every 3rd wave Morrow breathes: fog tide +2 everywhere.",
 "rows":rows(g),
 "movingLanes":[{"id":"northDrift","control":"seeded","rule":"each wave 50% open, never closed 3 waves in a row"},{"id":"southDrift","control":"seeded","rule":"opposite of northDrift on 70% of waves"}],
 "waveThemes":["all"],"finalBoss":"morrowDreaming","mode":"endless",
 "starChallenge":"Reach wave 30"})

for m in maps:
    try: check(m)
    except AssertionError: print("\n".join(m["rows"])); raise
json.dump({"version":1,"note":"Signature map per region. Grid format extends the prototype/Roblox map legend (S . # ~ E stay the same), so old parsers read new maps if they treat unknown letters as rock.","legend":LEGEND,"maps":maps},open(OUT,"w"),indent=1)
for m in maps:
    print(m["id"],m["width"],"x",m["height"]); print("\n".join(m["rows"]))
