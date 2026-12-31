class_name News
extends RefCounted
## What the paper prints when it is not printing him, and the many ways it prints him. Nobody in here is real.

const WAYS := {
	"home": [["Locksmiths booked through the month", "Three of the four in the book are not answering. Hardware stores have sold out of chain, and of the bars that go under a doorknob. \"I've had this door since 1951,\" one customer said. \"I never looked at it before.\""], ["Sleeping somewhere else", "Sisters have taken in sisters. A rooming house on Alton has men on the porch in shifts. People who live alone say it is not the dark, it is the hallway."], ["Kennels empty", "The county shelter gave away its last large dog on Tuesday. A woman asked if there was one that only looked large."]],
	"street": [["Commission votes lights for alleys", "Forty new lamps between Collins and Washington, money to be found later. Residents asked for the hedges to come down too. By evening some of them had."], ["Nobody walks", "Cab companies report their best weeks since the convention. The buses are full to Tenth and empty after. Women leaving work at the hotels go in fours, and count at each corner."], ["Short cuts closed", "The gate behind the laundry is chained. So is the one behind the theater. People are going the long way around, under the signs."]],
	"gun": [["Shots reported. A truck, mostly", "The switchboard took sixty calls about gunfire on Saturday. Fifty-one were a truck, a door, or a holiday. Officers now go two cars at a time."], ["On the floor of the diner", "A tray fell. Eleven people were under the tables before it stopped ringing. Nobody laughed, a waiter said. They just got up and finished."]],
	"car": [["Police look for a damaged car", "Body shops have been asked to write down who comes in with a broken lamp and no story. Parents of the whole block have painted SLOW on the road themselves."], ["People step back from the curb", "At the light on Fifth they now stand against the wall until it changes, and then a little longer."]],
	"ride": [["Do not get in", "Police say at least one victim was seen walking with a man, talking, not in any hurry. They ask people not to accept rides, or help, or company. \"He is going to seem nice,\" a sergeant said. \"That is the whole problem.\""], ["Nobody helps anybody", "A man with a flat tire on Alton stood an hour and a half. Forty cars. He said he understood it. He said he would not have stopped either."]]}

