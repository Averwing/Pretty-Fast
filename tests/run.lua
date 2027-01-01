-- Plays Pretty Fast in a pretend game: opens every window, presses every button, types every command, and then does a
-- lot of random things. Any Lua error or broken promise fails it. The release stops when this fails.
-- Run it from the addon's folder: lua5.1 tests/run.lua
local ROOT = "./"
local realPrint, failed, checks = print, {}, 0
local function check(ok, what) checks = checks + 1 if not ok and not failed[what] then failed[what] = true failed[#failed + 1] = what end end

---------------------------------------------------------------- widgets: only what each kind really has

local function set(words) local t = {} for w in words:gmatch("%S+") do t[w] = true end return t end
local REGION = "SetPoint SetAllPoints ClearAllPoints GetPoint SetSize SetWidth SetHeight GetWidth GetHeight Show Hide SetShown IsShown IsVisible SetAlpha GetAlpha GetParent GetCenter GetObjectType IsForbidden "
local HAS = {
	Texture = set(REGION .. "SetTexture SetTexCoord SetVertexColor SetColorTexture SetDrawLayer SetBlendMode SetDesaturated SetRotation"),
	FontString = set(REGION .. "SetText GetText SetFormattedText SetFont SetFontObject SetTextColor SetShadowColor SetShadowOffset SetJustifyH SetJustifyV SetSpacing SetWordWrap GetStringWidth GetStringHeight SetDrawLayer"),
	Frame = set(REGION .. "CreateTexture CreateFontString SetScript GetScript HookScript RegisterEvent UnregisterEvent SetFrameStrata GetFrameStrata SetFrameLevel GetFrameLevel Raise Lower SetClampedToScreen SetMovable EnableMouse RegisterForDrag StartMoving StopMovingOrSizing GetEffectiveScale SetScale"),
}
local BACKDROP = set("SetBackdrop SetBackdropColor SetBackdropBorderColor")
local all, now, combat = {}, 1000, false
local M = {}
local function fire(o, script, ...) local f = o.scripts and o.scripts[script] if f then return f(o, ...) end end
local function visible(o) while o do if not o.shown then return false end o = o.parent end return true end
local function setShown(o, yes)
	yes = yes and true or false
	if o.shown == yes then return end
	o.shown = yes
	fire(o, yes and "OnShow" or "OnHide")
end
function M:Show() setShown(self, true) end
function M:Hide() setShown(self, false) end
function M:SetShown(yes) setShown(self, yes) end
function M:IsShown() return self.shown end
function M:IsVisible() return visible(self) end
function M:SetScript(name, f) self.scripts[name] = f end
function M:GetScript(name) return self.scripts[name] end
function M:HookScript(name, f) local old = self.scripts[name] self.scripts[name] = function(...) if old then old(...) end f(...) end end
function M:RegisterEvent(name) self.events[name] = true end
function M:SetText(t) assert(t == nil or type(t) == "string" or type(t) == "number", "SetText wants text") self.text_ = t end
function M:GetText() return self.text_ end
function M:GetParent() return self.parent end
function M:SetPoint(p) assert(type(p) == "string", "SetPoint wants a point") end
function M:GetPoint() return "CENTER", nil, "CENTER", 1, 2 end
function M:GetCenter() return 100, 100 end
function M:GetFrameLevel() return 1 end
function M:GetFrameStrata() return "MEDIUM" end
function M:GetEffectiveScale() return 1 end
function M:GetWidth() return 140 end
function M:GetHeight() return 140 end
function M:IsForbidden() return false end
local new
function M:CreateTexture() return new("Texture", nil, self) end
function M:CreateFontString() return new("FontString", nil, self) end
local meta = { __index = function(o, key)
	if type(key) ~= "string" or not key:find("^%u") then return nil end
	if not (HAS[o.kind][key] or o.backdrop and BACKDROP[key]) then return nil end
	return M[key] or function() end
end }
function new(kind, name, parent, template)
	local o = setmetatable({ kind = kind, parent = parent, shown = true, scripts = kind == "Frame" and {} or nil, events = {},
		backdrop = template == "BackdropTemplate" }, meta)
	if kind == "Frame" then all[#all + 1] = o end
	if name then rawset(_G, name, o) end
	return o
end
function CreateFrame(kind, name, parent, template) local o = new("Frame", name, parent, template) o.button = kind == "Button" return o end
UIParent = new("Frame") WorldFrame = new("Frame") Minimap = new("Frame", nil, UIParent) GameMenuFrame = new("Frame", nil, UIParent) GameMenuFrame.shown = false
SettingsPanel = new("Frame", nil, UIParent) SettingsPanel.shown = false
GameTooltip = { SetOwner = function() end, SetText = function(_, t) assert(t) end, AddLine = function(_, t) assert(t) end, Show = function() end, Hide = function() end }

---------------------------------------------------------------- the game

local world = { map = 1429, instance = nil, resting = false, bad = 1 }
local cvars, reloads = {}, 0
local chat = {}
function print(...) chat[#chat + 1] = table.concat({ ... }, " ") end
function GetTime() return now end
function InCombatLockdown() return combat end
function IsInInstance() return world.instance ~= nil, world.instance or "none" end
function GetInstanceInfo() return "x", world.instance or "none", 1, "", 5, 0, false, 230 end
function IsResting() return world.resting end
function IsIndoors() return false end
function UnitName() return "Tester" end
function UnitGUID() return "Player-1-1" end
function UnitPosition() return 1, 2, 0, 0 end
function GetSubZoneText() return "" end
function GetRealZoneText() return "Zone " .. world.map end
function GetMouseFoci() return {} end
function GetCursorPosition() return 50, 60 end
function GetCurrentGraphicsSetting() return 0 end
function GetWeatherInfo() return world.weather or 0 end
function ReloadUI() reloads = reloads + 1 end
function HideUIPanel(f) f:Hide() end
function UpdateAddOnMemoryUsage() end
function GetAddOnMemoryUsage(i) return i * 5000 + now * i end
function debugprofilestop() return os.clock() * 1000 end
function strtrim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
date = os.date
time = os.time
SlashCmdList = {}
Enum = { AddOnProfilerMetric = { RecentAverageTime = 1, SessionAverageTime = 2 } }
C_AddOnProfiler = { IsEnabled = function() return true end, GetOverallMetric = function() return 4 end,
	GetTopKAddOnsForMetric = function() return { { addOnName = "Other", metricValue = 3 }, { addOnName = "PrettyFast", metricValue = 1 } } end }
local addons = { { "PrettyFast", "Pretty Fast" }, { "Other", "|cffff0000Other|r addon" } }
local function addon(id) for i, a in ipairs(addons) do if i == id or a[1] == id then return a end end end
C_AddOns = { GetNumAddOns = function() return #addons end, GetAddOnInfo = function(id) local a = addon(id) if a then return a[1], a[2] end end,
	IsAddOnLoaded = function(id) return addon(id) ~= nil end, GetAddOnMetadata = function() return "1" end,
	DisableAddOn = function() end, SaveAddOns = function() end, GetAddOnEnableState = function() return 0 end }
C_Map = { GetBestMapForUnit = function() return world.map end, GetPlayerMapPosition = function() end, GetWorldPosFromMapPos = function() end }
C_VideoOptions = { GetGxAdapterInfo = function() return { { name = "Card" } } end }
Settings = { RegisterCanvasLayoutCategory = function() return {} end, RegisterAddOnCategory = function() end }
local timers = {}
C_Timer = { After = function(s, f) timers[#timers + 1] = { now + s, f } end }
C_CVar = { GetCVar = function(n) return cvars[n] end, SetCVar = function(n, v)
	if cvars[n] == nil then error("no such cvar " .. n) end
	cvars[n] = tostring(v)
	-- Moving a slider makes the game overwrite the finer settings.
	if n:find("^graphics") then for _, k in ipairs({ "groundEffectDensity", "groundEffectDist", "terrainLodDist" }) do cvars[k] = "50" end end
end }

-- Reading a global that nobody made is a typo, except for these, which the addon checks for itself.
local MAYBE = set("PrettyFastDB issecretvalue C_Weather PrettyFastTips PrettyFastWelcome PrettyFastWarning PrettyFastWindow")
setmetatable(_G, { __index = function(_, k) if not MAYBE[k] then check(false, "unknown global: " .. tostring(k)) end end })

---------------------------------------------------------------- playing

local ns
local function try(what, f, ...)
	local ok, err = xpcall(function(...) return f() end, function(e) return tostring(e) .. "\n" .. debug.traceback("", 3) end)
	check(ok, what .. ": " .. (ok and "" or err))
	return ok
end
local function event(name, ...)
	local args = { ... }
	for _, f in ipairs({ unpack(all) }) do
		if f.events[name] then try("event " .. name, function() fire(f, "OnEvent", name, unpack(args)) end) end
	end
end
-- FPS falls as settings go up. world.bad: 1 is a normal computer, 5 a very weak one.
local function fpsNow()
	local cost = 0
	for _, s in ipairs(ns.LADDER) do
		if not s.extra and not s.scale then cost = cost + (tonumber(cvars["graphics" .. s.key]) or 0) / s.max end
	end
	return math.max(3, (world.fps or 200) / (world.bad * (1 + cost / 4)))
end
local function run(seconds)
	local stop = now + seconds
	while now < stop do
		local dt = math.max(1 / fpsNow(), .02) * (.9 + math.random() * .2)
		now = now + dt
		for _, f in ipairs({ unpack(all) }) do
			if f.scripts.OnUpdate and visible(f) or f.scripts.OnUpdate and not f.parent and f.shown then
				if not try("OnUpdate", function() fire(f, "OnUpdate", dt) end) then f.scripts.OnUpdate = nil end
			end
		end
		for i = #timers, 1, -1 do
			if timers[i][1] <= now then local f = table.remove(timers, i)[2] try("timer", f) end
		end
	end
end
local function load(map, instance, resting)
	event("LOADING_SCREEN_ENABLED")
	world.map, world.instance, world.resting = map, instance, resting
	event("PLAYER_ENTERING_WORLD")
	event("LOADING_SCREEN_DISABLED")
end
local function slash(msg) try("/pf " .. msg, function() SlashCmdList.PRETTYFAST(msg) end) end
local function press(b)
	for _, s in ipairs({ "OnEnter", "OnClick", "OnLeave" }) do try("button " .. s, function() fire(b, s, "LeftButton") end) end
end
local original
local function login(saved, clean)
	if clean ~= false then cvars = { useMaxFPS = "0", maxFPS = "100", useMaxFPSBk = "0", maxFPSBk = "30", vsync = "0", RAIDsettingsEnabled = "0", DynamicRenderScale = "0",
		GxAdapter = "Card", Gamma = "1.2", Brightness = "50", Contrast = "50" } end
	all, timers, combat = { }, {}, false
	for _, n in ipairs({ "PrettyFastTips", "PrettyFastWelcome", "PrettyFastWarning", "PrettyFastWindow" }) do rawset(_G, n, nil) end
	rawset(_G, "PrettyFastDB", saved)
	ns = {}
	for line in io.lines(ROOT .. "PrettyFast.toc") do
		line = line:gsub("%s+$", "")
		if line:find("%.lua$") then
			local f, err = loadfile(ROOT .. line)
			check(f, tostring(err))
			if f then try("loading " .. line, function() f("PrettyFast", ns) end) end
		end
	end
	if clean ~= false then
		for _, s in ipairs(ns.LADDER) do
			if s.scale then cvars[s.key] = "1"
			elseif s.extra then cvars[s.key] = tostring(math.abs(s.steps[#s.steps][1])) cvars["RAID" .. s.key] = cvars[s.key]
			else cvars["graphics" .. s.key] = "2" cvars["raidGraphics" .. s.key] = "2" end
		end
		original = {}
		for k, v in pairs(cvars) do original[k] = v end
	end
	event("ADDON_LOADED", "PrettyFast")
	event("PLAYER_ENTERING_WORLD")
	event("LOADING_SCREEN_DISABLED")
end
local function restored(when)
	for k, v in pairs(original) do
		if tonumber(v) then check(math.abs(tonumber(cvars[k]) - tonumber(v)) < .015, when .. ": " .. k .. " was not put back") end
	end
end
local function fly() PrettyFastWelcome.go.scripts.OnClick(PrettyFastWelcome.go) run(3) end
local function same(a, b) for k, v in pairs(a) do if b[k] ~= v then return false end end for k in pairs(b) do if a[k] == nil then return false end end return true end
local function copy(t) local c = {} for k, v in pairs(t) do c[k] = v end return c end

math.randomseed(tonumber(arg[1]) or 7)

-- A new player: welcome, speed test, tips page.
login()
run(5)
check(PrettyFastWelcome and PrettyFastWelcome.shown, "the welcome page did not open for a new player")
fly()
run(120)
check(ns.db.speed, "the first speed test did not finish")
check(PrettyFastTips and PrettyFastTips.shown, "the tips page did not open after the first speed test")
if PrettyFastTips then PrettyFastTips:Hide() end
run(20)
check(not PrettyFastTips.shown, "the tips page opened twice")

-- /pf welcome shows both pages again, without a new speed test.
slash("welcome") fly() run(5)
check(PrettyFastTips.shown and not ns.Engine.test, "/pf welcome did not bring the tips page back")
PrettyFastTips:Hide()

-- Players from before 1.0.8 missed the tips page: once, in a calm moment.
local function veteran() return { enabled = true, welcomed = true, version = 2, speed = { high = 60, low = 90, tuned = 70, beauty = 80 } } end
local function tipsOpen() return PrettyFastTips and PrettyFastTips.shown or false end
local saved = veteran()
saved.streaming = true
login(saved) run(60)
check(not tipsOpen(), "the tips page came up while streaming")
login(saved) saved.streaming = false load(230, "party") run(60)
check(not tipsOpen(), "the tips page came up in a dungeon")
load(1429) run(30)
check(tipsOpen(), "the tips page did not come up for a player who missed it")
login(saved) run(60)
check(not tipsOpen(), "the tips page came up again at the next login")
-- If it breaks, it is tried again at the next login, but not over and over.
saved = veteran()
login(saved)
local calls = 0
ns.Tips = function() calls = calls + 1 end
run(60)
check(calls == 1, "a broken tips page was opened " .. calls .. " times")
login(saved) run(60)
check(tipsOpen(), "a tips page that broke did not come back at the next login")
login() run(5) fly() run(100)

-- Every page, every button (off and on again), every command.
for round = 1, 2 do
	for _, page in ipairs({ "Graphics", "Places", "Addons", "Reports", "Options" }) do
		if not PrettyFastWindow.shown then slash("") end
		try("page " .. page, function() PrettyFastWindow.Page(page) end)
		run(1)
	end
end
local count = 0
for _, b in ipairs({ unpack(all) }) do if b.button then press(b) count = count + 1 run(.2) end end
check(count > 50, "only " .. count .. " buttons were found")
for _, m in ipairs({ "", "help", "?", "90", "0", "-5", "9999", "light", "light", "light 3", "light 0", "path", "path", "path forget", "costume", "tidy", "photo", "stream", "stream",
	"addons", "report", "overlay", "welcome", "allow", "log", "status", "max", "off", "on", "auto", "test", "nonsense", "  HELP " }) do slash(m) run(1) end
event("GLOBAL_MOUSE_DOWN") GameMenuFrame:Show() GameMenuFrame:Hide() run(1)
try("options page", function() ns.page:Show() ns.page:Hide() end)

-- Every line Zippy can say.
login({ enabled = true, welcomed = true, speed = { high = 60, low = 90, tuned = 70, beauty = 80 } })
for _, what in ipairs({ "slow", "target", "targetHigh", "targetLow", "kill", "early", "wipe", "level", "party", "over", "fast", "steady" }) do
	try("line " .. what, function() ns.Say(what, 5) end)
end

-- Holidays: the right one on the right day, the costume on and off again, and every line fits.
for day, want in pairs({ ["2027-1-1"] = "newyear", ["2027-1-2"] = "winter", ["2027-1-3"] = "none", ["2027-2-4"] = "none", ["2027-2-5"] = "lunar",
	["2027-2-13"] = "lunar", ["2027-2-14"] = "love", ["2027-2-20"] = "lunar", ["2027-2-21"] = "none", ["2028-1-26"] = "lunar", ["2028-2-10"] = "love",
	["2027-3-28"] = "easter", ["2028-4-16"] = "easter", ["2027-5-1"] = "children", ["2027-7-4"] = "summer", ["2027-7-5"] = "none", ["2027-9-19"] = "pirate",
	["2027-9-20"] = "brew", ["2027-10-31"] = "hallow", ["2027-11-1"] = "none", ["2027-11-25"] = "harvest", ["2026-11-26"] = "harvest",
	["2027-12-15"] = "none", ["2027-12-25"] = "winter", ["2027-12-31"] = "newyear" }) do
	local y, m, d = day:match("(%d+)-(%d+)-(%d+)")
	local got = ns.HolidayOn(tonumber(y), tonumber(m), tonumber(d)) or "none"
	check(got == want, day .. " should be " .. want .. " but is " .. got)
end
do
	local y, m, d = 2027, 2, 20
	date = function(f, t) return os.date(f, t or os.time({ year = y, month = m, day = d, hour = 12 })) end
	login({ enabled = true, welcomed = true, tipsSeen = true, speed = { high = 60, low = 90, tuned = 70, beauty = 80 } }) run(40)
	check(ns.db.wore == "lunar", "no costume during Chinese New Year")
	local animal = false
	for _ = 1, 20 do animal = animal or ns.Line("party", "Tester"):find("Year of the Goat, Tester") end
	check(animal, "2027 is the Year of the Goat")
	local said
	d = 21 run(40)
	check(ns.Line("party", "Tester") == nil, "the costume stayed on after midnight of the last day")
	login(PrettyFastDB)
	local say = ns.Say
	 ns.Say = function(what, ...) if what == "over" then said = true end return say(what, ...) end run(40)
	check(said and not ns.db.wore, "he did not say that the holiday is over")
	for _ = 1, 11 do
		slash("costume")
		for _ = 1, 12 do local line = ns.Line("party", "Tester") check(line and not line:find("[%%{]") and #line < 90, "holiday line: " .. tostring(line)) check(ns.Line("poke"), "no poke") end
	end
	slash("costume")
	check(ns.Line("party", "Tester") == nil, "the last costume did not come off")
	date = os.date
	for line in io.lines(ROOT .. "Zippy.lua") do
		local sheet = line:match('sheet = "(%w+)"')
		if sheet then local f = io.open(ROOT .. "Textures/" .. sheet .. ".tga", "rb") check(f, "no picture for " .. sheet) if f then f:close() end end
	end
end

-- Another graphics addon.
addons[3] = { "ForeverGraphics", "Forever Graphics" }
login() run(3)
check(PrettyFastWarning and PrettyFastWarning.shown, "no warning about another graphics addon")
for _, b in ipairs({ unpack(all) }) do if b.button then press(b) end end
slash("allow") run(5)
addons[3] = nil

-- Photo mode or a speed test when a loading screen comes: what the zone needs must not be forgotten.
for _, how in ipairs({ "photo", "test" }) do
	for _, walk in ipairs({ false, true }) do
		login() world.fps = 90 run(2) fly() run(200)
		local learned = copy(ns.db.places["m1429"] or {})
		check(next(learned), "the slow zone taught nothing, so this check checks nothing")
		slash(how) run(3)
		if walk then world.map = 1436 event("ZONE_CHANGED_NEW_AREA") else load(1436) end
		check(same(learned, ns.db.places["m1429"]), (walk and "walking out of a zone" or "a loading screen") .. " during " .. how .. " mode overwrote what the zone needs")
		run(5)
		if how == "photo" and not walk then
			local any = false
			for _, d in pairs(ns.Engine.depth) do any = any or d > 0 end
			check(any, "photo mode's maximum graphics stuck after a loading screen")
		end
		if how == "test" and not walk then check(not ns.Engine.test, "a speed test went on after a loading screen") end
		world.fps, world.map = nil, 1429
	end
end

-- Walking over a zone border: the game loads scenery and FPS dips for a moment. Nothing may change right then, and
-- walking back and forth must not turn into flickering or teach one zone the look of the other.
do
	login() world.fps = 260 run(2) fly() run(200)
	local lowered = {}
	for _, s in ipairs(ns.LADDER) do lowered[s.key] = math.min(2, #s.steps) end
	ns.db.places["m1428"] = lowered
	local atBorder, before = 0, ns.Engine.writes or 0
	for i = 1, 8 do
		local was = ns.Engine.writes or 0
		world.map = i % 2 == 1 and 1428 or 1429
		event("ZONE_CHANGED_NEW_AREA")
		world.fps = 70 run(4) world.fps = 260 run(4)
		atBorder = atBorder + (ns.Engine.writes or 0) - was
		run(12)
	end
	local whole = (ns.Engine.writes or 0) - before
	if os.getenv("PF_SHOW") then realPrint("border: " .. atBorder .. " settings changed right at the border, " .. whole .. " in all, over 8 crossings") end
	check(atBorder == 0, "graphics changed while walking over a zone border")
	check(same(lowered, ns.db.places["m1428"]), "a short visit overwrote what a zone needs")
	-- A zone that really is too slow still gets help soon after.
	world.map = 1428 event("ZONE_CHANGED_NEW_AREA") world.fps = 60
	local was = ns.Engine.writes or 0
	run(45)
	check((ns.Engine.writes or 0) > was, "a slow zone got no help after walking in")
	world.fps, world.map = nil, 1429
end

-- Logging out puts every setting back, also in the middle of things.
for _, m in ipairs({ "", "photo", "test", "overlay", "light" }) do
	login() run(2) fly() run(100) slash(m) run(3) event("PLAYER_LOGOUT") restored("logout during /pf " .. m)
end
-- A crash, then uninstall.
login() run(2) fly() run(60)
login(PrettyFastDB, false) run(5) slash("uninstall") slash("uninstall") restored("uninstall after a crash")
check(rawget(_G, "PrettyFastDB") == nil and reloads > 0, "uninstall did not finish")

-- Very weak computers, and lots of random play.
local commands = { "", "photo", "test", "overlay", "stream", "light", "path", "tidy", "max", "off", "on", "60", "144", "welcome", "addons", "report", "status", "log" }
local maps = { { 1429 }, { 1453, nil, true }, { 1416 }, { 230, "party" }, { 409, "raid" }, { 30, "pvp" }, { 1428 }, { 1452 } }
for player, bad in ipairs({ 1, 2, 5, 12, 40 }) do
	world.bad = bad
	login() run(2) fly() run(60)
	for _ = 1, 150 do
		local r = math.random(12)
		if r == 1 then slash(commands[math.random(#commands)])
		elseif r == 2 then local m = maps[math.random(#maps)] load(m[1], m[2], m[3])
		elseif r == 3 then local m = maps[math.random(#maps)] world.map, world.resting = m[1], m[3] event("ZONE_CHANGED_NEW_AREA")
		elseif r == 4 and not combat then combat = true event("PLAYER_REGEN_DISABLED") event("ENCOUNTER_START", 5, "Boss", 1)
		elseif combat and r < 8 then event("ENCOUNTER_END", 5, "Boss", 1, 5, math.random(0, 1)) combat = false event("PLAYER_REGEN_ENABLED")
		elseif r == 8 then world.weather = math.random(0, 3) event("WEATHER_CHANGED", world.weather)
		elseif r == 9 then event("PLAYER_LEVEL_UP", 12) event("PLAYER_DEAD")
		elseif r == 10 then SettingsPanel:SetShown(not SettingsPanel.shown)
		elseif r == 11 then local list = {} for _, b in ipairs(all) do if b.button and visible(b) then list[#list + 1] = b end end if #list > 0 then press(list[math.random(#list)]) end
		end
		run(math.random(1, 12))
	end
	SettingsPanel:Hide()
	if combat then combat = false event("ENCOUNTER_END", 5, "Boss", 1, 5, 1) event("PLAYER_REGEN_ENABLED") end
	if rawget(_G, "PrettyFastDB") then
		event("PLAYER_LOGOUT")
		if ns.db.clean and not next(ns.db.override) then restored("random play on computer " .. player) end
	end
	world.map, world.instance, world.resting, world.weather, world.bad = 1429, nil, false, 0, 1
end

realPrint(string.format("%d checks, %d problems", checks, #failed))
for _, what in ipairs(failed) do realPrint("PROBLEM: " .. what) end
if #failed > 0 then os.exit(1) end
