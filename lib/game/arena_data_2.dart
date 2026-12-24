// Tasks 13.1-13.10: 50 more country arenas, each a new landmark in a country that already has arenas (its theme's
// colours, song and weather, with its own backdrop and layout). Added to the end of arenaData (arena_data.dart), so
// that file doesn't double in size.

// --- Task 13.1 ---

const fujimirrorJson = r'''
{
  "id": "fujimirror",
  "name": "Fuji's Mirror",
  "theme": "japan",
  "backdrop": "fujimirror",
  "width": 2600,
  "height": 1600,
  "wind": 1,
  "p1": {"x":760,"height":0},
  "p2": {"x":1840,"height":0},
  "itemWeights": {"darts":1.5},
  "pieces": [
    {"kind":"sea","from":1230,"to":1370},
    {"kind":"ledge","x":1300,"height":120,"width":200},
    {"kind":"ledge","x":920,"height":150,"width":260},
    {"kind":"ledge","x":1690,"height":150,"width":280},
    {"kind":"ledge","x":680,"height":300,"width":300},
    {"kind":"ledge","x":1940,"height":300,"width":280},
    {"kind":"ledge","x":380,"height":450,"width":300},
    {"kind":"ledge","x":2230,"height":450,"width":320},
    {"kind":"ledge","x":130,"height":600,"width":260},
    {"kind":"ledge","x":2480,"height":600,"width":240}
  ]
}
''';

const pillarforestJson = r'''
{
  "id": "pillarforest",
  "name": "Pillar Forest",
  "theme": "china",
  "backdrop": "pillarforest",
  "width": 2600,
  "height": 1800,
  "wind": 1,
  "p1": {"x":800,"height":0},
  "p2": {"x":1800,"height":0},
  "itemWeights": {"jetpack":1.5,"darts":1.3},
  "pieces": [
    {"kind":"fan","x":1000,"height":0,"direction":"up","alwaysOn":false,"length":620},
    {"kind":"fan","x":1600,"height":0,"direction":"up","alwaysOn":false,"length":620},
    {"kind":"ledge","x":100,"height":150,"width":200},
    {"kind":"ledge","x":250,"height":300,"width":200},
    {"kind":"ledge","x":100,"height":450,"width":200},
    {"kind":"ledge","x":750,"height":150,"width":200},
    {"kind":"ledge","x":650,"height":300,"width":200},
    {"kind":"ledge","x":750,"height":450,"width":200},
    {"kind":"ledge","x":650,"height":600,"width":200},
    {"kind":"ledge","x":1250,"height":150,"width":200},
    {"kind":"ledge","x":1350,"height":300,"width":200},
    {"kind":"ledge","x":1250,"height":450,"width":200},
    {"kind":"ledge","x":1350,"height":600,"width":200},
    {"kind":"ledge","x":1250,"height":750,"width":200},
    {"kind":"ledge","x":1850,"height":150,"width":200},
    {"kind":"ledge","x":1950,"height":300,"width":200},
    {"kind":"ledge","x":1850,"height":450,"width":200},
    {"kind":"ledge","x":2500,"height":150,"width":200},
    {"kind":"ledge","x":2350,"height":300,"width":200},
    {"kind":"ledge","x":2500,"height":450,"width":200},
    {"kind":"ledge","x":2350,"height":600,"width":200}
  ]
}
''';

const endlessstepsJson = r'''
{
  "id": "endlesssteps",
  "name": "Endless Steps",
  "theme": "india",
  "backdrop": "endlesssteps",
  "width": 2400,
  "height": 1700,
  "wind": 1,
  "p1": {"x":600,"height":0},
  "p2": {"x":1800,"height":0},
  "itemWeights": {"mine":1.5},
  "pieces": [
    {"kind":"sea","from":1130,"to":1270},
    {"kind":"ledge","x":1200,"height":120,"width":200},
    {"kind":"ledge","x":860,"height":150,"width":180},
    {"kind":"ledge","x":540,"height":150,"width":180},
    {"kind":"ledge","x":700,"height":300,"width":180},
    {"kind":"ledge","x":380,"height":300,"width":180},
    {"kind":"ledge","x":540,"height":450,"width":180},
    {"kind":"ledge","x":90,"height":450,"width":180},
    {"kind":"ledge","x":380,"height":600,"width":180},
    {"kind":"ledge","x":240,"height":750,"width":200},
    {"kind":"ledge","x":1560,"height":150,"width":180},
    {"kind":"ledge","x":1880,"height":150,"width":180},
    {"kind":"ledge","x":1720,"height":300,"width":180},
    {"kind":"ledge","x":2040,"height":300,"width":180},
    {"kind":"ledge","x":1880,"height":450,"width":180},
    {"kind":"ledge","x":2310,"height":450,"width":180},
    {"kind":"ledge","x":2040,"height":600,"width":180},
    {"kind":"ledge","x":2160,"height":750,"width":200}
  ]
}
''';

const forestofcolumnsJson = r'''
{
  "id": "forestofcolumns",
  "name": "Forest of Columns",
  "theme": "egypt",
  "backdrop": "forestofcolumns",
  "width": 2600,
  "height": 1400,
  "wind": 1,
  "p1": {"x":500,"height":0},
  "p2": {"x":2100,"height":0},
  "itemWeights": {"saw":1.5},
  "pieces": [
    {"kind":"missile","x":1300,"height":0},
    {"kind":"barrier","x":1180,"width":24,"height":100},
    {"kind":"barrier","x":1420,"width":24,"height":100},
    {"kind":"ledge","x":330,"height":150,"width":260},
    {"kind":"ledge","x":960,"height":150,"width":260},
    {"kind":"ledge","x":1640,"height":150,"width":260},
    {"kind":"ledge","x":2270,"height":150,"width":260},
    {"kind":"ledge","x":650,"height":300,"width":220},
    {"kind":"ledge","x":1300,"height":300,"width":320},
    {"kind":"ledge","x":1950,"height":300,"width":220},
    {"kind":"ledge","x":380,"height":450,"width":260},
    {"kind":"ledge","x":980,"height":450,"width":260},
    {"kind":"ledge","x":1620,"height":450,"width":260},
    {"kind":"ledge","x":2220,"height":450,"width":260}
  ]
}
''';

const drawbridgeJson = r'''
{
  "id": "drawbridge",
  "name": "Drawbridge",
  "theme": "uk",
  "backdrop": "drawbridge",
  "width": 2600,
  "height": 1600,
  "wind": 1,
  "p1": {"x":520,"height":0},
  "p2": {"x":2080,"height":0},
  "itemWeights": {"bomb":1.5},
  "pieces": [
    {"kind":"sea","from":1230,"to":1370},
    {"kind":"ledge","x":1300,"height":120,"width":200},
    {"kind":"liftV","x":1020,"from":200,"to":340,"width":180,"speed":120},
    {"kind":"liftV","x":1580,"from":340,"to":200,"width":180,"speed":120},
    {"kind":"ledge","x":560,"height":150,"width":300},
    {"kind":"ledge","x":660,"height":300,"width":280},
    {"kind":"ledge","x":560,"height":450,"width":300},
    {"kind":"ledge","x":660,"height":600,"width":280},
    {"kind":"ledge","x":2040,"height":150,"width":300},
    {"kind":"ledge","x":1940,"height":300,"width":280},
    {"kind":"ledge","x":2040,"height":450,"width":300},
    {"kind":"ledge","x":1940,"height":600,"width":280},
    {"kind":"ledge","x":1300,"height":750,"width":1000}
  ]
}
''';

// --- Task 13.2 ---