const LIFE := [["Storm drains to be cleared before peak season", "City crews begin work on Washington Avenue this week. Commissioners say last summer's flooding must not be repeated."],
	["Preservationists rally for Ocean Drive hotels", "Residents and architects gathered to oppose demolition permits for two 1930s hotels. \"You don't tear down your own face,\" one speaker said."],
	["Arrivals rebuild lives on the Beach", "Years after the boatlift, many who came from Mariel now own shops, coach baseball and worry about rent like everyone else."],
	["Metromover ridership climbs", "The downtown loop is carrying more lunchtime riders than planners expected."],
	["Doctors warn of heat", "Older residents are asked to rest at midday and to check on neighbors who live alone."],
	["Retirees fight hotel closures", "Long-term guests say they were given thirty days. \"I have lived in this room eleven years,\" said one tenant."],
	["Fishing pier reopens after repairs", "Anglers lined up before dawn. The first catch of note was a boot."],
	["Domino park gets new tables", "The old ones were worn hollow. Two regulars asked to take theirs home."],
	["River tug pulls car from mud", "Nobody was in it. It had been reported stolen in 1981."],
	["Bus fares may rise a nickel", "Riders at the depot said they would believe it when the bus came."],
	["School band needs trombones", "Six students are sharing two. The bandleader calls it a lesson in rhythm."],
	["Causeway lights out for third week", "The county says the part is on order. Fishermen say the snook don't mind."],
	["Church kitchen feeds four hundred", "Volunteers in Overtown cooked through a power cut on two gas rings."],
	["Parrot returned after eleven days", "It had learned a new word. The family asked that it not be printed."],
	["Freighter crew stranded on the river", "Nine sailors unpaid since spring are living on rice and what neighbors bring to the rail."],
	["Bakery on Calle Ocho marks 20 years", "Lines formed at five for free guava pastry. By seven the free part was over."],
	["Bridge tender retires after 31 years", "He estimates he has made four million people late. \"Not one of them ever waved,\" he said."],
	["Hotel piano sold for forty dollars", "The buyer could not get it down the stairs. It was sold again, to the hotel, for ten."],
	["Tenants win ruling on broken elevator", "A judge walked up nine floors to see for himself. He ruled from the landing, sitting down."],
	["Iguana delays flight", "It had been on the wing since Thursday, ground crew said."],
	["City to paint water tower", "Residents were offered three shades of beige. Turnout was described as light."],
	["Bank branch robbed of pens", "Forty, in one afternoon. The manager says customers are welcome to the next batch."],
	["Overtown remembers the theaters", "Before the highway there were four on one street. A photograph of the last marquee hangs in a barber shop; the barber was the usher."],
	["Laundry co-op opens on Seventh Avenue", "Eleven families bought six machines. There is a waiting list and a very strict woman with a clipboard."],
	["Stolen flamingo found in dormitory", "It is plastic. Its owner says that is not the point."],
	["Nurses walk out over night staffing", "One nurse for twenty-two beds, they say. The hospital says eighteen."],
	["Power failure stops lottery of fish", "The annual raffle at the pier was held by flashlight. Nobody is sure who won the grouper."],
	["Dredging to begin in the river", "Captains are told to expect delays and objects."],
	["Skaters and strollers told to share", "The city has painted a line down the middle of the promenade. Dogs have ignored it."],
	["Street renamed; nobody told the street", "Mail for a block of Euclid went to Hialeah for nine days."],
	["Cuban sandwich record claimed", "It was eighty feet long and lasted eleven minutes."],
	["Landlord fined over hot water", "Tenants on Meridian had been boiling it since New Year. The fine is less than the boiler."],
	["Haitian radio hour finds a home", "The program moves to Sunday nights after listeners filled a hearing room and stayed to sing."],
	["Old men save a banyan", "They moved their chairs under it when the saw arrived, and went on with their game."],
	["Skyscraper sways, as designed", "Workers on the thirtieth floor in Brickell say it is the coffee that bothers them."],
	["Beach sand to be replaced again", "It will come from a mile out, where the last sand went."],
	["Drive-in to show last picture", "Projectionist has run the final reel eleven times this year already. This time, he says, he means it."],
	["Library lends out umbrellas", "Fourteen lent. Two returned. One was not theirs."],
	["Boxing gym turns fifty", "The ring is newer than the roof. The roof is newer than the coach."],
	["Payphone rings for two years", "It is a wrong number, says the woman who always answers. They have become friends."],
	["Court clears backlog by losing it", "Three cartons of traffic citations were found behind a radiator."],
	["Ferry proposal floated", "A commissioner says it would beat the causeway. A captain says it would not beat a pelican."],
	["Mango thief strikes again", "A ladder was left behind this time. Residents have recognized the ladder."],
	["Orchestra plays in the rain", "Nine hundred stayed. The cellos went home."],
	["Dentist honored for free Saturdays", "He has pulled six thousand teeth in a church basement. \"They keep growing them,\" he said."],
	["Airport carpet to be replaced", "Travelers have written in to defend it."],
	["Crossing guard and driver to marry", "He ran her stop sign in March."],
	["Fish market closes at the river", "The family sold for forty-one years from the same table. The table is staying."],
	["Condominium named for bird it displaced", "The builder says it is a tribute."],
	["Pawnshop clock stops traffic", "It has been wrong since the war. Somebody fixed it, and the whole corner was late."],
	["Seniors' dance fills ballroom", "There were nine women to every man. The men say it is hard work."],
	["Rooster ruled not a nuisance", "\"He was here first,\" the hearing officer wrote."],
	["Welder wins sculpture prize by accident", "It was a gate, he told the judges. They have asked him to keep that to himself."],
	["Water main breaks on Flagler", "Two shops sold every pair of sandals. One of them sells radios."],
	["City council meets for nine hours", "It agreed to meet again."],
	["Rent up a fifth in two years", "On the Beach, a survey found, a third of tenants over seventy spend more on a room than on everything else together."],
	["Sailboat found with no one aboard", "Coast Guard traced the owner to a bar, where he had not noticed."],
	["Night school graduates forty", "The oldest is seventy-three. She intends to correct her son's letters."],
	["Cafeteria counter seats landmarked", "The pie is not covered by the order."],
	["Bus shelter wins design award", "It has no roof."],
	["Trash strike enters second week", "Residents are asked to keep lids on. Cats have asked for nothing."],
	["Tourism up, towels down", "Hotels report the busiest season in years and four thousand missing towels."],
	["Judge finds against man who sued sea", "It had taken his car twice."],
	["New arrivals hall cuts the wait to four hours", "Officials called it a triumph. The line did not hear them."]]

