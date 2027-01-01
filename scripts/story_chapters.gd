class_name StoryChapters
extends RefCounted
## One long day at Big Dave's barbecue, in eight chapters. Words and numbers only: MissionDirector plays them.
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
	{
		"id": "smores", "title": "The s'mores incident", "time": "9:20 pm", "weather": 2, "dave_watches": true, # DRAFT
		"cause": "Uncle Rick's 'gourmet' marshmallow dip (9:20 pm) — it was warm mayonnaise and nobody told me.", # DRAFT
		"opening": "The fire pit is going. Uncle Rick offered me a s'more with a white sauce he called 'campfire glaze.' It was not glaze. Big Dave is guarding the porch with a flashlight.", # DRAFT
		"strain_rate": 32.0, "relief_rate": 11.5, "surge": 7.0, "tremor": 0.015, "knock": Vector2(7, 11), "text": Vector2(10, 14),
		"wind": 1.6, "drain": 2.6, "battery": 75.0,
		"errands": [
			{"item": "coffee", "at": 28.0, "to": OUTHOUSE, "goal": "Get the *hot coffee* to the outhouse.", "fetch": "Pick up the *hot coffee* from the porch table.", "why": "I need something hot enough to erase the memory of warm marshmallow mayonnaise."}, # DRAFT
			{"item": "spray", "at": 62.0, "to": OUTHOUSE, "goal": "Get the *bug spray* to the outhouse.", "fetch": "Pick up the *bug spray* from the porch table.", "why": "The porch light is off, so every moth in the county has moved in with me."}, # DRAFT
			{"item": "tp", "at": 82.0, "to": OUTHOUSE, "limit": 65.0, "goal": "Get the *toilet paper* to the outhouse before Big Dave locks up.", "fetch": "Pick up the *toilet paper* from the porch table.", "why": "Dave just yelled 'last call on the porch.' This is my last call too."}, # DRAFT
		],
		"won": "9:47 pm. The moths left first. I respect their judgment.", # DRAFT
		"seen": "9:34 pm. Big Dave shone the flashlight straight through the crescent moon on the door. We both pretended it was a raccoon.", # DRAFT
		"dignity": "9:34 pm. I ate a plain graham cracker in the dark to calm my stomach. It did not work.", # DRAFT
		"late": "9:38 pm. Big Dave turned off the porch light and locked the screen door. The roll is still on the table.", # DRAFT
	},
	{
		"id": "fireworks", "title": "Porch fireworks", "time": "10:35 pm", "weather": 2, "dave_watches": true, # DRAFT
		"cause": "Half a cold brisket sandwich and Roman candles (10:35 pm) — the outhouse shakes every time Dave cheers.", # DRAFT
		"opening": "Big Dave bought a box of fireworks called 'The Sheriff.' Every launch rattles the latch on this door. My phone is ringing, the wind is up, and the dog is barking at the drone.", # DRAFT
		"strain_rate": 35.0, "relief_rate": 11.0, "surge": 8.5, "tremor": 0.028, "knock": Vector2(6, 9), "text": Vector2(9, 13),
		"wind": 2.4, "drain": 3.2, "battery": 65.0,
		"errands": [
			{"item": "phone", "at": 30.0, "to": OUTHOUSE, "goal": "Get the *phone charger* to the outhouse.", "fetch": "Pick up the *phone charger* from the porch table.", "why": "Mom-in-Law is live-streaming the fireworks and asking the chat where I am."}, # DRAFT
			{"item": "chili", "at": 58.0, "to": CHILI_TABLE, "limit": 70.0, "goal": "Drop the *store-bought chili* on the picnic table before Dave packs the leftovers.", "fetch": "Pick up the *store-bought chili* from the porch table.", "why": "If Dave packs his real chili into my trunk, tomorrow is already ruined."}, # DRAFT
			{"item": "plunger", "at": 80.0, "to": OUTHOUSE, "goal": "Get the *plunger* to the outhouse.", "fetch": "Pick up the *plunger* from the porch table.", "why": "The Sheriff just shook loose something structural. Do not ask questions."}, # DRAFT
		],
		"won": "11:02 pm. The finale went off at the exact same second I pulled the latch. Nobody heard a thing.", # DRAFT
		"seen": "10:49 pm. A Roman candle lit up the drone mid-hover. Brother-in-Law yelled 'UFO' and Dave grabbed a spatula.", # DRAFT
		"dignity": "10:49 pm. The latch popped open during the salute. Eleven people clapped, and not for the sky.", # DRAFT
		"late": "10:53 pm. Dave loaded two gallons of contest chili into the passenger seat of my Honda.", # DRAFT
	},
	{
		"id": "leftovers", "title": "The midnight truce", "time": "11:45 pm", "weather": 1, "dave_watches": true, # DRAFT
		"cause": "Eleven hours of hospitality (11:45 pm) — if I make it to midnight, I am legally a resident of this shed.", # DRAFT
		"opening": "It is raining again, it is almost midnight, and the yard is down to me, Big Dave, and one dying battery. If I survive this last run, I can walk out to the car like a normal guest.", # DRAFT
		"strain_rate": 37.0, "relief_rate": 10.5, "surge": 9.0, "tremor": 0.030, "knock": Vector2(5, 8), "text": Vector2(8, 12),
		"wind": 3.0, "drain": 3.5, "battery": 55.0,
		"errands": [
			{"item": "tp", "at": 26.0, "to": OUTHOUSE, "goal": "Get the *toilet paper* to the outhouse.", "fetch": "Pick up the *toilet paper* from the porch table.", "why": "One final roll between me and the interstate."}, # DRAFT
			{"item": "coffee", "at": 56.0, "to": OUTHOUSE, "limit": 65.0, "goal": "Get the *hot coffee* to the outhouse before it cools.", "fetch": "Pick up the *hot coffee* from the porch table.", "why": "I have a forty-minute drive home and zero feeling below the knees."}, # DRAFT
			{"item": "plunger", "at": 82.0, "to": OUTHOUSE, "limit": 60.0, "goal": "Get the *plunger* to the outhouse for the final stand.", "fetch": "Pick up the *plunger* from the porch table.", "why": "Leave no trace. That is the rule of the woods and of Big Dave's yard."}, # DRAFT
		],
		"won": "12:04 am. I shook Big Dave's hand, took the foil-wrapped ribs, and did not look back. Captain's Log: complete.", # DRAFT
		"seen": "11:56 pm. Big Dave met me at the door with a poncho and two Tupperware tubs. He knows. He has always known.", # DRAFT
		"dignity": "11:56 pm. The drone died on the porch roof. I left it there. It belongs to Big Dave now.", # DRAFT
		"late": "12:00 am. Midnight struck. Mom-in-Law made up the pull-out couch. I am staying for breakfast.", # DRAFT
	},
]

