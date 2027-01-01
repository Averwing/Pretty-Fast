-- The window, the on-screen readout, the minimap button and the slash commands.
local _, ns = ...
local E = ns.Engine
local max, min = math.max, math.min
local window, readout, button, toast, warning, welcome, progress
local tips, tipsAt, toured
local db

local STATUS = {
	starting = "Getting ready", paused = "Paused", off = "Off, your own settings are back",
	max = "Maximum graphics", holding = "Holding your target", easing = "Easing graphics down",
	restoring = "Bringing graphics back", floor = "As low as this look allows",
	limit = "Graphics are not the limit here",
	waiting = "Waiting: another graphics addon is on", testing = "Testing your computer", photo = "Photo mode",
	hello = "Waiting for your go-ahead", still = "Holding still during the fight",
}

-- In the window if it is open, otherwise in a small bubble under the readout. force: also when he is told to be quiet.
function ns.Say(what, value, force)
	local line = ns.Line(what, value)
	if line then ns.SayText(line, force) end
end

function ns.SayText(line, force)
	if window:IsShown() then window.bubble.text:SetText(line) return end
	if db.streaming or not (db.chatty or force) or InCombatLockdown() then return end
	toast.bubble.text:SetText(line)
	toast.till = GetTime() + 6
	toast:Show()
end

local function setTarget(value, auto)
	db.target = math.max(20, math.min(240, math.floor(value + .5)))
	db.autoTarget = auto or false
	E.Refresh()
	ns.Say(db.target >= 120 and "targetHigh" or db.target <= 40 and "targetLow" or "target", db.target)
	ns.UpdateUI()
end

local function runTest()
	if E.StartTest() then ns.Say("test")
	else ns.Say(E.running and "noTest" or E.status == "waiting" and "waiting" or "off") end
	ns.UpdateUI()
end

-- The speed test finished: the target is already set, so tell the player what was found.
function ns.TestDone()
	local t = db.speed
	local line = ns.Line(t.low >= 100 and "fast" or "steady", t.low)
	if window:IsShown() then window.bubble.text:SetText(line) end
	if t.tuned < E.Target() * .9 then
		progress.Finish(line, string.format("%d FPS is the most graphics can do here. See Addons.", t.tuned))
	else progress.Finish(line, string.format("%d FPS at %d%% graphics. Target: %d.", t.tuned, t.beauty, E.Target())) end
	ns.Print(string.format("%s: %d FPS with everything at maximum, %d eased down. Tuned for this spot: %d FPS at %d%% graphics.",
		t.card or "This computer", t.high, t.low, t.tuned, t.beauty))
	if t.turbo then ns.Print("this looks like an older computer, so I switched to |cffffff00Turbo|r: it goes lower than usual and gives back what fits. Change it in /pf under \"When FPS drops\", or type /pf turbo.") end
	local strong, sure = E.StrongCard()
	if strong and (sure or t.high < 30) then
		ns.Print(string.format(sure and "important: the game runs on your weaker graphics card. Pick |cffffff00%s|r in the game's Options, under Graphics, Graphics Card."
			or "this computer has two graphics cards. In the game's Options, under Graphics, Graphics Card, pick |cffffff00%s|r to be sure the game uses it.", strong))
	end
	if t.high >= 30 then return end
	if t.bound == "processor" then ns.Print("your processor is the limit here, not the graphics card. Turning off addons you don't need helps most: /pf addons shows which.")
	elseif t.bound == "card" then ns.Print("your graphics card is the limit here. Lowering Texture Resolution in the game's own Options can help too. I leave that one alone.") end
end

local function choose(buttons, key)
	for k, b in pairs(buttons) do b:Choose(k == key) end
end

local REMOVE = "Uninstall and restore my settings"

