class_name StoryChapters
extends RefCounted
## One afternoon at Big Dave's barbecue, in five chapters. Words and numbers only: MissionDirector plays them.
##
## errands: `at` is the relief (0 to 100) that calls for the item, `to` is where it goes, `goal` marks the item
## with *stars* so the screen can print it in gold. `limit` is a time limit in seconds.

const OUTHOUSE := "outhouse"
const CHILI_TABLE := "chili_table"

const LIST: Array[Dictionary] = [
	{
		"id": "brisket", "title": "The brisket", "time": "1:10 pm", "weather": 0, "dave_watches": false,
		"cause": "Big Dave's 4-lb brisket (1:10 pm) — no regrets, several consequences.",
		"opening": "Big Dave served me a brisket the size of a car battery and watched me finish it. I have excused myself. I expect to be four minutes.",
		"strain_rate": 24.0, "relief_rate": 13.0, "surge": 0.0, "tremor": 0.0, "knock": Vector2(12, 16), "text": Vector2(9, 13),
		"wind": 1.0, "drain": 1.0, "battery": 100.0,
		"errands": [
			{"item": "tp", "at": 45.0, "to": OUTHOUSE, "goal": "Get the *toilet paper* to the outhouse.", "fetch": "Pick up the *toilet paper* from the porch table.", "why": "There is no paper. There was never any paper. I brought a drone to this barbecue, and now I know why."},
		],
		"won": "1:31 pm. Two-ply. I have never loved a machine before.",
		"seen": "1:22 pm. Big Dave opened the door to ask if I wanted seconds.",
		"dignity": "1:22 pm. I used the guest towel. It had ducks on it. They know.",
	},
	{
		"id": "sushi", "title": "Uncle Rick's sushi", "time": "1:55 pm", "weather": 0, "dave_watches": true,
		"cause": "Uncle Rick's bait-cooler sushi (1:55 pm) — it seemed rude to say no.",
		"opening": "Uncle Rick made sushi. It came out of a cooler that also had bait in it. Big Dave heard something buzzing earlier and is now watching the sky.",
		"strain_rate": 29.0, "relief_rate": 12.0, "surge": 6.5, "tremor": 0.010, "knock": Vector2(10, 14), "text": Vector2(10, 15),
		"wind": 1.0, "drain": 1.0, "battery": 100.0,
		"errands": [
			{"item": "tp", "at": 35.0, "to": OUTHOUSE, "goal": "Get the *toilet paper* to the outhouse.", "fetch": "Pick up the *toilet paper* from the porch table.", "why": "The roll is gone again. I did not know a person could do that in forty minutes."},
			{"item": "spray", "at": 72.0, "to": OUTHOUSE, "goal": "Get the *bug spray* to the outhouse.", "fetch": "Pick up the *bug spray* from the porch table.", "why": "Something with a lot of legs lives in here. It was here first and it is making that clear."},
		],
		"won": "2:24 pm. The bait was not in a separate bag. I have made my peace with it.",
		"seen": "2:11 pm. Big Dave asked whose drone that was. Everyone pointed at the outhouse.",
		"dignity": "2:11 pm. They heard me through the wall. Rick apologised to me by name.",
	},
	{
		"id": "coffee", "title": "Rain, and coffee", "time": "3:05 pm", "weather": 1, "dave_watches": false,
		"cause": "Sideways rain and camp coffee (3:05 pm) — the only dry roof in the yard.",
		"opening": "It is raining sideways. Everyone has moved under the porch, except me. I would like one hot coffee, and I would like it level.",
		"strain_rate": 27.0, "relief_rate": 12.5, "surge": 7.5, "tremor": 0.0, "knock": Vector2(13, 18), "text": Vector2(8, 12),
		"wind": 2.8, "drain": 1.0, "battery": 100.0,
		"errands": [
			{"item": "coffee", "at": 30.0, "to": OUTHOUSE, "goal": "Get the *hot coffee* to the outhouse.", "fetch": "Pick up the *hot coffee* from the porch table.", "why": "My legs went to sleep ten minutes ago. One of us should be awake."},
			{"item": "tp", "at": 70.0, "to": OUTHOUSE, "goal": "Get the *toilet paper* to the outhouse before it soaks.", "fetch": "Pick up the *toilet paper* from the porch table.", "why": "The roof leaks in one place. It is directly above the paper."},
		],
		"won": "3:29 pm. The coffee arrived warm. I cried a little, but it was raining, so nobody can prove it.",
		"seen": "3:18 pm. Mom-in-Law brought me an umbrella. Inside. We made eye contact.",
		"dignity": "3:18 pm. Cold, wet and out of paper. I have written a short will on the wall.",
	},
	{
		"id": "chili", "title": "The chili contest", "time": "4:40 pm", "weather": 0, "dave_watches": true,
		"cause": "Big Dave's contest chili (4:40 pm) — one spoonful at noon had a long memory.",
		"opening": "Big Dave's chili goes in front of the judges today. I have tasted it. If the judges taste it, there will be a line for this outhouse. I bought a can on the way here, in case.",
		"strain_rate": 33.0, "relief_rate": 12.0, "surge": 4.5, "tremor": 0.022, "knock": Vector2(10, 14), "text": Vector2(10, 14),
		"wind": 1.0, "drain": 1.0, "battery": 100.0,
		"errands": [
			{"item": "chili", "at": 30.0, "to": CHILI_TABLE, "limit": 75.0, "goal": "Drop the *store-bought chili* on the picnic table.", "fetch": "Pick up the *store-bought chili* from the porch table.", "why": "Judging is in one minute. Somebody has to swap that pot, and somebody is sitting down."},
			{"item": "tp", "at": 68.0, "to": OUTHOUSE, "goal": "Get the *toilet paper* to the outhouse.", "fetch": "Pick up the *toilet paper* from the porch table.", "why": "I had one spoonful at noon. One. It has a long memory."},
		],
		"won": "5:02 pm. A two-dollar can took first place. Big Dave is giving a speech about his grandfather.",
		"seen": "4:51 pm. Big Dave found the can. He is reading the ingredients out loud, slowly.",
		"dignity": "4:51 pm. The chili won. Not the contest.",
		"late": "4:51 pm. The judges tasted it. There are four people outside this door and one of them is a judge.",
	},
	{
		"id": "knocking", "title": "Someone's knocking", "time": "8:15 pm", "weather": 2, "dave_watches": true,
		"cause": "Eight hours of barbecue (8:15 pm) — hiding until the family photo ends.",
		"opening": "It is dark. I have been here for most of my marriage. The drone is nearly flat, and Mom-in-Law has started counting the people in the family photo.",
		"strain_rate": 30.0, "relief_rate": 11.5, "surge": 6.0, "tremor": 0.012, "knock": Vector2(5, 8), "text": Vector2(12, 17),
		"wind": 1.4, "drain": 3.0, "battery": 60.0,
		"errands": [
			{"item": "phone", "at": 32.0, "to": OUTHOUSE, "goal": "Get the *phone charger* to the outhouse.", "fetch": "Pick up the *phone charger* from the porch table.", "why": "My phone is at two percent. If I stop answering, she comes in."},
			{"item": "plunger", "at": 74.0, "to": OUTHOUSE, "goal": "Get the *plunger* to the outhouse.", "fetch": "Pick up the *plunger* from the porch table.", "why": "I am not going to write down why. Bring the plunger."},
		],
		"won": "8:41 pm. I walked out. Nobody said anything. Big Dave handed me a plate. It was brisket.",
		"seen": "8:27 pm. The door is open. The whole family is in the photo now. So am I.",
		"dignity": "8:27 pm. The light went out and I said \"hello?\" and eleven people said \"hello.\"",
	},
]