const KNOCKS := {
	"dave": [
		"Big Dave: You alright in there, sport?",
		"Big Dave: Brisket's going cold.",
		"Big Dave: Is that a drone I hear?",
		"Brother-in-Law: Bro. It has been twenty minutes.",
		"Big Dave: You still in there, sport? Even the brisket took less time than this.", # DRAFT
		"Big Dave: I got a fresh tray of ribs coming off. Say the word and I'll slide one under.", # DRAFT
		"Big Dave: Look, if it was Rick's sushi, just knock twice. No judgment.", # DRAFT
		"Big Dave: I heard a propeller again. Tell me we don't have hornets.", # DRAFT
	],
	"mom": ["Mom-in-Law: Sweetie? We are doing the photo.", "Mom-in-Law: I can see your shoes.", "Mom-in-Law: I have a key, you know.", "Mom-in-Law: Everyone is waiting. Everyone."],
}

const BIG_DAVE_BARKS := {
	"grill_idle": [
		"Big Dave: Sixteen hours at two-twenty-five... city boy doesn't know what he's missing.", # DRAFT
		"Big Dave: Tongs clicked twice. That means the coals are right.", # DRAFT
	],
	"patrol": [
		"Big Dave: Swear I saw a roll of two-ply fly past the clothesline.", # DRAFT
		"Big Dave: Barnaby, stop barking at the porch. There's nothing up there.", # DRAFT
	],
	"drone_spotted": [
		"Big Dave: Hold on—is that a little helicopter with my coffee?!", # DRAFT
		"Big Dave: Hey! Airspace over the grill is restricted!", # DRAFT
		"Big Dave: Rick! Get the binoculars—the bird's got a plunger!", # DRAFT
	],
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
	{"from": "Mom-in-Law", "min_chapter": 5, "body": "Did you try Rick's campfire glaze? He made it special for you.", "replies": [ # DRAFT
		{"say": "Saving it for home", "later": "Uncle Rick has put a pint of warm glaze in my coat pocket."}, # DRAFT
		{"say": "Already had two", "later": "Uncle Rick is making a fresh batch just for me."}]}, # DRAFT
	{"from": "Brother-in-Law", "min_chapter": 1, "body": "bro dad is staring at the sky with tongs again", "replies": [ # DRAFT
		{"say": "Tell him it's a hawk", "later": "Big Dave is now trying to feed brisket to a hawk that does not exist."}, # DRAFT
		{"say": "Distract him with ribs", "later": "Brother-in-Law ate the distraction ribs himself."}]}, # DRAFT
	{"from": "Big Dave", "min_chapter": 6, "body": "You missed the first mortar. You still on a work call?", "replies": [ # DRAFT
		{"say": "Big client in Tokyo", "later": "Big Dave is telling the neighbors I run a tuna syndicate in Tokyo."}, # DRAFT
		{"say": "Just checking my fantasy team", "later": "Big Dave wants to trade me his backup kicker through the door."}]}, # DRAFT
	{"from": "Uncle Rick", "min_chapter": 2, "body": "I think I saw your bird carrying a coffee mug.", "replies": [ # DRAFT
		{"say": "Smart breed", "later": "Uncle Rick has started a bird-watching group chat with the whole block."}, # DRAFT
		{"say": "That's the neighbor's owl", "later": "Uncle Rick is knocking on the neighbor's door to ask about their owl."}]}, # DRAFT
	{"from": "Mom-in-Law", "min_chapter": 7, "body": "We're packing leftovers! How many tubs of chili do you want?", "replies": [ # DRAFT
		{"say": "Just the store-bought one", "later": "Mom-in-Law paused for forty seconds and replied with a single question mark."}, # DRAFT
		{"say": "Surprise me", "later": "There are four gallons of chili taped shut in my back seat."}]}, # DRAFT
	{"from": "Big Dave", "min_chapter": 7, "body": "Rain's back. Porch light's staying on till you make it out, sport.", "replies": [ # DRAFT
		{"say": "Be right there, Dave", "later": "Big Dave set up a lawn chair facing the outhouse so I wouldn't get lost."}, # DRAFT
		{"say": "Go ahead without me", "later": "Big Dave brought a second umbrella for the outhouse door."}]}, # DRAFT
]

