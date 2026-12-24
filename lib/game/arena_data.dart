// The game's arenas, as JSON (see Arena.toJson / Arena.fromJson in arenas.dart).
//
// To add an arena to the game: build it in the Test Lab's "Arena builder",
// press Export, paste the block it gives you below (it is one `const ...Json
// = r'''...''';`), and add its name to [arenaData] at the bottom. The order
// of [arenaData] is the order the arena loop goes through them.
//
// The arena's "id" must be different from every other arena's.

import 'arena_data_2.dart';

const deskJson = r'''
{
  "id": "desk",
  "name": "The Desk",
  "theme": "desk",
  "width": 2400,
  "height": 1350,
  "wind": 1,
  "p1": {"x":850,"height":0},
  "p2": {"x":1550,"height":0},
  "itemWeights": {},
  "pieces": [
    {"kind":"barrier","x":1200,"width":24,"height":80},
    {"kind":"wall","x":250,"material":"brick"},
    {"kind":"wall","x":2150,"material":"brick"},
    {"kind":"spring","x":120,"width":60},
    {"kind":"spring","x":2280,"width":60},
    {"kind":"fan","x":40,"height":0,"direction":"right","alwaysOn":false,"length":700},
    {"kind":"fan","x":2360,"height":0,"direction":"left","alwaysOn":false,"length":700},
    {"kind":"pit","x":550,"width":150},
    {"kind":"pit","x":1850,"width":150},
    {"kind":"ledge","x":1200,"height":120,"width":120},
    {"kind":"ledge","x":560,"height":150,"width":240},
    {"kind":"ledge","x":1840,"height":150,"width":240},
    {"kind":"ledge","x":300,"height":300,"width":240},
    {"kind":"ledge","x":900,"height":300,"width":240},
    {"kind":"ledge","x":1500,"height":300,"width":240},
    {"kind":"ledge","x":2100,"height":300,"width":240},
    {"kind":"ledge","x":600,"height":450,"width":240},
    {"kind":"ledge","x":1200,"height":450,"width":240},
    {"kind":"ledge","x":1800,"height":450,"width":240},
    {"kind":"ledge","x":900,"height":600,"width":240},
    {"kind":"ledge","x":1500,"height":600,"width":240}
  ]
}
''';

const dungeonJson = r'''
{
  "id": "dungeon",
  "name": "Paper Dungeon",
  "theme": "dungeon",
  "width": 2000,
  "height": 1350,
  "wind": 1,
  "p1": {"x":622,"height":0},
  "p2": {"x":1339,"height":0},
  "itemWeights": {"darts":2,"mine":2},
  "pieces": [
    {"kind":"barrier","x":981,"width":24,"height":80},
    {"kind":"wall","x":321,"material":"brick"},
    {"kind":"wall","x":1752,"material":"brick"},
    {"kind":"liftV","x":130,"from":108,"to":389,"width":192,"speed":179},
    {"kind":"ledge","x":981,"height":120,"width":180},
    {"kind":"ledge","x":592,"height":133,"width":198},
    {"kind":"ledge","x":1402,"height":133,"width":182},
    {"kind":"ledge","x":497,"height":262,"width":242},
    {"kind":"ledge","x":1515,"height":262,"width":259},
    {"kind":"ledge","x":359,"height":389,"width":196},
    {"kind":"ledge","x":739,"height":389,"width":253}
  ]
}
''';

const templeJson = r'''
{
  "id": "temple",
  "name": "Paper Temple",
  "theme": "temple",
  "width": 2200,
  "height": 1800,
  "wind": 1,
  "p1": {"x":909,"height":0},
  "p2": {"x":1509,"height":0},
  "itemWeights": {"jetpack":2.5,"stick":1.3,"bomb":1.3,"darts":1.3},
  "pieces": [
    {"kind":"barrier","x":1209,"width":24,"height":80},
    {"kind":"fan","x":705,"height":0,"direction":"up","alwaysOn":true,"length":210},
    {"kind":"pit","x":2060,"width":150},
    {"kind":"sea","from":0,"to":432},
    {"kind":"liftV","x":377,"from":103,"to":270,"width":231,"speed":140},
    {"kind":"ledge","x":1209,"height":120,"width":180},
    {"kind":"ledge","x":1687,"height":127,"width":489},
    {"kind":"ledge","x":705,"height":270,"width":360},
    {"kind":"ledge","x":1386,"height":270,"width":406},
    {"kind":"ledge","x":1082,"height":418,"width":423},
    {"kind":"ledge","x":1640.5,"height":418,"width":393},
    {"kind":"ledge","x":1386,"height":572,"width":195},
    {"kind":"ledge","x":1831,"height":572,"width":208}
  ]
}
''';

const shipJson = r'''
{
  "id": "ship",
  "name": "Paper Ship",
  "theme": "ship",
  "width": 2800,
  "height": 1100,
  "wind": 1.4,
  "p1": {"x":995,"height":0},
  "p2": {"x":1713,"height":0},
  "itemWeights": {"bomb":2,"saw":0.5},
  "pieces": [
    {"kind":"barrier","x":1354,"width":24,"height":80},
    {"kind":"fan","x":40,"height":0,"direction":"right","alwaysOn":false,"length":700},
    {"kind":"fan","x":2760,"height":0,"direction":"left","alwaysOn":false,"length":700},
    {"kind":"sea","from":318,"to":702},
    {"kind":"sea","from":1998,"to":2417},
    {"kind":"liftH","from":592,"to":428,"height":69,"width":220,"speed":122},
    {"kind":"liftH","from":2112,"to":2304,"height":65,"width":227,"speed":168},
    {"kind":"ledge","x":1354,"height":120,"width":180},
    {"kind":"ledge","x":966,"height":135,"width":183},
    {"kind":"ledge","x":1756,"height":135,"width":193},
    {"kind":"ledge","x":1164,"height":281,"width":237},
    {"kind":"ledge","x":1629,"height":281,"width":186},
    {"kind":"ledge","x":880,"height":431,"width":236},
    {"kind":"ledge","x":1831.3,"height":431,"width":243.5}
  ]
}
''';

const volcanoJson = r'''
{
  "id": "volcano",
  "name": "Paper Volcano",
  "theme": "volcano",
  "width": 2800,
  "height": 1350,
  "wind": 1,
  "p1": {"x":843,"height":0},
  "p2": {"x":1593,"height":0},
  "itemWeights": {"gasCan":2},
  "pieces": [
    {"kind":"barrier","x":1218,"width":24,"height":80},
    {"kind":"lava","from":0,"to":461},
    {"kind":"lava","from":1985,"to":2477},
    {"kind":"liftH","from":2097,"to":2365,"height":61,"width":224,"speed":120},
    {"kind":"liftV","x":367,"from":100,"to":293,"width":186,"speed":165},
    {"kind":"ledge","x":1218,"height":120,"width":180},
    {"kind":"ledge","x":731,"height":136,"width":256},
    {"kind":"ledge","x":1700,"height":136,"width":248},
    {"kind":"ledge","x":778.3,"height":293,"width":552.5},
    {"kind":"ledge","x":1187,"height":436,"width":181},
    {"kind":"ledge","x":1365,"height":584,"width":244}
  ]
}
''';

const volcano2Json = r'''
{
  "id": "volcano2",
  "name": "Paper Volcano II",
  "theme": "volcano",
  "width": 2800,
  "height": 1350,
  "wind": 1,
  "p1": {"x":1300,"height":0},
  "p2": {"x":1905,"height":0},
  "itemWeights": {"gasCan":2},
  "pieces": [
    {"kind":"barrier","x":1603,"width":24,"height":80},
    {"kind":"fan","x":2149,"height":0,"direction":"up","alwaysOn":true,"length":547},
    {"kind":"pit","x":1068,"width":130},
    {"kind":"pit","x":2149,"width":130},
    {"kind":"lava","from":337,"to":783},
    {"kind":"lava","from":2405,"to":2800},
    {"kind":"liftH","from":674,"to":446,"height":48,"width":218,"speed":120},
    {"kind":"liftV","x":2475,"from":90,"to":607,"width":208,"speed":130},
    {"kind":"ledge","x":1603,"height":120,"width":180},
    {"kind":"ledge","x":128,"height":147,"width":256},
    {"kind":"ledge","x":1099.3,"height":147,"width":530.5},
    {"kind":"ledge","x":123.5,"height":307,"width":247},
    {"kind":"ledge","x":1350,"height":307,"width":229},
    {"kind":"ledge","x":128.5,"height":450,"width":257},
    {"kind":"ledge","x":1514.5,"height":450,"width":385},
    {"kind":"ledge","x":1295,"height":607,"width":205},
    {"kind":"ledge","x":2149,"height":607,"width":360}
  ]
}
''';

/// Every arena in the game, in the arena loop's order.
// test 001 (made in the arena builder; its id was "new", the builder's id for a new arena, so it is "test001" here).
const test001Json = r'''
{
  "id": "test001",
  "name": "test 001",
  "theme": "desk",
  "width": 2400,
  "height": 1350,
  "wind": 1,
  "p1": {"x":880,"height":0},
  "p2": {"x":1680,"height":0},
  "itemWeights": {},
  "pieces": [
    {"kind":"floor","x":690,"height":840,"material":"cement"},
    {"kind":"floor","x":1560,"height":840,"material":"cement"},
    {"kind":"floor","x":900,"height":710,"material":"brick"},
    {"kind":"floor","x":1350,"height":710,"material":"brick"},
    {"kind":"missile","x":690,"height":840},
    {"kind":"spring","x":1770,"width":60},
    {"kind":"spring","x":420,"width":60},
    {"kind":"liftV","x":1950,"from":70,"to":1160,"width":200,"speed":150},
    {"kind":"liftV","x":270,"from":90,"to":1150,"width":200,"speed":150},
    {"kind":"liftH","from":270,"to":2110,"height":1060,"width":200,"speed":150},
    {"kind":"liftV","x":480,"from":650,"to":960,"width":200,"speed":150},
    {"kind":"liftH","from":410,"to":810,"height":340,"width":200,"speed":150},
    {"kind":"liftH","from":1780,"to":2180,"height":720,"width":200,"speed":150},
    {"kind":"liftV","x":2230,"from":330,"to":640,"width":200,"speed":150},
    {"kind":"ledge","x":1150,"height":190,"width":320},
    {"kind":"ledge","x":1150,"height":340,"width":240},
    {"kind":"ledge","x":1030,"height":460,"width":180},
    {"kind":"ledge","x":1150,"height":600,"width":180},
    {"kind":"ledge","x":610,"height":490,"width":320},
    {"kind":"ledge","x":1080,"height":1020,"width":320},
    {"kind":"ledge","x":1460,"height":520,"width":320},
    {"kind":"ledge","x":1990,"height":890,"width":320},
    {"kind":"ledge","x":340,"height":930,"width":320}
  ]
}
''';