local function buildWindow()
	window = ns.Window("PrettyFastWindow", "Window", 440, 566, 792 / 1024, 1019 / 1024)
	local version = ns.Text(window, 11, ns.SOFT, nil, nil, "v" .. (C_AddOns.GetAddOnMetadata("PrettyFast", "Version") or "1.0.0"))
	version:SetPoint("TOP", 0, -540)

	local zippy = CreateFrame("Button", nil, window)
	zippy:SetSize(130, 130)
	zippy:SetPoint("TOPLEFT", 14, -18)
	ns.Face(zippy, 130):SetAllPoints()
	zippy:SetScript("OnClick", function() ns.Say("poke") end)
	window.bubble = ns.Bubble(window, 274, 52)
	window.bubble:SetPoint("TOPLEFT", 146, -74)

	window.fps = ns.Text(window, 26, ns.CREAM, 26, -157, "", true)
	window.live = ns.Text(window, 13, ns.SOFT, 26, -188)
	window.beauty = ns.Text(window, 16, ns.GOLD)
	window.beauty:SetPoint("TOPRIGHT", -26, -164)
	window.beauty:SetJustifyH("RIGHT")
	window.status = ns.Text(window, 13, ns.SOFT)
	window.status:SetPoint("TOPRIGHT", -26, -185)
	window.status:SetJustifyH("RIGHT")

	-- Pages under one header.
	local pages, tabs = {}, {}
	function window.Page(name)
		for key, page in pairs(pages) do page:SetShown(key == name) end
		choose(tabs, name)
		window.page = name
		if name == "Addons" then ns.CheckAddons() end
		ns.sure = nil
		window.remove:Label(REMOVE)
		ns.UpdateUI()
	end
	for i, name in ipairs({ "Graphics", "Places", "Addons", "Reports", "Options" }) do
		tabs[name] = ns.Button(window, 74, 26 + (i - 1) * 78.5, -206, name, function() window.Page(name) end)
		pages[name] = CreateFrame("Frame", nil, window)
		pages[name]:SetAllPoints()
	end

	-- Graphics
	local p = pages.Graphics
	ns.Text(p, 17, ns.GOLD, 26, -251, "FPS target", true)
	ns.Button(p, 40, 122, -246, "-5", function() setTarget(db.target - 5) end)
	window.target = ns.Text(p, 22, ns.CREAM)
	window.target:SetPoint("TOP", p, "TOPLEFT", 190, -248)
	ns.Button(p, 40, 218, -246, "+5", function() setTarget(db.target + 5) end)
	ns.Button(p, 146, 268, -246, "Test my computer", runTest,
		"Tries every kind of setting right here, then finds the best look that holds your target. Stand still for about a minute.")
	window.speed = ns.Text(p, 13, ns.SOFT, 26, -282)
	window.speed:SetWidth(388)
	ns.Text(p, 17, ns.GOLD, 26, -320, "When FPS drops", true)
	window.streaming = ns.Check(p, 104, 310, -317, "Streaming", function(yes)
		db.streaming = yes
		ns.Say(yes and "live" or "offAir")
		ns.UpdateUI()
	end, "For streamers", {
		"Tick this while you stream or record.",
		" ",
		"- Zippy stays off your screen.",
		"- Graphics never change during a fight, not even out in the world.",
		"- Outside of fights they change less often.",
		"- Leaves some power for your video, by aiming a little above your target.",
		" ",
		"Untick it when you are done.",
	})
	window.looks = {}
	for i, look in ipairs(ns.LOOKS) do
		window.looks[look.key] = ns.Button(p, 91, 26 + (i - 1) * 99, -341, look.name, function()
			db.look, db.turboAsked = look.key, true
			E.Refresh()
			ns.Say(look.key)
			ns.UpdateUI()
		end, look.tip)
	end
	ns.Text(p, 17, ns.GOLD, 26, -379, "When there is room, go back to", true)
	window.tops = {
		max = ns.Button(p, 190, 26, -400, "Maximum graphics", function() E.Max() ns.Say("max") ns.UpdateUI() end,
			"Every slider at the top, plus thicker grass, longer distances and small objects beyond the game's own sliders."),
		mine = ns.Button(p, 190, 224, -400, "My own settings", function()
			db.ceiling = "mine"
			E.Refresh()
			ns.Say("mine")
			ns.UpdateUI()
		end, "The settings you had before Pretty Fast."),
	}
	window.lowered = ns.Text(p, 13, ns.CREAM, 26, -438)
	window.lowered:SetWidth(388)
	window.lowered:SetHeight(66)
	window.lowered:SetJustifyV("TOP")
	window.toggle = ns.Button(p, 190, 26, -508, "", function()
		if E.status == "waiting" then return ns.WarnRivals() end
		ns.SetEnabled(not db.enabled)
	end, "Turning it off puts back the settings you had before.")
	ns.Button(p, 190, 224, -508, "Photo mode", function() ns.Photo() end,
		"Everything at maximum for 30 seconds, whatever the FPS. Closes this window. Alt+Z hides the rest of your screen.")

	-- Places
	p = pages.Places
	ns.Text(p, 14, ns.CREAM, 26, -246, "Give a kind of place its own FPS target, or let it stay pretty."):SetWidth(388)
	window.places = {}
	for i, place in ipairs({ { "world", "Open world" }, { "city", "Cities and inns" }, { "dungeon", "Dungeons" }, { "raid", "Raids" }, { "pvp", "PvP" } }) do
		local key, y = place[1], -276 - (i - 1) * 42
		local function change(target, pretty)
			db.targets[key], db.pretty[key] = target, pretty or nil
			if E.kind == key then E.Refresh() end
			ns.Say(pretty and "beauty" or "target", not pretty and (target or db.target) or nil)
			ns.UpdateUI()
		end
		local function step(by) change(max(20, min(240, (db.targets[key] or db.target) + by))) end
		local row = {}
		row.words = place[2]:lower():gsub("pvp", "PvP")
		row.name = ns.Text(p, 17, ns.GOLD, 26, y - 5, place[2], true)
		ns.Button(p, 34, 150, y, "-5", function() step(-5) end)
		row.value = ns.Text(p, 18, ns.CREAM)
		row.value:SetPoint("TOP", p, "TOPLEFT", 208, y - 3)
		ns.Button(p, 34, 232, y, "+5", function() step(5) end)
		row.same = ns.Button(p, 60, 276, y, "Same", function() change() end, "Use the main target.")
		row.pretty = ns.Button(p, 72, 342, y, "Pretty", function() change(nil, true) end,
			"Only trims the things you will hardly notice, and only below 30 FPS.")
		window.places[key] = row
	end
	window.here = ns.Text(p, 13, ns.SOFT, 26, -496)
	window.here:SetWidth(388)

	-- Addons
	p = pages.Addons
	ns.Text(p, 17, ns.GOLD, 26, -246, "Addons costing you FPS", true)
	window.caught = ns.Text(p, 13, ns.CREAM, 26, -270)
	window.caught:SetWidth(388)
	window.caught:SetHeight(134)
	window.caught:SetJustifyV("TOP")
	window.caught:SetSpacing(4)
	ns.Text(p, 17, ns.GOLD, 26, -406, "Addons using the most memory", true)
	window.memory = ns.Text(p, 12, ns.CREAM, 26, -428)
	window.memory:SetWidth(388)
	window.memory:SetHeight(78)
	window.memory:SetJustifyV("TOP")
	window.memory:SetSpacing(3)
	ns.Button(p, 190, 26, -508, "Check again", function()
		ns.CheckAddons()
		ns.MeasureMemory()
		ns.UpdateUI()
	end, "Looks at every addon once more. Adding up the memory can take a moment.")
	window.clear = ns.Button(p, 190, 224, -508, "Clear the list", function()
		db.named = {}
		ns.addonList = {}
		ns.Say("cleared")
		ns.UpdateUI()
	end, "Forgets the list. Zippy will tell you again if one gets slow.")

	-- Reports
	p = pages.Reports
	ns.Text(p, 17, ns.GOLD, 26, -244, "Last fights", true)
	window.fights = ns.Text(p, 12, ns.CREAM, 26, -265)
	window.fights:SetWidth(388)
	window.fights:SetHeight(120)
	window.fights:SetJustifyV("TOP")
	window.fights:SetSpacing(3)
	ns.Text(p, 17, ns.GOLD, 26, -406, "Overlay check", true)
	window.overlay = ns.Text(p, 13, ns.CREAM, 26, -428)
	window.overlay:SetWidth(388)
	window.overlayButton = ns.Button(p, 260, 90, -510, "", function() ns.OverlayCheck() end,
		"Addons cannot see other programs, so this measures your FPS with overlays on, then with them off.")

	-- Options
	p = pages.Options
	window.options = {}
	for i, option in ipairs({
		{ "readout", "FPS line on screen", "The small FPS line. Off by itself when another addon already shows your FPS. Drag it anywhere.", "show", "hide" },
		{ "chatty", "Zippy pops up", "Whether Zippy speaks on your screen when this window is closed. Never during a fight.", "chatty", "quiet" },
		{ "reports", "Boss reports in chat", "After each boss: your average and lowest FPS, and what was lowered." },
		{ "still", "Hold still in group fights", "In dungeons, raids and PvP nothing changes while you fight. A slow pull is made up for right after it. Off: he may ease graphics down mid-fight." },
		{ "early", "Get ready for bosses", "Only when holding still is off: remembers what each boss needed and eases graphics down as the pull starts." },
		{ "push", "Extra grass in the open world", "When your computer has power to spare, grass grows thicker and further than the game's own maximum. He tries a little more, keeps what stays above 60 FPS, and remembers it for each zone." },
		{ "tidy", "Tidy up addon memory", "Clears memory your addons no longer use, behind loading screens or a tiny bit per frame between fights, so it does not pile up and stutter. /pf tidy does it now." },
		{ "lightUp", "Light up dark places", "Turns brightness up where it is too dark to see the way, like the climb to Blackrock Spire, and back when you leave. Costs no FPS. /pf light adds or removes the place you are in." },
	}) do
		local key = option[1]
		window.options[key] = ns.Button(p, 388, 26, -246 - (i - 1) * 31, "", function()
			db[key] = not db[key]
			if key == "readout" then db.readoutChosen = true end
			if key == "push" then E.Refresh() end
			if option[4] then ns.Say(db[key] and option[4] or option[5]) end
			ns.UpdateUI()
		end, option[3])
		window.options[key].words = option[2]
	end
	window.remove = ns.Button(p, 300, 70, -500, REMOVE, function() ns.Uninstall() end,
		"Puts back every graphics setting you had before Pretty Fast, console tweaks included, then switches the addon off and reloads.")
	window:SetScript("OnHide", function()
		if ns.sure then ns.sure = nil window.remove:Label(REMOVE) end
		if E.status ~= "off" then E.Time("window closed") end
	end)
	window.Page("Graphics")