const foggateJson = r'''
{
  "id": "foggate",
  "name": "Fog Gate",
  "theme": "us",
  "backdrop": "foggate",
  "width": 2800,
  "height": 1600,
  "wind": 1,
  "p1": {"x":700,"height":0},
  "p2": {"x":2100,"height":0},
  "itemWeights": {"bomb":1.5},
  "pieces": [
    {"kind":"airstrike","x":1400,"height":150},
    {"kind":"barrier","x":900,"width":24,"height":100},
    {"kind":"barrier","x":1350,"width":24,"height":100},
    {"kind":"barrier","x":1900,"width":24,"height":100},
    {"kind":"ledge","x":120,"height":150,"width":240},
    {"kind":"ledge","x":330,"height":300,"width":240},
    {"kind":"ledge","x":2680,"height":150,"width":240},
    {"kind":"ledge","x":2470,"height":300,"width":240},
    {"kind":"ledge","x":420,"height":600,"width":260},
    {"kind":"ledge","x":700,"height":450,"width":260},
    {"kind":"ledge","x":980,"height":300,"width":260},
    {"kind":"ledge","x":1400,"height":150,"width":400},
    {"kind":"ledge","x":1820,"height":300,"width":260},
    {"kind":"ledge","x":2100,"height":450,"width":260},
    {"kind":"ledge","x":2380,"height":600,"width":260}
  ]
}
''';

const doublewallsJson = r'''
{
  "id": "doublewalls",
  "name": "Double Walls",
  "theme": "france",
  "backdrop": "doublewalls",
  "width": 2600,
  "height": 1500,
  "wind": 1,
  "p1": {"x":640,"height":0},
  "p2": {"x":2280,"height":0},
  "itemWeights": {"stick":1.5},
  "pieces": [
    {"kind":"missile","x":1460,"height":0},
    {"kind":"barrier","x":1260,"width":24,"height":100},
    {"kind":"barrier","x":1700,"width":24,"height":100},
    {"kind":"ledge","x":280,"height":150,"width":560},
    {"kind":"ledge","x":2330,"height":150,"width":540},
    {"kind":"ledge","x":760,"height":300,"width":500},
    {"kind":"ledge","x":1760,"height":300,"width":560},
    {"kind":"wall","x":800,"base":300,"material":"brick"},
    {"kind":"wall","x":1720,"base":300,"material":"brick"}
  ]
}
''';

const rialtostepsJson = r'''
{
  "id": "rialtosteps",
  "name": "Rialto Steps",
  "theme": "italy",
  "backdrop": "rialtosteps",
  "width": 2400,
  "height": 1300,
  "wind": 1,
  "p1": {"x":500,"height":0},
  "p2": {"x":1900,"height":0},
  "itemWeights": {"stick":0.7},
  "pieces": [
    {"kind":"sea","from":1130,"to":1270},
    {"kind":"ledge","x":1200,"height":120,"width":200},
    {"kind":"ledge","x":600,"height":150,"width":260},
    {"kind":"ledge","x":860,"height":300,"width":260},
    {"kind":"ledge","x":1200,"height":450,"width":500},
    {"kind":"ledge","x":1540,"height":300,"width":260},
    {"kind":"ledge","x":1810,"height":150,"width":280}
  ]
}
''';

const thousandpoolsJson = r'''
{
  "id": "thousandpools",
  "name": "Thousand Pools",
  "theme": "brazil",
  "backdrop": "thousandpools",
  "width": 2800,
  "height": 1200,
  "wind": 1,
  "p1": {"x":700,"height":0},
  "p2": {"x":2100,"height":0},
  "itemWeights": {"gasCan":1.5},
  "pieces": [
    {"kind":"fan","x":40,"height":0,"direction":"right","alwaysOn":false,"length":260},
    {"kind":"sea","from":930,"to":1070},
    {"kind":"ledge","x":1000,"height":120,"width":200},
    {"kind":"sea","from":1730,"to":1870},
    {"kind":"ledge","x":1800,"height":120,"width":200},
    {"kind":"ledge","x":530,"height":150,"width":340},
    {"kind":"ledge","x":1400,"height":150,"width":300},
    {"kind":"ledge","x":2300,"height":150,"width":500},
    {"kind":"ledge","x":1000,"height":300,"width":400},
    {"kind":"ledge","x":1800,"height":300,"width":400},
    {"kind":"ledge","x":2600,"height":300,"width":400}
  ]
}
''';

const threesistersJson = r'''
{
  "id": "threesisters",
  "name": "Three Sisters",
  "theme": "australia",
  "backdrop": "threesisters",
  "width": 2600,
  "height": 1700,
  "wind": 1,
  "p1": {"x":1100,"height":0},
  "p2": {"x":2450,"height":0},
  "itemWeights": {"jetpack":1.5},
  "pieces": [
    {"kind":"fan","x":760,"height":0,"direction":"up","alwaysOn":false,"length":600},
    {"kind":"quadcopter","x":1940,"height":300},
    {"kind":"ledge","x":350,"height":150,"width":240},
    {"kind":"ledge","x":450,"height":300,"width":240},
    {"kind":"ledge","x":350,"height":450,"width":240},
    {"kind":"ledge","x":450,"height":600,"width":240},
    {"kind":"ledge","x":350,"height":750,"width":240},
    {"kind":"ledge","x":1170,"height":150,"width":240},
    {"kind":"ledge","x":1270,"height":300,"width":240},
    {"kind":"ledge","x":1170,"height":450,"width":240},
    {"kind":"ledge","x":1700,"height":150,"width":200},
    {"kind":"ledge","x":1940,"height":300,"width":360},
    {"kind":"ledge","x":2310,"height":150,"width":180}
  ]
}
''';

// --- Task 13.3 ---

const pillarsoftheskyJson = r'''
{
  "id": "pillarsofthesky",
  "name": "Pillars of the Sky",
  "theme": "greece",
  "backdrop": "pillarsofthesky",
  "width": 2400,
  "height": 1800,
  "wind": 1,
  "p1": {"x":800,"height":0},
  "p2": {"x":1600,"height":0},
  "itemWeights": {"mine":1.5},
  "pieces": [
    {"kind":"quadcopter","x":1200,"height":300},
    {"kind":"liftV","x":600,"from":100,"to":380,"width":180,"speed":120},
    {"kind":"liftV","x":1800,"from":380,"to":100,"width":180,"speed":120},
    {"kind":"ledge","x":120,"height":150,"width":240},
    {"kind":"ledge","x":300,"height":300,"width":240},
    {"kind":"ledge","x":120,"height":450,"width":240},
    {"kind":"ledge","x":300,"height":600,"width":260},
    {"kind":"ledge","x":860,"height":150,"width":200},
    {"kind":"ledge","x":1200,"height":300,"width":360},
    {"kind":"ledge","x":1540,"height":150,"width":200},
    {"kind":"ledge","x":2280,"height":150,"width":240},
    {"kind":"ledge","x":2100,"height":300,"width":240},
    {"kind":"ledge","x":2280,"height":450,"width":240}
  ]
}
''';

const labyrinthJson = r'''
{
  "id": "labyrinth",
  "name": "The Labyrinth",
  "theme": "greece",
  "backdrop": "labyrinth",
  "width": 2400,
  "height": 1400,
  "wind": 1,
  "p1": {"x":400,"height":0},
  "p2": {"x":1880,"height":0},
  "itemWeights": {"saw":1.5},
  "pieces": [
    {"kind":"ledge","x":120,"height":150,"width":240},
    {"kind":"ledge","x":970,"height":150,"width":540},
    {"kind":"ledge","x":1620,"height":150,"width":480},
    {"kind":"ledge","x":2300,"height":150,"width":200},
    {"kind":"ledge","x":580,"height":300,"width":440},
    {"kind":"ledge","x":1280,"height":300,"width":320},
    {"kind":"ledge","x":2000,"height":300,"width":480},
    {"kind":"wall","x":960,"base":150,"material":"paper"},
    {"kind":"wall","x":1600,"base":150,"material":"brick"},
    {"kind":"wall","x":520,"base":300,"material":"brick"},
    {"kind":"wall","x":2040,"base":300,"material":"paper"}
  ]
}
''';

