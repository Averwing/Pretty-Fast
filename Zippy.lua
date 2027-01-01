-- Zippy the hummingbird: pretty, and fast. He shows what the addon is doing and has something to say about it.
local _, ns = ...
local E = ns.Engine

local POSE = { happy = 0, zoom = 1, sleep = 2, stop = 3, stand = 4, sit = 5, cold = 6, rain = 7, sand = 8, photo = 9, cheer = 10, snow1 = 11, snow2 = 12, snow3 = 13 }
local MOOD = { easing = "zoom", restoring = "zoom", testing = "zoom", paused = "sleep", off = "sleep", hello = "stand", waiting = "stop", photo = "photo", still = "zoom" }

local LINES = {
	morning = { "Morning, %s! The world's looking gorgeous.", "Up early, %s? Wings warmed up!" },
	afternoon = { "Hi %s! Pretty day to go fast.", "Afternoon, %s! Goggles on?" },
	evening = { "Evening, %s! Wait till you see this sunset.", "Welcome back, %s! I polished the scenery." },
	night = { "Late flight, %s? I'll keep it smooth.", "Stars are out, %s. I turned them all on." },
	target = { "%d FPS? Consider it flapped.", "%d it is! Goggles down.", "Aiming for %d. Hold my nectar." },
	targetHigh = { "%d?! I like you.", "%d FPS. My wings are tingling!" },
	targetLow = { "%d? More time to admire the grass!", "%d, nice and easy. Pretty comes first." },
	beauty = { "Beauty! A bird after my own heart.", "I'll barely touch a thing. Promise." },
	balanced = { "Balanced! Pretty AND fast. That's my whole name.", "A bit of both. Good taste." },
	turbo = { "Turbo! Every feather tucked in.", "Old computer? I like a challenge!" },
	fps = { "FPS first! Hold on to your feathers.", "Speed mode. Sorry, grass." },
	max = { "Everything to maximum! Look at that grass!", "Full sparkle. Every last leaf." },
	mine = { "Your settings, your rules.", "Back to how you like it." },
	on = { "I'm back! Did you miss me?", "Goggles on. Let's fly!" },
	off = { "Nap time. Your own settings are back.", "Resting my wings. Everything's as you left it." },
	show = { "I'll keep the numbers up top.", "There! Now you can watch me work." },
	hide = { "Numbers hidden. I'm still working!", "Out of sight, still flapping." },
	live = { "Lights, camera... I'll be as quiet as a feather!", "We're live? How are my goggles?" },
	offAir = { "And... cut! Can I talk again?", "Off the air! Phew, I was holding my breath." },
	quiet = { "Zipping my beak.", "Shh. Got it." },
	chatty = { "Oh good, I had SO much to say.", "Beak unzipped!" },
	outside = { "Ooh, you changed one yourself. Noted!", "Hands-on, are we? I'll respect that." },
	back = { "All the pretty is back!", "Phew! Full graphics again.", "And... sparkle restored!" },
	floor = { "I've trimmed all this look allows. Try FPS first?", "That's every trick I'm allowed!" },
	limit = { "It's not the graphics slowing us down. I put the pretty back.", "Too much going on here. Even I can't out-fly that one!" },
	test = { "Quick speed test! Stand still a few seconds.", "Let's see what this computer can do! Hold still." },
	fast = { "%d FPS! What a machine!", "Ooh, up to %d FPS. This thing FLIES." },
	steady = { "Up to %d FPS. We can work with that!", "%d FPS at best. I'll make every frame count." },
	noTest = { "Not in a fight! Ask me after.", "Bit busy! Try again when it's calm." },
	memory = { "Your addons fill up memory fast! The Addons page shows who." },
	dark = { "Dark in here! Goggles to night mode.", "Who turned off the lights? I've got you." },
	waiting = { "Can't fly while another graphics addon is on!", "Two pilots, one set of controls? No thanks." },
	leaving = { "Leaving? I'll put everything back just how you had it.", "Aw. Was it the goggles?" },
	rain = { "Rain! Good thing I packed a leaf.", "Pitter patter! I turned up the raindrops.", "Umbrella up! My feathers are dry-clean only." },
	snow = { "Snow! B-b-beautiful!", "Snowflakes! I'm catching one on my beak.", "Brrr! Pretty, but brrr!" },
	sandstorm = { "Sandstorm! Goggles down, scarf up!", "Mmmf mmf! ...I said, SANDSTORM!", "I'll be finding sand in my feathers for weeks." },
	snowman = { "Ta-da! I call him Sir Flakes.", "Finished! He's got my goggles AND my good looks.", "Snowman done! Don't tell him about summer." },
	clear = { "The sun's back! Look at it shine.", "All clear! Shaking off my feathers." },
	photo = { "Everything to maximum! Alt+Z hides the rest. Say nectar!", "Thirty seconds of pure sparkle. Go!" },
	photoDone = { "Got your shot? Back to normal.", "Camera's away!" },
	kill = { "Down goes %s! Feathers everywhere!", "%s is history! Did you SEE that?", "Goodbye, %s! I barely ruffled a feather." },
	wipe = { "%s got lucky. We've got this.", "Dust off, preen up, try %s again." },
	level = { "Level %d! You're glowing. That's not a setting.", "Ding! %d! I'd clap, but, wings." },
	dead = { "Ow. At least the grass looks nice down there.", "Shake it off. I'll keep the view pretty." },
	early = { "I remember %s. Already trimmed!", "%s again? I got ready early." },
	slow = { "It's not the grass, it's %s! I put it on the Addons page in /pf.", "%s is eating my nectar. Look it up any time: /pf, Addons." },
	cleared = { "Clean slate! I'll keep an eye out.", "List wiped. Fresh start!" },
	overlay = { "Not the graphics, not your addons. Maybe an overlay? Try the check in Reports.",
		"Something outside the game may be slowing us down, like an overlay. There's a check in Reports." },
	measure = { "Measuring! Stand still.", "Hold still, counting frames!" },
	over = { "Costume's back in the box. Same time next year!", "Holiday's over. Just me and my goggles again!" },
	poke = { "Hey! That tickles.", "Eighty flaps a second. You?", "Do these goggles make me look fast?",
		"Hummingbirds can fly backwards. Just saying.", "I once raced a gryphon. He still won't talk about it.",
		"Got any nectar?" },
}

