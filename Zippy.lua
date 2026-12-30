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
	party = { "Party hat ON. Happy holidays, %s!", "It's a holiday, %s! I dressed up." },
	poke = { "Hey! That tickles.", "Eighty flaps a second. You?", "Do these goggles make me look fast?",
		"Hummingbirds can fly backwards. Just saying.", "I once raced a gryphon. He still won't talk about it.",
		"Got any nectar?" },
}

local faces, last = {}, {}

function ns.Pose(face, name)
	local pose = POSE[name]
	if face.pose == pose then return end
	face.pose = pose
	local column, row = pose % 4, math.floor(pose / 4)
	face:SetTexCoord(column / 4, (column + 1) / 4, row / 4, (row + 1) / 4)
end

-- A mood of the moment, over the usual one.
local feeling, feelTill, hat = nil, 0, false
function ns.Feel(name, seconds) feeling, feelTill = name, GetTime() + seconds end

-- Holidays that fall on the same days every year (month * 100 + day).
local HOLIDAYS = { { 1216, 1231 }, { 101, 102 }, { 208, 214 }, { 501, 507 }, { 621, 704 }, { 920, 1005 }, { 1018, 1031 } }
function ns.IsHoliday()
	local today = tonumber(date("%m%d"))
	for _, h in ipairs(HOLIDAYS) do if today >= h[1] and today <= h[2] then return true end end
	return false
end

-- own: this one does not follow the addon's mood.
function ns.Face(parent, size, own)
	local face = parent:CreateTexture(nil, "ARTWORK")
	hat = ns.IsHoliday()
	face:SetTexture("Interface\\AddOns\\PrettyFast\\Textures\\" .. (hat and "ZippyHat" or "Zippy"))
	face:SetSize(size, size)
	if not own then faces[#faces + 1] = face end
	return face
end

function ns.ShowMood()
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
	local set = LINES[what]
	if not set then return end
	local i = math.random(#set)
	if i == last[what] then i = i % #set + 1 end
	last[what] = i
	return value and set[i]:format(value) or set[i]
end

function ns.Greeting()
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