end

function ns.ProgressDone(words, fps) progress.Finish(nil, string.format("%s, %d FPS.", words, fps + .5)) end
function ns.CloseWindow() window:Hide() end

-- The first thing anyone sees. Nothing is changed until they press "Let's fly!".
local function buildWelcome()
	welcome = ns.Window("PrettyFastWelcome", "Welcome", 560, 470, 1008 / 1024, 846 / 1024)
	local zippy = CreateFrame("Button", nil, welcome)
	zippy:SetSize(178, 178)
	zippy:SetPoint("TOPLEFT", 16, -20)
	zippy:SetFrameLevel(welcome:GetFrameLevel() + 10)
	local face = ns.Face(zippy, 178, true)
	face:SetAllPoints()
	local bubble = ns.Bubble(welcome, 320, 52, 15)
	bubble:SetPoint("TOPLEFT", 204, -110)
	zippy:SetScript("OnClick", function() bubble.text:SetText(ns.Line("poke")) end)
	for i, words in ipairs({
		"I run the game at maximum graphics, down to every last blade of grass.",
		"When FPS drops, I ease things down just enough, in group fights only after the pull. Then all the pretty comes back.",
		"First, a quick speed test. Stand still for about a minute after you press the button.",
	}) do
		local y = -206 - (i - 1) * 46
		ns.Text(welcome, 30, ns.GOLD, 34, y, tostring(i), true)
		local line = ns.Text(welcome, 15, ns.CREAM, 64, y - 3, words)
		line:SetWidth(464)
		line:SetSpacing(2)
	end
	local note = ns.Text(welcome, 13, ns.SOFT, 34, -350,
		"I will change your graphics settings. The ones you have now are backed up first, console tweaks included. "
		.. "To get them back, use Uninstall in the /pf window.")
	note:SetWidth(494)
	note:SetSpacing(2)

	local leaving
	welcome.go = ns.Button(welcome, 190, 270, -412, "Let's fly!", function()
		if leaving then return end
		leaving = 0
		ns.Pose(face, "happy")
		bubble.text:SetText("Wheee! Hold still a moment.")
	end, nil, true)
	ns.Button(welcome, 120, 142, -412, "Not now", function() welcome:Hide() end,
		"Nothing is changed. Type /pf when you are ready.")

	-- Before take-off he stands, sits and naps in turn.
	local idle = {
		{ "stand", "Hi! I'm Zippy. Pretty is my middle name." },
		{ "sit", "Comfy up here. Ready whenever you are!" },
		{ "sleep", "Zzz... every blade of grass... zzz..." },
	}
	local clock, turn = 99, 0
	welcome:SetScript("OnShow", function()
		clock, turn, leaving = 99, 0, nil
		zippy:SetPoint("TOPLEFT", 16, -20)
	end)
	welcome:SetScript("OnUpdate", function(_, dt)
		if leaving then
			leaving = leaving + dt
			local t = leaving / 1.4
			zippy:SetPoint("TOPLEFT", 16 + 420 * t * t, -20 + 190 * t * t + math.sin(leaving * 16) * 7)
			if t >= 1 then
				leaving = nil
				welcome:Hide()
				db.welcomed, db.enabled, db.tour, toured = true, true, true, nil
				E.Start(true)
				ns.UpdateUI()
			end
			return
		end
		clock = clock + dt
		if clock > 5 then
			clock, turn = 0, turn % #idle + 1
			ns.Pose(face, idle[turn][1])
			bubble.text:SetText(idle[turn][2])
		end
	end)