const ACHIEVEMENTS: Array[Dictionary] = [
	{"id": "ach_ghost_of_the_yard", "title": "Ghost of the Yard", "desc": "Finish any chapter without Big Dave spotting the drone once."}, # DRAFT
	{"id": "ach_two_ply_ace", "title": "Two-Ply Ace", "desc": "Earn an A grade on Chapters 1 through 5."}, # DRAFT
	{"id": "ach_chili_heist", "title": "The Two-Dollar Heist", "desc": "Swap the store-bought chili on the picnic table with at least 25s remaining."}, # DRAFT
	{"id": "ach_fumes_and_prayers", "title": "Fumes and Prayers", "desc": "Complete Chapter 5 or Chapter 8 with under 10% drone battery remaining."}, # DRAFT
	{"id": "ach_storm_pilot", "title": "Sideways Rain Certified", "desc": "Complete both rain chapters (coffee and leftovers) cleanly."}, # DRAFT
	{"id": "ach_smooth_texter", "title": "Diplomatic Immunity", "desc": "Reply to 10 family text messages in a campaign without timing out."}, # DRAFT
	{"id": "ach_low_altitude", "title": "Under the Tongs", "desc": "Fly beneath Big Dave's sight floor within 5m of him for 3 continuous seconds."}, # DRAFT
	{"id": "ach_midnight_survivor", "title": "Captain's Log Complete", "desc": "Survive all 8 chapters from 1:10 pm through midnight."}, # DRAFT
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


static func achievement_by_id(ach_id: String) -> Dictionary:
	for a in ACHIEVEMENTS:
		if str(a.get("id", "")) == ach_id:
			return a
	return {}


static func texts_for_chapter(ch_idx: int) -> Array[Dictionary]:
	var pool: Array[Dictionary] = []
	for t in TEXTS:
		if int(t.get("min_chapter", 0)) <= ch_idx:
			pool.append(t)
	return pool


static func evaluate_achievements(stats: Dictionary) -> Array[String]:
	var unlocked: Array[String] = []
	var won := bool(stats.get("won", false))
	var ch_id := str(stats.get("chapter_id", ""))
	if won and int(stats.get("drone_times_seen", stats.get("times_seen", 1))) == 0:
		unlocked.append("ach_ghost_of_the_yard")
	var grades_map: Dictionary = stats.get("grades", {})
	var five_a := true
	for idx in range(5):
		if str(grades_map.get(idx, "")) != "A":
			five_a = false
			break
	if five_a:
		unlocked.append("ach_two_ply_ace")
	if bool(stats.get("chili_swapped", false)) and float(stats.get("chili_remaining_s", 0.0)) >= 25.0:
		unlocked.append("ach_chili_heist")
	var bat := float(stats.get("battery", 100.0))
	if won and (ch_id == "knocking" or ch_id == "leftovers") and bat > 0.0 and bat < 10.0:
		unlocked.append("ach_fumes_and_prayers")
	var won_ids: Array = stats.get("won_ids", [])
	if "coffee" in won_ids and "leftovers" in won_ids:
		unlocked.append("ach_storm_pilot")
	if int(stats.get("texts_answered", 0)) >= 10:
		unlocked.append("ach_smooth_texter")
	if float(stats.get("stealth_near_dave_s", 0.0)) >= 3.0:
		unlocked.append("ach_low_altitude")
	var all_8 := true
	for ch in LIST:
		if not (ch["id"] in won_ids):
			all_8 = false
			break
	if all_8:
		unlocked.append("ach_midnight_survivor")
	return unlocked
