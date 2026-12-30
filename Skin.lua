-- The look: painted windows, buttons and lettering.
local _, ns = ...
local PATH = "Interface\\AddOns\\PrettyFast\\"
ns.GOLD, ns.CREAM, ns.SOFT = { 1, .84, .42 }, { 1, .96, .88 }, { .8, .72, .92 }

function ns.Text(parent, size, color, x, y, words, heading)
	local t = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	t:SetFont(PATH .. "Fonts\\" .. (heading and "Heading.ttf" or "Body.ttf"), heading and size or size + 2, "")
	t:SetTextColor(color[1], color[2], color[3])
	t:SetShadowColor(0, 0, 0, .8)
	t:SetShadowOffset(1, -1)
	if x then t:SetPoint("TOPLEFT", x, y) end
	t:SetJustifyH("LEFT")
	t:SetText(words or "")
	return t
end

-- Rows in Buttons.tga: 0 resting, 1 under the mouse, 2 chosen, 3 the main button of a window.
local CAP = 32 / 256
function ns.Button(parent, width, x, y, words, click, tip, main)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(width, 28)
	b:SetPoint("TOPLEFT", x, y)
	local parts = {}
	for i = 1, 3 do
		local p = b:CreateTexture(nil, "BACKGROUND")
		p:SetTexture(PATH .. "Textures\\Buttons")
		p:SetHeight(28)
		parts[i] = p
	end
	parts[1]:SetWidth(14) parts[1]:SetPoint("LEFT")
	parts[3]:SetWidth(14) parts[3]:SetPoint("RIGHT")
	parts[2]:SetPoint("LEFT", 14, 0) parts[2]:SetPoint("RIGHT", -14, 0)
	local label = ns.Text(b, 14, ns.CREAM)
	label:SetPoint("CENTER")
	label:SetJustifyH("CENTER")
	local over
	local function paint()
		local row = b.chosen and 2 or main and 3 or over and 1 or 0
		local top, bottom = row / 4, (row + 1) / 4
		parts[1]:SetTexCoord(0, CAP, top, bottom)
		parts[2]:SetTexCoord(CAP, 1 - CAP, top, bottom)
		parts[3]:SetTexCoord(1 - CAP, 1, top, bottom)
		label:SetTextColor(1, over and 1 or .96, over and .7 or .88)
	end
	function b:Label(what) label:SetText(what) end
	function b:Choose(yes)
		yes = yes and true or false
		if b.chosen ~= yes then b.chosen = yes paint() end
	end
	b:SetScript("OnClick", click)
	b:SetScript("OnEnter", function(self)
		over = true
		paint()
		if tip then
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			GameTooltip:SetText(tip, 1, 1, 1, 1, true)
			GameTooltip:Show()
		end
	end)
	b:SetScript("OnLeave", function() over = nil paint() GameTooltip:Hide() end)
	b:Label(words)
	paint()
	return b
end