end

function ns.Welcome()
	if not welcome then buildWelcome() end
	welcome:Show()
	ns.Front(welcome)
end

-- The second page of the welcome: how to use him. Comes once, when the first speed test is done.
function ns.Tips()
	if not tips then
		tips = ns.Window("PrettyFastTips", "Welcome", 560, 470, 1008 / 1024, 846 / 1024)
		local face = ns.Face(tips, 178, true)
		face:SetPoint("TOPLEFT", 16, -20)
		ns.Pose(face, "happy")
		local bubble = ns.Bubble(tips, 320, 52, 15)
		bubble:SetPoint("TOPLEFT", 204, -110)
		bubble.text:SetText("All set! Here is how we work together.")
		for i, line in ipairs({
			{ "Pick your FPS", "Type /pf and press -5 or +5. I do the rest, all by myself." },
			{ "Do you stream?", "Tick Streaming. I stay off your screen and leave power for your video." },
			{ "Still slow?", "The Addons page shows which addons cost you FPS and memory." },
			{ "All commands", "Type /pf help. It also lists dark places, photo mode and more." },
		}) do
			local y = -206 - (i - 1) * 48
			ns.Text(tips, 18, ns.GOLD, 34, y, line[1], true)
			ns.Text(tips, 14, ns.CREAM, 34, y - 23, line[2])
		end
		ns.Button(tips, 170, 100, -412, "Show me the window", function() tips:Hide() ns.Open() end)
		ns.Button(tips, 170, 290, -412, "Got it!", function() tips:Hide() end, nil, true)
	end
	tips:Show()
	ns.Front(tips)
	db.tour, db.tipsSeen = nil, true
end

local function tour()
	if not db.tour or toured then return end
	local now = GetTime()
	if not db.enabled or not E.running or E.test or E.photo or db.streaming or IsInInstance() or InCombatLockdown() or welcome and welcome:IsShown() or not (db.speed or (db.tries or 0) >= 3) then
		tipsAt = nil
		return
	end
	tipsAt = tipsAt or now + (db.tour == "missed" and 15 or progress:IsShown() and 5 or 1)
	if now < tipsAt then return end
	-- Tried once per login. It only counts as seen when it really opened.
	tipsAt, toured = nil, true
	ns.Tips()
end

local function buildToast()
	toast = CreateFrame("Frame", nil, UIParent)
	toast:SetSize(350, 64)
	toast:SetPoint("TOP", readout, "BOTTOM", 0, -2)
	toast:SetClampedToScreen(true)
	ns.Face(toast, 64):SetPoint("LEFT")
	toast.bubble = ns.Bubble(toast, 280, 48)
	toast.bubble:SetPoint("LEFT", 68, 0)
	toast:Hide()
end