const treeHouseJson = r'''
{
  "id": "treehouse",
  "name": "Tree House",
  "theme": "desk",
  "width": 2400,
  "height": 1350,
  "wind": 1,
  "p1": {"x":340,"height":0},
  "p2": {"x":1550,"height":0},
  "itemWeights": {},
  "pieces": [
    {"kind":"floor","x":1050,"height":810,"material":"cement"},
    {"kind":"tree","x":2010,"flip":false},
    {"kind":"airstrike","x":1060,"height":810},
    {"kind":"spring","x":70,"width":60,"base":0},
    {"kind":"ledge","x":490,"height":260,"width":320},
    {"kind":"ledge","x":1550,"height":240,"width":320},
    {"kind":"ledge","x":760,"height":420,"width":320},
    {"kind":"ledge","x":1220,"height":380,"width":320},
    {"kind":"ledge","x":790,"height":150,"width":180},
    {"kind":"ledge","x":1170,"height":150,"width":180},
    {"kind":"ledge","x":160,"height":1010,"width":320},
    {"kind":"ledge","x":160,"height":810,"width":320},
    {"kind":"ledge","x":400,"height":620,"width":180},
    {"kind":"ledge","x":270,"height":430,"width":180}
  ]
}
''';

const mallJson = r'''
{
  "id": "mall",
  "name": "Mall of Origmi",
  "theme": "desk",
  "width": 2400,
  "height": 1350,
  "wind": 1,
  "p1": {"x":1090,"height":0},
  "p2": {"x":1550,"height":0},
  "itemWeights": {},
  "pieces": [
    {"kind":"barrier","x":1360,"width":24,"height":80},
    {"kind":"floor","x":310,"height":1040,"material":"cement"},
    {"kind":"floor","x":2250,"height":200,"material":"paper"},
    {"kind":"floor","x":2010,"height":200,"material":"paper"},
    {"kind":"floor","x":1770,"height":200,"material":"paper"},
    {"kind":"floor","x":1990,"height":410,"material":"paper"},
    {"kind":"floor","x":1100,"height":440,"material":"paper"},
    {"kind":"floor","x":680,"height":260,"material":"paper"},
    {"kind":"spikes","x":670,"base":0},
    {"kind":"quadcopter","x":310,"height":1040},
    {"kind":"spring","x":50,"width":60,"base":0},
    {"kind":"spring","x":550,"width":60,"base":0},
    {"kind":"sea","from":1630,"to":2400},
    {"kind":"liftH","from":700,"to":1620,"height":390,"width":200,"speed":150},
    {"kind":"liftH","from":700,"to":1100,"height":330,"width":200,"speed":150},
    {"kind":"liftH","from":1230,"to":1440,"height":330,"width":200,"speed":150},
    {"kind":"liftH","from":1610,"to":2200,"height":330,"width":200,"speed":150},
    {"kind":"liftV","x":950,"from":500,"to":1080,"width":200,"speed":150},
    {"kind":"liftH","from":1230,"to":1840,"height":500,"width":200,"speed":150},
    {"kind":"liftV","x":790,"from":880,"to":1080,"width":200,"speed":150},
    {"kind":"liftH","from":570,"to":1930,"height":950,"width":200,"speed":150},
    {"kind":"ledge","x":310,"height":180,"width":320},
    {"kind":"ledge","x":310,"height":350,"width":320},
    {"kind":"ledge","x":310,"height":510,"width":320},
    {"kind":"ledge","x":310,"height":680,"width":320},
    {"kind":"ledge","x":300,"height":860,"width":240},
    {"kind":"ledge","x":1080,"height":700,"width":180},
    {"kind":"ledge","x":1400,"height":810,"width":180},
    {"kind":"ledge","x":1640,"height":650,"width":180},
    {"kind":"ledge","x":1890,"height":820,"width":180},
    {"kind":"ledge","x":2120,"height":660,"width":180},
    {"kind":"ledge","x":2160,"height":960,"width":180},
    {"kind":"ledge","x":2200,"height":500,"width":180},
    {"kind":"ledge","x":890,"height":170,"width":180},
    {"kind":"ledge","x":1220,"height":170,"width":180},
    {"kind":"ledge","x":1500,"height":170,"width":180},
    {"kind":"ledge","x":630,"height":680,"width":320}
  ]
}
''';

// Task 8.7: a missile and a quadcopter station (Task 10.5: one station per arena; the quadcopter stayed).
const harbourJson = r'''
{
  "id": "harbour",
  "name": "Paper Harbour",
  "theme": "ship",
  "width": 2400,
  "height": 1350,
  "wind": 1,
  "p1": {"x":850,"height":0},
  "p2": {"x":1650,"height":0},
  "itemWeights": {"bomb":0.7},
  "pieces": [
    {"kind":"wall","x":120,"base":0,"material":"brick"},
    {"kind":"wall","x":2330,"base":0,"material":"cement"},
    {"kind":"wall","x":660,"base":0,"material":"paper"},
    {"kind":"floor","x":2050,"height":150,"material":"brick"},
    {"kind":"floor","x":700,"height":600,"material":"brick"},
    {"kind":"quadcopter","x":2050,"height":150},
    {"kind":"spring","x":2200,"width":60,"base":0},
    {"kind":"pit","x":1250,"width":130},
    {"kind":"ledge","x":1000,"height":150,"width":240},
    {"kind":"ledge","x":1500,"height":150,"width":240},
    {"kind":"ledge","x":750,"height":300,"width":240},
    {"kind":"ledge","x":1250,"height":300,"width":240},
    {"kind":"ledge","x":1750,"height":300,"width":200},
    {"kind":"ledge","x":560,"height":450,"width":240},
    {"kind":"ledge","x":1000,"height":450,"width":240},
    {"kind":"ledge","x":1500,"height":450,"width":240},
    {"kind":"ledge","x":1900,"height":450,"width":200},
    {"kind":"ledge","x":1250,"height":600,"width":320}
  ]
}
''';

// Task 8.7: a quadcopter and a launcher station (Task 10.4: now an air strike station; Task 10.5: one station per
// arena, the air strike stayed).
const jadeStepsJson = r'''
{
  "id": "jadesteps",
  "name": "Jade Steps",
  "theme": "temple",
  "width": 2400,
  "height": 1350,
  "wind": 1,
  "p1": {"x":850,"height":0},
  "p2": {"x":1500,"height":0},
  "itemWeights": {"bomb":0.7},
  "pieces": [
    {"kind":"wall","x":150,"base":0,"material":"brick"},
    {"kind":"wall","x":300,"base":0,"material":"paper"},
    {"kind":"floor","x":580,"height":150,"material":"brick"},
    {"kind":"floor","x":1740,"height":150,"material":"cement"},
    {"kind":"tree","x":2200,"flip":false},
    {"kind":"airstrike","x":1740,"height":150},
    {"kind":"pit","x":1200,"width":130},
    {"kind":"ledge","x":1750,"height":300,"width":200},
    {"kind":"ledge","x":550,"height":300,"width":200},
    {"kind":"ledge","x":920,"height":300,"width":240},
    {"kind":"ledge","x":760,"height":450,"width":200},
    {"kind":"ledge","x":1480,"height":450,"width":240},
    {"kind":"ledge","x":1900,"height":450,"width":200},
    {"kind":"ledge","x":950,"height":550,"width":240},
    {"kind":"ledge","x":1870,"height":600,"width":240}
  ]
}
''';

// Task 8.7: a launcher and a missile station (Task 10.4: the launcher became an air strike station, and the missile
// station moved from x 1950 to 1300, as far from both starts; the lift's lowest stop went from 100 to 160 px to clear
// its booth and the missiles it launches. Task 10.5: one station per arena, the missile stayed. Task 10.11: its pits
// moved 15 px out, 450 -> 435 and 2250 -> 2265, so walking off the ledges beside them lands with room to spare now
// that a foot on the tacks is a KO).
const keepJson = r'''
{
  "id": "keep",
  "name": "Paper Keep",
  "theme": "dungeon",
  "width": 2600,
  "height": 1350,
  "wind": 1,
  "p1": {"x":900,"height":0},
  "p2": {"x":1700,"height":0},
  "itemWeights": {"bomb":0.7},
  "pieces": [
    {"kind":"wall","x":150,"base":0,"material":"brick"},
    {"kind":"wall","x":700,"base":0,"material":"paper"},
    {"kind":"floor","x":1150,"height":150,"material":"cement"},
    {"kind":"missile","x":1300,"height":0},
    {"kind":"fan","x":2560,"height":0,"direction":"left","alwaysOn":false,"length":600},
    {"kind":"pit","x":435,"width":130},
    {"kind":"pit","x":2265,"width":130},
    {"kind":"liftV","x":1400,"from":160,"to":600,"width":200,"speed":120},
    {"kind":"ledge","x":1650,"height":150,"width":200},
    {"kind":"ledge","x":850,"height":300,"width":240},
    {"kind":"ledge","x":1630,"height":300,"width":240},
    {"kind":"ledge","x":2020,"height":300,"width":240},
    {"kind":"ledge","x":680,"height":450,"width":240},
    {"kind":"ledge","x":1150,"height":450,"width":240},
    {"kind":"ledge","x":1800,"height":450,"width":240},
    {"kind":"ledge","x":850,"height":600,"width":240},
    {"kind":"ledge","x":1980,"height":600,"width":240}
  ]
}
''';

// Task 11.0: five country arenas, each with its own theme and landmark sky (folded_country_skies.dart).

// Japan: a climb up castle roofs (Himeji). Paper sliding doors at the sides, a spring and a lift, one spike pit.
const heronKeepJson = r'''
{
  "id": "heronkeep",
  "name": "White Heron Keep",
  "theme": "japan",
  "width": 2200,
  "height": 1700,
  "wind": 1,
  "p1": {"x":700,"height":0},
  "p2": {"x":1500,"height":0},
  "itemWeights": {"stick":1.4,"darts":1.4},
  "pieces": [
    {"kind":"wall","x":70,"base":0,"material":"paper"},
    {"kind":"wall","x":2130,"base":0,"material":"paper"},
    {"kind":"pit","x":1100,"width":130},
    {"kind":"spring","x":420,"width":60,"base":0},
    {"kind":"liftV","x":1840,"from":290,"to":600,"width":200,"speed":140},
    {"kind":"ledge","x":1100,"height":150,"width":520},
    {"kind":"ledge","x":600,"height":300,"width":400},
    {"kind":"ledge","x":1560,"height":290,"width":380},
    {"kind":"ledge","x":1060,"height":440,"width":360},
    {"kind":"ledge","x":680,"height":590,"width":300},
    {"kind":"ledge","x":1470,"height":600,"width":300},
    {"kind":"ledge","x":1100,"height":740,"width":300},
    {"kind":"ledge","x":850,"height":890,"width":220},
    {"kind":"ledge","x":1410,"height":880,"width":220},
    {"kind":"ledge","x":1120,"height":1030,"width":200},
    {"kind":"ledge","x":880,"height":1180,"width":180},
    {"kind":"ledge","x":1350,"height":1180,"width":180}
  ]
}
''';