const SEASON := {12: [["Boat parade lights the bay", "Forty boats, one collision, no injuries. A plastic reindeer is still missing."], ["Toy drive short this year", "Firefighters say the bins at every station are half empty."], ["Tree lot sells out of trees", "It still has a great deal of lot."], ["Hotel lights a palm", "It took nine hundred bulbs and a man who does not like heights."]],
	1: [["Growers wrap trees against cold", "Forty degrees by the airport before dawn. Iguanas fell out of trees in the park."], ["First baby of the year", "Seven pounds, at 12:04. The mother asked everyone to please stop clapping."], ["Coats seen on Flagler", "One shop sold the three it had. They had been in the window since 1979."]], 2: [["Boat show jams the causeway", "A man rowed to work."], ["Art fair spills into street", "A sofa left for collection sold for sixty dollars."]],
	3: [["Spring crowds fill Ocean Drive", "Hotels that were empty in fall are sleeping four to a room."], ["Calle Ocho dances for nine blocks", "Police estimated the crowd and then gave up."]], 4: [["Taxes due; line round the block", "A man sold lemonade to it. He says he will declare it."], ["Easter hats judged", "First prize had a live chick in it, against the rules and by popular demand."]],
	5: [["Turtles come ashore to nest", "Residents are asked to dim lights on the beach. The turtles do not like to be looked at."], ["Graduates throw hats off pier", "They are asked to come and get them."]], 6: [["Hurricane season opens", "Buy batteries, the county says. It says so every year."], ["School's out", "By noon the pool on Alton Road was full and by one it was closed."]],
	7: [["Fireworks over the bay", "Two hundred thousand people looked up at once."], ["Ice plant runs all night", "The heat has not gone below eighty since Sunday."], ["Blackout on the Beach", "Four hours without air. People slept on fire escapes and said it was not so bad."]], 8: [["Mosquito trucks out at dusk", "Residents are asked to close windows. Residents asked with what air."], ["Too hot for the horses", "Carriages on Ocean Drive are off until September."]],
	9: [["Schools open two rooms short", "Fourth grade is meeting on the stage."], ["Sea higher than anyone likes", "The full moon put four inches on Alton Road, and a mullet."]], 10: [["Stone crab season opens", "The first boats were in by nine. The first bibs were on by noon."], ["Pumpkins melt", "It is ninety degrees, a grocer pointed out."]], 11: [["Shelters set two thousand places", "Turkeys were given by a trucking firm and cooked by a prison."], ["Snowbirds back early", "License plates from eleven states were counted on one block of Collins."]]}

const LETTERS := ["My mother is 81 and has lived alone on Meridian for twenty years. She has started sleeping in the chair by the door. What are we paying you for? —Name withheld", "To the man who walked me from the bus on Tuesday and stood there until my light went on: you frightened me to death, and thank you. —Collins Ave.",
	"Enough. There are eleven pages before the box scores and he is on nine of them. I expect he buys a copy. —Alton Road", "I am a man who walks at night because I cannot sleep. I have been stopped five times. I carry my mother's phone number now. —Euclid Ave.", "Nobody wrote a word when my brother was killed on 3rd Avenue in 1984. I am glad you have found your pencils. —Overtown",
	"Why do you give him a name? My niece had a name. —Little Havana", "My husband has checked the closet every night for a month. We have been married forty years and I did not know he was brave. —Brickell", "The police came to my door and asked if I had seen anyone strange. I am from here. Everyone is strange. —Washington Ave.",
	"I closed my flower stand at dark for the first time since 1962. Then I sold every candle I had. I do not know how to feel about it. —Flagler St.", "You print where they lived, what they wore and what time they walked home. Print what time he did. —Flamingo Park"]

