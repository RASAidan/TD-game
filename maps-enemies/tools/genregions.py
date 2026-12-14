import json,sys
D=sys.argv[1]
terrain={"version":1,"tickRate":20,"note":"Rules for map features in maps.json legend. Ticks at 20/s.",
"features":{
 "shrine":{"activateTicks":40,"lightLevel":2,"radius":2,"colour":"hero House","variants":{
   "1":"Standing Stone: 2 lit at once = towers +10% damage",
   "2":"Heron Post: while held, water within r3 shines (+1 light)",
   "3":"Charcoal Altar: ignites every tree r2 at once (they burn out together)",
   "4":"Bell Rope: the hero rings all bells on the map once per wave",
   "5":"Throne Step: next lamp repair is free",
   "6":"Star Plinth: rotate one crystal 45 deg",
   "7":"Driftstone: hold to keep the current lanes for one more wave"}},
 "fogWell":{"refillRadius":2,"refillTo":3,"capRule":"lit at level 2+ for 60 ticks during a wave caps it for the rest of that wave","capGlow":15},
 "water":{"shine":"+1 light level on water tiles a beam crosses","beamContinues":True},
 "mirror":{"bend":90,"damageAfterBend_bp":9000,"heroRotate":"build phase only, free"},
 "crystal":{"split":"two beams at +-45 deg","eachDamage_bp":6000},
 "chasm":{"groundBlocked":True,"heroBlocked":True,"beamsPass":True,"flyersPass":True},
 "emberwoodTree":{"igniteBy":["red","amber","white"],"igniteTicks":40,"lightLevel":2,"radius":1.5,"burnsWaves":2,"becomes":"ash","smoke":{"beamLoss_bp":3000}},
 "ash":{"buildable":True,"towerRange_bp":11000},
 "bell":{"ringBy":["any beam","hero contact"],"slow_bp":4000,"radius":2,"durationTicks":60,"cooldownTicks":200},
 "ice":{"creatureSpeed_bp":14000,"meltBy":["red","amber"],"meltTicks":60,"slushSpeed_bp":7500,"refreezes":"next wave"},
 "ruinedLamp":{"repairGold":40,"lightLevel":2,"radius":2,"colour":"gold","herds":True,"canBeTakenByLampwight":"only while unrepaired"},
 "movingLane":{"telegraph":"always shown one wave ahead in the wave preview card","flowField":"recompute when a lane opens or closes","safety":"a lane never closes under a creature; it closes after the last creature leaves"},
 "landmark":{"blocksBeams":True,"note":"one per map, big set-piece art"}}}