// Egypt: a stepped pyramid of floor blocks, off centre, with ledges over the top and an open side; two tomb pits.
const sphinxJson = r'''
{
  "id": "sphinx",
  "name": "Sphinx's Shadow",
  "theme": "egypt",
  "width": 2600,
  "height": 1350,
  "wind": 1,
  "p1": {"x":700,"height":0},
  "p2": {"x":1900,"height":0},
  "itemWeights": {"mine":1.4},
  "pieces": [
    {"kind":"floor","x":1060,"height":150,"material":"brick"},
    {"kind":"floor","x":1300,"height":150,"material":"cement"},
    {"kind":"floor","x":1540,"height":150,"material":"brick"},
    {"kind":"floor","x":1110,"height":300,"material":"cement"},
    {"kind":"floor","x":1490,"height":300,"material":"cement"},
    {"kind":"floor","x":1300,"height":450,"material":"cement"},
    {"kind":"airstrike","x":1300,"height":450},
    {"kind":"pit","x":370,"width":130},
    {"kind":"pit","x":2230,"width":130},
    {"kind":"ledge","x":670,"height":150,"width":240},
    {"kind":"ledge","x":710,"height":300,"width":280},
    {"kind":"ledge","x":670,"height":450,"width":300},
    {"kind":"ledge","x":860,"height":600,"width":300},
    {"kind":"ledge","x":1930,"height":150,"width":240},
    {"kind":"ledge","x":1890,"height":300,"width":280},
    {"kind":"ledge","x":1930,"height":450,"width":300},
    {"kind":"ledge","x":1740,"height":600,"width":300}
  ]
}
''';

// Brazil: two hills of different heights with the bay between them, a slow cable car high over it and a low bridge.
const carnivalJson = r'''
{
  "id": "carnival",
  "name": "Carnival Peak",
  "theme": "brazil",
  "width": 2800,
  "height": 1350,
  "wind": 1,
  "p1": {"x":600,"height":0},
  "p2": {"x":2200,"height":0},
  "itemWeights": {"jetpack":1.5},
  "pieces": [
    {"kind":"sea","from":1200,"to":1600},
    {"kind":"tree","x":320,"flip":true},
    {"kind":"spring","x":1850,"width":60,"base":0},
    {"kind":"liftH","from":950,"to":1850,"height":640,"width":200,"speed":120},
    {"kind":"ledge","x":1400,"height":120,"width":520},
    {"kind":"ledge","x":800,"height":300,"width":280},
    {"kind":"ledge","x":760,"height":450,"width":280},
    {"kind":"ledge","x":900,"height":600,"width":260},
    {"kind":"ledge","x":2380,"height":150,"width":320},
    {"kind":"ledge","x":2620,"height":300,"width":360},
    {"kind":"ledge","x":2300,"height":450,"width":300},
    {"kind":"ledge","x":2150,"height":600,"width":300},
    {"kind":"ledge","x":2450,"height":750,"width":400}
  ]
}
''';

// The UK: a clock tower (a tall lift with ledges on alternate sides), brick walls, the river at the far right, and
// a dock pit by the left start; one quadcopter station in the open middle.
const chimesJson = r'''
{
  "id": "chimes",
  "name": "Midnight Chimes",
  "theme": "uk",
  "width": 2400,
  "height": 1500,
  "wind": 1,
  "p1": {"x":1250,"height":0},
  "p2": {"x":1950,"height":0},
  "itemWeights": {"bomb":1.4},
  "pieces": [
    {"kind":"sea","from":2150,"to":2400},
    {"kind":"pit","x":980,"width":130},
    {"kind":"wall","x":800,"base":0,"material":"brick"},
    {"kind":"wall","x":2330,"base":0,"material":"brick"},
    {"kind":"quadcopter","x":1600,"height":450},
    {"kind":"liftV","x":150,"from":150,"to":600,"width":200,"speed":200},
    {"kind":"ledge","x":420,"height":150,"width":260},
    {"kind":"ledge","x":620,"height":300,"width":260},
    {"kind":"ledge","x":420,"height":450,"width":260},
    {"kind":"ledge","x":620,"height":600,"width":260},
    {"kind":"ledge","x":1600,"height":150,"width":300},
    {"kind":"ledge","x":1330,"height":300,"width":240},
    {"kind":"ledge","x":1870,"height":300,"width":240},
    {"kind":"ledge","x":1600,"height":450,"width":260},
    {"kind":"ledge","x":900,"height":450,"width":360}
  ]
}
''';

// Romania: uneven ruins: jumpy ledges, a bare rock of floor blocks with a spike wall on top, brick walls, an updraft.
const draculaJson = r'''
{
  "id": "dracula",
  "name": "Dracula's Doorstep",
  "theme": "romania",
  "width": 2400,
  "height": 1600,
  "wind": 1,
  "p1": {"x":870,"height":0},
  "p2": {"x":1770,"height":0},
  "itemWeights": {"gasCan":1.5},
  "pieces": [
    {"kind":"floor","x":1030,"height":150,"material":"cement"},
    {"kind":"floor","x":1610,"height":150,"material":"cement"},
    {"kind":"spikes","x":1320,"base":440},
    {"kind":"fan","x":420,"height":0,"direction":"up","alwaysOn":false,"length":380},
    {"kind":"wall","x":2360,"base":0,"material":"brick"},
    {"kind":"ledge","x":130,"height":150,"width":260},
    {"kind":"ledge","x":650,"height":160,"width":180},
    {"kind":"ledge","x":130,"height":320,"width":260},
    {"kind":"ledge","x":680,"height":310,"width":240},
    {"kind":"ledge","x":130,"height":480,"width":260},
    {"kind":"ledge","x":680,"height":470,"width":240},
    {"kind":"ledge","x":1055,"height":300,"width":220},
    {"kind":"ledge","x":1585,"height":300,"width":220},
    {"kind":"ledge","x":1320,"height":440,"width":500},
    {"kind":"ledge","x":1990,"height":160,"width":200},
    {"kind":"ledge","x":2000,"height":310,"width":260},
    {"kind":"ledge","x":1840,"height":460,"width":260},
    {"kind":"ledge","x":2270,"height":480,"width":260}
  ]
}
''';

const dragonwallJson = r'''
{
  "id": "dragonwall",
  "name": "Dragon Wall",
  "theme": "china",
  "width": 2800,
  "height": 1350,
  "wind": 1,
  "p1": {"x":900,"height":0},
  "p2": {"x":1900,"height":0},
  "itemWeights": {"darts":1.4},
  "pieces": [
    {"kind":"missile","x":1400,"height":0},
    {"kind":"barrier","x":1250,"width":24,"height":110},
    {"kind":"barrier","x":1550,"width":24,"height":110},
    {"kind":"floor","x":1120,"height":450,"material":"cement"},
    {"kind":"floor","x":1680,"height":450,"material":"cement"},
    {"kind":"ledge","x":1400,"height":300,"width":360},
    {"kind":"ledge","x":110,"height":150,"width":220},
    {"kind":"ledge","x":2690,"height":150,"width":220},
    {"kind":"ledge","x":640,"height":300,"width":720},
    {"kind":"ledge","x":2160,"height":300,"width":720},
    {"kind":"ledge","x":640,"height":450,"width":240},
    {"kind":"ledge","x":2160,"height":450,"width":240}
  ]
}
''';

const marblemoonJson = r'''
{
  "id": "marblemoon",
  "name": "Marble Moon",
  "theme": "india",
  "width": 2400,
  "height": 1400,
  "wind": 1,
  "p1": {"x":700,"height":0},
  "p2": {"x":1700,"height":0},
  "itemWeights": {"gasCan":1.5},
  "pieces": [
    {"kind":"sea","from":320,"to":480},
    {"kind":"sea","from":1130,"to":1270},
    {"kind":"sea","from":1920,"to":2080},
    {"kind":"fan","x":900,"height":0,"direction":"up","alwaysOn":false,"length":420},
    {"kind":"fan","x":1500,"height":0,"direction":"up","alwaysOn":false,"length":420},
    {"kind":"ledge","x":400,"height":150,"width":300},
    {"kind":"ledge","x":1200,"height":150,"width":300},
    {"kind":"ledge","x":2000,"height":150,"width":300},
    {"kind":"ledge","x":120,"height":300,"width":240},
    {"kind":"ledge","x":650,"height":300,"width":220},
    {"kind":"ledge","x":1200,"height":300,"width":200},
    {"kind":"ledge","x":1750,"height":300,"width":220},
    {"kind":"ledge","x":2280,"height":300,"width":240},
    {"kind":"ledge","x":650,"height":450,"width":200},
    {"kind":"ledge","x":1200,"height":450,"width":300},
    {"kind":"ledge","x":1750,"height":450,"width":200}
  ]
}
''';

const ironlaceJson = r'''
{
  "id": "ironlace",
  "name": "Iron Lace",
  "theme": "france",
  "width": 2200,
  "height": 1500,
  "wind": 1,
  "p1": {"x":600,"height":0},
  "p2": {"x":1600,"height":0},
  "itemWeights": {"stick":0.7},
  "pieces": [
    {"kind":"wall","x":70,"base":0,"material":"paper"},
    {"kind":"wall","x":2130,"base":0,"material":"paper"},
    {"kind":"liftH","from":800,"to":1400,"height":300,"width":200,"speed":190},
    {"kind":"liftH","from":900,"to":1300,"height":600,"width":200,"speed":180},
    {"kind":"ledge","x":450,"height":150,"width":300},
    {"kind":"ledge","x":560,"height":300,"width":260},
    {"kind":"ledge","x":660,"height":450,"width":240},
    {"kind":"ledge","x":680,"height":600,"width":200},
    {"kind":"ledge","x":1750,"height":150,"width":300},
    {"kind":"ledge","x":1640,"height":300,"width":260},
    {"kind":"ledge","x":1540,"height":450,"width":240},
    {"kind":"ledge","x":1520,"height":600,"width":200},
    {"kind":"ledge","x":1100,"height":750,"width":600},
    {"kind":"ledge","x":1100,"height":900,"width":400},
    {"kind":"ledge","x":1100,"height":1050,"width":220}
  ]
}
''';