## Stories about him. {h} what he is called, {a} an area, {v} the last victim, {n} how many. The second list only once police say it is one man.
const DOUBT := [["Residents ask for more patrols", "Forty people came to a room with twenty chairs in {a}. A lieutenant promised to pass it on."], ["Coroner's office short of hands", "Two examiners for the county, and one of them is on leave. Families are waiting nine days."], ["\"Coincidence,\" says police spokesman", "He was asked how many it would take. He said that was not a helpful way to look at it."], ["Hardware stores notice something", "Chains, bolts and porch bulbs. \"Nobody says why,\" a clerk said. \"They just buy two.\""], ["Bus driver waits till they're in", "He has been written up twice for running late. He says to write it up."], ["Candles on {a} corner still burning", "Nobody admits to replacing them."]]
const DREAD := [["What the experts say about {h}", "\"He will be ordinary,\" said a professor who has never met him. \"He will hold a door for you.\" The department says it is following every lead."], ["Locks sold out from Flagler to the ocean", "One hardware store took ninety orders for deadbolts on Tuesday. A clerk said people who had never spoken before were comparing chains in line."],
	["Tip line overwhelmed", "Callers named husbands, landlords, a weatherman and a dog. Detectives read all of them."], ["Night buses run half empty", "Drivers say those who do ride sit up front and talk."], ["Neighbors walk each other home", "In {a} a group of eleven meets the last bus with flashlights and a whistle each."], ["Chief defends silence on killings", "\"If I tell you what we know, I tell him,\" the chief said. He was asked whether that meant they knew something."],
	["Second man cleared in killings", "He was in Tampa. He has lost his job and says he will not be going back to his apartment."], ["Gun counters report a record month", "Police asked new owners to keep them unloaded, and were laughed at."], ["Reward raised", "The hoteliers' association added money for information about {h}."], ["Family of {v} asks for quiet", "They have asked reporters to leave the block. \"There was a person before this,\" a cousin said."], ["Bars feel it after dark", "Owners on both sides of the bay say the late crowd is gone by ten. One has started closing his kitchen."],
	["Network vans fill the seawall", "They are filming the same palm tree. A producer asked a waitress to look worried and gave her five dollars."], ["Man shot by neighbor over noise at window", "It was his own window. He is expected to live. The neighbor is not expected to be charged."], ["Psychic visits {a}", "She felt cold, she said, near an ice machine."], ["Task force moves to larger room", "It has forty desks, two typewriters and a map. Reporters were allowed to photograph the map's back."], ["Dog pound empties", "Every animal over thirty pounds has been adopted. The small ones are being told to bark lower."],
	["Women's night class in {a} full", "The instructor teaches them to shout. \"Most have never tried,\" she said."], ["Hotels lose winter bookings", "A travel agent in Toronto said clients had asked about the water, the food and him."], ["Two forces, one file", "It took nine days for a report to cross the causeway, a source said. It is a twelve-minute drive."], ["Copycat calls plague switchboard", "Three teenagers and a dentist have been spoken to."], ["Children draw him", "A teacher in {a} asked for pictures of the neighborhood. In eleven of them there was a man."], ["Mail carrier finds she is a lifeline", "\"They wait for me,\" she said. \"Not for the mail.\""],
	["Curfew talked about, not voted on", "A commissioner said it would tell him he had won. Another said she would rather he won than the other thing."], ["Taxi drivers form watch", "Two hundred cabs will keep a radio channel open after midnight. The code word is not being printed."], ["Church doors to stay open all night", "\"Somebody should be up,\" the priest said."], ["What {n} families have in common", "Nothing, an investigation by this newspaper found, except the telephone call."], ["He may be reading this", "That was the first line of a letter from a retired detective, who asked that it be printed without the rest."],
	["Locksmith arrested", "He had been selling the same key to everyone. Police stress he is not {h}. He is only a thief."], ["Late show moved to seven", "The manager of a picture house says people want to be home by the time it gets frightening."], ["Clairvoyants, cranks and one good lead", "A sergeant described the week's mail. He would not say which was which."], ["Landlords cut back hedges", "The city is asking for eighteen inches or less. Gardeners are working from a list."], ["Sleep clinic books into spring", "Doctors say it is not insomnia if you are listening for something."]]
const LULL := [["{h}: where did he go?", "It has been {d} days. Detectives say he may be dead, in jail for something else, or in line behind you at the bank."], ["City sleeps, on advice", "Fewer patrols will run after midnight from next week. The union calls it early. The budget calls it late."], ["Task force cut by half", "The other half has been told not to unpack."], ["Bars open late again", "\"Nobody rang a bell,\" an owner said. \"They just stopped looking at the door.\""], ["Book planned on {h}", "The author has never been to Miami. He says that is his strength."], ["Whistles in the drawer", "A walking group in {a} met last night. Two came, and they talked about something else."], ["One detective still has the file", "He takes it home. His wife has asked him to keep it in the car."]]