-- The speed test's bar, with Zippy flying along it.
local BAR = 300
local function buildProgress()
	progress = ns.Bubble(UIParent, 340, 112)
	progress:SetPoint("TOP", 0, -150)
	progress:SetFrameStrata("HIGH")
	progress:SetClampedToScreen(true)
	progress.text:Hide()
	progress.title = ns.Text(progress, 18, ns.GOLD, 20, -10, "Speed test", true)
	progress.fps = ns.Text(progress, 14, ns.CREAM)
	progress.fps:SetPoint("TOPRIGHT", -20, -11)
	progress.fps:SetJustifyH("RIGHT")
	progress.step = ns.Text(progress, 13, ns.SOFT)
	progress.step:SetPoint("BOTTOM", 0, 9)
	progress.step:SetJustifyH("CENTER")
	local function strip(layer, height, r, g, b)
		local t = progress:CreateTexture(nil, layer)
		t:SetTexture("Interface\\Buttons\\WHITE8X8")
		t:SetVertexColor(r, g, b)
		t:SetHeight(height)
		return t
	end
	local edge = strip("BACKGROUND", 18, .85, .63, .24)
	edge:SetPoint("TOPLEFT", 18, -45)
	edge:SetWidth(BAR + 4)
	local groove = strip("BORDER", 14, .06, .03, .12)
	groove:SetPoint("TOPLEFT", 20, -47)
	groove:SetWidth(BAR)
	local fill = strip("ARTWORK", 14, .18, .78, .64)
	fill:SetPoint("TOPLEFT", 20, -47)
	local shine = strip("OVERLAY", 4, .62, .96, .88)
	shine:SetPoint("TOPLEFT", 20, -48)
	local flyer = CreateFrame("Frame", nil, progress)
	flyer:SetSize(46, 46)
	local face = ns.Face(flyer, 46, true)
	face:SetAllPoints()

	local shown, phase, till = 0, nil, 0
	local function paint()
		local width = math.max(1, BAR * shown)
		fill:SetWidth(width)
		shine:SetWidth(width)
		flyer:SetPoint("CENTER", progress, "TOPLEFT", 20 + width, -52 + (phase == "run" and math.sin(GetTime() * 9) * 3 or 0))
	end
	progress:SetScript("OnUpdate", function(_, dt)
		local goal, words = E.Progress()
		if phase == "run" and goal then
			-- Glide towards the real value, never backwards.
			shown = math.max(shown, shown + (goal - shown) * math.min(1, dt * 5))
			progress.step:SetText(words)
			progress.fps:SetText(string.format("%d FPS", (E.fps or 0) + .5))
		elseif phase == "run" then
			phase, till = "stopped", GetTime() + 5
			ns.Pose(face, "sit")
			progress.step:SetText(InCombatLockdown() and "A fight! I will finish this another time." or "Test stopped.")
		elseif GetTime() > till then
			phase = nil
			progress:Hide()
		end
		paint()
	end)
	function progress.Finish(line, result)
		phase, shown, till = "done", 1, GetTime() + 9
		ns.Pose(face, "cheer")
		progress.title:SetText("Speed test done!")
		progress.fps:SetText("")
		progress.step:SetText(result)
		progress:Show()
		paint()
	end
	function progress.Watch()
		if phase == "run" or not E.Progress() then return end
		phase, shown = "run", 0
		progress.title:SetText(E.test and E.test.done and "Overlay check" or "Speed test")
		ns.Pose(face, "zoom")
		progress:Show()
	end
	progress:Hide()
end

-- Shown when another graphics addon is on. Pretty Fast changes nothing until that is settled.
function ns.WarnRivals()
	if not warning then
		warning = ns.Window("PrettyFastWarning", "Welcome", 560, 470, 1008 / 1024, 846 / 1024)
		ns.Face(warning, 178):SetPoint("TOPLEFT", 16, -20)
		warning.bubble = ns.Bubble(warning, 320, 52, 15)
		warning.bubble:SetPoint("TOPLEFT", 204, -110)
		-- On the very first start, the introduction follows once this is closed. (Hiding the whole screen does not count.)
		warning:SetScript("OnHide", function()
			if warning:IsShown() then return end
			db.warnedFor, E.unanswered = E.shownFor, nil
			if not db.welcomed then
				E.greeted = true
				ns.Welcome()
			end
		end)
		warning.text = ns.Text(warning, 15, ns.CREAM, 34, -212)
		warning.text:SetWidth(494)
		warning.text:SetSpacing(3)
		ns.Button(warning, 120, 116, -412, "Not now", function() warning:Hide() end)
		ns.Button(warning, 200, 244, -412, "Turn them off and reload", function()
			-- The game knows characters by their ID here, like its own AddOns list does. A name is silently ignored.
			local me, stuck = UnitGUID("player"), {}
			for _, rival in ipairs(E.rivals) do
				C_AddOns.DisableAddOn(rival.name, me)
				if (C_AddOns.GetAddOnEnableState(rival.name, me) or 0) > 0 then stuck[#stuck + 1] = rival.title end
			end
			C_AddOns.SaveAddOns()
			if #stuck == 0 then return ReloadUI() end
			warning.bubble.text:SetText("Hmm, the game won't let me. Could you do it?")
			ns.Print("I could not turn off " .. table.concat(stuck, " and ") .. ". Please untick them yourself: Escape, AddOns, then Reload UI.")
		end, "Switches them off for this character. You can switch them back on in the AddOns list.", true)
	end
	warning.bubble.text:SetText(db.welcomed and "Whoa there! Two pilots, one set of controls?"
		or "Hi, I'm Zippy! One thing before we fly...")
	local names = {}
	for _, rival in ipairs(E.rivals) do names[#names + 1] = "|cffffd100" .. rival.title .. "|r" end
	warning.text:SetText("I can't do anything while another graphics addon is on:\n\n" .. table.concat(names, ", ")
		.. "\n\nWe would fight over the same settings. Turn them off and I will take over, all the way up to maximum detail."
		.. "\n\n|cffb8a6d9Not a graphics addon? Type /pf allow|r")
	warning:Show()
	ns.Front(warning)
	ns.ShowMood()
end

-- The first click asks, the second does it.
function ns.Uninstall()
	if not ns.sure then
		ns.sure = true
		window.remove:Label("Sure? Click again to uninstall")
		window:Show()
		ns.Front(window)
		window.Page("Options")
		ns.sure = true
		window.remove:Label("Sure? Click again to uninstall")
		return ns.Say("leaving")
	end
	ns.sure = nil
	local done, why = E.Uninstall()
	if done then return ReloadUI() end
	window.remove:Label(REMOVE)
	ns.Print(why)
	ns.UpdateUI()
end

function ns.SetEnabled(on)
	if on and not db.welcomed then return ns.Welcome() end
	E.SetEnabled(on)
	if E.status ~= "waiting" then ns.Say(on and "on" or "off", nil, true) end
	ns.UpdateUI()
end

local function buildReadout()
	readout = CreateFrame("Frame", "PrettyFastReadout", UIParent)
	readout:SetSize(220, 18)
	readout:SetClampedToScreen(true)
	readout:SetMovable(true)
	readout:EnableMouse(true)
	readout:RegisterForDrag("LeftButton")
	local p = db.point
	if p then readout:SetPoint(p[1], UIParent, p[2], p[3], p[4]) else readout:SetPoint("TOP", 0, -4) end
	readout:SetScript("OnDragStart", readout.StartMoving)
	readout:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		local point, _, relative, x, y = self:GetPoint()
		db.point = { point, relative, x, y }
	end)
	readout:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
		GameTooltip:SetText("Pretty Fast")
		GameTooltip:AddLine("Drag to move. Right-click to open.", 1, 1, 1)
		GameTooltip:AddLine("To hide it: /pf, Options.", .7, .7, .7)
		GameTooltip:Show()
	end)
	readout:SetScript("OnLeave", function() GameTooltip:Hide() end)
	readout:SetScript("OnMouseUp", function(_, which) if which == "RightButton" then ns.Toggle() end end)
	readout.text = readout:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmallOutline")
	readout.text:SetPoint("CENTER")