const gladiatorJson = r'''
{
  "id": "gladiator",
  "name": "Gladiator's Ring",
  "theme": "italy",
  "width": 2600,
  "height": 1300,
  "wind": 1,
  "p1": {"x":650,"height":0},
  "p2": {"x":1950,"height":0},
  "itemWeights": {"saw":1.4,"stick":1.4},
  "pieces": [
    {"kind":"wall","x":70,"base":0,"material":"brick"},
    {"kind":"wall","x":2530,"base":0,"material":"brick"},
    {"kind":"pit","x":1000,"width":130},
    {"kind":"pit","x":1600,"width":130},
    {"kind":"barrier","x":1300,"width":24,"height":70},
    {"kind":"ledge","x":400,"height":150,"width":260},
    {"kind":"ledge","x":130,"height":300,"width":260},
    {"kind":"ledge","x":400,"height":450,"width":260},
    {"kind":"ledge","x":130,"height":600,"width":260},
    {"kind":"ledge","x":2200,"height":150,"width":260},
    {"kind":"ledge","x":2470,"height":300,"width":260},
    {"kind":"ledge","x":2200,"height":450,"width":260},
    {"kind":"ledge","x":2470,"height":600,"width":260}
  ]
}
''';

const libertyJson = r'''
{
  "id": "liberty",
  "name": "Liberty Harbour",
  "theme": "us",
  "width": 2600,
  "height": 1400,
  "wind": 1,
  "p1": {"x":480,"height":0},
  "p2": {"x":1300,"height":0},
  "itemWeights": {"bomb":1.4},
  "pieces": [
    {"kind":"sea","from":700,"to":1050},
    {"kind":"sea","from":1550,"to":1900},
    {"kind":"wall","x":70,"base":0,"material":"brick"},
    {"kind":"wall","x":2070,"base":0,"material":"brick"},
    {"kind":"liftH","from":1660,"to":1790,"height":66,"width":220,"speed":120},
    {"kind":"ledge","x":875,"height":150,"width":480},
    {"kind":"ledge","x":380,"height":150,"width":220},
    {"kind":"ledge","x":560,"height":300,"width":220},
    {"kind":"ledge","x":2350,"height":150,"width":220},
    {"kind":"ledge","x":2480,"height":300,"width":240},
    {"kind":"ledge","x":1300,"height":300,"width":300},
    {"kind":"ledge","x":1300,"height":450,"width":240},
    {"kind":"ledge","x":2160,"height":450,"width":240}
  ]
}
''';

const coathangerJson = r'''
{
  "id": "coathanger",
  "name": "Coathanger Bay",
  "theme": "australia",
  "width": 2800,
  "height": 1500,
  "wind": 1,
  "p1": {"x":1000,"height":0},
  "p2": {"x":1800,"height":0},
  "itemWeights": {"jetpack":1.5},
  "pieces": [
    {"kind":"sea","from":300,"to":700},
    {"kind":"sea","from":2100,"to":2500},
    {"kind":"quadcopter","x":1400,"height":300},
    {"kind":"liftH","from":2210,"to":2390,"height":66,"width":220,"speed":120},
    {"kind":"ledge","x":1400,"height":300,"width":240},
    {"kind":"ledge","x":500,"height":150,"width":480},
    {"kind":"ledge","x":1020,"height":150,"width":240},
    {"kind":"ledge","x":870,"height":300,"width":240},
    {"kind":"ledge","x":1020,"height":450,"width":240},
    {"kind":"ledge","x":670,"height":600,"width":1000},
    {"kind":"ledge","x":1800,"height":150,"width":240},
    {"kind":"ledge","x":1920,"height":300,"width":200},
    {"kind":"ledge","x":1800,"height":450,"width":240},
    {"kind":"ledge","x":2150,"height":600,"width":1000}
  ]
}
''';

const heroeshillJson = r'''
{
  "id": "heroeshill",
  "name": "Hilltop of Heroes",
  "theme": "greece",
  "width": 2400,
  "height": 1600,
  "wind": 1,
  "p1": {"x":650,"height":0},
  "p2": {"x":1800,"height":0},
  "itemWeights": {"stick":0.7},
  "pieces": [
    {"kind":"floor","x":960,"height":150,"material":"cement"},
    {"kind":"floor","x":1200,"height":150,"material":"cement"},
    {"kind":"floor","x":1440,"height":150,"material":"cement"},
    {"kind":"floor","x":1010,"height":300,"material":"cement"},
    {"kind":"floor","x":1390,"height":300,"material":"cement"},
    {"kind":"floor","x":1200,"height":450,"material":"cement"},
    {"kind":"fan","x":420,"height":0,"direction":"up","alwaysOn":false,"length":430},
    {"kind":"ledge","x":1200,"height":600,"width":500},
    {"kind":"ledge","x":140,"height":150,"width":280},
    {"kind":"ledge","x":140,"height":300,"width":280},
    {"kind":"ledge","x":140,"height":450,"width":280},
    {"kind":"ledge","x":660,"height":300,"width":180},
    {"kind":"ledge","x":780,"height":450,"width":240},
    {"kind":"ledge","x":1950,"height":150,"width":240},
    {"kind":"ledge","x":2100,"height":300,"width":240},
    {"kind":"ledge","x":1620,"height":450,"width":240}
  ]
}
''';

const serpentstepsJson = r'''
{
  "id": "serpentsteps",
  "name": "Serpent Steps",
  "theme": "mexico",
  "width": 2600,
  "height": 1500,
  "wind": 1,
  "p1": {"x":500,"height":0},
  "p2": {"x":2100,"height":0},
  "itemWeights": {"mine":1.4},
  "pieces": [
    {"kind":"missile","x":1300,"height":450},
    {"kind":"pit","x":800,"width":130},
    {"kind":"pit","x":1800,"width":130},
    {"kind":"ledge","x":1300,"height":150,"width":600},
    {"kind":"ledge","x":1300,"height":300,"width":440},
    {"kind":"ledge","x":1300,"height":450,"width":280},
    {"kind":"ledge","x":130,"height":150,"width":260},
    {"kind":"ledge","x":330,"height":300,"width":260},
    {"kind":"ledge","x":130,"height":450,"width":260},
    {"kind":"ledge","x":2470,"height":150,"width":260},
    {"kind":"ledge","x":2270,"height":300,"width":260},
    {"kind":"ledge","x":2470,"height":450,"width":260}
  ]
}
''';

const cloudcityJson = r'''
{
  "id": "cloudcity",
  "name": "Cloud City",
  "theme": "peru",
  "width": 2400,
  "height": 1700,
  "wind": 1,
  "p1": {"x":700,"height":0},
  "p2": {"x":1700,"height":0},
  "itemWeights": {"jetpack":1.5},
  "pieces": [
    {"kind":"pit","x":430,"width":80},
    {"kind":"pit","x":1970,"width":80},
    {"kind":"quadcopter","x":1200,"height":300},
    {"kind":"liftV","x":960,"from":380,"to":620,"width":180,"speed":150},
    {"kind":"liftV","x":1440,"from":380,"to":620,"width":180,"speed":150},
    {"kind":"ledge","x":150,"height":150,"width":300},
    {"kind":"ledge","x":140,"height":300,"width":280},
    {"kind":"ledge","x":110,"height":450,"width":220},
    {"kind":"ledge","x":2250,"height":150,"width":300},
    {"kind":"ledge","x":2260,"height":300,"width":280},
    {"kind":"ledge","x":2290,"height":450,"width":220},
    {"kind":"ledge","x":1200,"height":150,"width":300},
    {"kind":"ledge","x":1200,"height":300,"width":240},
    {"kind":"ledge","x":680,"height":600,"width":240},
    {"kind":"ledge","x":1720,"height":600,"width":240},
    {"kind":"ledge","x":700,"height":150,"width":200},
    {"kind":"ledge","x":700,"height":300,"width":200},
    {"kind":"ledge","x":700,"height":450,"width":200},
    {"kind":"ledge","x":1700,"height":150,"width":200},
    {"kind":"ledge","x":1700,"height":300,"width":200},
    {"kind":"ledge","x":1700,"height":450,"width":200}
  ]
}
''';

const candydomesJson = r'''
{
  "id": "candydomes",
  "name": "Candy Domes",
  "theme": "russia",
  "width": 2400,
  "height": 1400,
  "wind": 1,
  "p1": {"x":800,"height":0},
  "p2": {"x":1600,"height":0},
  "itemWeights": {"bomb":1.4,"darts":0.7},
  "pieces": [
    {"kind":"wall","x":70,"base":0,"material":"paper"},
    {"kind":"wall","x":2330,"base":0,"material":"paper"},
    {"kind":"spring","x":1200,"width":60,"base":0},
    {"kind":"ledge","x":500,"height":150,"width":320},
    {"kind":"ledge","x":500,"height":300,"width":220},
    {"kind":"ledge","x":500,"height":450,"width":180},
    {"kind":"ledge","x":1200,"height":300,"width":360},
    {"kind":"ledge","x":1200,"height":450,"width":240},
    {"kind":"ledge","x":1200,"height":600,"width":180},
    {"kind":"ledge","x":1900,"height":150,"width":320},
    {"kind":"ledge","x":1900,"height":300,"width":220},
    {"kind":"ledge","x":1900,"height":450,"width":180}
  ]
}
''';

const bosphorusJson = r'''
{
  "id": "bosphorus",
  "name": "Bosphorus Watch",
  "theme": "turkey",
  "width": 2600,
  "height": 1400,
  "wind": 1,
  "p1": {"x":800,"height":0},
  "p2": {"x":1950,"height":0},
  "itemWeights": {"darts":1.4},
  "pieces": [
    {"kind":"sea","from":2250,"to":2600},
    {"kind":"pit","x":400,"width":130},
    {"kind":"ledge","x":120,"height":150,"width":240},
    {"kind":"ledge","x":120,"height":300,"width":240},
    {"kind":"ledge","x":120,"height":450,"width":240},
    {"kind":"ledge","x":120,"height":600,"width":240},
    {"kind":"ledge","x":120,"height":750,"width":240},
    {"kind":"ledge","x":760,"height":150,"width":220},
    {"kind":"ledge","x":1000,"height":270,"width":220},
    {"kind":"ledge","x":1240,"height":180,"width":220},
    {"kind":"ledge","x":1480,"height":300,"width":220},
    {"kind":"ledge","x":1720,"height":150,"width":220},
    {"kind":"ledge","x":1960,"height":270,"width":220},
    {"kind":"ledge","x":880,"height":420,"width":220},
    {"kind":"ledge","x":1360,"height":450,"width":240},
    {"kind":"ledge","x":1840,"height":420,"width":220}
  ]
}
''';