const cottonterracesJson = r'''
{
  "id": "cottonterraces",
  "name": "Cotton Terraces",
  "theme": "turkey",
  "backdrop": "cottonterraces",
  "width": 2600,
  "height": 1400,
  "wind": 1,
  "p1": {"x":680,"height":0},
  "p2": {"x":1800,"height":0},
  "itemWeights": {"gasCan":1.5},
  "pieces": [
    {"kind":"airstrike","x":1200,"height":450},
    {"kind":"spring","x":100,"width":60},
    {"kind":"spring","x":460,"width":60},
    {"kind":"spring","x":2500,"width":60},
    {"kind":"ledge","x":300,"height":150,"width":200},
    {"kind":"ledge","x":640,"height":150,"width":200},
    {"kind":"ledge","x":850,"height":300,"width":220},
    {"kind":"ledge","x":1200,"height":450,"width":400},
    {"kind":"ledge","x":1600,"height":300,"width":320},
    {"kind":"ledge","x":2100,"height":150,"width":480}
  ]
}
''';

const lostlibraryJson = r'''
{
  "id": "lostlibrary",
  "name": "Lost Library",
  "theme": "turkey",
  "backdrop": "lostlibrary",
  "width": 2400,
  "height": 1400,
  "wind": 1,
  "p1": {"x":450,"height":0},
  "p2": {"x":1950,"height":0},
  "itemWeights": {"darts":1.5},
  "pieces": [
    {"kind":"ledge","x":350,"height":150,"width":700},
    {"kind":"ledge","x":1250,"height":150,"width":700},
    {"kind":"ledge","x":2100,"height":150,"width":600},
    {"kind":"ledge","x":1100,"height":300,"width":200},
    {"kind":"ledge","x":2000,"height":300,"width":200},
    {"kind":"ledge","x":500,"height":450,"width":1000},
    {"kind":"ledge","x":1550,"height":450,"width":700},
    {"kind":"ledge","x":2250,"height":450,"width":300},
    {"kind":"wall","x":400,"base":150,"material":"paper"},
    {"kind":"wall","x":1450,"base":150,"material":"paper"}
  ]
}
''';

const fairytalecragJson = r'''
{
  "id": "fairytalecrag",
  "name": "Fairytale Crag",
  "theme": "germany",
  "backdrop": "fairytalecrag",
  "width": 2600,
  "height": 1700,
  "wind": 1,
  "p1": {"x":400,"height":0},
  "p2": {"x":2200,"height":0},
  "itemWeights": {"bomb":1.5,"stick":0.7},
  "pieces": [
    {"kind":"pit","x":1400,"width":80},
    {"kind":"ledge","x":1400,"height":120,"width":200},
    {"kind":"liftV","x":600,"from":120,"to":380,"width":180,"speed":120},
    {"kind":"ledge","x":910,"height":150,"width":260},
    {"kind":"ledge","x":1010,"height":300,"width":260},
    {"kind":"ledge","x":910,"height":450,"width":240},
    {"kind":"ledge","x":1295,"height":600,"width":810},
    {"kind":"ledge","x":960,"height":750,"width":200},
    {"kind":"ledge","x":1850,"height":150,"width":400},
    {"kind":"ledge","x":2060,"height":300,"width":380},
    {"kind":"ledge","x":1960,"height":450,"width":360}
  ]
}
''';

// --- Task 13.4 ---

const deepgorgeJson = r'''
{
  "id": "deepgorge",
  "name": "The Deep Gorge",
  "theme": "spain",
  "backdrop": "deepgorge",
  "width": 2400,
  "height": 1700,
  "wind": 1,
  "p1": {"x":600,"height":0},
  "p2": {"x":1800,"height":0},
  "itemWeights": {"stick":0.7},
  "pieces": [
    {"kind":"sea","from":1130,"to":1270},
    {"kind":"ledge","x":1200,"height":120,"width":200},
    {"kind":"ledge","x":300,"height":150,"width":300},
    {"kind":"ledge","x":420,"height":300,"width":300},
    {"kind":"ledge","x":300,"height":450,"width":300},
    {"kind":"ledge","x":420,"height":600,"width":300},
    {"kind":"ledge","x":2100,"height":150,"width":300},
    {"kind":"ledge","x":1980,"height":300,"width":300},
    {"kind":"ledge","x":2100,"height":450,"width":300},
    {"kind":"ledge","x":1980,"height":600,"width":300},
    {"kind":"ledge","x":860,"height":150,"width":180},
    {"kind":"ledge","x":1100,"height":300,"width":200},
    {"kind":"ledge","x":1350,"height":450,"width":200},
    {"kind":"ledge","x":1050,"height":600,"width":200},
    {"kind":"ledge","x":700,"height":750,"width":300},
    {"kind":"ledge","x":1250,"height":750,"width":300},
    {"kind":"ledge","x":1800,"height":750,"width":300}
  ]
}
''';

const skinnybridgeJson = r'''
{
  "id": "skinnybridge",
  "name": "Skinny Bridge",
  "theme": "netherlands",
  "backdrop": "skinnybridge",
  "width": 2400,
  "height": 1250,
  "wind": 1,
  "p1": {"x":600,"height":0},
  "p2": {"x":1800,"height":0},
  "itemWeights": {"darts":1.5},
  "pieces": [
    {"kind":"sea","from":1130,"to":1270},
    {"kind":"ledge","x":1200,"height":120,"width":200},
    {"kind":"liftV","x":960,"from":60,"to":330,"width":180,"speed":120},
    {"kind":"liftV","x":1440,"from":330,"to":60,"width":180,"speed":120},
    {"kind":"ledge","x":120,"height":150,"width":240},
    {"kind":"ledge","x":480,"height":150,"width":200},
    {"kind":"ledge","x":590,"height":300,"width":220},
    {"kind":"ledge","x":720,"height":450,"width":240},
    {"kind":"ledge","x":2280,"height":150,"width":240},
    {"kind":"ledge","x":1920,"height":150,"width":200},
    {"kind":"ledge","x":1810,"height":300,"width":220},
    {"kind":"ledge","x":1680,"height":450,"width":240}
  ]
}
''';

const floatingmarketJson = r'''
{
  "id": "floatingmarket",
  "name": "Floating Market",
  "theme": "thailand",
  "backdrop": "floatingmarket",
  "width": 2800,
  "height": 1300,
  "wind": 1,
  "p1": {"x":600,"height":0},
  "p2": {"x":2300,"height":0},
  "itemWeights": {"bomb":1.5},
  "pieces": [
    {"kind":"sea","from":1000,"to":1140},
    {"kind":"ledge","x":1070,"height":120,"width":200},
    {"kind":"sea","from":1800,"to":1940},
    {"kind":"ledge","x":1870,"height":120,"width":200},
    {"kind":"ledge","x":120,"height":150,"width":240},
    {"kind":"ledge","x":1430,"height":150,"width":200},
    {"kind":"ledge","x":2680,"height":150,"width":240},
    {"kind":"ledge","x":480,"height":300,"width":240},
    {"kind":"ledge","x":1470,"height":300,"width":240},
    {"kind":"ledge","x":2330,"height":300,"width":240}
  ]
}
''';

