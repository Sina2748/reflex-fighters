// The game's arenas, as JSON (see Arena.toJson / Arena.fromJson in arenas.dart).
//
// To add an arena to the game: build it in the Test Lab's "Arena builder",
// press Export, paste the block it gives you below (it is one `const ...Json
// = r'''...''';`), and add its name to [arenaData] at the bottom. The order
// of [arenaData] is the order the arena loop goes through them.
//
// The arena's "id" must be different from every other arena's.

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
  "p1": {"x":850,"height":0},
  "p2": {"x":1680,"height":0},
  "itemWeights": {},
  "pieces": [
    {"kind":"wall","x":460,"base":610,"material":"brick"},
    {"kind":"wall","x":1270,"base":840,"material":"brick"},
    {"kind":"wall","x":1770,"base":0,"material":"paper"},
    {"kind":"wall","x":360,"base":0,"material":"paper"},
    {"kind":"floor","x":1050,"height":600,"material":"paper"},
    {"kind":"floor","x":490,"height":610,"material":"paper"},
    {"kind":"floor","x":690,"height":840,"material":"cement"},
    {"kind":"floor","x":980,"height":840,"material":"cement"},
    {"kind":"floor","x":1270,"height":840,"material":"cement"},
    {"kind":"floor","x":1560,"height":840,"material":"cement"},
    {"kind":"floor","x":1700,"height":610,"material":"paper"},
    {"kind":"floor","x":650,"height":490,"material":"brick"},
    {"kind":"floor","x":1040,"height":400,"material":"brick"},
    {"kind":"floor","x":1490,"height":490,"material":"brick"},
    {"kind":"missile","x":680,"height":840},
    {"kind":"robot","x":970,"height":840},
    {"kind":"launcher","x":1570,"height":840},
    {"kind":"fan","x":510,"height":0,"direction":"right","alwaysOn":false,"length":700},
    {"kind":"fan","x":2220,"height":0,"direction":"right","alwaysOn":false,"length":700},
    {"kind":"sea","from":1050,"to":1450},
    {"kind":"liftV","x":1950,"from":70,"to":1160,"width":200,"speed":150},
    {"kind":"liftV","x":270,"from":380,"to":1160,"width":200,"speed":150},
    {"kind":"liftH","from":270,"to":2110,"height":1060,"width":200,"speed":150},
    {"kind":"ledge","x":310,"height":300,"width":320},
    {"kind":"ledge","x":2180,"height":300,"width":320},
    {"kind":"ledge","x":1730,"height":300,"width":320},
    {"kind":"ledge","x":1280,"height":300,"width":320},
    {"kind":"ledge","x":790,"height":300,"width":320},
    {"kind":"ledge","x":1040,"height":170,"width":180},
    {"kind":"ledge","x":1530,"height":170,"width":180},
    {"kind":"ledge","x":100,"height":170,"width":180}
  ]
}
''';

const arenaData = [deskJson, dungeonJson, templeJson, shipJson, volcanoJson, volcano2Json, test001Json];