const thundergateJson = r'''
{
  "id": "thundergate",
  "name": "Thunder Gate",
  "theme": "germany",
  "width": 2400,
  "height": 1350,
  "wind": 1,
  "p1": {"x":650,"height":0},
  "p2": {"x":1750,"height":0},
  "itemWeights": {"saw":1.4},
  "pieces": [
    {"kind":"wall","x":450,"base":0,"material":"brick"},
    {"kind":"wall","x":1950,"base":0,"material":"brick"},
    {"kind":"barrier","x":920,"width":30,"height":90},
    {"kind":"barrier","x":1080,"width":30,"height":90},
    {"kind":"barrier","x":1320,"width":30,"height":90},
    {"kind":"barrier","x":1480,"width":30,"height":90},
    {"kind":"fan","x":40,"height":0,"direction":"right","alwaysOn":false,"length":200},
    {"kind":"fan","x":2360,"height":0,"direction":"left","alwaysOn":false,"length":200},
    {"kind":"ledge","x":730,"height":150,"width":240},
    {"kind":"ledge","x":1670,"height":150,"width":240},
    {"kind":"ledge","x":1200,"height":300,"width":760},
    {"kind":"ledge","x":760,"height":450,"width":200},
    {"kind":"ledge","x":1640,"height":450,"width":200},
    {"kind":"ledge","x":1200,"height":450,"width":300},
    {"kind":"ledge","x":345,"height":150,"width":180},
    {"kind":"ledge","x":300,"height":300,"width":200},
    {"kind":"ledge","x":430,"height":450,"width":180},
    {"kind":"ledge","x":2055,"height":150,"width":180},
    {"kind":"ledge","x":2100,"height":300,"width":200},
    {"kind":"ledge","x":1970,"height":450,"width":180}
  ]
}
''';

const echoesJson = r'''
{
  "id": "echoes",
  "name": "Palace of Echoes",
  "theme": "spain",
  "width": 2600,
  "height": 1450,
  "wind": 1,
  "p1": {"x":950,"height":0},
  "p2": {"x":1600,"height":0},
  "itemWeights": {"stick":1.4,"darts":1.3,"saw":1.3},
  "pieces": [
    {"kind":"sea","from":1150,"to":1350},
    {"kind":"ledge","x":1750,"height":150,"width":1420},
    {"kind":"ledge","x":1250,"height":320,"width":300},
    {"kind":"ledge","x":130,"height":150,"width":260},
    {"kind":"ledge","x":130,"height":300,"width":260},
    {"kind":"ledge","x":130,"height":450,"width":260},
    {"kind":"ledge","x":130,"height":600,"width":260},
    {"kind":"ledge","x":2470,"height":300,"width":260},
    {"kind":"ledge","x":2470,"height":450,"width":260},
    {"kind":"ledge","x":2470,"height":600,"width":260},
    {"kind":"ledge","x":2470,"height":750,"width":260},
    {"kind":"ledge","x":600,"height":150,"width":240},
    {"kind":"ledge","x":600,"height":300,"width":200},
    {"kind":"ledge","x":1850,"height":300,"width":240},
    {"kind":"ledge","x":1250,"height":470,"width":240}
  ]
}
''';

const windmillsJson = r'''
{
  "id": "windmills",
  "name": "Windmill Row",
  "theme": "netherlands",
  "width": 2800,
  "height": 1300,
  "wind": 1,
  "p1": {"x":1090,"height":0},
  "p2": {"x":1710,"height":0},
  "itemWeights": {"gasCan":1.5},
  "pieces": [
    {"kind":"sea","from":700,"to":860},
    {"kind":"sea","from":1320,"to":1480},
    {"kind":"sea","from":1940,"to":2100},
    {"kind":"floor","x":780,"height":120,"material":"cement"},
    {"kind":"floor","x":1400,"height":120,"material":"cement"},
    {"kind":"floor","x":2020,"height":120,"material":"cement"},
    {"kind":"fan","x":40,"height":0,"direction":"right","alwaysOn":false,"length":600},
    {"kind":"fan","x":2760,"height":0,"direction":"left","alwaysOn":false,"length":600},
    {"kind":"ledge","x":780,"height":270,"width":240},
    {"kind":"ledge","x":1400,"height":270,"width":280},
    {"kind":"ledge","x":2020,"height":270,"width":240}
  ]
}
''';

const rosecanyonJson = r'''
{
  "id": "rosecanyon",
  "name": "Rose Canyon",
  "theme": "jordan",
  "width": 2200,
  "height": 1700,
  "wind": 1,
  "p1": {"x":800,"height":0},
  "p2": {"x":1400,"height":0},
  "itemWeights": {"mine":1.4},
  "pieces": [
    {"kind":"pit","x":1100,"width":80},
    {"kind":"floor","x":120,"height":900,"material":"cement"},
    {"kind":"floor","x":2080,"height":900,"material":"cement"},
    {"kind":"liftV","x":545,"from":150,"to":380,"width":220,"speed":130},
    {"kind":"liftV","x":1655,"from":150,"to":380,"width":220,"speed":130},
    {"kind":"ledge","x":1100,"height":150,"width":300},
    {"kind":"ledge","x":130,"height":150,"width":260},
    {"kind":"ledge","x":300,"height":300,"width":260},
    {"kind":"ledge","x":130,"height":450,"width":260},
    {"kind":"ledge","x":300,"height":600,"width":260},
    {"kind":"ledge","x":170,"height":750,"width":340},
    {"kind":"ledge","x":2070,"height":150,"width":260},
    {"kind":"ledge","x":1900,"height":300,"width":260},
    {"kind":"ledge","x":2070,"height":450,"width":260},
    {"kind":"ledge","x":1900,"height":600,"width":260},
    {"kind":"ledge","x":2030,"height":750,"width":340},
    {"kind":"ledge","x":880,"height":300,"width":200},
    {"kind":"ledge","x":1320,"height":300,"width":200},
    {"kind":"ledge","x":1100,"height":450,"width":260}
  ]
}
''';

const rootsofstoneJson = r'''
{
  "id": "rootsofstone",
  "name": "Roots of Stone",
  "theme": "cambodia",
  "width": 2400,
  "height": 1500,
  "wind": 1,
  "p1": {"x":800,"height":0},
  "p2": {"x":1600,"height":0},
  "itemWeights": {"darts":1.4},
  "pieces": [
    {"kind":"sea","from":1100,"to":1300},
    {"kind":"wall","x":70,"base":0,"material":"brick"},
    {"kind":"wall","x":2330,"base":0,"material":"brick"},
    {"kind":"tree","x":500,"flip":false},
    {"kind":"tree","x":1900,"flip":true},
    {"kind":"ledge","x":1200,"height":150,"width":400},
    {"kind":"ledge","x":1200,"height":300,"width":180},
    {"kind":"ledge","x":1200,"height":450,"width":200},
    {"kind":"ledge","x":820,"height":400,"width":200},
    {"kind":"ledge","x":1580,"height":400,"width":200}
  ]
}
''';

const riverofdawnJson = r'''
{
  "id": "riverofdawn",
  "name": "River of Dawn",
  "theme": "thailand",
  "width": 2800,
  "height": 1350,
  "wind": 1,
  "p1": {"x":950,"height":0},
  "p2": {"x":1850,"height":0},
  "itemWeights": {"stick":1.4},
  "pieces": [
    {"kind":"sea","from":1250,"to":1550},
    {"kind":"liftH","from":1150,"to":1650,"height":66,"width":200,"speed":130},
    {"kind":"liftH","from":1650,"to":1150,"height":160,"width":200,"speed":130},
    {"kind":"ledge","x":540,"height":150,"width":240},
    {"kind":"ledge","x":900,"height":150,"width":200},
    {"kind":"ledge","x":450,"height":300,"width":240},
    {"kind":"ledge","x":2260,"height":150,"width":240},
    {"kind":"ledge","x":1900,"height":150,"width":200},
    {"kind":"ledge","x":2350,"height":300,"width":240},
    {"kind":"ledge","x":1400,"height":300,"width":760},
    {"kind":"ledge","x":1400,"height":450,"width":300}
  ]
}
''';

const lanternpalaceJson = r'''
{
  "id": "lanternpalace",
  "name": "Lantern Palace",
  "theme": "korea",
  "width": 2400,
  "height": 1500,
  "wind": 1,
  "p1": {"x":650,"height":0},
  "p2": {"x":1750,"height":0},
  "itemWeights": {"bomb":1.4},
  "pieces": [
    {"kind":"wall","x":400,"base":0,"material":"paper"},
    {"kind":"wall","x":2000,"base":0,"material":"paper"},
    {"kind":"quadcopter","x":1200,"height":0},
    {"kind":"liftV","x":180,"from":150,"to":380,"width":200,"speed":140},
    {"kind":"ledge","x":920,"height":120,"width":240},
    {"kind":"ledge","x":1480,"height":120,"width":240},
    {"kind":"ledge","x":525,"height":270,"width":390},
    {"kind":"ledge","x":525,"height":420,"width":300},
    {"kind":"ledge","x":1875,"height":270,"width":390},
    {"kind":"ledge","x":1875,"height":420,"width":300},
    {"kind":"ledge","x":2115,"height":120,"width":200}
  ]
}
''';

const hallofkingsJson = r'''
{
  "id": "hallofkings",
  "name": "Hall of Kings",
  "theme": "iran",
  "width": 2600,
  "height": 1500,
  "wind": 1,
  "p1": {"x":750,"height":0},
  "p2": {"x":1850,"height":0},
  "itemWeights": {"saw":1.4},
  "pieces": [
    {"kind":"floor","x":400,"height":150,"material":"cement"},
    {"kind":"floor","x":2200,"height":150,"material":"cement"},
    {"kind":"pit","x":1300,"width":100},
    {"kind":"ledge","x":1300,"height":150,"width":720},
    {"kind":"ledge","x":1300,"height":300,"width":400},
    {"kind":"ledge","x":1140,"height":450,"width":180},
    {"kind":"ledge","x":1460,"height":450,"width":180},
    {"kind":"ledge","x":600,"height":300,"width":200},
    {"kind":"ledge","x":2000,"height":300,"width":200},
    {"kind":"ledge","x":420,"height":450,"width":200},
    {"kind":"ledge","x":2180,"height":450,"width":200}
  ]
}
''';