const windcatchersJson = r'''
{
  "id": "windcatchers",
  "name": "Wind Catchers",
  "theme": "iran",
  "backdrop": "windcatchers",
  "width": 2860,
  "height": 1500,
  "wind": 1,
  "p1": {"x":880,"height":0},
  "p2": {"x":1980,"height":0},
  "itemWeights": {"jetpack":1.5},
  "pieces": [
    {"kind":"fan","x":440,"height":0,"direction":"up","alwaysOn":false,"length":500},
    {"kind":"fan","x":1100,"height":0,"direction":"up","alwaysOn":false,"length":500},
    {"kind":"fan","x":1760,"height":0,"direction":"up","alwaysOn":false,"length":500},
    {"kind":"fan","x":2420,"height":0,"direction":"up","alwaysOn":false,"length":500},
    {"kind":"ledge","x":110,"height":300,"width":220},
    {"kind":"ledge","x":770,"height":300,"width":220},
    {"kind":"ledge","x":1430,"height":300,"width":220},
    {"kind":"ledge","x":2090,"height":300,"width":220},
    {"kind":"ledge","x":2750,"height":300,"width":220},
    {"kind":"ledge","x":140,"height":150,"width":280},
    {"kind":"ledge","x":700,"height":150,"width":200},
    {"kind":"ledge","x":1500,"height":150,"width":200},
    {"kind":"ledge","x":2020,"height":150,"width":200},
    {"kind":"ledge","x":2720,"height":150,"width":280}
  ]
}
''';

const paintedhillJson = r'''
{
  "id": "paintedhill",
  "name": "Painted Hill",
  "theme": "chile",
  "backdrop": "paintedhill",
  "width": 2600,
  "height": 1600,
  "wind": 1,
  "p1": {"x":1060,"height":0},
  "p2": {"x":1680,"height":0},
  "itemWeights": {"saw":1.5},
  "pieces": [
    {"kind":"airstrike","x":1370,"height":0},
    {"kind":"barrier","x":1250,"width":24,"height":100},
    {"kind":"barrier","x":1490,"width":24,"height":100},
    {"kind":"liftV","x":860,"from":100,"to":380,"width":180,"speed":120},
    {"kind":"liftV","x":1880,"from":380,"to":100,"width":180,"speed":120},
    {"kind":"ledge","x":100,"height":150,"width":200},
    {"kind":"ledge","x":440,"height":150,"width":200},
    {"kind":"ledge","x":240,"height":300,"width":200},
    {"kind":"ledge","x":580,"height":300,"width":200},
    {"kind":"ledge","x":400,"height":450,"width":200},
    {"kind":"ledge","x":240,"height":600,"width":200},
    {"kind":"ledge","x":2300,"height":150,"width":600},
    {"kind":"ledge","x":2350,"height":300,"width":500},
    {"kind":"ledge","x":2250,"height":450,"width":400}
  ]
}
''';

// --- Task 13.5 ---

const crookedwharfJson = r'''
{
  "id": "crookedwharf",
  "name": "Crooked Wharf",
  "theme": "norway",
  "backdrop": "crookedwharf",
  "width": 2880,
  "height": 1350,
  "wind": 1,
  "p1": {"x":1100,"height":0},
  "p2": {"x":2350,"height":0},
  "itemWeights": {"mine":1.5},
  "pieces": [
    {"kind":"ledge","x":465,"height":150,"width":930},
    {"kind":"ledge","x":150,"height":300,"width":300},
    {"kind":"ledge","x":250,"height":450,"width":220},
    {"kind":"wall","x":525,"base":150,"material":"paper"},
    {"kind":"ledge","x":830,"height":300,"width":200},
    {"kind":"ledge","x":1725,"height":150,"width":930},
    {"kind":"ledge","x":1410,"height":300,"width":300},
    {"kind":"ledge","x":1480,"height":450,"width":280},
    {"kind":"wall","x":1785,"base":150,"material":"paper"},
    {"kind":"ledge","x":2050,"height":300,"width":200},
    {"kind":"ledge","x":2700,"height":150,"width":360},
    {"kind":"ledge","x":2730,"height":300,"width":300},
    {"kind":"ledge","x":2630,"height":450,"width":220}
  ]
}
''';

const dyevatsJson = r'''
{
  "id": "dyevats",
  "name": "Dye Vats",
  "theme": "morocco",
  "backdrop": "dyevats",
  "width": 2400,
  "height": 1250,
  "wind": 1,
  "p1": {"x":380,"height":0},
  "p2": {"x":2020,"height":0},
  "itemWeights": {"gasCan":1.5},
  "pieces": [
    {"kind":"sea","from":710,"to":850},
    {"kind":"sea","from":1550,"to":1690},
    {"kind":"ledge","x":100,"height":150,"width":200},
    {"kind":"ledge","x":440,"height":150,"width":200},
    {"kind":"ledge","x":780,"height":150,"width":200},
    {"kind":"ledge","x":1620,"height":150,"width":200},
    {"kind":"ledge","x":1960,"height":150,"width":200},
    {"kind":"ledge","x":2300,"height":150,"width":200},
    {"kind":"ledge","x":240,"height":300,"width":200},
    {"kind":"ledge","x":580,"height":300,"width":200},
    {"kind":"ledge","x":1800,"height":300,"width":200},
    {"kind":"ledge","x":2160,"height":300,"width":200}
  ]
}
''';

const ravensbridgeJson = r'''
{
  "id": "ravensbridge",
  "name": "Raven's Bridge",
  "theme": "romania",
  "backdrop": "ravensbridge",
  "width": 2800,
  "height": 1500,
  "wind": 1,
  "p1": {"x":600,"height":0},
  "p2": {"x":2060,"height":0},
  "itemWeights": {"darts":1.5},
  "pieces": [
    {"kind":"quadcopter","x":1330,"height":300},
    {"kind":"ledge","x":500,"height":300,"width":600},
    {"kind":"ledge","x":1330,"height":300,"width":740},
    {"kind":"ledge","x":2080,"height":300,"width":440},
    {"kind":"ledge","x":860,"height":150,"width":200},
    {"kind":"ledge","x":1740,"height":150,"width":200},
    {"kind":"ledge","x":120,"height":150,"width":240},
    {"kind":"ledge","x":290,"height":450,"width":300},
    {"kind":"ledge","x":2310,"height":450,"width":300},
    {"kind":"ledge","x":2490,"height":600,"width":300},
    {"kind":"ledge","x":2320,"height":750,"width":240},
    {"kind":"ledge","x":2680,"height":150,"width":240}
  ]
}
''';

const saltcathedralJson = r'''
{
  "id": "saltcathedral",
  "name": "Salt Cathedral",
  "theme": "romania",
  "backdrop": "saltcathedral",
  "width": 2400,
  "height": 1700,
  "wind": 1,
  "p1": {"x":500,"height":0},
  "p2": {"x":1900,"height":0},
  "itemWeights": {"mine":1.5},
  "pieces": [
    {"kind":"sea","from":880,"to":1020},
    {"kind":"ledge","x":950,"height":120,"width":200},
    {"kind":"sea","from":1380,"to":1520},
    {"kind":"ledge","x":1450,"height":120,"width":200},
    {"kind":"liftV","x":1200,"from":120,"to":340,"width":180,"speed":120},
    {"kind":"ledge","x":380,"height":150,"width":360},
    {"kind":"ledge","x":580,"height":300,"width":280},
    {"kind":"ledge","x":740,"height":450,"width":280},
    {"kind":"ledge","x":880,"height":600,"width":240},
    {"kind":"ledge","x":2020,"height":150,"width":360},
    {"kind":"ledge","x":1820,"height":300,"width":280},
    {"kind":"ledge","x":1660,"height":450,"width":280},
    {"kind":"ledge","x":1520,"height":600,"width":240},
    {"kind":"ledge","x":1200,"height":750,"width":200}
  ]
}
''';