const KNOCKS := {
	"dave": ["Big Dave: You alright in there, sport?", "Big Dave: Brisket's going cold.", "Big Dave: Is that a drone I hear?", "Brother-in-Law: Bro. It has been twenty minutes."],
	"mom": ["Mom-in-Law: Sweetie? We are doing the photo.", "Mom-in-Law: I can see your shoes.", "Mom-in-Law: I have a key, you know.", "Mom-in-Law: Everyone is waiting. Everyone."],
}

## Each text can be answered two ways. The one you pick comes back on the next log page.
const TEXTS: Array[Dictionary] = [
	{"from": "Mom-in-Law", "body": "Family photo in a minute! Where are you?", "replies": [
		{"say": "Getting more ice", "later": "Eleven people are still waiting for the ice I said I was getting."},
		{"say": "Finding better light", "later": "Mom-in-Law has told everyone I am a photographer now."}]},
	{"from": "Mom-in-Law", "body": "Did you take the last roll from the guest bath?", "replies": [
		{"say": "It was Barnaby", "later": "Barnaby is in the time-out corner because of me. He looked right at me."},
		{"say": "What roll?", "later": "There is now a sign-out sheet for toilet paper on the fridge."}]},
	{"from": "Brother-in-Law", "body": "dude why is your drone over dad's grill", "replies": [
		{"say": "Filming the brisket", "later": "Big Dave wants to see the brisket film tonight. There is no brisket film."},
		{"say": "That's a bird", "later": "Uncle Rick is outside with binoculars, looking for my bird."}]},
	{"from": "Big Dave", "body": "Don't tell me my cooking got to you, city boy.", "replies": [
		{"say": "Best I ever had", "later": "Big Dave is packing me a cooler of leftovers. It has my name on it."},
		{"say": "Just stretching my legs", "later": "Big Dave has signed me up for the sack race, since I like my legs so much."}]},
]

static func count() -> int:
	return LIST.size()

static func at(i: int) -> Dictionary:
	return LIST[clampi(i, 0, LIST.size() - 1)]

static func label(i: int) -> String:
	return "%d. %s" % [i + 1, at(i)["title"]]

## The line on the caught page. `reason` is "seen", "dignity" or "late".
static func caught_line(reason: String, i: int) -> String:
	var ch := at(i)
	return str(ch.get(reason, ch["dignity"]))

static func grade(dignity: float, times_seen: int) -> String:
	if dignity >= 75.0 and times_seen <= 1: return "A"
	if dignity >= 50.0: return "B"
	return "C"

static func seen_words(times: int) -> String:
	if times == 0: return "Not seen once"
	if times == 1: return "Seen by in-laws once"
	if times == 2: return "Seen by in-laws twice"
	return "Seen by in-laws %d times" % times

static func clock(seconds: float) -> String:
	var s := int(seconds)
	@warning_ignore("integer_division")
	return "%d:%02d" % [s / 60, s % 60]