const frozentowerJson = r'''
{
  "id": "frozentower",
  "name": "Frozen Tower",
  "theme": "canada",
  "width": 2600,
  "height": 1400,
  "wind": 1,
  "p1": {"x":700,"height":0},
  "p2": {"x":1900,"height":0},
  "itemWeights": {"jetpack":1.5},
  "pieces": [
    {"kind":"pit","x":1300,"width":80},
    {"kind":"tree","x":300,"flip":false},
    {"kind":"tree","x":2300,"flip":true},
    {"kind":"liftV","x":1690,"from":200,"to":520,"width":200,"speed":140},
    {"kind":"ledge","x":1300,"height":150,"width":300},
    {"kind":"ledge","x":1200,"height":300,"width":240},
    {"kind":"ledge","x":1400,"height":450,"width":240},
    {"kind":"ledge","x":1200,"height":600,"width":240},
    {"kind":"ledge","x":1400,"height":750,"width":240},
    {"kind":"ledge","x":900,"height":150,"width":220},
    {"kind":"ledge","x":1850,"height":150,"width":220}
  ]
}
''';

const stonegiantsJson = r'''
{
  "id": "stonegiants",
  "name": "Stone Giants",
  "theme": "chile",
  "width": 2600,
  "height": 1400,
  "wind": 1,
  "p1": {"x":700,"height":0},
  "p2": {"x":1900,"height":0},
  "p3": {"x":1000,"height":300},
  "p4": {"x":1600,"height":300},
  "itemWeights": {"bomb":1.4},
  "pieces": [
    {"kind":"sea","from":0,"to":350},
    {"kind":"sea","from":2250,"to":2600},
    {"kind":"airstrike","x":1300,"height":450},
    {"kind":"ledge","x":1300,"height":150,"width":700},
    {"kind":"ledge","x":1000,"height":300,"width":200},
    {"kind":"ledge","x":1600,"height":300,"width":200},
    {"kind":"ledge","x":1300,"height":450,"width":240},
    {"kind":"ledge","x":550,"height":150,"width":200},
    {"kind":"ledge","x":2050,"height":150,"width":200},
    {"kind":"ledge","x":660,"height":300,"width":200},
    {"kind":"ledge","x":1940,"height":300,"width":200}
  ]
}
''';

const explorerJson = r'''
{
  "id": "explorer",
  "name": "Explorer's Tower",
  "theme": "portugal",
  "width": 2400,
  "height": 1500,
  "wind": 1,
  "p1": {"x":450,"height":0},
  "p2": {"x":1950,"height":0},
  "itemWeights": {"darts":1.4,"saw":1.4},
  "pieces": [
    {"kind":"sea","from":700,"to":900},
    {"kind":"sea","from":1500,"to":1700},
    {"kind":"liftH","from":1490,"to":1720,"height":66,"width":200,"speed":120},
    {"kind":"ledge","x":790,"height":150,"width":340},
    {"kind":"ledge","x":1200,"height":150,"width":200},
    {"kind":"ledge","x":1200,"height":300,"width":300},
    {"kind":"ledge","x":1200,"height":450,"width":200},
    {"kind":"ledge","x":450,"height":300,"width":240},
    {"kind":"ledge","x":2050,"height":150,"width":240},
    {"kind":"ledge","x":2050,"height":300,"width":240}
  ]
}
''';

const longshipJson = r'''
{
  "id": "longship",
  "name": "Longship Hall",
  "theme": "norway",
  "width": 2400,
  "height": 1600,
  "wind": 1,
  "p1": {"x":650,"height":0},
  "p2": {"x":1750,"height":0},
  "itemWeights": {"stick":1.4},
  "pieces": [
    {"kind":"sea","from":900,"to":1500},
    {"kind":"missile","x":1200,"height":300},
    {"kind":"liftH","from":890,"to":1510,"height":66,"width":240,"speed":120},
    {"kind":"ledge","x":1200,"height":300,"width":800},
    {"kind":"ledge","x":325,"height":300,"width":650},
    {"kind":"ledge","x":2075,"height":300,"width":650},
    {"kind":"ledge","x":500,"height":150,"width":240},
    {"kind":"ledge","x":1900,"height":150,"width":240},
    {"kind":"ledge","x":200,"height":450,"width":400},
    {"kind":"ledge","x":150,"height":600,"width":300},
    {"kind":"ledge","x":110,"height":750,"width":220}
  ]
}
''';

const sandcastleJson = r'''
{
  "id": "sandcastle",
  "name": "Sandcastle Citadel",
  "theme": "morocco",
  "width": 2400,
  "height": 1600,
  "wind": 1,
  "p1": {"x":900,"height":0},
  "p2": {"x":1700,"height":0},
  "itemWeights": {"gasCan":1.5},
  "pieces": [
    {"kind":"ledge","x":140,"height":150,"width":280},
    {"kind":"ledge","x":420,"height":270,"width":260},
    {"kind":"ledge","x":140,"height":390,"width":280},
    {"kind":"ledge","x":420,"height":510,"width":260},
    {"kind":"ledge","x":140,"height":630,"width":280},
    {"kind":"ledge","x":420,"height":750,"width":260},
    {"kind":"ledge","x":650,"height":150,"width":200},
    {"kind":"ledge","x":2000,"height":150,"width":260},
    {"kind":"ledge","x":2270,"height":300,"width":260},
    {"kind":"ledge","x":2000,"height":450,"width":260},
    {"kind":"ledge","x":2270,"height":600,"width":260},
    {"kind":"ledge","x":2000,"height":750,"width":260},
    {"kind":"ledge","x":1300,"height":150,"width":240},
    {"kind":"ledge","x":1300,"height":300,"width":300}
  ]
}
''';

const tabletopJson = r'''
{
  "id": "tabletop",
  "name": "Tabletop Storm",
  "theme": "southafrica",
  "width": 2800,
  "height": 1500,
  "wind": 1,
  "p1": {"x":700,"height":0},
  "p2": {"x":2100,"height":0},
  "itemWeights": {"mine":1.4},
  "pieces": [
    {"kind":"sea","from":2450,"to":2800},
    {"kind":"pit","x":350,"width":130},
    {"kind":"airstrike","x":1400,"height":0},
    {"kind":"fan","x":850,"height":600,"direction":"left","alwaysOn":false,"length":400},
    {"kind":"fan","x":1950,"height":600,"direction":"right","alwaysOn":false,"length":400},
    {"kind":"ledge","x":1400,"height":600,"width":1200},
    {"kind":"ledge","x":900,"height":150,"width":240},
    {"kind":"ledge","x":700,"height":300,"width":240},
    {"kind":"ledge","x":600,"height":450,"width":240},
    {"kind":"ledge","x":1900,"height":150,"width":240},
    {"kind":"ledge","x":2100,"height":300,"width":240},
    {"kind":"ledge","x":2200,"height":450,"width":240}
  ]
}
''';

const floatinggateJson = r'''
{
  "id": "floatinggate",
  "name": "Floating Gate",
  "theme": "japan",
  "backdrop": "floatinggate",
  "width": 2600,
  "height": 1400,
  "wind": 1,
  "p1": {"x":500,"height":0},
  "p2": {"x":2100,"height":0},
  "itemWeights": {"darts":1.5},
  "pieces": [
    {"kind":"sea","from":1000,"to":1600},
    {"kind":"liftH","from":1000,"to":1600,"height":66,"width":200,"speed":120},
    {"kind":"ledge","x":1300,"height":450,"width":1000},
    {"kind":"ledge","x":1300,"height":300,"width":700},
    {"kind":"ledge","x":780,"height":150,"width":200},
    {"kind":"ledge","x":1820,"height":150,"width":200},
    {"kind":"ledge","x":120,"height":150,"width":240},
    {"kind":"ledge","x":2480,"height":150,"width":240},
    {"kind":"ledge","x":350,"height":300,"width":200},
    {"kind":"ledge","x":2250,"height":300,"width":200}
  ]
}
''';

const clayarmyJson = r'''
{
  "id": "clayarmy",
  "name": "Clay Army",
  "theme": "china",
  "backdrop": "clayarmy",
  "width": 2800,
  "height": 1200,
  "wind": 1,
  "p1": {"x":300,"height":0},
  "p2": {"x":2500,"height":0},
  "itemWeights": {"saw":1.5},
  "pieces": [
    {"kind":"missile","x":1400,"height":0},
    {"kind":"barrier","x":1250,"width":24,"height":100},
    {"kind":"barrier","x":1550,"width":24,"height":100},
    {"kind":"ledge","x":800,"height":150,"width":600},
    {"kind":"ledge","x":2000,"height":150,"width":600},
    {"kind":"ledge","x":1400,"height":300,"width":700}
  ]
}
''';

const palaceofwindsJson = r'''
{
  "id": "palaceofwinds",
  "name": "Palace of Winds",
  "theme": "india",
  "backdrop": "palaceofwinds",
  "width": 2200,
  "height": 1700,
  "wind": 1.4,
  "p1": {"x":400,"height":0},
  "p2": {"x":1800,"height":0},
  "itemWeights": {"jetpack":1.5},
  "pieces": [
    {"kind":"fan","x":900,"height":0,"direction":"up","alwaysOn":false,"length":500},
    {"kind":"fan","x":1300,"height":0,"direction":"up","alwaysOn":false,"length":500},
    {"kind":"fan","x":460,"height":600,"direction":"right","alwaysOn":false,"length":500},
    {"kind":"ledge","x":140,"height":150,"width":280},
    {"kind":"ledge","x":460,"height":300,"width":260},
    {"kind":"ledge","x":140,"height":450,"width":280},
    {"kind":"ledge","x":460,"height":600,"width":260},
    {"kind":"ledge","x":140,"height":750,"width":280},
    {"kind":"ledge","x":2060,"height":150,"width":280},
    {"kind":"ledge","x":1740,"height":300,"width":260},
    {"kind":"ledge","x":2060,"height":450,"width":280},
    {"kind":"ledge","x":1740,"height":600,"width":260},
    {"kind":"ledge","x":2060,"height":750,"width":280}
  ]
}
''';