const sinkholeJson = r'''
{
  "id": "sinkhole",
  "name": "The Sinkhole",
  "theme": "mexico",
  "backdrop": "sinkhole",
  "width": 2200,
  "height": 1700,
  "wind": 1,
  "p1": {"x":600,"height":0},
  "p2": {"x":2020,"height":0},
  "itemWeights": {"stick":0.7},
  "pieces": [
    {"kind":"sea","from":1280,"to":1420},
    {"kind":"ledge","x":1350,"height":120,"width":260},
    {"kind":"ledge","x":170,"height":150,"width":340},
    {"kind":"ledge","x":610,"height":300,"width":340},
    {"kind":"ledge","x":1030,"height":450,"width":300},
    {"kind":"ledge","x":1500,"height":600,"width":280},
    {"kind":"ledge","x":1600,"height":300,"width":200},
    {"kind":"ledge","x":1700,"height":450,"width":200},
    {"kind":"ledge","x":1760,"height":150,"width":200},
    {"kind":"ledge","x":1960,"height":750,"width":480}
  ]
}
''';

// --- Task 13.6 ---

const buriedbelfryJson = r'''
{
  "id": "buriedbelfry",
  "name": "Buried Belfry",
  "theme": "mexico",
  "backdrop": "buriedbelfry",
  "width": 2600,
  "height": 1500,
  "wind": 1,
  "p1": {"x":450,"height":0},
  "p2": {"x":2250,"height":0},
  "itemWeights": {"gasCan":1.5},
  "pieces": [
    {"kind":"lava","from":700,"to":840},
    {"kind":"ledge","x":770,"height":120,"width":240},
    {"kind":"lava","from":1860,"to":2000},
    {"kind":"ledge","x":1930,"height":120,"width":240},
    {"kind":"ledge","x":300,"height":150,"width":300},
    {"kind":"ledge","x":500,"height":300,"width":240},
    {"kind":"ledge","x":1150,"height":150,"width":240},
    {"kind":"ledge","x":1250,"height":300,"width":240},
    {"kind":"ledge","x":1150,"height":450,"width":240},
    {"kind":"ledge","x":1250,"height":600,"width":220},
    {"kind":"ledge","x":2400,"height":150,"width":400},
    {"kind":"ledge","x":2300,"height":300,"width":240}
  ]
}
''';

const desertdrawingsJson = r'''
{
  "id": "desertdrawings",
  "name": "Desert Drawings",
  "theme": "peru",
  "backdrop": "desertdrawings",
  "width": 2800,
  "height": 1200,
  "wind": 1,
  "p1": {"x":900,"height":0},
  "p2": {"x":1900,"height":0},
  "itemWeights": {"darts":1.5},
  "pieces": [
    {"kind":"airstrike","x":1400,"height":0},
    {"kind":"fan","x":40,"height":600,"direction":"right","alwaysOn":false,"length":800},
    {"kind":"fan","x":2760,"height":600,"direction":"left","alwaysOn":false,"length":800},
    {"kind":"ledge","x":750,"height":150,"width":1100},
    {"kind":"ledge","x":2050,"height":150,"width":1100},
    {"kind":"ledge","x":1150,"height":300,"width":1500},
    {"kind":"ledge","x":2350,"height":300,"width":500},
    {"kind":"ledge","x":550,"height":450,"width":700},
    {"kind":"ledge","x":1750,"height":450,"width":1300}
  ]
}
''';

const reedislandsJson = r'''
{
  "id": "reedislands",
  "name": "Reed Islands",
  "theme": "peru",
  "backdrop": "reedislands",
  "width": 2800,
  "height": 1250,
  "wind": 1,
  "p1": {"x":700,"height":0},
  "p2": {"x":2100,"height":0},
  "itemWeights": {"bomb":1.5},
  "pieces": [
    {"kind":"sea","from":900,"to":1040},
    {"kind":"ledge","x":970,"height":120,"width":200},
    {"kind":"sea","from":1760,"to":1900},
    {"kind":"ledge","x":1830,"height":120,"width":200},
    {"kind":"ledge","x":300,"height":150,"width":300},
    {"kind":"ledge","x":480,"height":300,"width":240},
    {"kind":"ledge","x":1330,"height":150,"width":220},
    {"kind":"ledge","x":1450,"height":300,"width":220},
    {"kind":"ledge","x":1330,"height":450,"width":200},
    {"kind":"ledge","x":2500,"height":150,"width":300},
    {"kind":"ledge","x":2320,"height":300,"width":240}
  ]
}
''';

const woodendomesJson = r'''
{
  "id": "woodendomes",
  "name": "Wooden Domes",
  "theme": "russia",
  "backdrop": "woodendomes",
  "width": 2400,
  "height": 1700,
  "wind": 1,
  "p1": {"x":480,"height":0},
  "p2": {"x":1940,"height":0},
  "itemWeights": {"stick":0.7},
  "pieces": [
    {"kind":"spring","x":280,"width":60},
    {"kind":"spring","x":2140,"width":60},
    {"kind":"ledge","x":600,"height":150,"width":200},
    {"kind":"ledge","x":1000,"height":150,"width":200},
    {"kind":"ledge","x":1400,"height":150,"width":200},
    {"kind":"ledge","x":1800,"height":150,"width":200},
    {"kind":"ledge","x":800,"height":300,"width":200},
    {"kind":"ledge","x":1200,"height":300,"width":200},
    {"kind":"ledge","x":1600,"height":300,"width":200},
    {"kind":"ledge","x":1000,"height":450,"width":200},
    {"kind":"ledge","x":1400,"height":450,"width":200},
    {"kind":"ledge","x":1200,"height":600,"width":200}
  ]
}
''';

const grandcascadeJson = r'''
{
  "id": "grandcascade",
  "name": "Grand Cascade",
  "theme": "russia",
  "backdrop": "grandcascade",
  "width": 2600,
  "height": 1500,
  "wind": 1,
  "p1": {"x":560,"height":0},
  "p2": {"x":2040,"height":0},
  "itemWeights": {"mine":1.5},
  "pieces": [
    {"kind":"spring","x":1150,"width":60},
    {"kind":"spring","x":1450,"width":60},
    {"kind":"ledge","x":250,"height":450,"width":500},
    {"kind":"ledge","x":600,"height":300,"width":500},
    {"kind":"ledge","x":850,"height":150,"width":400},
    {"kind":"ledge","x":2400,"height":600,"width":400},
    {"kind":"ledge","x":2150,"height":450,"width":360},
    {"kind":"ledge","x":1900,"height":300,"width":320},
    {"kind":"ledge","x":1700,"height":150,"width":300}
  ]
}
''';

// --- Task 13.7 ---

const valleyofthemoonJson = r'''
{
  "id": "valleyofthemoon",
  "name": "Valley of the Moon",
  "theme": "jordan",
  "backdrop": "valleyofthemoon",
  "width": 2800,
  "height": 1500,
  "wind": 1,
  "p1": {"x":600,"height":0},
  "p2": {"x":2400,"height":0},
  "itemWeights": {"jetpack":1.5},
  "pieces": [
    {"kind":"quadcopter","x":1500,"height":300},
    {"kind":"barrier","x":1150,"width":24,"height":100},
    {"kind":"barrier","x":2150,"width":24,"height":100},
    {"kind":"ledge","x":170,"height":150,"width":340},
    {"kind":"ledge","x":100,"height":300,"width":200},
    {"kind":"ledge","x":500,"height":450,"width":600},
    {"kind":"ledge","x":840,"height":300,"width":200},
    {"kind":"ledge","x":980,"height":150,"width":180},
    {"kind":"ledge","x":1380,"height":150,"width":200},
    {"kind":"ledge","x":1500,"height":300,"width":360},
    {"kind":"ledge","x":1800,"height":150,"width":300},
    {"kind":"ledge","x":2500,"height":150,"width":300},
    {"kind":"ledge","x":2400,"height":300,"width":240},
    {"kind":"ledge","x":2550,"height":450,"width":200}
  ]
}
''';

