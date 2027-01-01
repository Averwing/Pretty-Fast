-- Slow addons, fight reports, getting ready for bosses, the overlay check, photo mode and places Zippy has a word for.
local ADDON, ns = ...
local E = ns.Engine
local floor, max, min = math.floor, math.max, math.min

-- Some values are hidden from addons during fights. Never touch those.
local function known(value)
	if value == nil or issecretvalue and issecretvalue(value) then return nil end
	return value
end
local function clean(name) return ((name or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")) end

---------------------------------------------------------------- slow addons

local function titleOf(name)
	local _, title = C_AddOns.GetAddOnInfo(name)
	title = clean(title)
	return title ~= "" and title or name
end

-- The busiest addons: { title, ms per frame, share of the frame }. recent: right now, not since login.
function ns.Busiest(count, recent)
	local list = {}
	local ok = pcall(function()
		if not C_AddOnProfiler.IsEnabled() then return end
		local metric = recent and Enum.AddOnProfilerMetric.RecentAverageTime or Enum.AddOnProfilerMetric.SessionAverageTime
		local frame = 1000 / max(E.fps or 60, 1)
		for _, entry in ipairs(C_AddOnProfiler.GetTopKAddOnsForMetric(metric, count)) do
			local ms = known(entry.metricValue)
			if ms and ms > 0 then
				list[#list + 1] = { name = entry.addOnName, title = titleOf(entry.addOnName), ms = ms, share = min(1, ms / frame) }
			end
		end
		list.total = known(C_AddOnProfiler.GetOverallMetric(metric)) or 0
		list.share = min(1, list.total / frame)
	end)
	return ok and list or {}
end

-- Keeps the worst seen of an addon that costs real FPS.
local function note(addon)
	ns.db.named = ns.db.named or {}
	local seen = ns.db.named[addon.name]
	if not seen then
		seen = { ms = 0 }
		ns.db.named[addon.name] = seen
	end
	if addon.ms > seen.ms then seen.title, seen.ms, seen.fps = addon.title, addon.ms, floor((E.fps or 0) + .5) end
end

-- Graphics are not the limit: say what is, if it can be told. Each addon is named once, the overlay hint comes once ever.
local lookAt, limitFor = 0, 0
local function findCulprit(now)
	if E.status ~= "limit" and E.status ~= "floor" then limitFor = 0 return end
	if now < lookAt then return end
	lookAt = now + 2
	limitFor = limitFor + 1
	if limitFor < 8 or InCombatLockdown() then return end
	limitFor = 0
	local list = ns.Busiest(1, true)
	local top = list[1]
	ns.db.named = ns.db.named or {}
	if top and top.name ~= ADDON and top.share >= .12 then
		note(top)
		local seen = ns.db.named[top.name]
		if not seen.told then
			seen.told = true
			ns.Say("slow", top.title)
		end
	elseif list.share and list.share < .3 and not ns.db.overlayHinted then
		ns.db.overlayHinted = true
		ns.Say("overlay")
	end
end

-- Other graphics addons that are on now.
function ns.RivalLine()
	local list = {}
	for name, title in pairs(ns.db.rivals) do
		if not ns.db.allowed[name] and C_AddOns.IsAddOnLoaded(name) then list[#list + 1] = title end
	end
	table.sort(list)
	return #list > 0 and "|cffff7070Another graphics addon is on:|r " .. table.concat(list, ", ") or nil
end

-- Addons that cost real FPS, worst first. Looked up once when the page opens, so the list holds still.
function ns.CheckAddons()
	local busiest = ns.Busiest(12)
	-- Many small addons add up, so say what they take together too.
	if busiest.total then
		local frame = 1000 / max(E.fps or 60, 1)
		local ms = min(busiest.total, frame * .9)
		ns.addonTotal = string.format("All your addons together: %.1f of the %.1f ms each frame takes (%d%%). Without any: up to %d FPS more.",
			ms, frame, ms / frame * 100 + .5, 1000 / (frame - ms) - 1000 / frame + .5)
	else
		ns.addonTotal = "The game is not sharing addon times right now, so this list cannot tell you anything yet."
	end
	for _, addon in ipairs(busiest) do
		if addon.name ~= ADDON and addon.ms >= .5 then note(addon) end
	end
	local list = {}
	for name, seen in pairs(ns.db.named or {}) do
		if C_AddOns.IsAddOnLoaded(name) then
			-- What the frame rate could have been without it, if nothing else held it back.
			local frame = 1000 / max(seen.fps, 1)
			list[#list + 1] = { title = seen.title, ms = seen.ms, gain = frame - seen.ms > 1 and floor(1000 / (frame - seen.ms) - seen.fps + .5) or 0 }
		end
	end
	table.sort(list, function(a, b) return a.ms > b.ms end)
	ns.addonList = list
end

---------------------------------------------------------------- overlay check

-- Addons cannot see other programs, so compare: once with overlays on, once with them off.
function ns.OverlayCheck()
	local first = ns.db.overlay
	local second = first and GetTime() - first.at < 1800 and GetTime() >= first.at
	local started = E.StartTest(function(fps)
		if not second then
			ns.db.overlay = { fps = fps, at = GetTime() }
			ns.overlayText = string.format("With overlays on: %d FPS. Now turn off your overlays (Discord, GeForce, Overwolf, "
				.. "Game Bar, Steam), stay on this spot and press the button again.", fps + .5)
		else
			ns.db.overlay = nil
			local gain = fps - first.fps
			if gain >= max(3, first.fps * .05) then
				ns.overlayText = string.format("Yes! %d FPS with them on, %d without. Overlays cost you about %d FPS here.", first.fps + .5, fps + .5, gain + .5)
			else
				ns.overlayText = string.format("No real difference: %d FPS with them on, %d without. Overlays are not the problem here.", first.fps + .5, fps + .5)
			end
		end
		ns.Print(ns.overlayText)
		ns.ProgressDone(second and "Overlays off: measured" or "Overlays on: measured", fps)
		ns.UpdateUI()
	end)
	ns.Say(started and "measure" or E.running and "noTest" or "off")
	ns.UpdateUI()
end

---------------------------------------------------------------- photo mode

function ns.Photo()
	if not E.StartPhoto(30) then return ns.Say(E.running and "noTest" or "off", nil, true) end
	if ns.CloseWindow then ns.CloseWindow() end
	ns.Say("photo", nil, true)
end
function ns.PhotoDone() ns.Say("photoDone") end

---------------------------------------------------------------- light in dark places

-- Some places are too dark to find the way. There, gamma and brightness go up and hard contrast comes down, which costs
-- no FPS. The player's own values are kept in db.dark until they are back.
-- Built in: the climb to Blackrock Spire past the great chain, in yards. The lava chamber around it has the same name and
-- looks best as it is, so only the path itself is lit.
local PATHS = {
	{ -1153, -7475, 0 }, { -1161, -7471, 0 }, { -1169, -7469, 0 }, { -1177, -7467, 0 }, { -1185, -7468, 0 }, { -1192, -7475, 0 },
	{ -1195, -7484, 0 },
}
local OPEN = { [1427] = true, [1428] = true }      -- Searing Gorge and Burning Steppes
local LIFT = { { 1.08, 0 }, { 1.15, 0 }, { 1.25, 1 }, { 1.45, 2 }, { 1.8, 5 } }   -- gamma times, brightness plus. Much brightness turns black into grey fog.
local KNOBS = { "Gamma", "Brightness", "Contrast" }
local lit, lastSet, darkUntil, leaveAlone = 0, nil, 0, false

local function knob(name)
	local ok, value = pcall(C_CVar.GetCVar, name)
	return ok and tonumber(value) or nil
end
local function turn(name, value) pcall(C_CVar.SetCVar, name, string.format("%.3f", value)) end

local function here()
	local sub, zone = GetSubZoneText and GetSubZoneText() or "", GetRealZoneText and GetRealZoneText() or ""
	return sub ~= "" and sub or zone, zone
end

local function underTheSky()
	local map = C_Map.GetBestMapForUnit("player")
	return (OPEN[map or 0] and not (IsIndoors and IsIndoors())) and true or false, map
end

-- Dark paths inside a place that is fine otherwise. Walked once with /pf path, kept as spots in yards.
local WIDE, APART, MOST = 18, 8, 300
local walking, walked, nearPath, pathLook = false, 0, false, 0

local function standing()
	local ok, y, x, _, world = pcall(UnitPosition, "player")
	if ok and x and y and not (issecretvalue and (issecretvalue(x) or issecretvalue(y))) then return x, y, world or 0 end
	local map = C_Map.GetBestMapForUnit("player")
	local spot = map and C_Map.GetPlayerMapPosition(map, "player")
	if not spot then return end
	local continent, pos = C_Map.GetWorldPosFromMapPos(map, spot)
	if pos and not (issecretvalue and issecretvalue(pos.x)) then return pos.y, pos.x, continent or 0 end
end

local function nearest(x, y, world)
	local best = math.huge
	for _, path in ipairs({ PATHS, ns.db.path }) do
		for _, p in ipairs(path) do
			if p[3] == world then best = min(best, (p[1] - x) ^ 2 + (p[2] - y) ^ 2) end
		end
	end
	return best ^ .5
end

local function onPath()
	local now = GetTime()
	if now < pathLook then return nearPath end
	pathLook = now + .2
	local was = nearPath
	nearPath = false
	local ok, x, y, world = pcall(standing)
	if not (ok and x) then return false end
	local gap = nearest(x, y, world)
	if walking and gap >= APART and #ns.db.path < MOST then
		ns.db.path[#ns.db.path + 1] = { floor(x + .5), floor(y + .5), world, (here()) }
		walked = walked + 1
		gap = 0
	end
	nearPath = walking or gap <= WIDE + (was and 8 or 0)     -- a little further to leave than to enter, so the edge does not blink
	return nearPath
end

local function pathEnds()
	walking = false
	ns.Print(walked > 0 and "got it. This path is lit from now on, both ways." or "I already know this path.")
end

-- /pf path: start, walk it, and again at the end. A loading screen ends it too. /pf path forget: all paths.
function ns.Path(forget)
	if forget then
		walking, nearPath = false, false
		ns.db.path = {}
		ns.Print("all paths you taught me are forgotten.")
		return
	end
	if walking then return pathEnds() end
	local ok, x = pcall(standing)
	if not (ok and x) then ns.Print("the game does not tell me where we are in here, so I can't learn a path.") return end
	ns.db.lightUp, leaveAlone = true, false
	walking, walked, pathLook = true, 0, 0
	ns.Print("lights on! Walk the dark path now, I'm learning it. Type |cffffff00/pf path|r again at the end, or just enter the dungeon.")
	ns.UpdateUI()
end

-- A learned path wins, then the smallest place the player chose for.
local function tooDark()
	if not (ns.db.enabled and ns.db.lightUp and ns.db.welcomed) then return false end
	if onPath() then return true end
	local spot, zone = here()
	for _, name in ipairs({ spot, zone }) do
		if ns.db.lit[name] ~= nil then return ns.db.lit[name] end
	end
	return false
end

local function lightAt(own, amount)
	local lift = LIFT[ns.db.lightLevel] or LIFT[1]
	local bright = {
		Gamma = own.Gamma and max(own.Gamma, min(2.8, max(own.Gamma, 1.3) * lift[1])),
		Brightness = own.Brightness and max(own.Brightness, min(100, max(own.Brightness, 50) + lift[2])),
		Contrast = own.Contrast and min(own.Contrast, 50),
	}
	for _, name in ipairs(KNOBS) do
		if own[name] then turn(name, own[name] + (bright[name] - own[name]) * amount) end
	end
	lastSet = {}
	for _, name in ipairs(KNOBS) do lastSet[name] = knob(name) end
end

function ns.LightOff()
	local own = ns.db and ns.db.dark
	lit, lastSet = 0, nil
	if not own then return end
	for _, name in ipairs(KNOBS) do if own[name] then turn(name, own[name]) end end
	ns.db.dark = nil
end

local lightClock, saidLight, ready = 0, false, false
local function noteLight(way)
	local spot, zone = here()
	local _, map = underTheSky()
	ns.db.log[#ns.db.log + 1] = string.format("%s light %s in %s (%s), map %s, %s", date("%H:%M:%S"), way, spot, zone, tostring(map),
		IsIndoors and IsIndoors() and "indoors" or "outdoors")
end
local function lightTick(dt)
	lightClock = lightClock + dt
	if lightClock < .05 then return end
	local step = lightClock
	lightClock = 0
	local now, dark = GetTime(), tooDark()
	-- Between two dark corners it stays on for a moment. In the open it goes off right away.
	if dark then darkUntil = now + (nearPath and .5 or 4) elseif lit > 0 and underTheSky() then darkUntil = min(darkUntil, now) end
	if not dark then leaveAlone = leaveAlone and now < darkUntil end
	local on = (dark or now < darkUntil and lit > 0 and ns.db.enabled and ns.db.lightUp) and not leaveAlone
	-- Moved a slider themselves, or another addon did: theirs stays.
	if lastSet then
		for _, name in ipairs(KNOBS) do
			local value = knob(name)
			if value and lastSet[name] and math.abs(value - lastSet[name]) > .02 then
				ns.db.dark, lastSet, lit, leaveAlone = nil, nil, 0, true
				return
			end
		end
	end
	if on and lit < 1 then
		if not ns.db.dark then
			ns.db.dark = {}
			for _, name in ipairs(KNOBS) do ns.db.dark[name] = knob(name) end
			noteLight("up")
			if not saidLight then saidLight = true ns.Say("dark") end
		end
		lit = min(1, lit + step)
		lightAt(ns.db.dark, lit)
	elseif not on and lit > 0 then
		if lit == 1 then noteLight("down") end
		lit = max(0, lit - step)
		if lit == 0 then ns.LightOff() else lightAt(ns.db.dark, lit) end
	end
end

-- /pf light: this place, on or off. /pf light 1 to 5: how much.
function ns.Light(level)
	local db = ns.db
	if level then
		db.lightLevel = max(1, min(#LIFT, floor(level + .5)))
		ns.Print("dark places are lit at strength " .. db.lightLevel .. " of " .. #LIFT .. ".")
		if db.dark and lit > 0 then lightAt(db.dark, lit) end
		return
	end
	if nearPath and not walking then
		ns.Print("this is a dark path I know, so it is lit. |cffffff00/pf light 1|r to |cffffff005|r sets how much, and Options turns it off.")
		return
	end
	local spot, was = here(), tooDark()
	db.lightUp, leaveAlone = true, false
	db.lit[spot] = not was
	if was then darkUntil = 0 end
	ns.Print(was and spot .. " stays dark from now on." or spot .. " is lit from now on. Too much or too little? Try |cffffff00/pf light 1|r to |cffffff005|r.")
	ns.UpdateUI()
end

---------------------------------------------------------------- addon memory

-- Addons leave used-up memory behind, and the game clears it whenever it likes. We clear it when nobody notices: all at
-- once behind a loading screen, or a thousandth of a second per frame outside fights once a lot has piled up.
local GROWN, PILED = 100 * 1024, 250 * 1024       -- in KB
local SLICE = 1                                   -- milliseconds per frame
local base, sweep, nextLook = nil, nil, 0

local function inMB(kb) return floor(kb / 1024 + .5) end

-- Who uses it. The game has to add everything up for this, which can hitch, so only behind loading screens and when asked.
local last
function ns.MeasureMemory()
	if InCombatLockdown() or not (UpdateAddOnMemoryUsage and GetAddOnMemoryUsage) then return end
	if not pcall(UpdateAddOnMemoryUsage) then return end
	local now, kb, list = GetTime(), {}, {}
	for i = 1, C_AddOns.GetNumAddOns() do
		local name, title = C_AddOns.GetAddOnInfo(i)
		if name and C_AddOns.IsAddOnLoaded(i) then
			local ok, used = pcall(GetAddOnMemoryUsage, i)
			used = ok and tonumber(used) or 0
			kb[name] = used
			-- How fast it fills up, from two looks at least twenty seconds apart.
			local before = last and now - last.at >= 20 and last.kb[name]
			list[#list + 1] = { title = E.Plain(title or name), mb = used / 1024, rate = before and (used - before) / 1024 / (now - last.at) * 60 or 0 }
		end
	end
	if not last or now - last.at >= 20 then last = { at = now, kb = kb } end
	table.sort(list, function(a, b) return a.mb > b.mb end)
	local fastest
	for _, addon in ipairs(list) do
		if addon.rate >= 5 and (not fastest or addon.rate > fastest.rate) then fastest = addon end
	end
	ns.memory = { list = list, at = now, total = collectgarbage("count") / 1024, fastest = fastest }
end
local function swept(how, before, detail)
	base = collectgarbage("count")
	-- Piled up again within ten minutes: worth a word, once.
	if detail:find("frames") and not ns.tidyAsked then
		local now = GetTime()
		if ns.sweptAt and now - ns.sweptAt < 600 then
			ns.memoryHot = true
			if not ns.db.memoryTold and not ns.db.streaming then ns.db.memoryTold = true ns.Say("memory") end
		end
		ns.sweptAt = now
	end
	local log = ns.db.log
	-- This happens every few minutes. One line that counts leaves room for the changes you can see.
	local times = 1
	for i = #log, max(1, #log - 5), -1 do
		if log[i]:find("addon memory tidied", 1, true) then
			times = (tonumber(log[i]:match("%((%d+) times")) or 1) + 1
			table.remove(log, i)
			break
		end
	end
	log[#log + 1] = string.format("%s addon memory tidied %s, %d to %d MB, %s%s", date("%H:%M:%S"), how, inMB(before), inMB(base), detail,
		times > 1 and " (" .. times .. " times)" or "")
	while #log > 60 do table.remove(log, 1) end
	if ns.tidyAsked then
		ns.tidyAsked = nil
		ns.Print(string.format("tidied up: %d MB before, %d MB now. What is left is in use by your addons.", inMB(before), inMB(base)))
	end
end

local function tidyBehindScreen()
	local now = collectgarbage("count")
	base = base or now
	sweep = nil
	if ns.db.enabled and ns.db.tidy and now - base >= GROWN then
		local start = debugprofilestop()
		collectgarbage("collect")
		swept("behind a loading screen", now, string.format("%d ms", debugprofilestop() - start))
	end
	if ns.db.welcomed then ns.MeasureMemory() end
end

local function startSweep(asked)
	ns.tidyAsked = asked or nil
	sweep = { before = collectgarbage("count"), frames = 0, rounds = 0 }
end

local function tidyTick()
	if InCombatLockdown() or E.encounter or E.test then return end
	if not sweep then
		local now = GetTime()
		if now < nextLook then return end
		nextLook = now + 5
		if not (ns.db.enabled and ns.db.tidy) then return end
		local count = collectgarbage("count")
		base = min(base or count, count)
		if count - base > PILED then startSweep() end
		return
	end
	sweep.frames = sweep.frames + 1
	local start, done = debugprofilestop(), false
	repeat done = collectgarbage("step", 0) until done or debugprofilestop() - start >= SLICE
	-- The first round may have been half done already, so only the second one is sure to catch everything.
	if done then sweep.rounds = sweep.rounds + 1 end
	if sweep.rounds >= 2 or sweep.frames > 20000 then
		local before, frames = sweep.before, sweep.frames
		sweep = nil
		swept("a little at a time", before, frames .. " frames")
		nextLook = GetTime() + 60
	end
end

-- /pf tidy
function ns.Tidy()
	startSweep(true)
	ns.Print("tidying up addon memory, a little at a time so nothing stutters.")
end

---------------------------------------------------------------- fights

local fight
local later   -- something to say once the fight is really over

local function beginFight(name, id)
	fight = { name = name, id = id, at = GetTime(), sum = 0, count = 0, low = nil, below = 0, trimmed = 0, beauty = 100, lowered = {} }
end

function ns.OnSample(now, fps)
	if fight then
		fight.sum, fight.count = fight.sum + fps, fight.count + 1
		fight.low = min(fight.low or fps, fps)
		if E.running then
			if fps < E.Target() * .95 then fight.below = fight.below + 1 end
			local beauty = E.Beauty()
			if beauty < 100 then fight.trimmed = fight.trimmed + 1 end
			if beauty < fight.beauty then fight.beauty, fight.lowered = beauty, E.Lowered() end
		end
	end
	if later and not InCombatLockdown() then
		local say = later
		later = nil
		if now - say.at < 30 then ns.Say(say.what, say.value) end
	end
	findCulprit(now)
end

function ns.FightLine(f)
	return string.format("%s: %d FPS average, %d lowest. %s", f.name, f.average, f.low,
		f.trimmed > 0 and string.format("Trimmed for %d of %d seconds, never below %d%% graphics.", f.trimmed, f.seconds, f.beauty)
		or "Full graphics the whole time.")
end

local function endFight(boss)
	local f = fight
	fight = nil
	if not f or f.count == 0 then return end
	local seconds = GetTime() - f.at
	if seconds < (boss and 5 or 20) then return end
	local done = {
		name = f.name, boss = boss, seconds = floor(seconds + .5), average = floor(f.sum / f.count + .5), low = floor(f.low + .5),
		trimmed = min(floor(f.trimmed * seconds / f.count + .5), floor(seconds + .5)), beauty = f.beauty,
	}
	local fights = ns.db.fights
	table.insert(fights, 1, done)
	while #fights > 6 do table.remove(fights) end
	if boss and ns.db.reports then
		ns.Print(ns.FightLine(done))
		if #f.lowered > 0 then ns.Print("Lowered: " .. table.concat(f.lowered, ", ")) end
	end
	-- Remember what this boss needed, and need a little less next time if there was plenty of room.
	if boss and f.id and E.running then
		local depths, easy = {}, f.sum / f.count > E.Target() * 1.2 and f.below == 0
		for key, depth in pairs(E.depth) do
			local d = easy and floor(depth * .7) or depth
			if d > 0 then depths[key] = d end
		end
		ns.db.bosses[f.id] = next(depths) and { target = E.Target(), depths = depths } or nil
	end
end

---------------------------------------------------------------- places

-- By map number, so it works in every language. A mood may come with it.
local PLACES = {
	[1452] = { "B-b-b-brr! The snow is p-p-pretty though.", "cold" },
	[1426] = { "Snow! Do these goggles come with wipers?", "cold" },
	[1416] = { "Chilly up here in the mountains!", "cold" },
	[1434] = { "So many flowers! This jungle is a buffet." },
	[1444] = { "Big trees, bigger yetis. Fly low!" },
	[1449] = { "Un'Goro! Every leaf turned on. Watch for teeth." },
	[1450] = { "Moonglade. My favourite. Shh, it's so pretty." },
	[1446] = { "Sand in my goggles. Sand EVERYWHERE." },
	[1451] = { "Bugs! Normally I'd say yum. Not these." },
	[1431] = { "Spooky! I'm not scared. You're scared." },
	[1423] = { "The poor trees. I'll make the sky look nice." },
	[1422] = { "The poor plants! I can't fix this with a slider." },
	[1428] = { "Hot, hot, hot! My tail is toasting." },
	[1427] = { "I wanted a warm spot, not THIS warm." },
	[1429] = { "Sunny Elwynn! Smell those flowers." },
	[1413] = { "Long flight ahead. Good thing I'm quick." },
	[1411] = { "Red rocks, blue sky. I turned both up." },
	[1412] = { "Look at all that grass! Every blade is on." },
	[1438] = { "A tree THIS big? I may move in." },
	[1453] = { "Stormwind! Busy, busy. I've got the FPS." },
	[1454] = { "Orgrimmar! So many spikes. Mind the wings." },
	[1455] = { "Ironforge! Toasty. Who left the lava on?" },
	[1456] = { "Thunder Bluff! Now THIS is a perch." },
	[1457] = { "Darnassus! It's like a garden with a bank." },
	[1458] = { "Undercity. Is that slime... glowing? Pretty!" },
}
local visited, placeSaid = {}, -60
local function visit()
	local map = C_Map.GetBestMapForUnit("player")
	local place = map and PLACES[map]
	local snowy = place and place[2] == "cold"
	if snowy and not ns.snowSince then
		ns.snowSince = GetTime()
		C_Timer.After(26, function()
			if ns.snowSince and not ns.builtOne and not InCombatLockdown() then ns.builtOne = true ns.Say("snowman") end
		end)
	elseif not snowy then
		ns.snowSince = nil
	end
	local now = GetTime()
	if not place or visited[map] or not E.running or InCombatLockdown() or now - placeSaid < 60 then return end
	visited[map], placeSaid = true, now
	if snowy then ns.Feel("cold", 6) end
	ns.SayText(place[1])
end

---------------------------------------------------------------- weather

-- He dresses for it while it lasts, and mentions it when it starts and when it clears up.
local WEATHER = { [1] = { "rain", "rain" }, [2] = { "snow", "cold" }, [3] = { "sandstorm", "sand" } }
local current, weatherSaid = 0, {}
local function weather(kind)
	local ok, value = pcall(function()
		if C_Weather and C_Weather.GetCurrentWeather then return (C_Weather.GetCurrentWeather()) end
		return GetWeatherInfo and (GetWeatherInfo())
	end)
	kind = ok and tonumber(known(value)) or tonumber(known(kind)) or 0
	if not WEATHER[kind] then kind = 0 end
	if kind == current then return end
	local before = WEATHER[current]
	current = kind
	ns.weatherMood = WEATHER[kind] and WEATHER[kind][2] or nil
	local what = WEATHER[kind] and WEATHER[kind][1] or before and "clear"
	local now = GetTime()
	-- Showers come and go: mention each kind at most every ten minutes.
	if E.running and what and not InCombatLockdown() and now - (weatherSaid[what] or -600) >= 600 then
		weatherSaid[what] = now
		ns.Say(what)
	end
end

---------------------------------------------------------------- events

local on = {}
function on.PLAYER_REGEN_DISABLED() if not fight then beginFight(GetRealZoneText() or "Fight") end end
function on.PLAYER_REGEN_ENABLED() if fight and not fight.id then endFight(false) end end
function on.ENCOUNTER_START(id, name, difficulty)
	E.encounter = true
	id, name, difficulty = known(id), known(name), known(difficulty)
	beginFight(name or "Boss", id and id .. ":" .. (difficulty or 0) or "unknown")
	local plan = id and ns.db.early and ns.db.bosses[fight.id]
	if plan and E.Target() >= plan.target * .9 then fight.early = E.Prepare(plan.depths) > 0 end
end
function on.ENCOUNTER_END(id, name, _, _, success)
	E.encounter = nil
	if not fight then return end
	local early, boss = fight.early, fight.name
	if fight.id == "unknown" then fight.id = nil end
	endFight(true)
	success = known(success)
	if success == 1 or success == true then
		ns.Feel("cheer", 15)
		later = { what = early and math.random(3) == 1 and "early" or "kill", value = boss, at = GetTime() }
	elseif success then
		later = { what = "wipe", value = boss, at = GetTime() }
	end
end
function on.PLAYER_LEVEL_UP(level)
	level = known(level)
	if not level then return end
	ns.Feel("cheer", 15)
	later = { what = "level", value = level, at = GetTime() }
end
function on.PLAYER_DEAD() later = later or { what = "dead", at = GetTime() } end
function on.WEATHER_CHANGED(kind) weather(kind) end
function on.ZONE_CHANGED_NEW_AREA() weather() C_Timer.After(4, visit) end
function on.PLAYER_ENTERING_WORLD()
	if walking then pathEnds() end
	tidyBehindScreen()
	-- Still lit from last time means the game closed without saying goodbye: back to the player's own first.
	if not ready then ns.LightOff() ready = true end
	C_Timer.After(12, function()
		weather()
		local holiday = ns.IsHoliday()
		local over = not holiday and ns.db.wore
		ns.db.wore = holiday
		if over and E.running then
			ns.Say("over")
			C_Timer.After(10, visit)
		elseif holiday and E.running and ns.db.partied ~= date("%Y%m%d") then
			ns.db.partied = date("%Y%m%d")
			ns.Say("party", (UnitName("player")))
			C_Timer.After(10, visit)
		else
			visit()
		end
	end)
end

local frame = CreateFrame("Frame")
ns.extras = frame
frame:SetScript("OnUpdate", function(_, dt) if ready then lightTick(dt) tidyTick() end end)
for event in pairs(on) do pcall(frame.RegisterEvent, frame, event) end
frame:SetScript("OnEvent", function(_, event, ...) if ns.db then on[event](...) end end)
