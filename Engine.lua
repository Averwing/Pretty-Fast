-- Watches your FPS and moves settings up and down the ladder.
local ADDON, ns = ...
local E = { status = "starting", depth = {}, tooMuch = {}, expected = {}, cap = {}, off = {}, conflicts = {} }
ns.Engine = E

local TICK = 0.5            -- length of one FPS sample, in seconds
local LOW, SEVERE = 0.90, 0.65
local REST = 30             -- seconds of peace after a change before anything comes back
local SLUMP = 12            -- in cities and while streaming: seconds FPS must stay low before anything is lowered
local BORDER = 12           -- seconds without changes after walking into another zone, while the game loads its scenery
local STAY = 60             -- and how long a walk through must last before it says anything about what that zone needs
local VISIT = 2             -- and how often that may happen before the next loading screen

local GetCVar = C_CVar.GetCVar
local SetCVar = C_CVar.SetCVar
local floor, max, min, abs = math.floor, math.max, math.min, math.abs

local db
local samples, queue = {}, {}
local pending, holdUntil, nextRaise
local slump, calmFps            -- how long FPS has been low, and the last quiet reading
local visits = {}               -- what we learned about each place since the last loading screen
local loading, movie = true, false

function ns.Print(text) print("|cff66ccffPretty Fast:|r " .. text) end

local function read(cvar)
	local ok, value = pcall(GetCVar, cvar)
	return ok and tonumber(value) or nil
end

---------------------------------------------------------------- names and ceilings

-- With the game's "Raid and Battleground" graphics turned on, raids draw from a second set of settings.
local function raidSet()
	if read("RAIDsettingsEnabled") ~= 1 or not GetCurrentGraphicsSetting then return false end
	local ok, set = pcall(GetCurrentGraphicsSetting)
	return ok and tonumber(set) == 1
end

local function cvarFor(s, raid)
	if s.scale then return s.key end
	if s.extra then return (raid and "RAID" or "") .. s.key end
	return (raid and "raidGraphics" or "graphics") .. s.key
end
local function cvarOf(s) return cvarFor(s, E.raid) end

-- Between the game's number and ours (see "less" in Ladder.lua). Works both ways.
local function flip(s, value) return value and (s.less and -value or value) end

local function ceilingOf(s)
	local cvar = cvarOf(s)
	local original, top = flip(s, db.original[cvar]), nil
	if E.forceMax then top = (s.scale or s.extra) and max(s.max, original or s.max) or s.max
	elseif db.override[cvar] then top = flip(s, db.override[cvar])
	elseif db.ceiling == "mine" then top = original or s.max
	else top = (s.scale or s.extra) and max(s.max, original or s.max) or s.max end
	return E.cap[cvar] and min(top, E.cap[cvar]) or top
end

-- Grass beyond the maximum, for the open world when there is power to spare. Each level about doubles the blades.
local GRASS = { groundEffectDensity = { 128, 176, 256 }, groundEffectDist = { 400, 500, 600 }, groundEffectFade = { 420, 520, 620 } }
local LUSHEST = 3
E.lush = 0

local function valueAt(s, depth)
	local top = ceilingOf(s)
	if depth == 0 then
		local cvar = cvarOf(s)
		local extra = E.lush > 0 and GRASS[s.key] and not E.forceMax and not E.test and db.ceiling ~= "mine" and not db.override[cvar]
		return extra and min(max(top, GRASS[s.key][E.lush]), E.cap[cvar] or 1e6) or top
	end
	local level = s.steps[depth][1]
	return s.scale and floor(top * level * 100 + .5) / 100 or min(top, level)
end

local function usable(s)
	if E.off[cvarOf(s)] then return false end
	-- The game's own dynamic render scale is in charge when it is on.
	return not (s.scale and read("DynamicRenderScale") == 1)
end

local function turbo() return db.look == "turbo" end

local function limit()
	if turbo() then return 99 end      -- an old computer needs all of it everywhere
	local wanted = db.pretty[E.kind] and "beauty" or db.look
	for _, look in ipairs(ns.LOOKS) do if look.key == wanted then return look.limit end end
	return 26
end

local function stepId(s, i) return s.key .. i end
-- The open world keeps its own list: grass costs nothing in a city that has none.
local function gainKey(s, i) return (E.kind == "world" and "w:" or "") .. stepId(s, i) end
local function gainOf(s, i)
	return db.gain[gainKey(s, i)] or not (E.kind == "world" and GRASS[s.key]) and db.gain[stepId(s, i)] or s.steps[i][3]
end

-- The next step down that really changes something (steps at or above the ceiling do nothing).
local function nextDown(s, depth)
	local now = valueAt(s, depth)
	for i = depth + 1, #s.steps do
		if valueAt(s, i) < now - .001 then return i end
	end
end
local function nextUp(s, depth)
	local now = valueAt(s, depth)
	for i = depth - 1, 0, -1 do
		if valueAt(s, i) > now + .001 then return i end
	end
end

---------------------------------------------------------------- writing

local function want(s)
	local cvar = cvarOf(s)
	local value = valueAt(s, E.depth[s.key] or 0)
	queue[cvar] = { s = s, value = value, top = value >= ceilingOf(s) }
end

local function same(a, b) return a and b and abs(a - b) < .015 end

local function write(cvar, item)
	local s, before = item.s, read(cvar)
	if before == nil then E.off[cvar] = true return end
	local wanted = flip(s, item.value)
	if same(before, wanted) then E.expected[cvar] = before return end
	pcall(SetCVar, cvar, s.scale and string.format("%.2f", wanted) or tostring(wanted))
	E.writes = (E.writes or 0) + 1
	local after = read(cvar)
	E.lastWrite = GetTime()
	if not s.extra and not s.scale then E.extrasDirty, E.sliderAt = true, E.lastWrite end
	if same(after, before) and InCombatLockdown() then
		E.expected[cvar] = after
		E.combatLocked = true          -- refused in combat: keep it for when the fight ends
		return true
	end
	-- Refused outright: try the next best level this setting may have.
	if item.top and s.top and same(after, before) then
		for i = 2, #s.top do
			if s.top[i] > flip(s, after) then
				pcall(SetCVar, cvar, tostring(flip(s, s.top[i])))
				after = read(cvar)
				if not same(after, before) then break end
			end
		end
	end
	E.expected[cvar] = after
	if same(after, wanted) then return end
	if item.top and item.value > flip(s, after) then
		E.cap[cvar] = flip(s, after)   -- as high as this graphics card goes
	elseif same(after, before) then
		E.off[cvar] = true
	end
end