const ovalplazaJson = r'''
{
  "id": "ovalplaza",
  "name": "Oval Plaza",
  "theme": "jordan",
  "backdrop": "ovalplaza",
  "width": 2600,
  "height": 1300,
  "wind": 1,
  "p1": {"x":400,"height":0},
  "p2": {"x":2200,"height":0},
  "itemWeights": {"saw":1.5},
  "pieces": [
    {"kind":"missile","x":1300,"height":0},
    {"kind":"barrier","x":1150,"width":24,"height":100},
    {"kind":"barrier","x":1450,"width":24,"height":100},
    {"kind":"barrier","x":650,"width":24,"height":100},
    {"kind":"barrier","x":1950,"width":24,"height":100},
    {"kind":"ledge","x":240,"height":150,"width":480},
    {"kind":"ledge","x":640,"height":300,"width":480},
    {"kind":"ledge","x":1300,"height":450,"width":1000},
    {"kind":"ledge","x":1960,"height":300,"width":480},
    {"kind":"ledge","x":2360,"height":150,"width":480}
  ]
}
''';

const stiltvillageJson = r'''
{
  "id": "stiltvillage",
  "name": "Stilt Village",
  "theme": "cambodia",
  "backdrop": "stiltvillage",
  "width": 2600,
  "height": 1450,
  "wind": 1,
  "p1": {"x":600,"height":0},
  "p2": {"x":2000,"height":0},
  "itemWeights": {"bomb":1.5},
  "pieces": [
    {"kind":"liftH","from":1210,"to":1390,"height":400,"width":200,"speed":120},
    {"kind":"ledge","x":250,"height":300,"width":500},
    {"kind":"ledge","x":580,"height":150,"width":200},
    {"kind":"ledge","x":740,"height":300,"width":200},
    {"kind":"ledge","x":900,"height":450,"width":400},
    {"kind":"ledge","x":1700,"height":450,"width":400},
    {"kind":"ledge","x":1860,"height":300,"width":200},
    {"kind":"ledge","x":2020,"height":150,"width":200},
    {"kind":"ledge","x":2350,"height":300,"width":500}
  ]
}
''';

const sevenstepsJson = r'''
{
  "id": "sevensteps",
  "name": "Seven Steps",
  "theme": "cambodia",
  "backdrop": "sevensteps",
  "width": 2400,
  "height": 1800,
  "wind": 1,
  "p1": {"x":400,"height":0},
  "p2": {"x":1900,"height":0},
  "itemWeights": {"stick":0.7},
  "pieces": [
    {"kind":"spring","x":2150,"width":60},
    {"kind":"ledge","x":340,"height":150,"width":200},
    {"kind":"ledge","x":460,"height":300,"width":200},
    {"kind":"ledge","x":580,"height":450,"width":200},
    {"kind":"ledge","x":700,"height":600,"width":200},
    {"kind":"ledge","x":950,"height":750,"width":300},
    {"kind":"ledge","x":1070,"height":600,"width":260},
    {"kind":"ledge","x":1255,"height":450,"width":350},
    {"kind":"ledge","x":1440,"height":300,"width":420},
    {"kind":"ledge","x":1750,"height":150,"width":600}
  ]
}
''';

const sunrisecraterJson = r'''
{
  "id": "sunrisecrater",
  "name": "Sunrise Crater",
  "theme": "korea",
  "backdrop": "sunrisecrater",
  "width": 2600,
  "height": 1400,
  "wind": 1,
  "p1": {"x":500,"height":0},
  "p2": {"x":2100,"height":0},
  "itemWeights": {"mine":1.5},
  "pieces": [
    {"kind":"airstrike","x":1300,"height":0},
    {"kind":"ledge","x":200,"height":450,"width":400},
    {"kind":"ledge","x":500,"height":300,"width":400},
    {"kind":"ledge","x":750,"height":150,"width":300},
    {"kind":"ledge","x":2400,"height":450,"width":400},
    {"kind":"ledge","x":2100,"height":300,"width":400},
    {"kind":"ledge","x":1850,"height":150,"width":300}
  ]
}
''';

// --- Task 13.8 ---

const moonlitrampartJson = r'''
{
  "id": "moonlitrampart",
  "name": "Moonlit Rampart",
  "theme": "korea",
  "backdrop": "moonlitrampart",
  "width": 2800,
  "height": 1400,
  "wind": 1,
  "p1": {"x":800,"height":0},
  "p2": {"x":2100,"height":0},
  "itemWeights": {"darts":1.5},
  "pieces": [
    {"kind":"ledge","x":200,"height":150,"width":400},
    {"kind":"ledge","x":680,"height":300,"width":440},
    {"kind":"ledge","x":1160,"height":150,"width":400},
    {"kind":"ledge","x":1620,"height":450,"width":400},
    {"kind":"ledge","x":2080,"height":300,"width":400},
    {"kind":"ledge","x":2570,"height":150,"width":460},
    {"kind":"wall","x":560,"base":300,"material":"brick"},
    {"kind":"wall","x":1980,"base":300,"material":"brick"}
  ]
}
''';

const copperroofsJson = r'''
{
  "id": "copperroofs",
  "name": "Copper Roofs",
  "theme": "canada",
  "backdrop": "copperroofs",
  "width": 2400,
  "height": 1700,
  "wind": 1,
  "p1": {"x":450,"height":0},
  "p2": {"x":2250,"height":0},
  "itemWeights": {"bomb":1.5,"stick":0.7},
  "pieces": [
    {"kind":"liftV","x":2000,"from":120,"to":380,"width":180,"speed":120},
    {"kind":"ledge","x":1000,"height":150,"width":1600},
    {"kind":"ledge","x":520,"height":300,"width":240},
    {"kind":"ledge","x":1680,"height":300,"width":240},
    {"kind":"ledge","x":680,"height":450,"width":240},
    {"kind":"ledge","x":1520,"height":450,"width":240},
    {"kind":"ledge","x":840,"height":600,"width":240},
    {"kind":"ledge","x":1360,"height":600,"width":240},
    {"kind":"ledge","x":1100,"height":750,"width":280}
  ]
}
''';

const thunderfallsJson = r'''
{
  "id": "thunderfalls",
  "name": "Thunder Falls",
  "theme": "canada",
  "backdrop": "thunderfalls",
  "width": 2600,
  "height": 1600,
  "wind": 1,
  "p1": {"x":650,"height":0},
  "p2": {"x":1950,"height":0},
  "itemWeights": {"jetpack":1.5,"darts":1.3},
  "pieces": [
    {"kind":"sea","from":900,"to":1040},
    {"kind":"ledge","x":970,"height":120,"width":200},
    {"kind":"sea","from":1560,"to":1700},
    {"kind":"ledge","x":1630,"height":120,"width":200},
    {"kind":"fan","x":1300,"height":0,"direction":"up","alwaysOn":false,"length":700},
    {"kind":"ledge","x":150,"height":150,"width":300},
    {"kind":"ledge","x":350,"height":300,"width":300},
    {"kind":"ledge","x":550,"height":450,"width":300},
    {"kind":"ledge","x":650,"height":600,"width":300},
    {"kind":"ledge","x":2450,"height":150,"width":300},
    {"kind":"ledge","x":2250,"height":300,"width":300},
    {"kind":"ledge","x":2050,"height":450,"width":300},
    {"kind":"ledge","x":1950,"height":600,"width":300}
  ]
}
''';