local faces, everyone, last = {}, {}, {}

function ns.Pose(face, name)
	local pose = POSE[name]
	if face.pose == pose then return end
	face.pose = pose
	local column, row = pose % 4, math.floor(pose / 4)
	face:SetTexCoord(column / 4, (column + 1) / 4, row / 4, (row + 1) / 4)
end

-- A mood of the moment, over the usual one.
local feeling, feelTill = nil, 0
function ns.Feel(name, seconds) feeling, feelTill = name, GetTime() + seconds end

-- Holidays: what he wears (a sheet in Textures, drawn by art/costumes.py) and what he says. hello gets the player's name.
local HOLIDAYS = {
	newyear = { name = "New Year", sheet = "ZippyHat",
		hello = { "Happy New Year, %s! Party hat ON.", "New year, same goggles. Happy New Year, %s!" },
		poke = { "My resolution? More FPS.", "Eighty flaps a second, all year long!", "3... 2... 1... SPARKLE!" } },
	winter = { name = "Winter Veil", sheet = "ZippySanta",
		hello = { "Happy holidays, %s! Like my hat?", "Merry Winter Veil, %s! I wrapped your FPS." },
		poke = { "Reindeer? Please. I do eighty flaps a second.", "I asked for nectar. And a graphics card.", "Ho ho hummm!" } },
	lunar = { name = "Chinese New Year", sheet = "ZippyLantern",
		hello = { "Happy Chinese New Year, %s!", "Happy Year of the {animal}, %s!", "Good luck and good FPS this year, %s!" },
		poke = { "Lanterns lit! I checked every one.", "Fireworks! I kept the particles pretty.", "A red envelope? For me? Is there nectar in it?" } },
	love = { name = "Valentine's Day", sheet = "ZippyHearts",
		hello = { "Happy Valentine's, %s! My heart's going eighty a second.", "Love is in the air, %s! So am I." },
		poke = { "Roses are red, my feathers are teal...", "I love you almost as much as nectar.", "These hearts? They bounce. Watch!" } },
	easter = { name = "Easter", sheet = "ZippyBunny",
		hello = { "Happy Easter, %s! Yes, these are my real ears.", "Egg hunt, %s? I turned the grass up. Sorry!" },
		poke = { "Hop hop! I mean, flap flap.", "I found three eggs. None were mine.", "Chocolate nectar. Think about it." } },
	children = { name = "Children's Week", sheet = "ZippyBeanie",
		hello = { "It's Children's Week, %s! Look, a spare propeller!", "Hi %s! Best hat of the year. It SPINS." },
		poke = { "Propeller AND wings. Unfair, really.", "Are we there yet? Are we there yet?", "Race you to the ice cream!" } },
	summer = { name = "Midsummer", sheet = "ZippyFlowers",
		hello = { "Happy Midsummer, %s! I'm wearing lunch.", "Long days, warm fires. Happy Midsummer, %s!" },
		poke = { "Careful, my hat is a little bit on fire.", "Flowers on my head. A snack for later.", "Sunshine at maximum!" } },
	pirate = { name = "Pirates' Day", sheet = "ZippyPirate",
		hello = { "Ahoy, %s! Captain Zippy at yer service.", "Arrr, %s! Hoist the frames!" },
		poke = { "A parrot? I be a HUMMINGBIRD, ye scallywag!", "Thar she flaps!", "X marks the nectar. Arrr." } },
	brew = { name = "Brewfest", sheet = "ZippyBrewer",
		hello = { "Happy Brewfest, %s! Nectar's on me.", "Cheers, %s! The tall glass is mine." },
		poke = { "One nectar, extra foam!", "I don't wobble. That's how I always fly.", "Do I look good in a feather that isn't mine?" } },
	hallow = { name = "Hallow's End", sheet = "ZippyWitch",
		hello = { "Happy Hallow's End, %s! Boo! Did I get you?", "Trick or treat, %s? I pick nectar." },
		poke = { "Who needs a broom? I've got wings.", "Low FPS. Now THAT'S scary.", "Double, double, flap and bubble!" } },
	harvest = { name = "Pilgrim's Bounty", sheet = "ZippyHarvest",
		hello = { "Happy Pilgrim's Bounty, %s! Save me a seat.", "I'm thankful for you, %s. And for grass." },
		poke = { "I'm a hummingbird, not a turkey. Just making sure.", "Pass the nectar, please!", "I ate so much I'm down to sixty flaps." } },
}
local ORDER = { "newyear", "winter", "lunar", "love", "easter", "children", "summer", "pirate", "brew", "hallow", "harvest" }

