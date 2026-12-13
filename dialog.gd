class_name Dlg

const NAMES := ["Joe", "Maria", "Big Tony", "Mrs. Lee", "Old Pete", "Sam", "Dana", "Rico", "Nina", "Mr. Park", "Lucy", "Hank", "Rosa", "Eddie", "Tina", "Jack", "Mika", "Carl", "Ana", "Ben"]

static func pick_name() -> String:
	return NAMES.pick_random()

static func pick_role(farm: bool) -> String:
	if farm and randf() < 0.7:
		return "farmer"
	return ["citizen", "citizen", "merchant", "driver", "student"].pick_random()

static func chat(nm: String, role: String) -> Array:
	var pool: Array = Lang.a("chat_" + role)
	if pool.is_empty():
		pool = Lang.a("chat_merchant")
	var l: Array = [nm + ": " + Lang.a("greet").pick_random(), nm + ": " + pool.pick_random()]
	if randf() < 0.5:
		l.append(nm + ": " + pool.pick_random())
	if randf() < 0.4:
		l.append(nm + ": " + Lang.a("lore").pick_random())
	l.append(nm + ": " + Lang.a("bye").pick_random())
	return l

# giver = id landmark pemberi, to = tujuan, car = wajib pakai kendaraan
const QUESTS := [
	{"giver": "plaza", "type": "reach", "to": "cityhall", "car": false, "reward": 200},
	{"giver": "cityhall", "type": "reach", "to": "hospital", "car": false, "reward": 250},
	{"giver": "hospital", "type": "reach", "to": "harbor", "car": true, "reward": 500},
	{"giver": "harbor", "type": "reach", "to": "steelyard", "car": true, "reward": 600},
	{"giver": "steelyard", "type": "kill", "n": 5, "reward": 800},
	{"giver": "steelyard", "type": "reach", "to": "farm", "car": true, "reward": 800},
	{"giver": "farm", "type": "reach", "to": "airfield", "car": true, "reward": 1000},
	{"giver": "airfield", "type": "reach", "to": "lighthouse", "car": true, "reward": 1200},
	{"giver": "lighthouse", "type": "reach", "to": "beach", "car": false, "reward": 400},
	{"giver": "beach", "type": "reach", "to": "observatory", "car": true, "reward": 1200},
	{"giver": "observatory", "type": "reach", "to": "plaza", "car": true, "reward": 1500},
	{"giver": "plaza", "type": "kill", "n": 10, "reward": 2500},
]