const doubledeckJson = r'''
{
  "id": "doubledeck",
  "name": "Double Deck",
  "theme": "portugal",
  "backdrop": "doubledeck",
  "width": 2800,
  "height": 1500,
  "wind": 1,
  "p1": {"x":650,"height":0},
  "p2": {"x":2150,"height":0},
  "itemWeights": {"saw":1.5},
  "pieces": [
    {"kind":"sea","from":1330,"to":1470},
    {"kind":"liftV","x":200,"from":120,"to":330,"width":180,"speed":200},
    {"kind":"liftV","x":2600,"from":330,"to":120,"width":180,"speed":200},
    {"kind":"ledge","x":900,"height":120,"width":400},
    {"kind":"ledge","x":1400,"height":120,"width":300},
    {"kind":"ledge","x":1900,"height":120,"width":400},
    {"kind":"ledge","x":1030,"height":300,"width":200},
    {"kind":"ledge","x":1770,"height":300,"width":200},
    {"kind":"ledge","x":650,"height":450,"width":500},
    {"kind":"ledge","x":1400,"height":450,"width":500},
    {"kind":"ledge","x":2150,"height":450,"width":500}
  ]
}
''';

const caveoflightJson = r'''
{
  "id": "caveoflight",
  "name": "Cave of Light",
  "theme": "portugal",
  "backdrop": "caveoflight",
  "width": 2200,
  "height": 1500,
  "wind": 1,
  "p1": {"x":450,"height":0},
  "p2": {"x":1750,"height":0},
  "itemWeights": {"mine":1.5},
  "pieces": [
    {"kind":"airstrike","x":1100,"height":0},
    {"kind":"spring","x":700,"width":60},
    {"kind":"spring","x":1500,"width":60},
    {"kind":"ledge","x":170,"height":150,"width":340},
    {"kind":"ledge","x":350,"height":300,"width":300},
    {"kind":"ledge","x":150,"height":450,"width":300},
    {"kind":"ledge","x":450,"height":600,"width":300},
    {"kind":"ledge","x":2030,"height":150,"width":340},
    {"kind":"ledge","x":1850,"height":300,"width":300},
    {"kind":"ledge","x":2050,"height":450,"width":300},
    {"kind":"ledge","x":1750,"height":600,"width":300}
  ]
}
''';

// --- Task 13.9 ---

const capeofstormsJson = r'''
{
  "id": "capeofstorms",
  "name": "Cape of Storms",
  "theme": "southafrica",
  "backdrop": "capeofstorms",
  "width": 2400,
  "height": 1600,
  "wind": 1.4,
  "p1": {"x":600,"height":0},
  "p2": {"x":1800,"height":0},
  "itemWeights": {"stick":0.7},
  "pieces": [
    {"kind":"sea","from":0,"to":200},
    {"kind":"sea","from":2200,"to":2400},
    {"kind":"fan","x":40,"height":300,"direction":"right","alwaysOn":false,"length":700},
    {"kind":"fan","x":2360,"height":600,"direction":"left","alwaysOn":false,"length":700},
    {"kind":"ledge","x":450,"height":150,"width":300},
    {"kind":"ledge","x":650,"height":300,"width":300},
    {"kind":"ledge","x":850,"height":450,"width":300},
    {"kind":"ledge","x":1020,"height":600,"width":280},
    {"kind":"ledge","x":1220,"height":750,"width":240},
    {"kind":"ledge","x":1950,"height":150,"width":300},
    {"kind":"ledge","x":1750,"height":300,"width":300},
    {"kind":"ledge","x":1550,"height":450,"width":300},
    {"kind":"ledge","x":1430,"height":600,"width":260}
  ]
}
''';

const roundhousesJson = r'''
{
  "id": "roundhouses",
  "name": "Round Houses",
  "theme": "southafrica",
  "backdrop": "roundhouses",
  "width": 2800,
  "height": 1500,
  "wind": 1,
  "p1": {"x":500,"height":0},
  "p2": {"x":2300,"height":0},
  "itemWeights": {"mine":1.5},
  "pieces": [
    {"kind":"quadcopter","x":1400,"height":300},
    {"kind":"pit","x":1340,"width":80},
    {"kind":"ledge","x":1400,"height":150,"width":520},
    {"kind":"ledge","x":1400,"height":300,"width":360},
    {"kind":"ledge","x":800,"height":300,"width":400},
    {"kind":"ledge","x":610,"height":150,"width":180},
    {"kind":"ledge","x":2000,"height":300,"width":400},
    {"kind":"ledge","x":2190,"height":150,"width":180},
    {"kind":"ledge","x":2520,"height":300,"width":240},
    {"kind":"ledge","x":2690,"height":150,"width":220}
  ]
}
''';

const thatchedvalleyJson = r'''
{
  "id": "thatchedvalley",
  "name": "Thatched Valley",
  "theme": "japan",
  "backdrop": "thatchedvalley",
  "width": 2600,
  "height": 1300,
  "wind": 1,
  "p1": {"x":620,"height":0},
  "p2": {"x":2420,"height":0},
  "itemWeights": {"bomb":1.5},
  "pieces": [
    {"kind":"missile","x":1520,"height":0},
    {"kind":"barrier","x":1400,"width":24,"height":100},
    {"kind":"barrier","x":1640,"width":24,"height":100},
    {"kind":"ledge","x":270,"height":150,"width":220},
    {"kind":"ledge","x":730,"height":150,"width":220},
    {"kind":"ledge","x":500,"height":300,"width":320},
    {"kind":"ledge","x":1600,"height":150,"width":200},
    {"kind":"ledge","x":1960,"height":150,"width":200},
    {"kind":"ledge","x":1780,"height":300,"width":240},
    {"kind":"ledge","x":2330,"height":150,"width":180},
    {"kind":"ledge","x":2490,"height":300,"width":220}
  ]
}
''';

const forbiddencourtJson = r'''
{
  "id": "forbiddencourt",
  "name": "Forbidden Court",
  "theme": "china",
  "backdrop": "forbiddencourt",
  "width": 2400,
  "height": 1350,
  "wind": 1,
  "p1": {"x":520,"height":0},
  "p2": {"x":1880,"height":0},
  "itemWeights": {"stick":1.5,"darts":1.3,"saw":1.4,"bomb":1.3},
  "pieces": [
    {"kind":"airstrike","x":1200,"height":150},
    {"kind":"ledge","x":1200,"height":150,"width":1400},
    {"kind":"ledge","x":1200,"height":300,"width":800},
    {"kind":"ledge","x":1200,"height":450,"width":400},
    {"kind":"wall","x":640,"base":150,"material":"brick"},
    {"kind":"wall","x":1760,"base":150,"material":"brick"},
    {"kind":"ledge","x":100,"height":150,"width":200},
    {"kind":"ledge","x":240,"height":300,"width":200},
    {"kind":"ledge","x":100,"height":450,"width":200},
    {"kind":"ledge","x":2300,"height":150,"width":200},
    {"kind":"ledge","x":2160,"height":300,"width":200},
    {"kind":"ledge","x":2300,"height":450,"width":200}
  ]
}
''';

const harbourgateJson = r'''
{
  "id": "harbourgate",
  "name": "Harbour Gate",
  "theme": "india",
  "backdrop": "harbourgate",
  "width": 2600,
  "height": 1400,
  "wind": 1,
  "p1": {"x":720,"height":0},
  "p2": {"x":2100,"height":0},
  "itemWeights": {"darts":1.5},
  "pieces": [
    {"kind":"sea","from":360,"to":500},
    {"kind":"ledge","x":430,"height":120,"width":240},
    {"kind":"pit","x":2350,"width":80},
    {"kind":"liftV","x":1900,"from":120,"to":380,"width":180,"speed":120},
    {"kind":"ledge","x":1100,"height":450,"width":600},
    {"kind":"ledge","x":1110,"height":150,"width":180},
    {"kind":"ledge","x":730,"height":300,"width":220},
    {"kind":"ledge","x":780,"height":150,"width":180},
    {"kind":"ledge","x":1470,"height":300,"width":220},
    {"kind":"ledge","x":1660,"height":150,"width":200}
  ]
}
''';

// --- Task 13.10 ---