const colossuscourtJson = r'''
{
  "id": "colossuscourt",
  "name": "Colossus Court",
  "theme": "egypt",
  "backdrop": "colossuscourt",
  "width": 2600,
  "height": 1500,
  "wind": 1,
  "p1": {"x":700,"height":0},
  "p2": {"x":1950,"height":0},
  "itemWeights": {"mine":1.5},
  "pieces": [
    {"kind":"pit","x":1300,"width":100},
    {"kind":"pit","x":2470,"width":100},
    {"kind":"wall","x":960,"base":150,"material":"brick"},
    {"kind":"ledge","x":450,"height":150,"width":360},
    {"kind":"ledge","x":960,"height":150,"width":360},
    {"kind":"ledge","x":1620,"height":150,"width":360},
    {"kind":"ledge","x":2150,"height":150,"width":360},
    {"kind":"ledge","x":450,"height":300,"width":240},
    {"kind":"ledge","x":1620,"height":300,"width":240},
    {"kind":"ledge","x":2150,"height":300,"width":240}
  ]
}
''';

const abbeyislandJson = r'''
{
  "id": "abbeyisland",
  "name": "Abbey Island",
  "theme": "france",
  "backdrop": "abbeyisland",
  "width": 2600,
  "height": 1700,
  "wind": 1,
  "p1": {"x":550,"height":0},
  "p2": {"x":2050,"height":0},
  "itemWeights": {"bomb":1.5},
  "pieces": [
    {"kind":"sea","from":0,"to":350},
    {"kind":"sea","from":2250,"to":2600},
    {"kind":"spring","x":800,"width":60,"base":0},
    {"kind":"spring","x":1800,"width":60,"base":0},
    {"kind":"ledge","x":1300,"height":150,"width":900},
    {"kind":"ledge","x":1300,"height":300,"width":640},
    {"kind":"ledge","x":1300,"height":450,"width":420},
    {"kind":"ledge","x":1300,"height":600,"width":220}
  ]
}
''';

const offbalanceJson = r'''
{
  "id": "offbalance",
  "name": "Off Balance",
  "theme": "italy",
  "backdrop": "offbalance",
  "width": 2200,
  "height": 1700,
  "wind": 1,
  "p1": {"x":960,"height":0},
  "p2": {"x":1960,"height":0},
  "itemWeights": {"stick":1.5},
  "pieces": [
    {"kind":"pit","x":1450,"width":80},
    {"kind":"liftV","x":260,"from":120,"to":380,"width":180,"speed":140},
    {"kind":"ledge","x":640,"height":150,"width":300},
    {"kind":"ledge","x":680,"height":300,"width":440},
    {"kind":"ledge","x":860,"height":450,"width":280},
    {"kind":"ledge","x":940,"height":600,"width":280},
    {"kind":"ledge","x":1020,"height":750,"width":280},
    {"kind":"ledge","x":1100,"height":900,"width":280},
    {"kind":"ledge","x":1180,"height":1050,"width":280}
  ]
}
''';

const solsticestonesJson = r'''
{
  "id": "solsticestones",
  "name": "Solstice Stones",
  "theme": "uk",
  "backdrop": "solsticestones",
  "width": 2400,
  "height": 1200,
  "wind": 1,
  "p1": {"x":900,"height":0},
  "p2": {"x":2000,"height":0},
  "itemWeights": {"darts":1.5},
  "pieces": [
    {"kind":"airstrike","x":1450,"height":0},
    {"kind":"spring","x":680,"width":60,"base":0},
    {"kind":"spring","x":1720,"width":60,"base":0},
    {"kind":"ledge","x":400,"height":150,"width":440},
    {"kind":"ledge","x":400,"height":300,"width":220},
    {"kind":"ledge","x":1150,"height":120,"width":360},
    {"kind":"ledge","x":1150,"height":270,"width":200},
    {"kind":"ledge","x":2200,"height":140,"width":400},
    {"kind":"ledge","x":2300,"height":290,"width":200}
  ]
}
''';

const canyonedgeJson = r'''
{
  "id": "canyonedge",
  "name": "Canyon Edge",
  "theme": "us",
  "backdrop": "canyonedge",
  "width": 2400,
  "height": 1600,
  "wind": 1,
  "p1": {"x":500,"height":0},
  "p2": {"x":1900,"height":0},
  "itemWeights": {"jetpack":1.5},
  "pieces": [
    {"kind":"pit","x":1200,"width":100},
    {"kind":"airstrike","x":1200,"height":150},
    {"kind":"fan","x":950,"height":0,"direction":"up","alwaysOn":false,"length":400},
    {"kind":"liftH","from":850,"to":1550,"height":600,"width":200,"speed":130},
    {"kind":"ledge","x":1200,"height":150,"width":200},
    {"kind":"ledge","x":150,"height":150,"width":300},
    {"kind":"ledge","x":450,"height":300,"width":300},
    {"kind":"ledge","x":650,"height":450,"width":300},
    {"kind":"ledge","x":2250,"height":150,"width":300},
    {"kind":"ledge","x":1950,"height":300,"width":300},
    {"kind":"ledge","x":1750,"height":450,"width":300}
  ]
}
''';

const devilsthroatJson = r'''
{
  "id": "devilsthroat",
  "name": "Devil's Throat",
  "theme": "brazil",
  "backdrop": "devilsthroat",
  "width": 2600,
  "height": 1500,
  "wind": 1,
  "p1": {"x":350,"height":0},
  "p2": {"x":2150,"height":0},
  "itemWeights": {"bomb":1.5},
  "pieces": [
    {"kind":"sea","from":2380,"to":2600},
    {"kind":"pit","x":100,"width":80},
    {"kind":"liftV","x":680,"from":170,"to":400,"width":180,"speed":140},
    {"kind":"liftV","x":1480,"from":60,"to":250,"width":180,"speed":140},
    {"kind":"ledge","x":280,"height":450,"width":560},
    {"kind":"ledge","x":1080,"height":300,"width":560},
    {"kind":"ledge","x":1880,"height":150,"width":560},
    {"kind":"ledge","x":300,"height":150,"width":200},
    {"kind":"ledge","x":400,"height":300,"width":200},
    {"kind":"ledge","x":1000,"height":150,"width":200}
  ]
}
''';

const twelvestacksJson = r'''
{
  "id": "twelvestacks",
  "name": "Twelve Stacks",
  "theme": "australia",
  "backdrop": "twelvestacks",
  "width": 2800,
  "height": 1350,
  "wind": 1,
  "p1": {"x":800,"height":0},
  "p2": {"x":1900,"height":0},
  "itemWeights": {"darts":1.5},
  "pieces": [
    {"kind":"sea","from":450,"to":600},
    {"kind":"sea","from":1000,"to":1150},
    {"kind":"sea","from":1550,"to":1700},
    {"kind":"sea","from":2150,"to":2500},
    {"kind":"liftH","from":2250,"to":2400,"height":66,"width":200,"speed":120},
    {"kind":"ledge","x":525,"height":120,"width":200},
    {"kind":"ledge","x":1075,"height":120,"width":180},
    {"kind":"ledge","x":1625,"height":120,"width":200},
    {"kind":"ledge","x":330,"height":270,"width":240},
    {"kind":"ledge","x":800,"height":270,"width":240},
    {"kind":"ledge","x":1350,"height":270,"width":260},
    {"kind":"ledge","x":1350,"height":420,"width":180},
    {"kind":"ledge","x":1900,"height":270,"width":240},
    {"kind":"ledge","x":2700,"height":150,"width":200},
    {"kind":"ledge","x":2700,"height":300,"width":200}
  ]
}
''';

const whitecalderaJson = r'''
{
  "id": "whitecaldera",
  "name": "White Caldera",
  "theme": "greece",
  "backdrop": "whitecaldera",
  "width": 2400,
  "height": 1700,
  "wind": 1,
  "p1": {"x":500,"height":0},
  "p2": {"x":1900,"height":0},
  "itemWeights": {"gasCan":1.5},
  "pieces": [
    {"kind":"airstrike","x":1200,"height":150},
    {"kind":"ledge","x":1200,"height":150,"width":500},
    {"kind":"ledge","x":120,"height":150,"width":240},
    {"kind":"ledge","x":330,"height":300,"width":200},
    {"kind":"ledge","x":120,"height":450,"width":240},
    {"kind":"ledge","x":330,"height":600,"width":200},
    {"kind":"ledge","x":540,"height":450,"width":200},
    {"kind":"ledge","x":540,"height":150,"width":200},
    {"kind":"ledge","x":750,"height":300,"width":200},
    {"kind":"ledge","x":1850,"height":150,"width":500},
    {"kind":"ledge","x":2120,"height":300,"width":560},
    {"kind":"ledge","x":1800,"height":450,"width":500}
  ]
}
''';

const balloonvalleyJson = r'''
{
  "id": "balloonvalley",
  "name": "Balloon Valley",
  "theme": "turkey",
  "backdrop": "balloonvalley",
  "width": 2800,
  "height": 1700,
  "wind": 1,
  "p1": {"x":450,"height":0},
  "p2": {"x":2350,"height":0},
  "itemWeights": {"jetpack":1.5},
  "pieces": [
    {"kind":"quadcopter","x":1400,"height":300},
    {"kind":"liftV","x":150,"from":200,"to":500,"width":180,"speed":120},
    {"kind":"liftV","x":2650,"from":200,"to":500,"width":180,"speed":120},
    {"kind":"liftH","from":700,"to":1000,"height":450,"width":200,"speed":120},
    {"kind":"liftH","from":1800,"to":2100,"height":600,"width":200,"speed":120},
    {"kind":"ledge","x":1400,"height":300,"width":220},
    {"kind":"ledge","x":450,"height":150,"width":260},
    {"kind":"ledge","x":450,"height":300,"width":180},
    {"kind":"ledge","x":450,"height":450,"width":180},
    {"kind":"ledge","x":1100,"height":150,"width":240},
    {"kind":"ledge","x":1060,"height":300,"width":180},
    {"kind":"ledge","x":1700,"height":150,"width":240},
    {"kind":"ledge","x":1740,"height":300,"width":180},
    {"kind":"ledge","x":2350,"height":150,"width":260},
    {"kind":"ledge","x":2350,"height":300,"width":180},
    {"kind":"ledge","x":2350,"height":450,"width":180}
  ]
}
''';