regions=[
 {"id":1,"name":"Hollow Hills","house":"aldervane","palette":{"ground":"#7CC44E","path":"#E2B77A","accent":"#FFD35C","fog":"#3B4F8A"},"identity":"Rolling green hills, dry-stone walls, sun-whale standing stones, the Wickhall lighthouse always on the horizon. Warm, safe-looking, the fog comes in low.","gimmickFamily":"Shrines (standing stones)",
  "maps":[["hollow-hills-1","Wickhall Gate","the tutorial lane (current MVP map)"],["hollow-hills-2","Sheepfold Crossing","dry-stone pens form a natural maze; Hillrollers come down the long straight"],["hollow-hills-3","Standing Stones","two routes round Barrow Hill; light a stone to herd (signature)"],["hollow-hills-4","Mill Race","a waterwheel turns: its paddles are a moving lane that opens every other wave"],["hollow-hills-5","Cragmaw's Hollow","boss: the hill itself wakes up; its back is the landmark"]]},
 {"id":2,"name":"Glasswater Marsh","house":"thornwood","palette":{"ground":"#5FA06A","path":"#B98852","accent":"#3DBE6A","water":"#7FC9C2","fog":"#2C4A6E"},"identity":"Still mirror-lakes, stilt villages, glow-gardens, reeds. Everything doubled in the water; the sky is green-teal at dusk.","gimmickFamily":"Water shine, lift-boardwalks, reed mirrors",
  "maps":[["glasswater-marsh-1","Stilt Row","boardwalk village; first water shine"],["glasswater-marsh-2","Lily Steps","stepping-stone lane that sinks when a Shellback walks it"],["glasswater-marsh-3","Mossmere Gardens","glow-gardens: lit garden tiles grow Glowcap light over 3 waves"],["glasswater-marsh-4","Gulp Pond","boss Old Gulp; one big pond, reed mirrors"],["glasswater-marsh-5","Reedmother's Mere","two lift-boardwalks; Dusk Lord Nerissa (signature)"]]},
 {"id":3,"name":"Cinderpine Woods","house":"brannock","palette":{"ground":"#4A3A2A","path":"#C77A3A","accent":"#E86A1F","tree":"#FF8A3C","fog":"#2A2440"},"identity":"Dark pine forest whose emberwood trunks glow orange from inside; charcoal kilns, forges, falling sparks. The fog here is smoky violet.","gimmickFamily":"Ignite trees, ash clearings, smoke",
  "maps":[["cinderpine-woods-1","Sawpit Road","first trees to ignite"],["cinderpine-woods-2","The Kindling Grove","rows of trees on a switchback (signature)"],["cinderpine-woods-3","Forge Bridge","a forge bridge whose bellows push smoke onto one lane each wave"],["cinderpine-woods-4","Sootmother's Den","boss Sootmother"],["cinderpine-woods-5","Cinderhold Walls","Dusk Lord the Charred Stag; the forest is already burning cold"]]},
 {"id":4,"name":"Frostbell Peaks","house":"vantry","palette":{"ground":"#DDE8F2","path":"#9FC6E8","accent":"#2F8FE0","ice":"#BFE6FF","fog":"#3A4E7A"},"identity":"White cliffs, bell towers on every ledge, glass lens-houses of House Vantry, blue shadows. Bright and cold; sound matters.","gimmickFamily":"Ice, bells, chasm switchbacks, avalanches",
  "maps":[["frostbell-peaks-1","Lens Steps","first ice and the hero as a bumper"],["frostbell-peaks-2","Glasswatch Ledge","two lanes separated by a chasm"],["frostbell-peaks-3","Whitehorn Drift","boss Whitehorn; avalanche bends"],["frostbell-peaks-4","Bellwalk Pass","switchbacks, bells, the Avalanche Chute (signature)"],["frostbell-peaks-5","The Grandsire Bell","Dusk Lord Old Hoarfrost"]]},
 {"id":5,"name":"Sunken Aurelan","house":None,"palette":{"ground":"#C9B98A","path":"#E9E2D0","accent":"#F2B630","water":"#2E6F7A","fog":"#1F3550"},"identity":"A drowned golden capital: marble causeways half under water, toppled statues, dead lamps, gold leaf turned green. Teal water, gold, white marble.","gimmickFamily":"Tide lanes, ruined lamps, gilded mirrors",
  "maps":[["sunken-aurelan-1","The Drowned Causeway","tide floods the short causeways on even waves (signature)"],["sunken-aurelan-2","Lamplighters' Street","12 lamps to repair; Lampwights try first"],["sunken-aurelan-3","Tollshell Harbour","boss Tollshell"],["sunken-aurelan-4","The Mirror Court","gilded mirrors on turntables (the hero turns them)"],["sunken-aurelan-5","The Lantern Throne","Dusk Lord Castor the Gilded"]]},
 {"id":6,"name":"Starfall Crater","house":"elsmere","palette":{"ground":"#3A2E5A","path":"#9C86D8","accent":"#8A4FE0","crystal":"#C9A2FF","fog":"#1A1438"},"identity":"A violet crater of crystals where a piece of Morrow fell; the Starfall Observatory on the rim; stars visible through thin fog. Spiral, inward-facing maps.","gimmickFamily":"Beam-splitting crystals, chasm rings, falling stars",
  "maps":[["starfall-crater-1","Rim Road","first crystals"],["starfall-crater-2","The Lens Field","a grid of crystals you can rotate with a shrine"],["starfall-crater-3","The Splintered Bowl","village in the middle, 4 rim gates (signature)"],["starfall-crater-4","Carapace Ridge","boss Gloamcarapace"],["starfall-crater-5","The Shepherd's Fold","Dusk Lord the Shepherd; light attracts in phase 3"]]},
 {"id":7,"name":"The Hushlands","house":None,"palette":{"ground":"#2A3458","path":"#6E86C4","accent":"#BFD4FF","water":"#141C3A","fog":"#0E1630"},"identity":"The open fog sea: islands of dark rock, drowned lanterns glowing below, Morrow's eye far beneath. Almost monochrome blue; your light is the only warm colour.","gimmickFamily":"Seeded drifting lanes, fog wells, Morrow's breath",
  "maps":[["hushlands-1","The Drift","endless; lanes drift every wave (signature)"],["hushlands-2","Lantern Graveyard","drowned lanterns you can raise as ruined lamps"],["hushlands-3","Leviathan Shallows","boss Drift Leviathan Calf"],["hushlands-4","The Long Night","endless mode map with all gimmicks rotating"],["hushlands-5","Morrow's Eye","the finale: Morrow, dreaming"]]},
]
json.dump(terrain,open(D+"/terrain.json","w"),indent=1)
json.dump({"version":1,"regions":regions},open(D+"/regions.json","w"),indent=1)