-- Everything that belongs to one change lands in the same frame, so the picture changes once instead of rippling.
local function flush()
	if not next(queue) and not E.extrasDirty then return end
	if E.combatLocked and InCombatLockdown() then return end
	for round = 1, 2 do
		-- Ladder order: sliders first, then the extra detail they overwrite.
		for _, s in ipairs(ns.LADDER) do
			local cvar = cvarOf(s)
			local item = queue[cvar]
			if item then
				if write(cvar, item) then return end
				queue[cvar] = nil
			end
		end
		if not E.extrasDirty then break end
		E.extrasDirty = false
		for _, s in ipairs(ns.LADDER) do if s.extra then want(s) end end
	end
	for cvar in pairs(queue) do queue[cvar] = nil end   -- left over from the other graphics set
end

-- A short diary of every visible change, so that flickering can be traced (/pf log).
local function note(why, list, undo)
	db.log = db.log or {}
	local parts = {}
	for i, move in ipairs(list or {}) do
		if i > 6 then parts[#parts + 1] = "+" .. (#list - 6) break end
		parts[#parts + 1] = move.s.name .. " " .. (undo and move.to or move.from) .. ">" .. (undo and move.from or move.to)
	end
	local speed = why:find("loading") and "" or string.format(" at %d FPS", (E.fps or 0) + .5)     -- a loading screen has no FPS
	db.log[#db.log + 1] = string.format("%s %s: %s%s (target %d). %s", date("%H:%M:%S"), E.kind or "?", why,
		speed, E.Target(), table.concat(parts, ", "))
	while #db.log > 60 do table.remove(db.log, 1) end
end

-- Times the two seconds after something, to find out where a hitch comes from. Shown by /pf log.
local timing
function E.Time(what)
	if not E.fps or E.fps <= 0 then return end
	timing = { what = what, left = 2, longest = 0, usual = 1000 / E.fps, wrote = 0, sum = 0, frames = 0 }
end
local function timed(dt)
	timing.left, timing.sum, timing.frames = timing.left - dt, timing.sum + dt, timing.frames + 1
	if dt * 1000 > timing.longest then timing.longest, timing.at = dt * 1000, timing.sum end
	if timing.left > 0 then return end
	local t = timing
	timing = nil
	db.log[#db.log + 1] = string.format("%s %s: longest frame %d ms after %.1f s (usual %d ms), %d graphics settings written",
		date("%H:%M:%S"), t.what, t.longest + .5, t.at or 0, t.usual + .5, t.wrote)
	while #db.log > 60 do table.remove(db.log, 1) end
end

-- Cities and streams: the crowd swings FPS all the time, and following it is what flickers. So the look is kept.
-- It may drop after a long slump, twice at most, and only comes back up behind a loading screen, where nobody sees it.
-- Capitals count as cities everywhere, also in the streets that do not count as resting.
local CAPITAL = { m1453 = true, m1454 = true, m1455 = true, m1456 = true, m1457 = true, m1458 = true }
function E.Steady() return (db.streaming or E.kind == "city" or E.kind == "world" and CAPITAL[E.place or ""]) and true or false end

---------------------------------------------------------------- choosing steps

-- Settings that cost nothing here stay up. spare: take even those, as a last resort.
local FREE = .004
local function pickDown(need, spare, most)
	local list, total, depth = {}, 1, {}
	local top = min(limit(), most or 99)
	while #list < (turbo() and 60 or 24) and total < 1 + need do
		local best, bestStep, bestScore
		for _, s in ipairs(ns.LADDER) do
			if usable(s) then
				local d = depth[s.key] or E.depth[s.key] or 0
				local i = nextDown(s, d)
				if i and s.steps[i][2] <= top and (spare or gainOf(s, i) > FREE) then
					-- The least visible loss for the most FPS.
					local score = (s.steps[i][2] + 3) / max(gainOf(s, i), .002)
					if not bestScore or score < bestScore then best, bestStep, bestScore = s, i, score end
				end
			end
		end
		if not best then break end
		list[#list + 1] = { s = best, from = depth[best.key] or E.depth[best.key] or 0, to = bestStep }
		depth[best.key] = bestStep
		total = total * (1 + gainOf(best, bestStep))
	end
	return list, total - 1
end

-- What can come back within room (1.2 = 20% more FPS than needed). Settings that proved too much here are left out.
local function pickUp(room, most)
	local list, total, depth, full, paid = {}, 1, {}, {}, 0
	while #list < 60 and paid < (most or 60) do
		local best, bestTo, bestPain
		for _, s in ipairs(ns.LADDER) do
			if usable(s) and not full[s.key] and not E.tooMuch[s.key] then
				local d = depth[s.key] or E.depth[s.key] or 0
				local to = d > 0 and nextUp(s, d)
				-- Out in the open, grass comes first.
				local pain = to and s.steps[d][2] + (E.kind == "world" and GRASS[s.key] and 100 or 0)
				if to and (not bestPain or pain > bestPain) then best, bestTo, bestPain = s, to, pain end
			end
		end
		if not best then break end
		local from = depth[best.key] or E.depth[best.key]
		local cost = 1 + gainOf(best, from)
		if room and total * cost > room then
			full[best.key] = true
		else
			total = total * cost
			list[#list + 1] = { s = best, from = from, to = bestTo }
			depth[best.key] = bestTo
			if cost > 1 + FREE then paid = paid + 1 end
		end
	end
	return list, total - 1
end

local function apply(list, undo)
	if undo then
		for i = #list, 1, -1 do E.depth[list[i].s.key] = list[i].from want(list[i].s) end
	else
		for _, move in ipairs(list) do E.depth[move.s.key] = move.to want(move.s) end
	end
end

-- Compares what a batch really did with the guess, and nudges the guess that way.
local function learn(list, guess, real)
	if guess <= 0 then return end
	local ratio = max(.1, min(3, real / guess))
	for _, move in ipairs(list) do
		local i = max(move.from, move.to)
		local old = gainOf(move.s, i)
		db.gain[gainKey(move.s, i)] = max(.002, min(.25, old * (.75 + .25 * ratio)))
	end
end

---------------------------------------------------------------- the loop

-- What kind of place this is, for targets of its own.
function E.Kind()
	local inside, kind = IsInInstance()
	if inside then return kind == "raid" and "raid" or (kind == "pvp" or kind == "arena") and "pvp" or "dungeon" end
	return IsResting() and "city" or "world"
end

function E.Target()
	-- "Stay pretty": only step in when it gets really slow.
	local target = db.pretty[E.kind] and 30 or db.targets[E.kind] or db.target
	-- A frame cap below the target could never be reached.
	if read("useMaxFPS") == 1 then target = min(target, max(20, (read("maxFPS") or target) - 1)) end
	return target
end

local function median(count)
	if #samples < count then return end
	local list = {}
	for i = #samples - count + 1, #samples do list[#list + 1] = samples[i].fps end
	table.sort(list)
	return (list[floor((count + 1) / 2)] + list[floor(count / 2) + 1]) / 2
end

local function clear() for i = #samples, 1, -1 do samples[i] = nil end end

-- A tabbed-out game sits perfectly evenly on its background frame cap. That is not low FPS.
local function inBackground()
	local cap = read("maxFPSBk")
	if read("useMaxFPSBk") ~= 1 or not cap or cap >= E.Target() * LOW then return false end
	local s = samples[#samples]
	return s and abs(s.fps - cap) < 1.5 and s.spread < .15
end

-- While streaming: fewer changes for viewers to see, and some power left over for the video.
-- Every time something raised had to go down again soon after, the next try waits twice as long. That stops see-sawing.
local raisedAt, swings = nil, 0
local function rest() return (db.streaming and 90 or REST) * 2 ^ min(swings, 4) end
local function swung()
	if raisedAt and GetTime() - raisedAt < 300 then swings = swings + 1 end
	raisedAt = nil
end
local function spareRoom() return db.streaming and 1.1 or 1 end

-- How fast the open world should stay while detail is added: 60, or the target if that is higher. Slower computers use
-- their target.
local function goalFor(fps, target)
	local wish = max(target, 60)
	return E.kind == "world" and fps > wish * 1.2 and wish or target
end

local function setLush(level, why)
	if level == E.lush then return end
	E.lush = level
	if E.place then db.lush[E.place] = level end
	for _, s in ipairs(ns.LADDER) do if GRASS[s.key] then want(s) end end
	if why then note(string.format("extra grass %d of %d, %s", level, LUSHEST, why)) end
end

local function lushCost(level) return db.gain["lush" .. level] or .1 + .06 * level end

local function finish(now, target)
	local after = median(3)
	if not after then return end
	local p = pending
	pending = nil
	if p.lush then
		-- What this much grass really costs. One try is not the whole truth, so the memory moves slowly.
		local cost = max(.002, min(1.5, p.before / after - 1))
		db.gain["lush" .. p.lush] = db.gain["lush" .. p.lush] and db.gain["lush" .. p.lush] * .6 + cost * .4 or cost
		if after < p.goal * .95 then
			if E.place then db.lushTop[E.place] = { p.lush - 1, 4 } end
			setLush(p.lush - 1, "too much here")
		end
		nextRaise = now + rest()
		return clear()
	end
	if p.up and p.goal and p.goal > target then
		learn(p.list, p.guess, p.before / after - 1)
		if after < p.goal * .85 then
			-- Came out slower than planned: hand back the last things added until it fits.
			local back, fps = {}, after
			for i = #p.list, 1, -1 do
				if fps >= p.goal then break end
				local move = p.list[i]
				back[#back + 1] = { s = move.s, from = move.to, to = move.from }
				fps = fps * (1 + gainOf(move.s, move.from))
				E.tooMuch[move.s.key] = true
			end
			apply(back)
			note("a bit much, some put back", back)
		end
		nextRaise = now + rest()
		return clear()
	end
	if p.up then
		learn(p.list, p.guess, p.before / after - 1)
		if after < target * .95 then
			-- Too much for this place. Put it back once and do not try again while we are here.
			apply(p.list, true)
			note("too much, put back", p.list, true)
			for _, move in ipairs(p.list) do E.tooMuch[move.s.key] = true end
		end
		nextRaise = now + rest()
		clear()
	else
		learn(p.list, p.guess, after / p.before - 1)
		if p.spare and after < p.before * 1.04 then
			-- Even the last resort did nothing: graphics are not the limit here, so keep them pretty.
			apply(p.list, true)
			note("no gain, put back", p.list, true)
			E.noGain = true
			clear()
		end
	end
end

-- In dungeons, raids and PvP nothing changes during a fight. A slow fight is made up for once, after it ends.
local function grouped() return E.kind == "dungeon" or E.kind == "raid" or E.kind == "pvp" end
function E.Still() return (db.streaming or db.still and grouped()) and (InCombatLockdown() or E.encounter) and true or false end

local fightFps = {}
local function afterFight(target)
	local n = #fightFps
	if n == 0 then return end
	table.sort(fightFps)
	local fps = fightFps[max(1, floor(n * .4))]      -- the slower part of the fight, without the odd hitch
	fightFps = {}
	E.fought = true
	if n < 10 or fps >= target * LOW then return end
	local list = pickDown(target * 1.03 * spareRoom() / fps - 1)
	if #list == 0 then return end
	if E.Steady() then
		if (E.drops or 0) >= VISIT then return end
		E.drops = (E.drops or 0) + 1
	end
	apply(list)
	note("after a slow fight", list)
	clear()
	nextRaise = GetTime() + rest()
	return true
end

local function start(list, guess, up, before, spare, goal)
	pending = { list = list, guess = guess, up = up, before = before, spare = spare, goal = goal }
	if up then raisedAt = GetTime() else swung() end
	apply(list)
	note(up and "raised" or "lowered", list)
	clear()
	nextRaise = GetTime() + rest()
end

-- Is something holding FPS at a fixed number: vsync, a frame cap, or a limiter outside the game (those run dead even)?
local function capped()
	if read("vsync") == 1 or read("useMaxFPS") == 1 then return true end
	for _, s in ipairs(samples) do if s.spread > .12 then return false end end
	return true
end

-- The open world: use the room there is. Everything back to maximum first, then more grass than the game offers.
local thin
local function pushWorld(now, target)
	if CAPITAL[E.place or ""] then return end      -- there the crowd decides
	if InCombatLockdown() or now < nextRaise or (E.drops or 0) > 0 and now < (E.nextDrop or 0) + 240 then return end
	local calm = median(10)
	if not calm then return end
	local goal, spare = goalFor(calm, target), spareRoom()
	-- Extra grass goes before the last bits of everything else, as soon as normal grass is complete.
	local full = db.push and not turbo() and goal >= 60 and E.lush < LUSHEST and db.ceiling ~= "mine"
	for key in pairs(GRASS) do if (E.depth[key] or 0) > 0 then full = false end end
	local top = E.place and db.lushTop[E.place]
	local level = E.lush + 1
	if full and not (top and level > top[1]) and calm / (1 + lushCost(level)) >= goal * 1.1 * spare then
		setLush(level, "room for more")
		pending = { list = {}, lush = level, before = calm, goal = goal }
		raisedAt = now
		E.status = "restoring"
		clear()
		nextRaise = now + rest()
		return true
	end
	if calm > goal * 1.12 * spare then
		local list, guess = pickUp(calm / (goal * 1.05 * spare))
		if #list > 0 then
			E.status = "restoring"
			start(list, guess, true, calm, nil, goal)
			return true
		end
	end
end

-- Extra grass is the first to go, long before anything else has to.
local function thinOut(now, target)
	local fps = E.lush > 0 and median(6)
	if not fps or fps >= max(target * LOW, 45) then thin = nil return end
	thin = thin or now
	if now - thin < 6 then return end
	thin = nil
	local level = fps < target * LOW and 0 or E.lush - 1
	if E.place then db.lushTop[E.place] = { level, 4 } end
	swung()
	setLush(level, "too slow")
	clear()
	nextRaise = now + rest()
	return true
end

local function decideSteady(now, target)
	local fps = median(6)
	if not fps then return end
	E.status = E.Beauty() >= 100 and "max" or "holding"
	if E.kind == "world" and fps >= target * LOW and pushWorld(now, target) then slump = nil return end
	if median(10) and not InCombatLockdown() then calmFps = calmFps and calmFps * .97 + median(10) * .03 or median(10) end
	if fps >= target * LOW then slump = nil return end
	slump = slump or now
	if now - slump < (turbo() and 5 or SLUMP) or now < (E.nextDrop or 0) then return end
	if E.noGain or (E.drops or 0) >= (turbo() and 4 or VISIT) then
		E.status = E.noGain and "limit" or "floor"
		return
	end
	-- Only what is hard to see. A crowded city is mostly processor work, so big cuts would not bring FPS anyway.
	local list, guess = pickDown(target * 1.05 * spareRoom() / fps - 1, nil, not turbo() and 12 or nil)
	if #list == 0 then E.noGain = true return end
	E.drops, E.nextDrop, slump = (E.drops or 0) + 1, now + 60, nil
	if E.place then db.hold[E.place] = 4 end      -- do not try more here again for the next few visits
	E.status = "easing"
	start(list, guess, false, fps)
end

local function decide(now)
	local target = E.Target()
	if afterFight(target) then return end
	if pending then return finish(now, target) end
	if thinOut(now, target) then return end
	if E.Steady() then return decideSteady(now, target) end
	slump = nil

	-- A real slump: two seconds far below target. Otherwise five seconds a good bit below it.
	local n = #samples
	local severe = n >= 4
	for i = max(1, n - 3), n do severe = severe and samples[i].fps < target * SEVERE end
	local steady = median(10)
	if severe or (steady and steady < target * LOW) then
		local fps = severe and median(3) or steady
		local need = target * 1.03 * spareRoom() / fps - 1
		local list, guess = pickDown(need)
		if #list > 0 then
			E.status = "easing"
			return start(list, guess, false, fps)
		end
		if not E.noGain then
			list, guess = pickDown(need, true)
			if #list > 0 then
				E.status = "easing"
				return start(list, guess, false, fps, true)
			end
		end
		-- As low as it goes, or lowering does not help. Hold still: no use in flickering.
		E.status = E.noGain and "limit" or "floor"
		return
	end

	E.status = E.Beauty() >= 100 and "max" or "holding"
	if InCombatLockdown() or now < nextRaise then return end
	if E.kind == "world" and pushWorld(now, target) then return end
	-- Between pulls the look stays as it is, or it would go up and down with every pack.
	if (db.still or db.streaming) and E.fought and grouped() then return end
	local calm = median(10)
	if not calm then return end
	local list, guess
	if calm > target * 1.12 * spareRoom() then
		list, guess = pickUp(calm / (target * 1.05 * spareRoom()))      -- one change that fits, not many little ones
	elseif calm >= target * .97 and capped() then
		list, guess = pickUp(nil, 4)                      -- FPS is capped, so the room cannot be seen, only tried
	end
	if list and #list > 0 then
		E.status = "restoring"
		start(list, guess, true, calm)
	end
end

-- The player (or another addon) changed a setting we manage: theirs wins.
local function noticeChanges()
	for _, s in ipairs(ns.LADDER) do
		local cvar = cvarOf(s)
		local now, expected = read(cvar), E.expected[cvar]
		if expected and now and not same(now, expected) and not E.off[cvar] then
			-- The game catching up with a slider we just moved, not the player.
			if s.extra and E.sliderAt and GetTime() - E.sliderAt < 3 then E.extrasDirty = true return end
			note(string.format("%s changed from outside, %s to %s", cvar, tostring(expected), tostring(now)))
			E.expected[cvar] = now
			E.conflicts[cvar] = (E.conflicts[cvar] or 0) + 1
			if E.conflicts[cvar] > 3 then
				E.off[cvar] = true
				ns.Print(s.name .. " keeps being changed by something else, so I am leaving it alone until you log in again.")
			else
				E.depth[s.key], E.cap[cvar] = 0, nil
				db.override[cvar], db.original[cvar] = now, now
				ns.Print(s.name .. " was changed outside Pretty Fast. That is now its highest level. Type |cffffff00/pf max|r to go back to maximum.")
				if ns.Say then ns.Say("outside") end
			end
		end
	end
end

-- The average of the last minute, for a number that does not jump. Loading screens do not count.
local minute, spot, total = {}, 0, 0
local function average(fps, now)
	if loading or movie then
		if #minute > 0 then minute, spot, total = {}, 0, 0 end
		return
	end
	if now < (holdUntil or 0) and #minute == 0 then return end
	spot = spot % floor(60 / TICK) + 1
	total = total - (minute[spot] or 0) + fps
	minute[spot] = fps
end
function E.Average() return #minute >= 6 and total / #minute or E.fps or 0 end

function E.Tick(fps, spread)
	local now = GetTime()
	E.fps = fps
	average(fps, now)
	if ns.OnSample then ns.OnSample(now, fps) end
	if not E.running then return end
	if E.photo then
		if now >= E.photo then E.EndPhoto() end
		return
	end
	local panel = SettingsPanel and SettingsPanel:IsShown()
	if loading or movie or panel or now < holdUntil then
		if pending and pending.up then apply(pending.list, true) end
		pending = nil
		if E.test and not loading then E.EndTest() elseif E.test then E.test.at, E.test.list = nil, {} end
		E.status = "paused"
		if panel then holdUntil = now + 1 end
		return clear()
	end
	if next(queue) then return end
	if raidSet() ~= E.raid then return E.SwitchSet() end
	if E.test then return E.TestTick(now, fps) end
	local kind = E.Kind()
	if kind ~= E.kind and not E.encounter then
		-- A new target needs no jump: whatever fits it comes in its own time.
		E.kind = kind
		pending = nil
		nextRaise = max(nextRaise or 0, now + 60)
		return clear()
	end
	noticeChanges()
	if E.lastWrite and now - E.lastWrite < TICK + .2 then return clear() end
	samples[#samples + 1] = { fps = fps, spread = spread }
	if #samples > 10 then table.remove(samples, 1) end
	if inBackground() then
		E.status = "paused"
		holdUntil = now + 1
		return clear()
	end
	if E.Still() then
		E.status = "still"
		pending = nil
		if #fightFps < 2000 then fightFps[#fightFps + 1] = fps end
		return
	end
	-- The first speed test comes before anything else. Easing graphics down now would only hold it up.
	if not db.speed and (db.tries or 0) < 3 and not InCombatLockdown() then
		if #samples >= 6 then
			db.tries = (db.tries or 0) + 1
			E.StartTest()
		end
		return
	end
	-- Just walked over a zone border: this dip passes by itself, and following it is what flickers.
	if now < (E.border or 0) then
		E.status = "holding"
		return clear()
	end
	decide(now)
end

---------------------------------------------------------------- zones

local function place()
	local _, kind, _, _, _, _, _, id = GetInstanceInfo()
	if kind and kind ~= "none" then return "i" .. tostring(id) end
	local map = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
	return map and "m" .. map or nil
end

local function remember()
	local copy = {}
	-- Photo mode and the speed test only borrow the graphics. What this place needs is the look from before them.
	for key, depth in pairs(E.photo and E.photoDepth or E.test and E.test.before or E.depth) do
		if depth > 0 then copy[key] = depth end
	end
	db.last = copy
	if E.place and not (E.walkedIn and GetTime() - E.walkedIn < STAY) then
		db.places[E.place] = copy
		if calmFps then db.room[E.place] = calmFps / E.Target() end
	end
end

-- A zone that ran far above its target last time starts at full detail: a lowered look kept from an earlier visit
-- would only climb back in plain sight. The speed test knows what full detail costs at most on this computer.
local function freshStart(here, room)
	if E.kind ~= "world" or CAPITAL[here] or not db.speed or (db.speed.high or 0) < 5 then return end
	local target = E.Target()
	local cost = max(1.15, (db.speed.low or 0) / db.speed.high)
	local fps = room * target / cost
	if fps < target * 1.2 * spareRoom() or fps < max(target, 60) * .85 then return end
	local list = {}
	for _, s in ipairs(ns.LADDER) do
		local depth = E.depth[s.key] or 0
		if usable(s) and depth > 0 then list[#list + 1] = { s = s, from = depth, to = 0 } end
	end
	return list
end

-- Behind a loading screen: what this place had room for last time comes back now.
local function hiddenRaise(here)
	local room = here and db.room[here]
	if not room then return end
	local hold = db.hold[here] or 0
	local fresh = hold == 0 and freshStart(here, room)
	if fresh then
		db.room[here] = nil
		if #fresh > 0 then
			apply(fresh)
			note("full detail behind a loading screen", fresh)
		end
		return
	end
	if not E.Steady() then return end
	db.room[here] = nil
	if hold > 0 then db.hold[here] = hold - 1 return end
	local target = E.Target()
	room = room * target / goalFor(room * target, target)
	if room < 1.12 * spareRoom() then return end
	local list = pickUp(room / (1.05 * spareRoom()), E.kind ~= "world" and 4 or nil)
	if #list == 0 then return end
	apply(list)
	note("raised behind a loading screen", list)
end

local function resetPace(delay)
	nextRaise = GetTime() + (delay or rest())
end

-- load: a loading screen hides the change, so jump straight to what worked here last time.
-- A new place starts with the look we already had: starting over at maximum would only flicker.
local function arrive(load)
	local here = place()
	-- Neither goes on behind a loading screen, and their look must not come along.
	if load then E.EndTest() E.EndPhoto() end
	local moved = here ~= E.place
	if moved or load then
		if E.settled then remember() end
		if load then visits, swings, raisedAt = {}, 0, nil
		elseif E.place then visits[E.place] = { tooMuch = E.tooMuch, noGain = E.noGain, drops = E.drops, nextDrop = E.nextDrop } end
		E.place = here
		local seen = here and visits[here] or {}
		-- Walking back and forth between two parts of a city must not start everything over.
		E.tooMuch, E.noGain, E.drops, E.nextDrop = seen.tooMuch or {}, seen.noGain, seen.drops, seen.nextDrop
		E.fought, E.encounter, fightFps, slump, calmFps = nil, nil, {}, nil, nil
		if load then resetPace() else nextRaise = max(nextRaise or 0, GetTime() + 60) end
		thin = nil
		local top = here and db.lushTop[here]
		if top and load then
			top[2] = top[2] - 1
			if top[2] <= 0 then db.lushTop[here] = nil end      -- time to try again
		end
		local kind = E.Kind()
		-- On foot the grass stays as it is: changing it at the border is plain to see. If it is too much here, it goes later.
		if load then E.lush = kind == "world" and db.push and here and db.lush[here] or 0 end
	end
	if load then E.walkedIn, E.border = nil, nil
	elseif moved then
		-- FPS from two different zones cannot be compared, so a change still being measured simply stays.
		pending = nil
		E.walkedIn = GetTime()
		if E.walkedIn >= (E.border or 0) then E.border = E.walkedIn + BORDER end
		clear()
	end
	E.settled = true
	local known = here and db.places[here]
	if load then
		E.kind = E.Kind()
		pending = nil
		E.photo, E.forceMax = nil, nil
		for _, s in ipairs(ns.LADDER) do
			local depth = E.depth[s.key] or db.last[s.key] or 0
			if known then depth = known[s.key] or 0 end
			E.depth[s.key] = min(depth, #s.steps)
		end
		hiddenRaise(here)
		for _, s in ipairs(ns.LADDER) do want(s) end
		flush()
	end
end

function E.SwitchSet()
	E.raid = raidSet()
	pending = nil
	clear()
	for _, s in ipairs(ns.LADDER) do want(s) end
end

---------------------------------------------------------------- on, off, options

local function eachCVar(fn)
	for _, s in ipairs(ns.LADDER) do
		fn(cvarFor(s, false), s)
		if not s.scale then fn(cvarFor(s, true), s) end
	end
	-- Last, because putting a slider back may move these.
	for _, name in ipairs(ns.KEEP) do
		fn(name, ns.KEEP)
		fn("RAID" .. name, ns.KEEP)
	end
end

-- Other addons that change graphics on their own. Names are compared without spaces, capitals or symbols.
local RIVALS = {}
for name in ("ForeverGraphics ForeverGraphicsEnhanced ForeverSmartGraphics AdaptiveGraphicsForever ForeverVisuals "
	.. "RealmlyVision CVarsPlus Hyperframe WorthItGraphics PeaversPerformance GraphicsPresets SmartGraphicsProfiles "
	.. "AutoMBGraphics FPSBoost FPSBoostAdvanced FPSPlusPlus FPSMasterPro TokaBoosterPro BetterFPS"):gmatch("%S+") do
	RIVALS[name:lower()] = true
end
local function plain(name) return ((name or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
E.Plain = plain
local function bare(name) return (plain(name):lower():gsub("[^%w]", "")) end

function E.Rivals()
	local list = {}
	for i = 1, C_AddOns.GetNumAddOns() do
		local name, title = C_AddOns.GetAddOnInfo(i)
		if name and name ~= ADDON and not db.allowed[name] and C_AddOns.IsAddOnLoaded(i)
			and (RIVALS[bare(name)] or bare(name):find("graphic") or bare(title):find("graphic")) then
			list[#list + 1] = { name = name, title = title and plain(title) ~= "" and plain(title) or name }
		end
	end
	return list
end

-- Addons that already show FPS, so ours is not needed: by name, or with "fps" in it.
local METERS = { titanperformance = true, elvui = true, tukui = true }
function E.HasMeter()
	for i = 1, C_AddOns.GetNumAddOns() do
		local name = C_AddOns.GetAddOnInfo(i)
		if name and name ~= ADDON and C_AddOns.IsAddOnLoaded(i) and (METERS[bare(name)] or bare(name):find("fps")) then return true end
	end
	return false
end

-- asked: the player switched it on by hand, so answer even if they have seen the warning.
function E.Start(asked)
	if E.running then return end
	-- Other graphics addons first, so that nothing interrupts the take-off after the welcome.
	E.rivals = E.Rivals()
	if #E.rivals > 0 then
		E.status = "waiting"
		-- Warn once for each set of addons, not at every login or loading screen. It counts as seen when the player
		-- answers it, not when it opens. Until the first "Let's fly!" it always comes before the welcome.
		local names = {}
		for _, rival in ipairs(E.rivals) do
			names[#names + 1] = rival.name
			db.rivals[rival.name] = rival.title     -- kept for the Addons page
		end
		table.sort(names)
		local set = table.concat(names, ",")
		local due = (db.warnedFor ~= set or not db.welcomed) and E.shownFor ~= set
		E.shownFor = set
		if (asked or due) and ns.WarnRivals then
			E.unanswered = true
			return ns.WarnRivals()
		end
		if E.unanswered then return end
	else
		db.warnedFor = nil
	end
	if not db.welcomed then
		if #E.rivals == 0 then E.status = "hello" end
		-- By itself only once each time the game starts. /pf always brings it back.
		if ns.Welcome and not E.greeted then ns.Welcome() end
		E.greeted = true
		return
	end
	if #E.rivals > 0 then return end
	if db.capWas then pcall(SetCVar, "useMaxFPS", db.capWas) db.capWas = nil end
	-- After a crash the settings on disk may be ours, so the backup is only renewed after a clean exit.
	eachCVar(function(cvar)
		if db.clean or db.original[cvar] == nil then db.original[cvar] = read(cvar) end
	end)
	db.clean = false
	E.running, E.raid, E.kind = true, raidSet(), E.Kind()
	E.expected, E.conflicts, E.off, E.cap, pending = {}, {}, {}, {}, nil
	holdUntil = GetTime() + 3
	E.startedAt = GetTime()
	E.tooMuch, E.noGain = {}, nil
	resetPace()
	clear()
	E.place, E.settled, visits = place(), nil, {}
	arrive(true)
end

-- Puts back exactly what you had before Pretty Fast.
function E.Stop()
	if ns.LightOff then ns.LightOff() end
	if not E.running then E.status = "off" return end
	E.EndTest()
	E.EndPhoto()
	remember()
	E.running, E.status, pending = false, "off", nil
	for cvar in pairs(queue) do queue[cvar] = nil end
	eachCVar(function(cvar, s)
		local value = db.original[cvar]
		-- Extra detail is always written: restoring a slider may have just moved it.
		if value and (s.extra or not same(read(cvar), value)) then
			pcall(SetCVar, cvar, s.scale and string.format("%.4f", value) or tostring(value))
			if timing then timing.wrote = timing.wrote + 1 end
		end
	end)
	db.clean = true
	eachCVar(function(cvar)
		if db.original[cvar] and not same(read(cvar), db.original[cvar]) then db.clean = false end
	end)
end

-- Puts everything back, checks that it worked, then forgets all data and switches the addon off.
function E.Uninstall()
	if InCombatLockdown() then return false, "Not during a fight. Try again when it ends." end
	if ns.LightOff then ns.LightOff() end
	if E.running then E.Stop()
	elseif not db.clean then
		-- The last session ended in a crash and nothing has been put back since.
		E.running = true
		E.Stop()
	end
	db.enabled = false
	if not db.clean then
		return false, "Some settings would not go back, so I have not uninstalled. Your backup is safe. Restart the game and try again."
	end
	PrettyFastDB = nil
	C_AddOns.DisableAddOn(ADDON)
	C_AddOns.SaveAddOns()
	return true
end

function E.SetEnabled(on)
	if not on and InCombatLockdown() and E.combatLocked then return ns.Print("I can turn off once the fight ends.") end
	db.enabled = on
	E.Time(on and "turned on" or "turned off")
	if on then E.Start(true) else E.Stop() end
end

-- Options changed: drop anything the new look does not allow, then start climbing again.
function E.Refresh()
	if not E.running then return end
	if not db.push then E.lush = 0 end
	E.EndTest()
	E.EndPhoto()
	pending = nil
	local top = limit()
	for _, s in ipairs(ns.LADDER) do
		local d = E.depth[s.key] or 0
		while d > 0 and s.steps[d][2] > top do d = d - 1 end
		E.depth[s.key] = d
		want(s)
	end
	E.tooMuch, E.noGain, E.drops, E.nextDrop, slump = {}, nil, nil, nil, nil
	resetPace(1)
	clear()
end

-- Everything at maximum for a while, whatever the FPS, then back to how it was.
function E.StartPhoto(seconds)
	if not E.running or E.test or InCombatLockdown() then return false end
	E.EndPhoto()
	pending = nil
	E.photoDepth = {}
	for key, depth in pairs(E.depth) do E.photoDepth[key] = depth end
	E.photo, E.forceMax, E.status = GetTime() + seconds, true, "photo"
	for _, s in ipairs(ns.LADDER) do E.depth[s.key] = 0 want(s) end
	return true
end

function E.EndPhoto()
	if not E.photo then return end
	E.photo, E.forceMax = nil, nil
	for _, s in ipairs(ns.LADDER) do E.depth[s.key] = E.photoDepth[s.key] or 0 want(s) end
	resetPace(1)
	clear()
	if ns.PhotoDone then ns.PhotoDone() end
end

-- Lower at once to what is known to be needed here. Never raises anything.
function E.Prepare(depths)
	if not E.running or E.test or E.photo or E.combatLocked or E.Still() then return 0 end
	if pending and pending.up then apply(pending.list, true) end
	pending = nil
	local count, top = 0, limit()
	for _, s in ipairs(ns.LADDER) do
		local d = min(depths[s.key] or 0, #s.steps)
		while d > 0 and s.steps[d][2] > top do d = d - 1 end
		if d > (E.depth[s.key] or 0) then
			E.depth[s.key] = d
			want(s)
			count = count + 1
		end
	end
	clear()
	return count
end

function E.Max()
	db.override, db.ceiling = {}, "max"
	for _, s in ipairs(ns.LADDER) do E.depth[s.key] = 0 end
	E.Refresh()
end

-- 100 means every setting is at its ceiling.
function E.Beauty()
	local lost, all = 0, 0
	for _, s in ipairs(ns.LADDER) do
		if usable(s) then
			local d = E.depth[s.key] or 0
			if valueAt(s, d) >= ceilingOf(s) then d = 0 end
			for i, step in ipairs(s.steps) do
				if step[2] <= ns.TURBO or turbo() then
					all = all + step[2]
					if i <= d then lost = lost + step[2] end
				end
			end
		end
	end
	return all > 0 and floor(100 * (1 - lost / all)) or 100
end

function E.Lowered()
	local list, extra = {}, false
	for _, s in ipairs(ns.LADDER) do
		local value, top = valueAt(s, E.depth[s.key] or 0), ceilingOf(s)
		if usable(s) and value < top - .001 then
			if s.extra then extra = true
			else list[#list + 1] = s.scale and string.format("%s %d%%", s.name, floor(value * 100 + .5))
				or string.format("%s %d/%d", s.name, value, top) end
		end
	end
	if extra then list[#list + 1] = "extra detail" end
	return list
end

---------------------------------------------------------------- speed test

-- Addons can see the graphics card's name, but no processor and no "maximum FPS". So measure this very computer:
-- once with everything at maximum, once with everything as low as the chosen look allows.
function E.Card()
	local wanted = GetCVar("GxAdapter")
	local ok, list = pcall(function() return C_VideoOptions.GetGxAdapterInfo() end)
	if not ok or type(list) ~= "table" then return end
	local best
	for _, card in ipairs(list) do
		if wanted and wanted ~= "" and card.name == wanted then return card.name end
		if not best or best.isLowPower and not card.isLowPower then best = card end
	end
	return best and best.name
end

-- Laptops often have two graphics cards. Returns the strong one when the game may be running on the weak one,
-- and whether that is certain.
function E.StrongCard()
	local ok, list = pcall(function() return C_VideoOptions.GetGxAdapterInfo() end)
	if not ok or type(list) ~= "table" then return end
	local wanted, strong, weak = GetCVar("GxAdapter") or "", nil, nil
	for _, card in ipairs(list) do
		if card.isLowPower then weak = card.name else strong = card.name end
	end
	if strong and weak and wanted ~= strong then return strong, wanted == weak end
end

local function floorOf(s)
	local d = 0
	for i, step in ipairs(s.steps) do if step[2] <= limit() then d = i end end
	return d
end

-- done: only measure at maximum graphics and hand the result over, for the overlay check.
function E.StartTest(done)
	if not E.running or E.test or InCombatLockdown() then return false end
	E.EndPhoto()
	if read("useMaxFPS") == 1 then
		db.capWas = "1"
		pcall(SetCVar, "useMaxFPS", "0")
	end
	local before = {}
	for key, depth in pairs(E.depth) do before[key] = depth end
	E.forceMax = done and true or nil
	E.test, pending, E.status = { phase = "high", list = {}, before = before, done = done, group = 0 }, nil, "testing"
	clear()
	for _, s in ipairs(ns.LADDER) do E.depth[s.key] = 0 want(s) end
	return true
end

local function uncap()
	if db.capWas then pcall(SetCVar, "useMaxFPS", db.capWas) db.capWas = nil end
end

-- Stopped early: back to how it was.
function E.EndTest()
	if not E.test then return end
	local before = E.test.before
	E.test, E.forceMax = nil, nil
	uncap()
	for _, s in ipairs(ns.LADDER) do E.depth[s.key] = before[s.key] or 0 want(s) end
	resetPace()
	clear()
end

-- How far the speed test is, 0 to 1, and what it is doing. Nothing when there is no test.
function E.Progress()
	if not E.running then return end
	local t, now = E.test, GetTime()
	if not t then
		-- The first test starts by itself a few seconds after "Let's fly!".
		if db.speed or (db.tries or 0) >= 3 or InCombatLockdown() then return end
		return min(.08, (now - E.startedAt) / 6 * .08), "Getting ready. Stand still!"
	end
	if t.done then return (t.at and min(1, (now - t.at) / 2.5) or 0) * .4 + #t.list / 16 * .6, "Counting frames" end
	local part = t.at and min(1, (now - t.at) / 4.5) or 0
	if t.phase == "high" then return .08 + part * .09, "Maximum graphics" end
	if t.phase == "low" then return .17 + part * .09, "Eased down" end
	return .26 + .74 * min(1, (t.group - 1 + part) / #ns.GROUPS), string.format("Trying %s (%d of %d)", ns.GROUPS[t.group][1], t.group, #ns.GROUPS)
end

local function setGroup(group, share)
	for i = 2, #group do
		local s = ns.byKey[group[i]]
		if usable(s) then
			E.depth[s.key] = floor(floorOf(s) * share + .5)
			want(s)
		end
	end
end

-- Spread what a group costs over its steps, in proportion to the first guesses.
local function price(group, cost)
	local all = 0
	for i = 2, #group do
		local s = ns.byKey[group[i]]
		for d = 1, floorOf(s) do all = all + s.steps[d][3] end
	end
	for i = 2, #group do
		local s = ns.byKey[group[i]]
		for d = 1, #s.steps do db.gain[E.kind == "world" and gainKey(s, d) or stepId(s, d)] = all > 0 and max(.0005, min(.4, cost * s.steps[d][3] / all)) or s.steps[d][3] end
	end
end

local function finishTest(t)
	local fps = t.base
	E.test, E.forceMax = nil, nil
	uncap()
	db.speed = { card = E.Card(), high = floor(t.high + .5), low = floor(t.low + .5), tuned = floor(fps + .5), capped = t.capped, target = db.target, beauty = E.Beauty(), bound = t.bound, turbo = t.turbo }
	E.tooMuch, E.noGain, E.drops, slump, calmFps = {}, t.low < E.Target() * LOW or nil, nil, nil, nil
	resetPace()
	clear()
	remember()
	if ns.TestDone then ns.TestDone() end
end

-- Something outside the game holds FPS at a fixed number: that is not a slow computer.
local function weak(high, low) return low < 35 or low < 45 and high < 25 end
local function limited(fps, wobble) return fps >= 25 and wobble < 1.015 end

-- First everything up, then everything down, then each group up on its own. What costs nothing or still fits the
-- target stays up, the rest stays down. The end of the test is the look for this place.
function E.TestTick(now, fps)
	local t = E.test
	E.status = "testing"
	t.at = t.at or now
	if now - t.at < (t.phase == "groups" and 1 or 2.5) then return end      -- let the new settings load in
	t.list[#t.list + 1] = fps
	if #t.list < (t.done and 16 or t.phase == "groups" and 3 or 5) then return end
	table.sort(t.list)
	local middle = #t.list / 2
	local result = (t.list[floor(middle + .5)] + t.list[floor(middle) + 1]) / 2
	if t.done then
		local done = t.done
		E.EndTest()
		return done(result)
	end
	local wobble = t.list[#t.list] / max(t.list[1], 1)
	t.at, t.list = nil, {}
	if t.phase == "high" then
		t.high, t.phase = result, "low"
		for _, s in ipairs(ns.LADDER) do E.depth[s.key] = floorOf(s) want(s) end
		return
	elseif t.phase == "low" then
		-- Still slow with everything eased down: an older computer. Measure once more with Turbo, and keep that.
		if weak(t.high, result) and not turbo() and not db.turboAsked and not limited(result, wobble) then
			db.look, db.turboAsked, t.turbo = "turbo", true, true
			for _, s in ipairs(ns.LADDER) do E.depth[s.key] = floorOf(s) want(s) end
			return
		end
		t.low, t.base = max(t.high, result), max(t.high, result)
		t.capped = result < t.high * 1.04
		if db.autoTarget then
			if t.capped and read("vsync") == 1 then db.target = max(30, min(144, floor(t.high + .5)))     -- the monitor's own limit
			-- An old computer gets smooth first. What is left goes into the picture, not into more FPS.
			else db.target = max(30, min(turbo() and 45 or 144, floor(t.low * .8 / 5) * 5)) end
		end
		t.phase, t.group, t.try = "groups", 1, 0
		return setGroup(ns.GROUPS[1], 0)
	end
	local group, target = ns.GROUPS[t.group], E.Target() * 1.05
	if t.try == 0 then
		price(group, max(0, t.base / result - 1))
		-- More pixels are work for the graphics card alone. When they cost next to nothing, the processor is the limit.
		if group[2] == "RenderScale" and usable(ns.byKey.RenderScale) then t.bound = t.base / result - 1 > .2 and "card" or "processor" end
	end
	-- Free (within what a busy street does by itself), or still above target with some air.
	if result >= t.base * .97 and result >= t.low * .92 or result >= target then
		t.base = result
	elseif t.try == 0 then
		t.try = 1
		return setGroup(group, .5)
	else
		setGroup(group, 1)
	end
	t.group, t.try = t.group + 1, 0
	if not ns.GROUPS[t.group] then return finishTest(t) end
	setGroup(ns.GROUPS[t.group], 0)
end

---------------------------------------------------------------- events

local frame = CreateFrame("Frame")
ns.frame = frame
local elapsed, frames, shortest, longest = 0, 0, 1e9, 0
frame:SetScript("OnUpdate", function(_, dt)
	local before = E.writes or 0
	if E.running then flush() end
	if timing then
		timing.wrote = timing.wrote + (E.writes or 0) - before
		timed(dt)
	end
	elapsed, frames = elapsed + dt, frames + 1
	if dt < shortest then shortest = dt end
	if dt > longest then longest = dt end
	if elapsed >= TICK then
		local fps, mean = frames / elapsed, elapsed / frames
		local spread = (longest - shortest) / mean
		elapsed, frames, shortest, longest = 0, 0, 1e9, 0
		if db then
			E.Tick(fps, spread)
			if ns.UpdateUI then ns.UpdateUI() end
		end
	end
end)

local on = {}
function on.ADDON_LOADED(name)
	if name ~= ADDON then return end
	PrettyFastDB = PrettyFastDB or {}
	db = PrettyFastDB
	ns.db = db
	for key, value in pairs({ enabled = true, target = 60, look = "balanced", ceiling = "max", clean = true, readout = true, angle = 200, chatty = true, reports = true, early = true, still = true, streaming = false, lightUp = true, lightLevel = 1, push = true, tidy = true }) do
		if db[key] == nil then db[key] = value end
	end
	if db.autoTarget == nil then db.autoTarget = db.target == 60 end
	for _, key in ipairs({ "original", "override", "gain", "places", "allowed", "targets", "pretty", "bosses", "rivals", "last", "fights", "room", "hold", "log", "lit", "path", "lush", "lushTop" }) do db[key] = db[key] or {} end
	-- Measurements from before the test priced each setting are no good now.
	if db.version ~= 2 then
		db.version, db.gain, db.places, db.bosses, db.last, db.speed, db.tries, db.named = 2, {}, {}, {}, {}, nil, nil, nil
	end
	-- Measured slow before there was Turbo: test again, so it can switch over.
	if db.speed and not db.speed.capped and (db.speed.low or 0) >= 4 and weak(db.speed.high or 99, db.speed.low or 99) and db.look ~= "turbo" and not db.turboAsked then db.speed, db.tries = nil, nil end
	ns.byKey = {}
	for _, s in ipairs(ns.LADDER) do ns.byKey[s.key] = s end
	if ns.BuildUI then ns.BuildUI() end
end
function on.PLAYER_ENTERING_WORLD()
	loading = false
	-- Until the player picks, the FPS line only shows when nothing else does that job.
	if not db.readoutChosen then db.readout = not E.HasMeter() end
	if not db.enabled then E.status = "off" return end
	if E.running then
		holdUntil = GetTime() + 3
		arrive(true)
	else
		E.Start()
	end
end
function on.LOADING_SCREEN_ENABLED() loading = true end
function on.LOADING_SCREEN_DISABLED() loading = false holdUntil = GetTime() + (E.Steady() and 8 or 3) end
function on.CINEMATIC_START() movie = true end
function on.CINEMATIC_STOP() movie = false holdUntil = GetTime() + 2 end
on.PLAY_MOVIE, on.STOP_MOVIE = on.CINEMATIC_START, on.CINEMATIC_STOP
function on.ZONE_CHANGED_NEW_AREA() if E.running then arrive(false) end end
function on.PLAYER_REGEN_DISABLED()
	-- A fight is a different load, so what did not help before it may help now.
	E.noGain = nil
	-- Do not carry an experiment into a fight.
	if E.test then E.EndTest() end
	if E.photo then E.EndPhoto() end
	if E.running and pending and pending.up and not E.Still() then apply(pending.list, true) pending = nil clear() end
end
function on.PLAYER_REGEN_ENABLED() if E.running then nextRaise = max(nextRaise or 0, GetTime() + 8) end end
function on.PLAYER_LOGOUT() E.Stop() end
function on.ADDON_ACTION_BLOCKED(name)
	if name == ADDON and InCombatLockdown() then E.combatLocked = true end
end
for event in pairs(on) do pcall(frame.RegisterEvent, frame, event) end
frame:SetScript("OnEvent", function(_, event, ...) on[event](...) end)