-- Chinese New Year follows the moon, so its first day is listed (month * 100 + day). Add years here.
local LUNAR = { [2027] = 206, [2028] = 126, [2029] = 213, [2030] = 203, [2031] = 123, [2032] = 211, [2033] = 131, [2034] = 219, [2035] = 208,
	[2036] = 128, [2037] = 215, [2038] = 204, [2039] = 124, [2040] = 212 }
local ANIMALS = { "Rat", "Ox", "Tiger", "Rabbit", "Dragon", "Snake", "Horse", "Goat", "Monkey", "Rooster", "Dog", "Pig" }

local function dayOfYear(y, m, d) return tonumber(date("%j", time({ year = y, month = m, day = d, hour = 12 }))) end
local function easterDay(y)
	local a, b, c = y % 19, math.floor(y / 100), y % 100
	local h = (19 * a + b - math.floor(b / 4) - math.floor((b - math.floor((b + 8) / 25) + 1) / 3) + 15) % 30
	local l = (32 + 2 * (b % 4) + 2 * math.floor(c / 4) - h - c % 4) % 7
	local n = h + l - 7 * math.floor((a + 11 * h + 22 * l) / 451) + 114
	return dayOfYear(y, math.floor(n / 31), n % 31 + 1)
end

-- Which holiday a day belongs to, or nil. Where two meet, the first one here wins.
function ns.HolidayOn(y, m, d)
	local md, day = m * 100 + d, dayOfYear(y, m, d)
	if md >= 1231 or md == 101 then return "newyear" end
	if md >= 1216 or md == 102 then return "winter" end
	if md == 214 then return "love" end
	local moon = LUNAR[y] and dayOfYear(y, math.floor(LUNAR[y] / 100), LUNAR[y] % 100)
	if moon and day >= moon - 1 and day <= moon + 14 then return "lunar" end       -- from the eve to the Lantern Festival
	if md >= 208 and md <= 213 then return "love" end
	local egg = easterDay(y)
	if day >= egg - 2 and day <= egg + 7 then return "easter" end
	if md >= 501 and md <= 507 then return "children" end
	if md >= 621 and md <= 704 then return "summer" end
	if md == 919 then return "pirate" end
	if md >= 920 and md <= 1005 then return "brew" end
	if md >= 1018 and md <= 1031 then return "hallow" end
	if m == 11 then
		-- The fourth Thursday of November, from the Monday before to the Sunday after.
		local first = tonumber(date("%w", time({ year = y, month = 11, day = 1, hour = 12 })))
		local thursday = 22 + (4 - first) % 7
		if d >= thursday - 3 and d <= thursday + 3 then return "harvest" end
	end