static func fill(t: String, m: Media, day: int) -> String:
	return t.replace("{h}", m.him().trim_prefix("the ") if t.begins_with("{h}") else m.him()).replace("{a}", m.toll[-1].area if m.toll else "South Beach").replace("{v}", m.toll[-1].name if m.toll else "the victims").replace("{n}", str(m.killings)).replace("{d}", str(day - m.last_kill))

## Something that has not been printed lately.
static func pick(m: Media, pool: Array, rng: RandomNumberGenerator, day: int, rest := 150) -> Array:
	var best: Array = []; var old := 1 << 30
	for tries in 14:
		var q: Array = pool[rng.randi() % pool.size()]; var last: int = m.printed.get(q[0], -9999)
		if day - last >= rest: m.printed[q[0]] = day; return q
		if last < old: old = last; best = q
	if rest > 300: return []  # better nothing than the same fireworks twice
	m.printed[best[0]] = day; return best

## The columns that are there every day and never the same: the blotter, the classifieds, sport, the courts.
static func column(m: Media, r: RandomNumberGenerator) -> Dictionary:
	var any := func(a: Array) -> Variant: return a[r.randi() % a.size()]
	var road: String = any.call(["Collins", "Washington", "Euclid", "Meridian", "Alton Road", "Flagler", "7th Avenue", "Calle Ocho", "Brickell", "3rd Avenue", "Ocean Drive", "NW 10th Street"])
	match r.randi() % 4:
		0:
			var o := []
			for k in 2 + r.randi() % 2:
				var what: Array = any.call([["A bicycle", "taken"], ["A car radio", "taken"], ["Eleven hubcaps", "recovered"], ["A window", "broken"], ["A wallet", "handed in, empty"], ["A man", "asked to come down from a sign"], ["A canoe", "reported missing"], ["Two men", "separated"], ["A purse", "snatched"], ["A mattress", "set alight"], ["A television", "carried out by a man who said good evening"], ["Shouting", "reported; it was a radio"], ["A parked truck", "relieved of its limes"], ["A woman", "locked out, and in again"], ["A safe", "found in the road, closed"]])
				o.append("%s, %d:%02d %s: %s %s." % [any.call(["Collins", "Washington", "Euclid", "Alton Road", "Flagler", "7th Avenue", "Calle Ocho", "3rd Avenue"]), 1 + r.randi() % 12, r.randi() % 12 * 5, any.call(["a.m.", "p.m."]), what[0], what[1]])
			if m.stage >= 2: o.append(any.call(["%d calls about a man standing still." % r.randi_range(6, 60), "Prowler, %d reports. %d were husbands." % [r.randi_range(9, 40), r.randi_range(3, 8)], "Resident fired on a raccoon.", "Officer let himself in to check on a caller. She had a skillet."]))
			return {"title": "Police blotter", "body": " ".join(o)}
		1:
			var calm := ["ROOM, %s, third floor, fan, no pets, $%d." % [road, r.randi_range(16, 32) * 10], "PIANO, needs four men and a tuner. Free.", "LOST: gray cat, one ear, answers to nothing.", "DINETTE, six chairs, five good.", "RIDE offered to Tampa, Fridays. No smokers. No talkers.", "FOUND: wedding ring, %s. Describe the inside." % road, "SEWING done, hems while you wait.", "WANTED: dishwasher, nights. Must be there.", "BOAT, 16 ft., sank once.", "TYPIST, fast, discreet, two languages.", "AQUARIUM, with or without.", "WINDOW UNIT, cold, loud.", "BABY CLOTHES, like new. Call after six.", "SALSA lessons, patient teacher, any age.", "ACCORDION. Wife says today."]
			var scared := ["ROOM, %s, third floor, two locks, neighbors home all day." % road, "WANTED: woman to share, nights especially.", "DOG, large, dark, looks worse than he is. $%d." % r.randi_range(40, 200), "WALKERS wanted, bus stop at %s, ten to midnight." % road, "DOOR CHAINS fitted, Sundays too.", "MOVING NORTH. Everything goes. Come before dark.", "LIGHT SLEEPER will sit with elderly.", "FOR RENT, ground floor, reduced. Reduced again."]
			var o := []; for k in 3: var t: String = any.call(scared if m.stage >= 2 and r.randf() < .5 else calm); if t not in o: o.append(t)
			return {"title": "Classified", "body": " ".join(o)}
		2:
			var a := r.randi_range(0, 9); var b := r.randi_range(0, 9); if a == b: a += 1
			var one: String = any.call(["Little River", "Flamingo Park", "the Longshoremen", "Allapattah", "the Night Mail", "Coral Way", "Station Two", "St. Brendan's"]); var two: String = any.call(["Hialeah Gardens", "Edison Annex", "the Icemen", "Shenandoah", "Surfside", "the Pilots", "Wynwood"])
			one = one.left(1).to_upper() + one.substr(1); return {"title": "Sport", "body": any.call(["%s beat %s %d to %d in a game called for darkness." % [one, two, maxi(a, b), mini(a, b)], "%s lost to %s, %d to %d. The coach blamed the sun, which both sides had." % [one, two, mini(a, b), maxi(a, b)], "%s and %s split two in the heat." % [one, two]]) + " " + any.call(["Fronton: the favorite fell in the sixth.", "Dog track: number %d, again." % r.randi_range(1, 8), "Bowling: a perfect game on Biscayne, witnessed by one man, asleep.", "Fishing: a %d-pound tarpon off the pier, released." % r.randi_range(60, 170), "Boxing: Saturday's card is moved to Sunday, and so is Sunday.", "Pool: the table at the Sunset Room is level again."])}
	return {"title": "In the courts", "body": any.call(["A man who took %d parking meters said he was collecting." % r.randi_range(3, 40), "A landlord on %s was told, again, about the roof." % road, "Two brothers settled over a boat neither can sail.", "A baker fined for a sidewalk sign paid in rolls and was fined again.", "A driver argued that the light had been green \"in spirit.\"", "Sixty days for a man who stole a police bicycle and rode it past the station.", "A woman won back her deposit and asked for the apartment."]) + " " + any.call(["The docket runs to %d cases." % r.randi_range(80, 400), "Judge out Friday.", "The air conditioning is also under appeal.", "Jurors are thanked."])}