const twinspiresJson = r'''
{
  "id": "twinspires",
  "name": "Twin Spires",
  "theme": "germany",
  "backdrop": "twinspires",
  "width": 2200,
  "height": 1800,
  "wind": 1,
  "p1": {"x":600,"height":0},
  "p2": {"x":1600,"height":0},
  "itemWeights": {"stick":1.5},
  "pieces": [
    {"kind":"wall","x":1100,"base":870,"material":"paper"},
    {"kind":"ledge","x":1100,"height":870,"width":1000},
    {"kind":"ledge","x":140,"height":120,"width":280},
    {"kind":"ledge","x":420,"height":240,"width":220},
    {"kind":"ledge","x":140,"height":360,"width":280},
    {"kind":"ledge","x":420,"height":480,"width":220},
    {"kind":"ledge","x":140,"height":600,"width":280},
    {"kind":"ledge","x":420,"height":720,"width":220},
    {"kind":"ledge","x":1780,"height":150,"width":300},
    {"kind":"ledge","x":2060,"height":300,"width":280},
    {"kind":"ledge","x":1780,"height":450,"width":300},
    {"kind":"ledge","x":2060,"height":600,"width":280},
    {"kind":"ledge","x":1780,"height":750,"width":300}
  ]
}
''';

const aqueductrunJson = r'''
{
  "id": "aqueductrun",
  "name": "Aqueduct Run",
  "theme": "spain",
  "backdrop": "aqueductrun",
  "width": 2800,
  "height": 1500,
  "wind": 1,
  "p1": {"x":600,"height":0},
  "p2": {"x":2200,"height":0},
  "itemWeights": {"saw":1.5},
  "pieces": [
    {"kind":"spring","x":100,"width":60,"base":0},
    {"kind":"spring","x":2700,"width":60,"base":0},
    {"kind":"ledge","x":750,"height":300,"width":1100},
    {"kind":"ledge","x":2050,"height":300,"width":1100},
    {"kind":"ledge","x":350,"height":150,"width":300},
    {"kind":"ledge","x":850,"height":150,"width":300},
    {"kind":"ledge","x":1400,"height":150,"width":300},
    {"kind":"ledge","x":1950,"height":150,"width":300},
    {"kind":"ledge","x":2450,"height":150,"width":300}
  ]
}
''';

const rooftopcanalJson = r'''
{
  "id": "rooftopcanal",
  "name": "Rooftop Canal",
  "theme": "netherlands",
  "backdrop": "rooftopcanal",
  "width": 2600,
  "height": 1400,
  "wind": 1,
  "p1": {"x":600,"height":0},
  "p2": {"x":2000,"height":0},
  "itemWeights": {"bomb":1.5},
  "pieces": [
    {"kind":"sea","from":950,"to":1050},
    {"kind":"sea","from":1550,"to":1650},
    {"kind":"missile","x":1300,"height":0},
    {"kind":"barrier","x":1200,"width":24,"height":100},
    {"kind":"barrier","x":1400,"width":24,"height":100},
    {"kind":"ledge","x":1300,"height":270,"width":300},
    {"kind":"ledge","x":1000,"height":120,"width":240},
    {"kind":"ledge","x":1600,"height":120,"width":240},
    {"kind":"ledge","x":160,"height":150,"width":320},
    {"kind":"ledge","x":480,"height":300,"width":200},
    {"kind":"ledge","x":760,"height":200,"width":200},
    {"kind":"ledge","x":1840,"height":200,"width":200},
    {"kind":"ledge","x":2120,"height":300,"width":200},
    {"kind":"ledge","x":2440,"height":150,"width":320}
  ]
}
''';

const needlerockJson = r'''
{
  "id": "needlerock",
  "name": "Needle Rock",
  "theme": "thailand",
  "backdrop": "needlerock",
  "width": 2800,
  "height": 1500,
  "wind": 1,
  "p1": {"x":450,"height":0},
  "p2": {"x":1950,"height":0},
  "itemWeights": {"stick":1.5},
  "pieces": [
    {"kind":"sea","from":690,"to":840},
    {"kind":"sea","from":2200,"to":2360},
    {"kind":"liftH","from":2160,"to":2400,"height":66,"width":200,"speed":120},
    {"kind":"quadcopter","x":1150,"height":300},
    {"kind":"ledge","x":1150,"height":300,"width":200},
    {"kind":"ledge","x":760,"height":120,"width":200},
    {"kind":"ledge","x":1450,"height":150,"width":200},
    {"kind":"ledge","x":1800,"height":150,"width":200},
    {"kind":"ledge","x":1910,"height":300,"width":260},
    {"kind":"ledge","x":1810,"height":450,"width":340},
    {"kind":"ledge","x":2680,"height":150,"width":240}
  ]
}
''';

const thirtythreearchesJson = r'''
{
  "id": "thirtythreearches",
  "name": "Thirty-Three Arches",
  "theme": "iran",
  "backdrop": "thirtythreearches",
  "width": 2800,
  "height": 1200,
  "wind": 1,
  "p1": {"x":600,"height":0},
  "p2": {"x":2200,"height":0},
  "itemWeights": {"darts":1.5},
  "pieces": [
    {"kind":"sea","from":1000,"to":1150},
    {"kind":"sea","from":1650,"to":1800},
    {"kind":"barrier","x":450,"width":24,"height":90},
    {"kind":"barrier","x":1400,"width":24,"height":90},
    {"kind":"barrier","x":2350,"width":24,"height":90},
    {"kind":"ledge","x":1075,"height":150,"width":240},
    {"kind":"ledge","x":1725,"height":150,"width":240},
    {"kind":"ledge","x":400,"height":150,"width":240},
    {"kind":"ledge","x":2400,"height":150,"width":240},
    {"kind":"ledge","x":700,"height":300,"width":240},
    {"kind":"ledge","x":1400,"height":300,"width":300},
    {"kind":"ledge","x":2100,"height":300,"width":240}
  ]
}
''';

const howlingtowersJson = r'''
{
  "id": "howlingtowers",
  "name": "Howling Towers",
  "theme": "chile",
  "backdrop": "howlingtowers",
  "width": 2400,
  "height": 1700,
  "wind": 1.4,
  "p1": {"x":500,"height":0},
  "p2": {"x":1210,"height":0},
  "itemWeights": {"jetpack":1.5},
  "pieces": [
    {"kind":"pit","x":850,"width":80},
    {"kind":"fan","x":40,"height":0,"direction":"right","alwaysOn":false,"length":600},
    {"kind":"fan","x":2360,"height":0,"direction":"left","alwaysOn":false,"length":600},
    {"kind":"ledge","x":850,"height":150,"width":180},
    {"kind":"ledge","x":500,"height":150,"width":240},
    {"kind":"ledge","x":500,"height":300,"width":220},
    {"kind":"ledge","x":1210,"height":150,"width":240},
    {"kind":"ledge","x":1200,"height":300,"width":240},
    {"kind":"ledge","x":1200,"height":450,"width":220},
    {"kind":"ledge","x":1900,"height":150,"width":260},
    {"kind":"ledge","x":1900,"height":300,"width":240},
    {"kind":"ledge","x":1900,"height":450,"width":220},
    {"kind":"ledge","x":1950,"height":600,"width":180}
  ]
}
''';

const trollstongueJson = r'''
{
  "id": "trollstongue",
  "name": "Troll's Tongue",
  "theme": "norway",
  "backdrop": "trollstongue",
  "width": 2400,
  "height": 1600,
  "wind": 1,
  "p1": {"x":600,"height":0},
  "p2": {"x":1300,"height":0},
  "itemWeights": {"mine":1.5},
  "pieces": [
    {"kind":"sea","from":800,"to":1100},
    {"kind":"liftV","x":1850,"from":120,"to":330,"width":180,"speed":130},
    {"kind":"ledge","x":850,"height":450,"width":1100},
    {"kind":"ledge","x":150,"height":150,"width":300},
    {"kind":"ledge","x":330,"height":300,"width":260},
    {"kind":"ledge","x":1450,"height":150,"width":200},
    {"kind":"ledge","x":1560,"height":300,"width":200},
    {"kind":"ledge","x":2250,"height":150,"width":300}
  ]
}
''';

const nightmarketJson = r'''
{
  "id": "nightmarket",
  "name": "Night Market",
  "theme": "morocco",
  "backdrop": "nightmarket",
  "width": 2600,
  "height": 1300,
  "wind": 1,
  "p1": {"x":600,"height":0},
  "p2": {"x":2000,"height":0},
  "itemWeights": {"gasCan":1.5,"darts":0.8},
  "pieces": [
    {"kind":"spring","x":150,"width":60,"base":0},
    {"kind":"spring","x":1000,"width":60,"base":0},
    {"kind":"spring","x":1500,"width":60,"base":0},
    {"kind":"spring","x":2450,"width":60,"base":0},
    {"kind":"ledge","x":300,"height":150,"width":200},
    {"kind":"ledge","x":700,"height":150,"width":200},
    {"kind":"ledge","x":1100,"height":150,"width":200},
    {"kind":"ledge","x":1500,"height":150,"width":200},
    {"kind":"ledge","x":1900,"height":150,"width":200},
    {"kind":"ledge","x":2300,"height":150,"width":200},
    {"kind":"ledge","x":500,"height":270,"width":180},
    {"kind":"ledge","x":1300,"height":270,"width":180},
    {"kind":"ledge","x":2100,"height":270,"width":180},
    {"kind":"ledge","x":800,"height":420,"width":500},
    {"kind":"ledge","x":1800,"height":420,"width":500}
  ]
}
''';

const arenaData = [
  deskJson, dungeonJson, templeJson, shipJson, volcanoJson, volcano2Json, test001Json, treeHouseJson, mallJson, harbourJson, jadeStepsJson, keepJson, //
  heronKeepJson, sphinxJson, carnivalJson, chimesJson, draculaJson,
  dragonwallJson,
  marblemoonJson,
  ironlaceJson,
  gladiatorJson,
  libertyJson,
  coathangerJson,
  heroeshillJson,
  serpentstepsJson,
  cloudcityJson,
  candydomesJson,
  bosphorusJson,
  thundergateJson,
  echoesJson,
  windmillsJson,
  rosecanyonJson,
  rootsofstoneJson,
  riverofdawnJson,
  lanternpalaceJson,
  hallofkingsJson,
  frozentowerJson,
  stonegiantsJson,
  explorerJson,
  longshipJson,
  sandcastleJson,
  tabletopJson,
  floatinggateJson,
  clayarmyJson,
  palaceofwindsJson,
  colossuscourtJson,
  abbeyislandJson,
  offbalanceJson,
  solsticestonesJson,
  canyonedgeJson,
  devilsthroatJson,
  twelvestacksJson,
  whitecalderaJson,
  balloonvalleyJson,
  twinspiresJson,
  aqueductrunJson,
  rooftopcanalJson,
  needlerockJson,
  thirtythreearchesJson,
  howlingtowersJson,
  trollstongueJson,
  nightmarketJson,
  ...arenaData2, // (Tasks 13.1-13.10, in arena_data_2.dart)
];