end

local function placeButton()
	local a, r = math.rad(db.angle), Minimap:GetWidth() / 2 + 8
	button:ClearAllPoints()
	button:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * r, math.sin(a) * r)
end

local function buildButton()
	if not Minimap then return end
	button = CreateFrame("Button", "PrettyFastMinimapButton", Minimap)
	button:SetSize(31, 31)
	button:SetFrameStrata("MEDIUM")
	button:SetFrameLevel(8)
	local icon = button:CreateTexture(nil, "BACKGROUND")
	icon:SetTexture("Interface\\AddOns\\PrettyFast\\Textures\\Icon")
	icon:SetSize(19, 19)
	icon:SetPoint("CENTER")
	local ring = button:CreateTexture(nil, "OVERLAY")
	ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
	ring:SetSize(53, 53)
	ring:SetPoint("TOPLEFT")
	button:RegisterForDrag("LeftButton")
	button:SetScript("OnClick", function() ns.Toggle() end)
	button:SetScript("OnDragStart", function(self)
		self:SetScript("OnUpdate", function()
			local mx, my = Minimap:GetCenter()
			local x, y = GetCursorPosition()
			local scale = Minimap:GetEffectiveScale()
			db.angle = math.deg(math.atan2(y / scale - my, x / scale - mx))
			placeButton()
		end)
	end)
	button:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
	button:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_LEFT")
		GameTooltip:SetText("Pretty Fast")
		GameTooltip:AddLine(STATUS[E.status] or "", 1, 1, 1)
		GameTooltip:AddLine("Click to open. Drag to move.", .7, .7, .7)
		GameTooltip:AddLine("All commands: /pf help", .7, .7, .7)
		GameTooltip:Show()
	end)
	button:SetScript("OnLeave", function() GameTooltip:Hide() end)
	placeButton()
end

function ns.Toggle()
	if not db.welcomed then return ns.Welcome() end
	window:SetShown(not window:IsShown())
	if not window:IsShown() then return end
	ns.Front(window)
	if window:IsShown() then window.bubble.text:SetText(ns.Greeting()) end
	if E.status == "waiting" and window:IsShown() then ns.Say("waiting") end
	ns.UpdateUI()
end
function PrettyFast_OnCompartmentClick() ns.Toggle() end