## The days after a death are about a person. One of these at a time, in order.
static func after(m: Media, day: int, rng: RandomNumberGenerator) -> Array:
	for v: Dictionary in m.toll.slice(-4):
		var d: int = day - v.day; var k: int = v.get("told", 0); var he: String = ["He", "She"][v.sex]; var his: String = ["his", "her"][v.sex]; var first: String = v.name.get_slice(" ", 0)
		if d < 2 or d > 40 or k > 3 or d < [2, 5, 11, 24][k] or rng.randf() > .45: continue
		v.told = k + 1; var job: String = v.get("job", ""); var trade: String = {"clerk": "worked a counter", "office": "worked in an office downtown", "retiree": "was retired", "labor": "worked on building sites", "waiter": "waited tables", "cook": "ran a kitchen", "tourist": "was here on vacation", "bartender": "tended bar", "nurse": "worked nights at the hospital", "homeless": "had no address"}.get(job, "worked here")
		match k:
			0: return ["Who was %s?" % v.name, ["%s %s and fed two cats that were not %s own. The cats have been seen on the step." % [first, trade, his], "%s %s. A neighbor said %s hummed on the stairs, always the same song, and that nobody ever asked which." % [first, trade, he.to_lower()], "%s %s. There was a library book due Thursday. The library says to forget about it." % [first, trade], "%s %s. \"%s was going to teach me to drive,\" said a boy from the building." % [first, trade, he]][rng.randi() % 4]]
			1: return ["%s buried" % v.name, ["A hundred came, and stood. The family thanked the police and did not look at them.", "It rained. Nobody opened an umbrella until it was over.", "Eleven people, one of them a detective. He stayed at the back and left before the coffee."][rng.randi() % 3]]
			2: return ["Police return to %s" % v.where, ["Officers stopped every car at the same hour, two weeks on, and asked the same question. Four people had seen a man. They had not seen the same man.", "A window was measured. Neighbors watched from other windows."][rng.randi() % 2]]
			3: return ["A month since %s" % v.name, ["The room has been let. The new tenant was told, and asked for ten dollars off.", "%s mail still comes. The super has not decided what to do with it." % his.capitalize(), "The case has eleven folders and no names, a source said."][rng.randi() % 3]]
	return []