end
function ns.IsHoliday() return ns.HolidayOn(tonumber(date("%Y")), tonumber(date("%m")), tonumber(date("%d"))) end

-- What he wears now: a look ahead with /pf costume, or today's holiday. Checked now and then, so it also changes at midnight.
local trying, wearing, lookAt = nil, nil, 0
local function costume()
	if trying then return trying ~= "none" and trying or nil end
	if GetTime() >= lookAt then lookAt, wearing = GetTime() + 30, ns.IsHoliday() end
	return wearing
end

local function dress(face)
	local sheet = costume() and HOLIDAYS[costume()].sheet or "Zippy"
	if face.sheet == sheet then return end
	face.sheet = sheet
	face:SetTexture("Interface\\AddOns\\PrettyFast\\Textures\\" .. sheet)
end

-- own: this one does not follow the addon's mood.
function ns.Face(parent, size, own)
	local face = parent:CreateTexture(nil, "ARTWORK")
	dress(face)
	face:SetSize(size, size)
	everyone[#everyone + 1] = face
	if not own then faces[#faces + 1] = face end
	return face
end

-- /pf costume: the next one each time, to see them all. After the last one it is back to today's own look.
function ns.TryCostume()
	local at = 0
	for i, key in ipairs(ORDER) do if key == trying then at = i end end
	trying = ORDER[at + 1]
	ns.ShowMood()
	if not trying then return ns.Print("that was the last costume. Zippy is back to today's look.") end
	ns.Print(HOLIDAYS[trying].name .. string.format(" (%d of %d). Type |cffffff00/pf costume|r for the next one.", at + 1, #ORDER))
	ns.Say("party", (UnitName("player")), true)
end

function ns.ShowMood()
	for _, face in ipairs(everyone) do dress(face) end
	local mood = MOOD[E.status]
	-- Nothing to do at maximum, so he lands: standing for a while, then sitting.
	if E.status == "max" then mood = GetTime() % 40 < 20 and "stand" or "sit" end
	-- In snowy lands he builds a snowman, one ball at a time.
	if ns.snowSince and (mood == "stand" or mood == "sit" or not mood) then
		local t = GetTime() - ns.snowSince
		mood = t < 12 and "snow1" or t < 24 and "snow2" or "snow3"
	end
	local idle = not mood or mood == "stand" or mood == "sit" or mood:find("^snow")
	if ns.weatherMood and idle and E.status ~= "hello" and not (ns.snowSince and ns.weatherMood == "cold") then mood = ns.weatherMood end
	if feeling and GetTime() < feelTill and mood ~= "stop" then mood = feeling end
	for _, face in ipairs(faces) do ns.Pose(face, mood or "happy") end
end

-- Picks a line for the moment, never the same one twice in a row.
function ns.Line(what, value)
	local set, holiday = LINES[what], costume() and HOLIDAYS[costume()]
	if what == "party" then set = holiday and holiday.hello
	elseif what == "poke" and holiday and math.random(2) == 1 then what, set = "holidayPoke", holiday.poke end
	if not set then return end
	local i = math.random(#set)
	if i == last[what] then i = i % #set + 1 end
	last[what] = i
	local line = set[i]:gsub("{animal}", ANIMALS[(tonumber(date("%Y")) - 4) % 12 + 1])
	return value and line:format(value) or line
end

function ns.Greeting()
	if costume() and math.random(2) == 1 then return ns.Line("party", (UnitName("player"))) end
	local hour = tonumber(date("%H"))
	local part = (hour < 5 or hour >= 22) and "night" or hour < 12 and "morning" or hour < 17 and "afternoon" or "evening"
	return ns.Line(part, (UnitName("player")))
end

-- Big moments he brings up by himself: only after a real change, never in a fight, and not too often.
local dipped, lastSaid = false, 0
function ns.Watch()
	local status, now = E.status, GetTime()
	if status == "easing" then dipped = true end
	if InCombatLockdown() or now - lastSaid < 90 then return end
	local what = dipped and status == "max" and "back" or (status == "limit" or status == "floor") and last.status ~= status and status
	if status ~= "easing" and status ~= "restoring" then last.status = status end
	if what then
		lastSaid = now
		if what == "back" then dipped = false end
		ns.Say(what)
	end
end