const lostlighthouseJson = r'''
{
  "id": "lostlighthouse",
  "name": "Lost Lighthouse",
  "theme": "egypt",
  "backdrop": "lostlighthouse",
  "width": 2200,
  "height": 1800,
  "wind": 1,
  "p1": {"x":300,"height":0},
  "p2": {"x":1900,"height":0},
  "itemWeights": {"jetpack":1.5},
  "pieces": [
    {"kind":"sea","from":0,"to":100},
    {"kind":"sea","from":2100,"to":2200},
    {"kind":"fan","x":520,"height":0,"direction":"up","alwaysOn":false,"length":700},
    {"kind":"liftV","x":1700,"from":120,"to":380,"width":180,"speed":120},
    {"kind":"ledge","x":1100,"height":150,"width":840},
    {"kind":"ledge","x":1100,"height":300,"width":600},
    {"kind":"ledge","x":850,"height":450,"width":300},
    {"kind":"ledge","x":1350,"height":450,"width":300},
    {"kind":"ledge","x":1100,"height":600,"width":400},
    {"kind":"ledge","x":1100,"height":750,"width":200}
  ]
}
''';

const giantsstairsJson = r'''
{
  "id": "giantsstairs",
  "name": "Giant's Stairs",
  "theme": "uk",
  "backdrop": "giantsstairs",
  "width": 2700,
  "height": 1300,
  "wind": 1,
  "p1": {"x":800,"height":0},
  "p2": {"x":2050,"height":0},
  "itemWeights": {"mine":1.5},
  "pieces": [
    {"kind":"sea","from":0,"to":180},
    {"kind":"pit","x":2600,"width":60},
    {"kind":"ledge","x":360,"height":120,"width":200},
    {"kind":"ledge","x":650,"height":270,"width":200},
    {"kind":"ledge","x":940,"height":420,"width":200},
    {"kind":"ledge","x":1230,"height":300,"width":200},
    {"kind":"ledge","x":1520,"height":150,"width":200},
    {"kind":"ledge","x":1810,"height":270,"width":200},
    {"kind":"ledge","x":2100,"height":420,"width":200},
    {"kind":"ledge","x":2390,"height":150,"width":200}
  ]
}
''';

const geyserfieldJson = r'''
{
  "id": "geyserfield",
  "name": "Geyser Field",
  "theme": "us",
  "backdrop": "geyserfield",
  "width": 2800,
  "height": 1350,
  "wind": 1,
  "p1": {"x":700,"height":0},
  "p2": {"x":2100,"height":0},
  "itemWeights": {"gasCan":1.5},
  "pieces": [
    {"kind":"fan","x":400,"height":0,"direction":"up","alwaysOn":false,"length":600},
    {"kind":"fan","x":1100,"height":0,"direction":"up","alwaysOn":false,"length":600},
    {"kind":"fan","x":1700,"height":0,"direction":"up","alwaysOn":false,"length":600},
    {"kind":"fan","x":2400,"height":0,"direction":"up","alwaysOn":false,"length":600},
    {"kind":"spring","x":150,"width":60},
    {"kind":"spring","x":2650,"width":60},
    {"kind":"ledge","x":660,"height":450,"width":200},
    {"kind":"ledge","x":820,"height":300,"width":200},
    {"kind":"ledge","x":870,"height":150,"width":180},
    {"kind":"ledge","x":1400,"height":150,"width":200},
    {"kind":"ledge","x":1470,"height":300,"width":180},
    {"kind":"ledge","x":1360,"height":450,"width":200},
    {"kind":"ledge","x":1930,"height":150,"width":180},
    {"kind":"ledge","x":1980,"height":300,"width":200},
    {"kind":"ledge","x":2140,"height":450,"width":200}
  ]
}
''';

const twelveroadsJson = r'''
{
  "id": "twelveroads",
  "name": "Twelve Roads",
  "theme": "france",
  "backdrop": "twelveroads",
  "width": 2600,
  "height": 1400,
  "wind": 1,
  "p1": {"x":600,"height":0},
  "p2": {"x":2000,"height":0},
  "itemWeights": {"saw":1.5},
  "pieces": [
    {"kind":"missile","x":1300,"height":0},
    {"kind":"barrier","x":1180,"width":24,"height":100},
    {"kind":"barrier","x":1420,"width":24,"height":100},
    {"kind":"barrier","x":500,"width":24,"height":100},
    {"kind":"barrier","x":2100,"width":24,"height":100},
    {"kind":"ledge","x":1300,"height":450,"width":600},
    {"kind":"ledge","x":980,"height":150,"width":200},
    {"kind":"ledge","x":900,"height":300,"width":200},
    {"kind":"ledge","x":1620,"height":150,"width":200},
    {"kind":"ledge","x":1700,"height":300,"width":200},
    {"kind":"ledge","x":120,"height":150,"width":240},
    {"kind":"ledge","x":2480,"height":150,"width":240}
  ]
}
''';

const underthevolcanoJson = r'''
{
  "id": "underthevolcano",
  "name": "Under the Volcano",
  "theme": "italy",
  "backdrop": "underthevolcano",
  "width": 2600,
  "height": 1400,
  "wind": 1,
  "p1": {"x":400,"height":0},
  "p2": {"x":2200,"height":0},
  "p3": {"x":1450,"height":300},
  "p4": {"x":1140,"height":0},
  "itemWeights": {"gasCan":1.5},
  "pieces": [
    {"kind":"lava","from":960,"to":1100},
    {"kind":"lava","from":1500,"to":1640},
    {"kind":"barrier","x":830,"width":24,"height":100},
    {"kind":"barrier","x":1770,"width":24,"height":100},
    {"kind":"ledge","x":180,"height":150,"width":360},
    {"kind":"ledge","x":630,"height":150,"width":260},
    {"kind":"ledge","x":1030,"height":150,"width":260},
    {"kind":"ledge","x":1570,"height":150,"width":260},
    {"kind":"ledge","x":1970,"height":150,"width":260},
    {"kind":"ledge","x":2420,"height":150,"width":360},
    {"kind":"ledge","x":450,"height":300,"width":400},
    {"kind":"ledge","x":1300,"height":300,"width":400},
    {"kind":"ledge","x":2150,"height":300,"width":400},
    {"kind":"wall","x":90,"base":150,"material":"paper"},
    {"kind":"wall","x":2510,"base":150,"material":"paper"}
  ]
}
''';

/// The arenas in this file, in loop order (they come after arena_data.dart's own).
const arenaData2 = <String>[
  fujimirrorJson, pillarforestJson, endlessstepsJson, forestofcolumnsJson, drawbridgeJson, // Task 13.1
  foggateJson, doublewallsJson, rialtostepsJson, thousandpoolsJson, threesistersJson, // Task 13.2
  pillarsoftheskyJson, labyrinthJson, cottonterracesJson, lostlibraryJson, fairytalecragJson, // Task 13.3
  deepgorgeJson, skinnybridgeJson, floatingmarketJson, windcatchersJson, paintedhillJson, // Task 13.4
  crookedwharfJson, dyevatsJson, ravensbridgeJson, saltcathedralJson, sinkholeJson, // Task 13.5
  buriedbelfryJson, desertdrawingsJson, reedislandsJson, woodendomesJson, grandcascadeJson, // Task 13.6
  valleyofthemoonJson, ovalplazaJson, stiltvillageJson, sevenstepsJson, sunrisecraterJson, // Task 13.7
  moonlitrampartJson, copperroofsJson, thunderfallsJson, doubledeckJson, caveoflightJson, // Task 13.8
  capeofstormsJson, roundhousesJson, thatchedvalleyJson, forbiddencourtJson, harbourgateJson, // Task 13.9
  lostlighthouseJson, giantsstairsJson, geyserfieldJson, twelveroadsJson, underthevolcanoJson, // Task 13.10
];