-- A box to tick, with its words beside it. click(yes) gets the new state.
function ns.Check(parent, width, x, y, words, click, title, tip)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(width, 22)
	b:SetPoint("TOPLEFT", x, y)
	local function square(layer, size, r, g, blue)
		local t = b:CreateTexture(nil, layer)
		t:SetTexture("Interface\\Buttons\\WHITE8X8")
		t:SetVertexColor(r, g, blue)
		t:SetSize(size, size)
		t:SetPoint("LEFT", (20 - size) / 2, 0)
		return t
	end
	local edge = square("BACKGROUND", 20, .85, .63, .24)
	square("BORDER", 16, .06, .03, .12)
	local tick = b:CreateTexture(nil, "OVERLAY")
	tick:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
	tick:SetSize(28, 28)
	tick:SetPoint("LEFT", -4, 1)
	tick:Hide()
	local label = ns.Text(b, 14, ns.CREAM, nil, nil, words)
	label:SetPoint("LEFT", 27, 0)
	function b:Tick(yes)
		b.ticked = yes and true or false
		tick:SetShown(b.ticked)
	end
	b:SetScript("OnClick", function() click(not b.ticked) end)
	b:SetScript("OnEnter", function(self)
		edge:SetVertexColor(1, .9, .6)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText(title)
		for _, line in ipairs(tip) do GameTooltip:AddLine(line, 1, 1, 1, true) end
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", function() edge:SetVertexColor(.85, .63, .24) GameTooltip:Hide() end)
	return b
end

-- A dark speech bubble or box with a gold edge.
function ns.Bubble(parent, width, height, size)
	local b = CreateFrame("Frame", nil, parent, "BackdropTemplate")
	b:SetSize(width, height)
	b:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		edgeSize = 14, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
	b:SetBackdropColor(.11, .06, .2, .94)
	b:SetBackdropBorderColor(1, .8, .36)
	b.text = ns.Text(b, size or 14, ns.CREAM)
	b.text:SetPoint("TOPLEFT", 12, -6)
	b.text:SetPoint("BOTTOMRIGHT", -12, 6)
	b.text:SetJustifyV("MIDDLE")
	return b
end

-- Windows step behind when another window is clicked, and come forward when they are.
local windows = {}
function ns.Front(w)
	w.behind = nil
	w:SetFrameStrata("DIALOG")
	w:Raise()
end

-- What was clicked: true for something inside w, false for another window, nil for the game world.
local function clicked(w)
	local other
	for _, frame in ipairs(GetMouseFoci and GetMouseFoci() or {}) do
		while frame and frame ~= WorldFrame and frame ~= UIParent do
			if frame == w then return true end
			if frame.IsForbidden and frame:IsForbidden() then return false end
			other = true
			frame = frame:GetParent()
		end
	end
	if other then return false end
end

local mouse = CreateFrame("Frame")
ns.mouse = mouse
pcall(mouse.RegisterEvent, mouse, "GLOBAL_MOUSE_DOWN")
mouse:SetScript("OnEvent", function()
	for _, w in ipairs(windows) do
		if w:IsShown() then
			local inside = clicked(w)
			-- Only when it is needed: moving a whole window between layers is work for the game.
			if inside then if w.behind then ns.Front(w) end
			elseif inside == false and not w.behind then w.behind = true w:SetFrameStrata("LOW") end
		end
	end
end)

-- Escape does not close these windows (only the x and the buttons do), so it opens the game menu. Make way for it.
local hooked = false
function ns.WatchMenu()
	if hooked or not GameMenuFrame then return end
	hooked = true
	GameMenuFrame:HookScript("OnShow", function()
		for _, w in ipairs(windows) do w.behind = true w:SetFrameStrata("LOW") end
	end)
end

-- art: a painted 1024 x 1024 picture; u and v: how much of it is the window.
function ns.Window(name, art, width, height, u, v)
	local w = CreateFrame("Frame", name, UIParent)
	w:SetSize(width, height)
	w:SetPoint("CENTER")
	w:SetFrameStrata("DIALOG")
	windows[#windows + 1] = w
	ns.WatchMenu()
	w:SetClampedToScreen(true)
	w:SetMovable(true)
	w:EnableMouse(true)
	w:RegisterForDrag("LeftButton")
	w:SetScript("OnDragStart", w.StartMoving)
	w:SetScript("OnDragStop", w.StopMovingOrSizing)
	w:Hide()
	local back = w:CreateTexture(nil, "BACKGROUND")
	back:SetTexture(PATH .. "Textures\\" .. art)
	back:SetTexCoord(0, u, 0, v)
	back:SetAllPoints()
	local close = CreateFrame("Button", nil, w)
	close:SetSize(26, 26)
	close:SetPoint("TOPRIGHT", -13, -13)
	local x = ns.Text(close, 20, ns.CREAM, nil, nil, "x")
	x:SetPoint("CENTER", 0, 1)
	close:SetScript("OnEnter", function() x:SetTextColor(1, .5, .7) end)
	close:SetScript("OnLeave", function() x:SetTextColor(1, .96, .88) end)
	close:SetScript("OnClick", function() w:Hide() end)
	return w
end