function ns.UpdateUI()
	if not readout then return end
	ns.ShowMood()
	ns.Watch()
	progress.Watch()
	tour()
	if toast:IsShown() and (GetTime() > (toast.till or 0) or InCombatLockdown()) then toast:Hide() end
	-- The big number is right now. Its color goes by the average, so it does not blink at every dip.
	local live, average, target = E.fps or 0, E.Average(), E.Target()
	local color = average >= target * .95 and "66ff66" or average >= target * .7 and "ffd100" or "ff5555"
	local line = string.format("|cff%s%d FPS|r", color, live + .5)
	local steady = string.format("average %d", average + .5)
	local beauty = E.running and E.Beauty() or nil
	readout:SetShown(db.readout and E.status ~= "photo")
	if db.readout then
		readout.text:SetText(beauty and string.format("%s   %s   %d%% graphics", line, steady, beauty)
			or E.status == "waiting" and line .. "   other graphics addon on" or line)
	end
	if not window:IsShown() then return end
	window.fps:SetText(line)
	window.live:SetText(string.format("Right now. Average: %d", average + .5))
	window.beauty:SetText(beauty and beauty .. "% graphics" or "")
	window.status:SetText(STATUS[E.status] or "")
	window.target:SetText(db.target)
	window.toggle:Label(E.status == "waiting" and "Other addons" or db.enabled and "Turn off" or "Turn on")
	local t = db.speed
	window.speed:SetText((db.targets[E.kind] or db.pretty[E.kind]) and E.running and string.format("This kind of place has its own target: %d FPS. See Places.", E.Target())
		or t and string.format("%s: %d FPS with everything at maximum, up to %d eased down.", t.card or "This computer", t.high, t.low)
		or (E.Card() and E.Card() .. ": not tested yet." or "Not tested yet."))
	choose(window.looks, db.look)
	window.streaming:Tick(db.streaming)
	choose(window.tops, db.ceiling)
	local list = E.running and E.Lowered() or {}
	window.lowered:SetText(#list > 0 and "|cffffd100Lowered right now:|r " .. table.concat(list, ", ")
		or E.running and "Nothing is lowered right now." or "")
	for key, b in pairs(window.options) do
		b:Label(b.words .. (db[key] and ": on" or ": off"))
		b:Choose(db[key])
	end
	for key, row in pairs(window.places) do
		row.value:SetText(db.pretty[key] and "30" or db.targets[key] or db.target)
		row.same:Choose(not db.pretty[key] and not db.targets[key])
		row.pretty:Choose(db.pretty[key])
		if E.kind == key then
			window.here:SetText(string.format("Right now you are in: %s. Target here: %d FPS.", row.words, E.Target()))
		end
	end
	local lines = {}
	if window.page == "Addons" then
		lines[1] = ns.RivalLine()
		for i, addon in ipairs(ns.addonList or {}) do
			if i > 4 then break end
			lines[#lines + 1] = string.format("|cffffd66b%s|r  %.1f ms per frame%s", addon.title, addon.ms,
				addon.gain > 0 and string.format(", up to %d FPS", addon.gain) or "")
		end
		if #lines == 0 then lines[1] = "No single addon stands out." end
		lines[#lines + 1] = "|cffb8a6d9" .. (ns.addonTotal or "") .. "|r"
		window.caught:SetText(table.concat(lines, "\n"))
		window.clear:SetShown(#(ns.addonList or {}) > 0)
		local memory, uses = ns.memory, {}
		if not memory then
			window.memory:SetText("Not measured yet. Press Check again.")
			return
		end
		for i = 1, math.min(3, #memory.list) do
			local addon = memory.list[i]
			uses[i] = string.format("|cffffd66b%s|r  %d MB%s", addon.title, addon.mb + .5, addon.rate >= 1 and string.format(", growing %d MB a minute", addon.rate + .5) or "")
		end
		local fastest, listed = memory.fastest, false
		for i = 1, 3 do if fastest and memory.list[i] == fastest then listed = true end end
		local ago = math.floor((GetTime() - memory.at) / 60)
		uses[#uses + 1] = "|cffb8a6d9" .. (fastest and not listed and string.format("Fills up fastest: %s, %d MB a minute.", fastest.title, fastest.rate + .5)
			or string.format("All together: %d MB, measured %s.", memory.total + .5, ago < 1 and "just now" or ago == 1 and "a minute ago" or ago .. " minutes ago")) .. "|r"
		window.memory:SetText(table.concat(uses, "\n"))
		return
	end
	if window.page ~= "Reports" then return end
	for i = 1, math.min(6, #db.fights) do
		local f = db.fights[i]
		lines[i] = string.format("|cffffd66b%s|r  %d average, %d lowest%s", f.name, f.average, f.low,
			f.trimmed > 0 and string.format(", trimmed for %d seconds", f.trimmed) or ", full graphics")
	end
	window.fights:SetText(#lines > 0 and table.concat(lines, "\n") or "Nothing yet. Bosses and longer fights show up here.")
	window.overlay:SetText(ns.overlayText or "Think an overlay is slowing you down? Measure with your overlays on first, then off.")
	window.overlayButton:Label(db.overlay and "Overlays are off, measure again" or "Check my overlays")
end

-- Every command, for the page in the game's Options and for /pf help.
local COMMANDS = {
	{ "/pf", "Open the window" }, { "/pf help", "Show this list in chat" }, { "/pf 90", "Set the FPS target, 20 to 240" },
	{ "/pf test", "Measure this computer again" }, { "/pf light", "Light up the dark place you are in, or stop" },
	{ "/pf light 1", "How bright, 1 to 5" }, { "/pf path", "Teach Zippy a dark path: type it, walk, type it again" },
	{ "/pf tidy", "Clear unused addon memory" }, { "/pf turbo", "For older computers: as low as it takes, on or off" }, { "/pf photo", "Everything at maximum for 30 seconds" },
	{ "/pf stream", "Streaming mode on or off" }, { "/pf addons", "Addons that slowed you down" }, { "/pf report", "Your last fights" },
	{ "/pf overlay", "Check what your overlays cost" }, { "/pf welcome", "Meet Zippy again and see how it all works" },
	{ "/pf costume", "Try on Zippy's holiday costumes" },
	{ "/pf uninstall", "Put your settings back and switch the addon off" },
}

-- Pretty Fast's page in the game's own Options, under AddOns.
local function buildOptionsPage()
	if not (Settings and Settings.RegisterCanvasLayoutCategory) then return end
	local page = CreateFrame("Frame", "PrettyFastOptionsPage")
	page:SetSize(620, 560)
	page:Hide()
	local face = ns.Face(page, 170, true)
	face:SetPoint("TOPLEFT", 10, -10)
	ns.Pose(face, "stand")
	ns.Text(page, 40, ns.GOLD, 196, -30, "Pretty Fast", true)
	ns.Text(page, 15, ns.CREAM, 198, -80, "Max graphics when you can. Max FPS when you can't.")
	page.status = ns.Text(page, 14, ns.SOFT, 198, -106)
	ns.Button(page, 200, 198, -136, "Open Pretty Fast", function()
		-- Zippy rests while the game's Options are open, so close them first.
		if SettingsPanel and SettingsPanel:IsShown() and not InCombatLockdown() then HideUIPanel(SettingsPanel) end
		ns.Open()
	end, nil, true)
	page.toggle = ns.Button(page, 130, 408, -136, "", function()
		if E.status == "waiting" then return ns.WarnRivals() end
		ns.SetEnabled(not db.enabled)
		page.Refresh()
	end, "Turning it off puts back the settings you had before.")
	ns.Text(page, 20, ns.GOLD, 20, -206, "Commands", true)
	for i, line in ipairs(COMMANDS) do
		ns.Text(page, 14, ns.GOLD, 24, -234 - (i - 1) * 20, line[1])
		ns.Text(page, 14, ns.CREAM, 170, -234 - (i - 1) * 20, line[2])
	end
	function page.Refresh()
		page.toggle:Label(E.status == "waiting" and "Other addons" or db.enabled and "Turn off" or "Turn on")
		page.status:SetText(not db.welcomed and "Zippy is waiting to meet you. Press Open to start."
			or E.status == "waiting" and "Waiting: another graphics addon is on."
			or db.enabled and string.format("On. Target: %d FPS. Zippy rests while Options are open.", E.Target()) or "Off. Your own settings are back.")
	end
	page:SetScript("OnShow", page.Refresh)
	ns.page = page
	local category = Settings.RegisterCanvasLayoutCategory(page, "Pretty Fast")
	Settings.RegisterAddOnCategory(category)
end

function ns.Open()
	if window:IsShown() then return ns.Front(window) end
	ns.Toggle()
end

function ns.BuildUI()
	db = ns.db
	-- Before 1.0.7 this page never opened, so everyone who already flies with Zippy gets it once.
	if db.welcomed and not db.tipsSeen then db.tour = db.tour or "missed" end
	buildWindow()
	buildReadout()
	buildToast()
	buildProgress()
	buildButton()
	buildOptionsPage()
end

SLASH_PRETTYFAST1 = "/pf"
SLASH_PRETTYFAST2 = "/prettyfast"
SlashCmdList.PRETTYFAST = function(msg)
	msg = strtrim(msg or ""):lower()
	local number = tonumber(msg)
	if msg == "auto" or msg == "test" then
		if msg == "auto" then db.autoTarget = true end     -- a target set by hand is kept
		runTest()
	elseif msg == "stream" then
		db.streaming = not db.streaming
		ns.Print(db.streaming and "streaming mode is on: quiet, and no changes in fights." or "streaming mode is off.")
		ns.UpdateUI()
	elseif msg:find("^light") then
		ns.Light(tonumber(msg:match("%d+")))
	elseif msg:find("^path") then
		ns.Path(msg:find("forget"))
	elseif msg == "help" or msg == "commands" or msg == "?" then
		ns.Print("here is everything I listen to:")
		for _, line in ipairs(COMMANDS) do print("  |cffffd66b" .. line[1] .. "|r  " .. line[2]) end
	elseif msg == "turbo" then
		db.look, db.turboAsked = db.look == "turbo" and "balanced" or "turbo", true
		E.Refresh()
		ns.Print(db.look == "turbo" and "Turbo is on: as low as it takes, and everything back that fits. Type /pf test to fit it to this computer." or "Turbo is off. Back to Balanced.")
		ns.Say(db.look)
		ns.UpdateUI()
	elseif msg == "tidy" then
		ns.Tidy()
	elseif msg == "costume" then
		ns.TryCostume()
	elseif msg == "photo" then
		ns.Photo()
	elseif msg == "overlay" then
		ns.OverlayCheck()
	elseif msg == "report" or msg == "addons" then
		window:Show()
		ns.Front(window)
		window.Page(msg == "addons" and "Addons" or "Reports")
	elseif msg == "welcome" then
		ns.Welcome()
	elseif msg == "allow" then
		for _, rival in ipairs(E.rivals or {}) do db.allowed[rival.name] = true end
		if warning then warning:Hide() end
		if db.enabled then E.Start() end
		ns.Print("okay, I will stop treating those as graphics addons.")
	elseif number then
		setTarget(number)
		ns.Print("target is now " .. db.target .. " FPS.")
	elseif msg == "on" or msg == "off" then
		ns.SetEnabled(msg == "on")
		ns.Print(STATUS[E.status] or E.status)
	elseif msg == "uninstall" then
		ns.Uninstall()
	elseif msg == "max" then
		E.Max()
		ns.Say("max", nil, true)
		ns.Print("going back to maximum graphics.")
	elseif msg == "log" then
		local list = ns.db.log
		if #list == 0 then ns.Print("no graphics changes written down yet.") end
		for i = max(1, #list - 9), #list do ns.Print(list[i]) end
	elseif msg == "status" then
		ns.Print(string.format("%d FPS on average, %d right now, target %d. %s.", E.Average() + .5, (E.fps or 0) + .5, E.Target(), STATUS[E.status] or E.status))
		if E.lush > 0 then ns.Print("Extra grass: " .. E.lush .. " of 3.") end
		ns.Print("Changes during combat: " .. (E.combatLocked and "refused by the game, waiting for fights to end" or "working"))
		local list = E.Lowered()
		if E.running and #list > 0 then ns.Print("Lowered: " .. table.concat(list, ", ")) end
	else
		ns.Toggle()
	end
end
