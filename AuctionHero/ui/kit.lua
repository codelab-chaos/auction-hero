-- Kit: the window's building blocks, drawn from plain textures and text so
-- they take their look from data\theme.lua and not from the game's stock
-- (red) button art. Every tab is built from these.
local _, ns = ...
local Theme = ns.Theme
local C = Theme.color

local Kit = {}
ns.Kit = Kit

local WHITE = "Interface\\Buttons\\WHITE8x8"
local CHECK = "Interface\\Buttons\\UI-CheckBox-Check"
local ARROW = "Interface\\ChatFrame\\ChatFrameExpandArrow"

-- ========= Text ============================================================
local fonts = {}

-- A font object for a size, made once. Falls back to the game's standard font
-- when the theme's font cannot be loaded.
function Kit.Font(size)
	local font = fonts[size]
	if not font then
		font = CreateFont("AuctionHeroFont" .. size)
		local ok = pcall(font.SetFont, font, Theme.font, size, "")
		if not ok or not font:GetFont() then
			font:SetFont(STANDARD_TEXT_FONT, size, "")
		end
		fonts[size] = font
	end
	return font
end

-- A line of text. size is a key of Theme.fontSize, color a Theme color.
function Kit.Text(parent, size, color, justify)
	local text = parent:CreateFontString(nil, "OVERLAY")
	text:SetFontObject(Kit.Font(Theme.fontSize[size or "normal"]))
	text:SetTextColor(unpack(color or C.text))
	text:SetJustifyH(justify or "LEFT")
	text:SetWordWrap(false)
	return text
end

-- ========= Surfaces ========================================================
function Kit.Fill(frame, color, layer)
	local texture = frame:CreateTexture(nil, layer or "BACKGROUND")
	texture:SetAllPoints()
	texture:SetColorTexture(unpack(color))
	return texture
end

-- A top-to-bottom gradient. Returns the texture, with :SetColors(top, bottom).
function Kit.Gradient(frame, top, bottom, layer)
	local texture = frame:CreateTexture(nil, layer or "BACKGROUND")
	texture:SetAllPoints()
	function texture:SetColors(first, second)
		self:SetColorTexture(1, 1, 1, 1)
		local ok = pcall(self.SetGradient, self, "VERTICAL", CreateColor(unpack(second)), CreateColor(unpack(first)))
		if not ok then
			self:SetColorTexture(unpack(first))
		end
	end
	texture:SetColors(top, bottom)
	return texture
end

-- A one-pixel outline. Returns an object with :SetColor(color).
function Kit.Border(frame, color, layer)
	local edges = {}
	for index = 1, 4 do
		edges[index] = frame:CreateTexture(nil, layer or "BORDER")
	end
	edges[1]:SetPoint("TOPLEFT")
	edges[1]:SetPoint("TOPRIGHT")
	edges[1]:SetHeight(1)
	edges[2]:SetPoint("BOTTOMLEFT")
	edges[2]:SetPoint("BOTTOMRIGHT")
	edges[2]:SetHeight(1)
	edges[3]:SetPoint("TOPLEFT")
	edges[3]:SetPoint("BOTTOMLEFT")
	edges[3]:SetWidth(1)
	edges[4]:SetPoint("TOPRIGHT")
	edges[4]:SetPoint("BOTTOMRIGHT")
	edges[4]:SetWidth(1)
	local border = {}
	function border:SetColor(next)
		for _, edge in ipairs(edges) do
			edge:SetColorTexture(unpack(next))
		end
	end
	border:SetColor(color)
	return border
end

-- A bordered panel, the box each column of a tab sits in.
function Kit.Panel(parent)
	local panel = CreateFrame("Frame", nil, parent)
	Kit.Fill(panel, C.panel)
	Kit.Border(panel, C.line)
	return panel
end

-- A thin horizontal rule.
function Kit.Rule(parent, color)
	local rule = parent:CreateTexture(nil, "ARTWORK")
	rule:SetHeight(1)
	rule:SetColorTexture(unpack(color or C.line))
	return rule
end

-- ========= Tooltips ========================================================
-- lines is a list of strings, or a function returning one. The first line is
-- the title. Nothing is shown when there are no lines.
function Kit.Tip(frame, lines)
	frame:SetScript("OnEnter", function(self)
		if self.onHover then
			self:onHover(true)
		end
		local list = lines
		if type(lines) == "function" then
			list = lines(self)
		end
		if not list or #list == 0 then
			return
		end
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT", 0, -2)
		GameTooltip:SetText(list[1], 1, 0.82, 0)
		for index = 2, #list do
			GameTooltip:AddLine(list[index], 0.95, 0.91, 0.84, true)
		end
		GameTooltip:Show()
	end)
	frame:SetScript("OnLeave", function(self)
		if self.onHover then
			self:onHover(false)
		end
		GameTooltip:Hide()
	end)
end

-- ========= Popups ==========================================================
-- Makes a frame close when a click misses it: while it is shown, a click
-- anywhere else lands on a sheet under it and hides it.
function Kit.Away(frame)
	frame:SetFrameStrata("FULLSCREEN_DIALOG")
	frame:EnableMouse(true)
	local away = CreateFrame("Button", nil, UIParent)
	away:SetFrameStrata("FULLSCREEN")
	away:SetAllPoints(UIParent)
	away:RegisterForClicks("AnyUp")
	away:Hide()
	away:SetScript("OnClick", function()
		frame:Hide()
	end)
	frame:HookScript("OnShow", function()
		away:Show()
	end)
	frame:HookScript("OnHide", function()
		away:Hide()
	end)
	return frame
end

-- ========= Popup ==========================================================
-- A panel that floats over everything, for a control to open beside itself.
-- It belongs to the screen, not to the window it opens from: a window that
-- comes to the front on a click would pull its own children back under the
-- click-away sheet. It closes with its owner. Returns the frame.
function Kit.Popup(owner)
	local popup = CreateFrame("Frame", nil, UIParent)
	popup:Hide()
	Kit.Away(popup)
	owner:HookScript("OnHide", function()
		popup:Hide()
	end)
	return popup
end

-- ========= Menu ============================================================
-- A short menu at the mouse, as a right click opens. entries: a list of
-- { label, onPick }. One menu is shared. Picking an entry or clicking
-- anywhere else closes it. Nothing opens for no entries.
local menu
function Kit.Menu(entries)
	if not entries or #entries == 0 then
		return
	end
	if not menu then
		menu = CreateFrame("Frame", nil, UIParent)
		menu:Hide()
		Kit.Away(menu)
		Kit.Fill(menu, C.panel)
		Kit.Border(menu, C.inputBorder)
		menu.rows = {}
	end
	local height, width = Theme.controlHeight, 120
	for index, entry in ipairs(entries) do
		local row = menu.rows[index]
		if not row then
			row = CreateFrame("Button", nil, menu)
			row:SetHeight(height)
			row:SetPoint("TOPLEFT", 1, -1 - (index - 1) * height)
			row:SetPoint("TOPRIGHT", -1, -1 - (index - 1) * height)
			row.hover = Kit.Fill(row, C.rowHover, "BACKGROUND")
			row.hover:Hide()
			row.label = Kit.Text(row, "normal", C.text)
			row.label:SetPoint("LEFT", 10, 0)
			row:SetScript("OnEnter", function(self)
				self.hover:Show()
			end)
			row:SetScript("OnLeave", function(self)
				self.hover:Hide()
			end)
			row:SetScript("OnClick", function(self)
				menu:Hide()
				self.entry.onPick()
			end)
			menu.rows[index] = row
		end
		row.entry = entry
		row.label:SetText(entry.label)
		row:Show()
		width = math.max(width, (row.label:GetStringWidth() or 0) + 20)
	end
	for index = #entries + 1, #menu.rows do
		menu.rows[index]:Hide()
	end
	menu:SetSize(width + 2, #entries * height + 2)
	local x, y = GetCursorPosition()
	local scale = UIParent:GetEffectiveScale()
	menu:ClearAllPoints()
	menu:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / scale, y / scale)
	menu:Show()
end

-- ========= Buttons =========================================================
-- Looks, as data: gradient, border and text color when idle and when active.
local BUTTON_LOOKS = {
	control = {
		top = C.controlTop, bottom = C.controlBottom, border = C.inputBorder, text = C.controlText,
		activeTop = C.activeTop, activeBottom = C.activeBottom, activeBorder = C.activeBorder, activeText = C.accent,
	},
	tab = {
		top = C.tabTop, bottom = C.tabBottom, border = C.inputBorder, text = C.tabText,
		activeTop = C.tabActiveTop, activeBottom = C.tabActiveBottom, activeBorder = C.tabActiveBorder, activeText = C.accent,
	},
	action = {
		top = C.actionTop, bottom = C.actionBottom, border = C.actionBorder, text = C.accent,
		hoverTop = C.actionHoverTop, hoverBottom = C.actionHoverBottom,
	},
	header = {
		top = C.controlTop, bottom = C.controlBottom, border = C.inputBorder, text = C.accent,
	},
}

-- A button. options: text, look (a key above), size ("small" | "normal" |
-- "large"), width, height, tip (lines or function), onClick.
-- Returns the button, with :SetActive(on), :SetLabel(text), :SetDisabled(on).
function Kit.Button(parent, options)
	local look = BUTTON_LOOKS[options.look or "control"]
	local button = CreateFrame("Button", nil, parent)
	button:SetHeight(options.height or Theme.controlHeight)
	button.fill = Kit.Gradient(button, look.top, look.bottom)
	button.border = Kit.Border(button, look.border)
	button.label = Kit.Text(button, options.size or "normal", look.text, options.justify or "CENTER")
	button.label:SetPoint("LEFT", options.inset or 6, 0)
	button.label:SetPoint("RIGHT", -(options.inset or 6), 0)
	-- An icon in place of the text, centred, as big as the button allows.
	-- iconFill: an item or spell icon filling the button, its own bevel
	-- trimmed off as the game's bags do.
	if options.icon then
		local inset = options.iconFill and 3 or 8
		local size = (options.height or Theme.controlHeight) - inset
		button.icon = button:CreateTexture(nil, "ARTWORK")
		button.icon:SetSize(size, size)
		button.icon:SetPoint("CENTER")
		button.icon:SetTexture(options.icon)
		if options.iconFill then
			button.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		end
	end

	local function Paint()
		local active, hover = button.active, button.hover and not button.disabled
		if active and look.activeTop then
			button.fill:SetColors(look.activeTop, look.activeBottom)
			button.border:SetColor(look.activeBorder)
			button.label:SetTextColor(unpack(look.activeText))
		else
			if hover and look.hoverTop then
				button.fill:SetColors(look.hoverTop, look.hoverBottom)
			else
				button.fill:SetColors(look.top, look.bottom)
			end
			button.border:SetColor(hover and C.activeBorder or look.border)
			button.label:SetTextColor(unpack(look.text))
		end
		button:SetAlpha(button.disabled and 0.4 or 1)
	end

	function button:SetActive(on)
		self.active = on and true or false
		Paint()
	end

	function button:SetDisabled(on)
		self.disabled = on and true or false
		Paint()
	end

	function button:SetLabel(text)
		self.label:SetText(text)
		if not options.width then
			self:SetWidth(math.floor(self.label:GetStringWidth() + 0.5) + (options.padding or 16))
		end
	end

	function button:onHover(on)
		self.hover = on
		Paint()
	end

	Kit.Tip(button, options.tip)
	button:SetScript("OnClick", function(self)
		if not self.disabled and options.onClick then
			options.onClick(self)
		end
	end)
	if options.width then
		button:SetWidth(options.width)
	end
	button:SetLabel(options.text or "")
	Paint()
	return button
end

-- A row of buttons where one (or none) is lit. options: items (each with
-- label and tip, and an icon to show in place of the label, which then
-- leads the tooltip), gap, joined (no gap, like one segmented control),
-- isActive (item), onPick(item). Returns the row frame with :Refresh().
function Kit.Choices(parent, options)
	local row = CreateFrame("Frame", nil, parent)
	row:SetHeight(options.height or Theme.controlHeight)
	local gap = options.joined and -1 or (options.gap or 4)
	local buttons = {}
	local x = 0
	for index, item in ipairs(options.items) do
		local height = options.height or Theme.controlHeight
		local button = Kit.Button(row, {
			text = not item.icon and item.label or nil,
			icon = item.icon,
			iconFill = item.icon ~= nil,
			width = item.icon and height or nil,
			size = options.size or "normal",
			height = options.height,
			padding = options.padding or 16,
			tip = (item.tip or item.icon) and { item.label, item.tip } or nil,
			onClick = function()
				options.onPick(item)
			end,
		})
		button:SetPoint("LEFT", x, 0)
		x = x + button:GetWidth() + gap
		buttons[index] = button
	end
	row:SetWidth(math.max(1, x - gap))

	function row:Refresh()
		for index, button in ipairs(buttons) do
			button:SetActive(options.isActive(options.items[index]))
		end
	end
	row:Refresh()
	return row
end

-- ========= Checkbox ========================================================
-- A small box. :SetState(true | false | "some") draws a check, nothing, or a
-- dash for "partly ticked".
function Kit.Check(parent, size)
	local box = CreateFrame("Frame", nil, parent)
	box:SetSize(size or 14, size or 14)
	Kit.Fill(box, C.input)
	box.border = Kit.Border(box, C.muted)
	box.mark = box:CreateTexture(nil, "OVERLAY")
	box.mark:SetTexture(CHECK)
	box.mark:SetPoint("TOPLEFT", -3, 3)
	box.mark:SetPoint("BOTTOMRIGHT", 3, -3)
	box.mark:SetVertexColor(unpack(C.accent))
	box.dash = box:CreateTexture(nil, "OVERLAY")
	box.dash:SetColorTexture(unpack(C.accent))
	box.dash:SetPoint("LEFT", 3, 0)
	box.dash:SetPoint("RIGHT", -3, 0)
	box.dash:SetHeight(2)

	function box:SetState(state)
		self.mark:SetShown(state == true)
		self.dash:SetShown(state == "some")
		self.border:SetColor((state == true or state == "some") and C.accent or C.muted)
	end
	box:SetState(false)
	return box
end

-- ========= Icons ===========================================================
-- An item icon with a thin dark edge. :SetIcon(fileID) hides it when nil.
-- edge: the width of the frame around the art, 1 unless given.
-- :SetEdge(color) tints that frame, as the game does for an item's rarity.
function Kit.Icon(parent, size, edge)
	edge = edge or 1
	local icon = CreateFrame("Frame", nil, parent)
	icon:SetSize(size, size)
	icon.back = Kit.Fill(icon, C.black)
	icon.art = icon:CreateTexture(nil, "ARTWORK")
	icon.art:SetPoint("TOPLEFT", edge, -edge)
	icon.art:SetPoint("BOTTOMRIGHT", -edge, edge)
	icon.art:SetTexCoord(0.07, 0.93, 0.07, 0.93)

	function icon:SetIcon(fileID)
		self.art:SetTexture(fileID)
		self.art:SetShown(fileID ~= nil)
	end
	function icon:SetEdge(color)
		self.back:SetColorTexture(unpack(color or C.black))
	end
	-- Grayed and dimmed: the thing is known of, not at hand.
	function icon:SetFaded(faded)
		self.art:SetDesaturated(faded == true)
		self.art:SetAlpha(faded and Theme.fadedIconAlpha or 1)
	end
	return icon
end

-- An arrow that points right when closed and down when open.
function Kit.Caret(parent)
	local caret = parent:CreateTexture(nil, "OVERLAY")
	caret:SetTexture(ARROW)
	caret:SetSize(10, 10)
	caret:SetVertexColor(unpack(C.tabText))
	function caret:SetOpen(open)
		self:SetRotation(open and -math.pi / 2 or 0)
	end
	return caret
end

-- ========= Text entry ======================================================
-- options: width, height, numeric, placeholder, maxLetters, justify,
-- onChange(text) for typing only, onNumber(n) for typing that reads as a
-- whole number (an emptied box is mid-edit, so nothing is called until a
-- number is typed), onDone(box) when it loses focus. Returns the edit box.
function Kit.Input(parent, options)
	local box = CreateFrame("EditBox", nil, parent)
	box:SetSize(options.width or 80, options.height or Theme.controlHeight)
	box:SetAutoFocus(false)
	box:SetFontObject(Kit.Font(Theme.fontSize[options.size or "normal"]))
	box:SetTextColor(unpack(C.white))
	box:SetTextInsets(6, options.rightInset or (options.clearable and 22) or 6, 0, 0)
	box:SetJustifyH(options.justify or "LEFT")
	if options.numeric then
		box:SetNumeric(true)
	end
	if options.maxLetters then
		box:SetMaxLetters(options.maxLetters)
	end
	Kit.Fill(box, C.input)
	box.border = Kit.Border(box, C.inputBorder)

	if options.placeholder then
		box.placeholder = Kit.Text(box, options.size or "normal", C.muted)
		box.placeholder:SetPoint("LEFT", 7, 0)
		box.placeholder:SetText(options.placeholder)
	end
	-- clearable: a small x at the right end, there while the box holds text.
	-- Pressing it empties the box, which counts as typing: onChange hears "".
	if options.clearable then
		local clear = CreateFrame("Button", nil, box)
		clear:SetSize(18, 18)
		clear:SetPoint("RIGHT", -3, 0)
		clear.label = Kit.Text(clear, options.size or "normal", C.muted, "CENTER")
		clear.label:SetAllPoints()
		clear.label:SetText("x")
		clear:SetScript("OnEnter", function(self)
			self.label:SetTextColor(unpack(C.text))
		end)
		clear:SetScript("OnLeave", function(self)
			self.label:SetTextColor(unpack(C.muted))
		end)
		clear:SetScript("OnClick", function()
			box:SetValue("")
			box:ClearFocus()
			if options.onChange then
				options.onChange("")
			end
		end)
		clear:Hide()
		box.clear = clear
	end
	local function UpdatePlaceholder()
		local empty = box:GetText() == ""
		if box.placeholder then
			box.placeholder:SetShown(empty)
		end
		if box.clear then
			box.clear:SetShown(not empty)
		end
	end

	box:SetScript("OnTextChanged", function(self, userInput)
		UpdatePlaceholder()
		if userInput and options.onChange then
			options.onChange(self:GetText())
		end
		local number = userInput and options.onNumber and tonumber(self:GetText())
		if number then
			options.onNumber(math.floor(number))
		end
	end)
	box:SetScript("OnEscapePressed", box.ClearFocus)
	box:SetScript("OnEnterPressed", box.ClearFocus)
	box:SetScript("OnEditFocusGained", function(self)
		self.border:SetColor(C.accent)
		self:HighlightText()
	end)
	box:SetScript("OnEditFocusLost", function(self)
		self.border:SetColor(C.inputBorder)
		self:HighlightText(0, 0)
		if options.onDone then
			options.onDone(self)
		end
	end)

	-- Sets the text without it counting as typing.
	function box:SetValue(text)
		self:SetText(text)
		UpdatePlaceholder()
	end
	return box
end

-- ========= Stepper =========================================================
-- A whole number in a box with up and down arrows beside it. The arrows and
-- the mouse wheel step it by one; it can also be typed. options: width,
-- limits() returning lowest and highest, onChange(number). Returns the frame
-- with :SetNumber(n), which leaves the box alone while it is being typed in.
function Kit.Stepper(parent, options)
	local height = options.height or Theme.controlHeight
	local arrowWidth = 14
	local stepper = CreateFrame("Frame", nil, parent)
	stepper:SetSize((options.width or 40) + arrowWidth + 2, height)

	local function Clamp(number)
		local low, high = options.limits()
		return math.max(low, math.min(high, math.floor(number)))
	end
	local function Change(number)
		number = Clamp(number)
		stepper.box:SetValue(tostring(number))
		options.onChange(number)
	end

	stepper.box = Kit.Input(stepper, {
		width = options.width or 40,
		height = height,
		numeric = true,
		maxLetters = options.maxLetters or 3,
		justify = "CENTER",
		onNumber = function(number)
			options.onChange(Clamp(number))
		end,
	})
	stepper.box:SetPoint("LEFT")

	-- Up on top, down below, each half the box's height.
	local function Arrow(step, rotation, point)
		local button = CreateFrame("Button", nil, stepper)
		button:SetSize(arrowWidth, math.floor(height / 2))
		button:SetPoint(point, stepper.box, point == "TOPLEFT" and "TOPRIGHT" or "BOTTOMRIGHT", 2, 0)
		Kit.Fill(button, C.input)
		button.arrow = button:CreateTexture(nil, "OVERLAY")
		button.arrow:SetTexture(ARROW)
		button.arrow:SetSize(8, 8)
		button.arrow:SetPoint("CENTER")
		button.arrow:SetRotation(rotation)
		button.arrow:SetVertexColor(unpack(C.tabText))
		button.step = step
		button:SetScript("OnClick", function()
			Change((tonumber(stepper.box:GetText()) or 0) + step)
		end)
		button:SetScript("OnEnter", function(self)
			self.arrow:SetVertexColor(unpack(C.accent))
		end)
		button:SetScript("OnLeave", function(self)
			self.arrow:SetVertexColor(unpack(C.tabText))
		end)
		return button
	end
	stepper.up = Arrow(1, math.pi / 2, "TOPLEFT")
	stepper.down = Arrow(-1, -math.pi / 2, "BOTTOMLEFT")

	stepper:EnableMouseWheel(true)
	stepper:SetScript("OnMouseWheel", function(_, delta)
		Change((tonumber(stepper.box:GetText()) or 0) + delta)
	end)

	function stepper:SetNumber(number)
		if not self.box:HasFocus() then
			self.box:SetValue(tostring(number))
		end
	end
	return stepper
end

-- A price as three boxes, gold, silver and copper, the way the game takes a
-- price. The mouse wheel over a box steps the price by one of that box's
-- coin, carrying into the next. options: compact, onChange(copper),
-- onEnter(). Returns the row with :SetAmount(copper) and :GetAmount().
function Kit.MoneyInput(parent, options)
	local compact = options.compact
	local height = compact and 24 or 28
	-- Each box is wide enough to show all its digits beside its letter: a
	-- box too narrow takes the second digit and shows only one.
	local parts = {
		{ id = "gold", letter = "g", unit = 10000, width = compact and 64 or 76, max = 7, color = C.gold },
		{ id = "silver", letter = "s", unit = 100, width = compact and 46 or 58, max = 2, color = Theme.Hex("#c7c7cf") },
		{ id = "copper", letter = "c", unit = 1, width = compact and 46 or 58, max = 2, color = Theme.Hex("#eda55f") },
	}
	local row = CreateFrame("Frame", nil, parent)
	row:SetHeight(height)
	local boxes = {}

	function row:GetAmount()
		local gold = tonumber(boxes.gold:GetText()) or 0
		local silver = tonumber(boxes.silver:GetText()) or 0
		local copper = tonumber(boxes.copper:GetText()) or 0
		return gold * 10000 + silver * 100 + copper
	end

	function row:SetAmount(amount)
		amount = math.max(0, math.floor(amount or 0))
		boxes.gold:SetValue(tostring(math.floor(amount / 10000)))
		boxes.silver:SetValue(tostring(math.floor(amount / 100) % 100))
		boxes.copper:SetValue(tostring(amount % 100))
	end

	local x = 0
	for index, part in ipairs(parts) do
		local box = Kit.Input(row, {
			width = part.width,
			height = height,
			numeric = true,
			maxLetters = part.max,
			justify = "RIGHT",
			rightInset = 18,
			size = compact and "normal" or "large",
			onChange = function()
				if options.onChange then
					options.onChange(row:GetAmount())
				end
			end,
		})
		box:SetPoint("LEFT", x, 0)
		local letter = Kit.Text(box, compact and "normal" or "large", part.color, "RIGHT")
		letter:SetPoint("RIGHT", -6, 0)
		letter:SetText(part.letter)
		boxes[part.id] = box
		x = x + part.width + (compact and 3 or 6)
		-- A resting 0 would take one of the box's few letters, so it steps
		-- aside while the box is typed in, and zeros in front are dropped.
		box:HookScript("OnEditFocusGained", function(self)
			if self:GetText() == "0" then
				self:SetValue("")
			end
		end)
		box:HookScript("OnEditFocusLost", function(self)
			if self:GetText() == "" then
				self:SetValue("0")
			end
		end)
		box:HookScript("OnTextChanged", function(self, userInput)
			local trimmed = userInput and self:GetText():match("^0+(%d+)$")
			if trimmed then
				self:SetValue(trimmed)
			end
		end)
		box:EnableMouseWheel(true)
		box:SetScript("OnMouseWheel", function(_, delta)
			row:SetAmount(row:GetAmount() + delta * part.unit)
			if options.onChange then
				options.onChange(row:GetAmount())
			end
		end)
		if options.onEnter then
			box:HookScript("OnEnterPressed", options.onEnter)
		end
		-- Tab moves to the next box, and wraps around.
		box:SetScript("OnTabPressed", function()
			boxes[parts[index % #parts + 1].id]:SetFocus()
		end)
	end
	row:SetWidth(x)
	row:SetAmount(0)
	return row
end

-- ========= Meter ===========================================================
-- A row of pips. :SetReading(reading) takes a reading from ns.Signals
-- (level.pips, level.tone). Returns the frame.
function Kit.Meter(parent, pips)
	local meter = CreateFrame("Frame", nil, parent)
	meter:SetSize(pips * 9 - 2, 11)
	meter.pips = {}
	for index = 1, pips do
		local pip = meter:CreateTexture(nil, "ARTWORK")
		pip:SetSize(7, 11)
		pip:SetPoint("LEFT", (index - 1) * 9, 0)
		meter.pips[index] = pip
	end
	function meter:SetReading(reading)
		local on = reading and reading.level.pips or 0
		local tone = reading and Theme.tone[reading.level.tone] or C.pipOff
		for index, pip in ipairs(self.pips) do
			pip:SetColorTexture(unpack(index <= on and tone or C.pipOff))
		end
	end
	meter:SetReading(nil)
	return meter
end

-- ========= Slider ==========================================================
-- options: width, onChange(value) for dragging only. Returns the slider with
-- :SetRange(max) (the minimum is always 1) and :SetShownValue(value).
function Kit.Slider(parent, options)
	local slider = CreateFrame("Slider", nil, parent)
	slider:SetOrientation("HORIZONTAL")
	slider:SetSize(options.width or 160, 16)
	slider:SetValueStep(1)
	slider:SetObeyStepOnDrag(true)
	slider:SetMinMaxValues(1, 1)
	slider:SetValue(1)

	local track = slider:CreateTexture(nil, "BACKGROUND")
	track:SetPoint("LEFT")
	track:SetPoint("RIGHT")
	track:SetHeight(4)
	track:SetColorTexture(unpack(C.inputBorder))
	slider:SetThumbTexture(WHITE)
	local thumb = slider:GetThumbTexture()
	thumb:SetSize(10, 16)
	thumb:SetVertexColor(unpack(C.accent))

	local settingValue = false
	slider:SetScript("OnValueChanged", function(self, value)
		if not settingValue and options.onChange then
			options.onChange(math.floor(value + 0.5))
		end
	end)

	function slider:SetRange(max)
		settingValue = true
		self:SetMinMaxValues(1, math.max(1, max))
		settingValue = false
		self:SetAlpha(max <= 1 and 0.4 or 1)
		self:EnableMouse(max > 1)
	end

	function slider:SetShownValue(value)
		settingValue = true
		self:SetValue(value)
		settingValue = false
	end
	return slider
end

-- ========= Scrolling =======================================================
-- A plain scrolling area for a column whose content can outgrow it. Build
-- into .content, then call :SetContentHeight(height).
-- options.bar: a thin bar down the right edge showing where the view is, in
-- this color, drawn only when there is more than fits.
function Kit.Scroll(parent, options)
	local scroll = CreateFrame("ScrollFrame", nil, parent)
	scroll.content = CreateFrame("Frame", nil, scroll)
	scroll.content:SetSize(1, 1)
	scroll:SetScrollChild(scroll.content)
	scroll:EnableMouseWheel(true)
	-- Where the view is, as a thumb on the right: its length is the share of
	-- the content in view, its place how far down the view is.
	local function PlaceBar()
		local bar = scroll.bar
		if not bar then
			return
		end
		local view, total = scroll:GetHeight() or 0, scroll.contentHeight or 0
		if total <= view or view <= 0 then
			return bar:Hide()
		end
		local length = math.max(16, math.floor(view * view / total))
		local offset = math.floor((view - length) * scroll:GetVerticalScroll() / (total - view) + 0.5)
		bar:SetHeight(length)
		bar:ClearAllPoints()
		bar:SetPoint("TOPRIGHT", scroll, "TOPRIGHT", 0, -offset)
		bar:Show()
	end
	if options and options.bar then
		scroll.bar = scroll:CreateTexture(nil, "OVERLAY")
		scroll.bar:SetColorTexture(unpack(options.bar))
		scroll.bar:SetWidth(3)
		scroll.bar:Hide()
	end

	scroll:SetScript("OnMouseWheel", function(self, delta)
		local range = math.max(0, (self.contentHeight or 0) - self:GetHeight())
		local next = math.min(range, math.max(0, self:GetVerticalScroll() - delta * 40))
		self:SetVerticalScroll(next)
		PlaceBar()
	end)
	scroll:SetScript("OnSizeChanged", function(self, width)
		self.content:SetWidth(width)
		PlaceBar()
	end)

	function scroll:SetContentHeight(height)
		self.contentHeight = height
		self.content:SetHeight(math.max(1, height))
		local range = math.max(0, height - self:GetHeight())
		if self:GetVerticalScroll() > range then
			self:SetVerticalScroll(range)
		end
		PlaceBar()
	end
	return scroll
end

-- ========= Sizer ===========================================================
-- A vertical separator that can be dragged left and right. Written once and
-- used wherever two things share a row: list columns, and the panels of a tab.
--
-- options:
--   get()       the current size of whatever this resizes
--   set(size)   called with each new size while dragging
--   direction   1 when dragging right makes it bigger, -1 for the opposite
--   min, max    how small and how big it may go
--   onDone()    called once when the drag ends
--   onDoubleClick()  called on a double click instead of a drag
-- Returns the frame. The caller places it and gives it a height.
function Kit.Sizer(parent, options)
	local sizer = CreateFrame("Frame", nil, parent)
	sizer:SetWidth(Theme.sizerWidth)
	sizer:SetFrameLevel(parent:GetFrameLevel() + 5)
	sizer:EnableMouse(true)
	local mark = sizer:CreateTexture(nil, "OVERLAY")
	mark:SetColorTexture(unpack(C.accent))
	mark:SetWidth(1)
	mark:SetPoint("TOP", 0, -3)
	mark:SetPoint("BOTTOM", 0, 3)
	mark:SetAlpha(Theme.sizerIdleAlpha)

	local startX, startSize
	local function Stop()
		if not startX then
			return
		end
		startX = nil
		sizer:SetScript("OnUpdate", nil)
		mark:SetAlpha(sizer:IsMouseOver() and Theme.sizerHoverAlpha or Theme.sizerIdleAlpha)
		if options.onDone then
			options.onDone()
		end
	end
	sizer:SetScript("OnEnter", function()
		mark:SetAlpha(Theme.sizerHoverAlpha)
	end)
	sizer:SetScript("OnLeave", function()
		if not startX then
			mark:SetAlpha(Theme.sizerIdleAlpha)
		end
	end)
	local lastDown = 0
	sizer:SetScript("OnMouseDown", function(self)
		local now = GetTime()
		if options.onDoubleClick and now - lastDown < 0.35 then
			lastDown = 0
			options.onDoubleClick()
			return
		end
		lastDown = now
		startX = GetCursorPosition() / self:GetEffectiveScale()
		startSize = options.get()
		local last = startSize
		self:SetScript("OnUpdate", function()
			if not IsMouseButtonDown("LeftButton") then
				return Stop()
			end
			local moved = GetCursorPosition() / self:GetEffectiveScale() - startX
			local wanted = math.floor(startSize + moved * (options.direction or 1) + 0.5)
			wanted = math.max(options.min, math.min(options.max, wanted))
			if wanted ~= last then
				last = wanted
				options.set(wanted)
			end
		end)
	end)
	sizer:SetScript("OnMouseUp", Stop)
	return sizer
end

-- Puts a sizer in the gap beside a panel, so the panel's width can be dragged.
-- The width is kept for the character under options.id.
--
-- options:
--   id        the name the width is saved under
--   edge      "RIGHT" or "LEFT": the side of the panel the sizer sits on
--   min, max  how narrow and how wide the panel may go
--   onChange  called when a drag ends, to redraw what depends on the width
function Kit.Split(panel, options)
	local saved = ns.charDb.panelWidths or {}
	ns.charDb.panelWidths = saved
	if saved[options.id] then
		panel:SetWidth(math.max(options.min, math.min(options.max, saved[options.id])))
	end
	local right = options.edge == "RIGHT"
	local sizer = Kit.Sizer(panel:GetParent(), {
		direction = right and 1 or -1,
		min = options.min,
		max = options.max,
		get = function()
			return panel:GetWidth()
		end,
		set = function(size)
			panel:SetWidth(size)
			saved[options.id] = size
		end,
		onDone = options.onChange,
	})
	local gap = Theme.pad
	sizer:SetWidth(gap)
	if right then
		sizer:SetPoint("TOPLEFT", panel, "TOPRIGHT")
		sizer:SetPoint("BOTTOMLEFT", panel, "BOTTOMRIGHT")
	else
		sizer:SetPoint("TOPRIGHT", panel, "TOPLEFT")
		sizer:SetPoint("BOTTOMRIGHT", panel, "BOTTOMLEFT")
	end
	return sizer
end

-- ========= Copy box ========================================================
-- Addons cannot write to the clipboard, so this is the usual way round it: a
-- box of selectable text, opened with everything already selected, so Ctrl+C
-- copies it. Covers its parent; Escape or Close puts it away.
-- Returns the frame with :Open(title, text).
function Kit.CopyBox(parent)
	local cover = CreateFrame("Frame", nil, parent)
	cover:SetAllPoints()
	cover:SetFrameLevel(parent:GetFrameLevel() + 50)
	cover:EnableMouse(true)
	Kit.Fill(cover, C.window)
	Kit.Border(cover, C.border)
	cover:Hide()

	local title = Kit.Text(cover, "normal", C.accent)
	title:SetPoint("TOPLEFT", 10, -9)
	local hint = Kit.Text(cover, "small", C.muted)
	hint:SetPoint("LEFT", title, "RIGHT", 12, 0)
	hint:SetText(ns.L.COPY_HINT)

	local scroll = Kit.Scroll(cover)
	scroll:SetPoint("TOPLEFT", 8, -32)
	scroll:SetPoint("BOTTOMRIGHT", -8, 8)
	Kit.Fill(scroll, C.input)

	local box = CreateFrame("EditBox", nil, scroll)
	box:SetMultiLine(true)
	box:SetAutoFocus(false)
	box:SetFontObject(Kit.Font(Theme.fontSize.small))
	box:SetTextColor(unpack(C.text))
	box:SetTextInsets(6, 6, 4, 4)
	box:SetMaxLetters(0)
	scroll:SetScrollChild(box)
	scroll:SetScript("OnSizeChanged", function(_, width)
		box:SetWidth(width)
	end)

	local function SelectAll()
		box:SetFocus()
		box:HighlightText()
	end
	local close = Kit.Button(cover, { text = ns.L.COPY_CLOSE, onClick = function()
		cover:Hide()
	end })
	close:SetPoint("TOPRIGHT", -8, -5)
	local again = Kit.Button(cover, { text = ns.L.COPY_SELECT, onClick = SelectAll })
	again:SetPoint("RIGHT", close, "LEFT", -5, 0)

	-- The text is for reading and copying. Typing puts it back as it was.
	local shown = ""
	box:SetScript("OnTextChanged", function(self, userInput)
		if userInput then
			self:SetText(shown)
			self:HighlightText()
		end
		scroll:SetContentHeight(self:GetHeight())
	end)
	box:SetScript("OnEscapePressed", function()
		cover:Hide()
	end)
	cover:SetScript("OnHide", function()
		box:ClearFocus()
	end)

	function cover:Open(heading, text)
		shown = text
		title:SetText(heading)
		box:SetWidth(scroll:GetWidth())
		box:SetText(text)
		scroll:SetVerticalScroll(0)
		self:Show()
		SelectAll()
	end
	return cover
end

-- ========= Coin drip =======================================================
-- A few gold coins dropping in a small box (ns.CoinDrip), moving only while
-- shown. Used where something is being fetched.
function Kit.CoinDrip(parent)
	local rule = ns.CoinDrip
	local drip = CreateFrame("Frame", nil, parent)
	drip:SetSize(rule.width, rule.height)
	drip:SetClipsChildren(true)
	drip.coins = {}
	for index = 1, rule.count do
		local coin = drip:CreateTexture(nil, "ARTWORK")
		coin:SetTexture(rule.icon)
		coin:SetSize(rule.size, rule.size)
		drip.coins[index] = coin
	end
	local function Place()
		local now = GetTime()
		for index, coin in ipairs(drip.coins) do
			local left, top, bright = ns.CoinMotion.At(rule, index, now)
			coin:ClearAllPoints()
			coin:SetPoint("TOPLEFT", drip, "TOPLEFT", left, -top)
			coin:SetAlpha(bright)
		end
	end
	drip:SetScript("OnUpdate", Place)
	Place()
	return drip
end

-- ========= List ============================================================
-- A table with a header and scrolling rows.
--
-- options:
--   reads       the kinds of data (of ns.DataEvents) the rows' text comes
--               from; a fit is kept while none of them changes. All, without
--   columns     { id, label, width | flex, align, sortable,
--                 fixed = true,                   the width cannot be dragged
--                 fit = true,                     as wide as its widest text
--                                                 (header or row), no wider
--                 hideEmpty = true,               hide when every row is blank
--                 live = true,                    its text changes without a data message (see
--                                                 ns.DataEvents), so whether it is blank is read each draw
--                 anyValue() -> boolean,          for a live column: whether any row has text, asked
--                                                 instead of reading every row
--                 labelColor,                     the header's color
--                 text(row) -> string,            what the cell says
--                 color(row) -> color | nil,      its text color
--                 icon(row) -> fileID | nil,      an icon before the text
--                                                 (centered when the column has
--                                                 no text and align = "CENTER")
--                 iconEdge(row) -> color | nil,   a 2px frame around it
--                 iconSize = number,              its size, the row's height less 7 unless given
--                 iconFaded(row) -> boolean,      gray and dim it
--                 headerTip = lines,              a tooltip on the heading
--                 meter(row) -> reading, pips,    draw a meter instead of text
--                 badge(row) -> string | nil,     draw a tinted badge instead
--                 badgeColor(row) -> color,       its color (green unless given)
--                 drip(row) -> boolean,           a coin drip in place of the text while true
--                                                 (something is being fetched for the row)
--                 priority = number,              when the list is too narrow for every column,
--                                                 the lowest steps aside first; none: always shown
--                 resizable = false,              no grip (fixed columns that do not fit their
--                                                 text are not resizable either)
--                 tip(row) -> lines | nil }       a tooltip while the mouse is over this
--                                                 column's cell, in place of the row's.
--                                                 Or { link, lines, compare = { link, lines } }:
--                                                 that item's tooltip with the lines under
--                                                 it, and a second item beside it
--   rowHeight, empty (text when there are no rows), gap (between columns, 8)
--   onClick(row), isSelected(row), tip(row) -> lines, link(row) -> item link
--   menu(row) -> entries for Kit.Menu, opened by a right click on the row
--   onSort(columnId)
-- Returns the frame with :SetRows(rows, keepScroll) and :SetSort(id, descending).
function Kit.List(parent, options)
	local list = Kit.Panel(parent)
	local columns = options.columns
	local rowHeight = options.rowHeight or Theme.rowHeight
	local scrollWidth = 12
	local sort = {}

	local header = CreateFrame("Frame", nil, list)
	header:SetPoint("TOPLEFT", 1, -1)
	header:SetPoint("TOPRIGHT", -1, -1)
	header:SetHeight(Theme.headerHeight)
	Kit.Fill(header, C.panel2)

	local scrollBox = CreateFrame("Frame", nil, list, "WowScrollBoxList")
	scrollBox:SetPoint("TOPLEFT", 1, -(Theme.headerHeight + 1))
	scrollBox:SetPoint("BOTTOMRIGHT", -(scrollWidth + 4), 1)
	local scrollBar = CreateFrame("EventFrame", nil, list, "MinimalScrollBar")
	scrollBar:SetPoint("TOPLEFT", scrollBox, "TOPRIGHT", 3, -2)
	scrollBar:SetPoint("BOTTOMLEFT", scrollBox, "BOTTOMRIGHT", 3, 2)

	local empty = Kit.Text(list, "normal", C.muted, "CENTER")
	empty:SetPoint("TOP", scrollBox, "TOP", 0, -30)
	empty:SetText(options.empty or "")

	-- Widths the player set, by column id (pinned by a drag or a double
	-- click). A list with an id keeps them for the character; one without
	-- keeps them until the next reload. Widths kept by the earlier way of
	-- sizing meant something else, so they are dropped once.
	local pinned = {}
	if options.id and ns.charDb then
		local saved = ns.charDb.columnWidths or {}
		if ns.charDb.columnLayout ~= ns.ColumnLayoutVersion then
			saved = {}
			ns.charDb.columnLayout = ns.ColumnLayoutVersion
		end
		ns.charDb.columnWidths = saved
		saved[options.id] = saved[options.id] or {}
		pinned = saved[options.id]
	end
	local fitted, hidden = {}, {} -- worked out from the rows last set
	local squeezed = {} -- columns that left the row for lack of room
	local function Out(column)
		return hidden[column.id] or squeezed[column.id]
	end
	-- A column can be resized unless it is a fixed one that does not fit its
	-- text (an icon column, say).
	local function Resizable(column)
		return column.resizable ~= false and not (column.fixed and not column.fit)
	end

	-- Fit the rendered text, including money colors and the smaller badge font.
	-- Reserve either sort marker so changing direction does not move a column.
	local measure = Kit.Text(list, "normal", C.text)
	measure:Hide()
	local badgeMeasure = Kit.Text(list, "small", C.good)
	badgeMeasure:Hide()
	-- Measuring every row's text is the slow part of drawing a long list, so a
	-- fit is kept and only redone as far as it must be, while the data the
	-- list reads (options.reads, kinds of ns.DataEvents; all kinds without)
	-- holds: see ui\list-fit.lua for the plan. A live column (its text
	-- changes without a data message) has its emptiness read every time.
	-- :Refit() measures everything again.
	local fitState -- what ns.ListFit.Remember kept from the last fit
	local function Fit(rows)
		local version = ns.VersionOf(options.reads)
		local plan, unseen = ns.ListFit.Plan(fitState, rows, version, ns.ListFitRule)
		local valid = plan ~= "all" -- adding to the kept fit, not starting again
		local fresh = plan == "all" and rows or unseen -- the rows to measure, nil for none
		fitState = ns.ListFit.Remember(fitState, plan, rows, version, unseen)

		local measured, badgeMeasured = {}, {}
		local function TextWidth(text, badge)
			text = tostring(text or "")
			local cache = badge and badgeMeasured or measured
			if not cache[text] then
				local font = badge and badgeMeasure or measure
				font:SetText(text)
				cache[text] = math.ceil(font:GetStringWidth() or 0)
			end
			return cache[text]
		end
		for _, column in ipairs(columns) do
			if fresh and (column.fit or column.hideEmpty) then
				local widest, hasValue
				if valid then
					-- Adding to the kept fit.
					widest, hasValue = fitted[column.id] or 0, not hidden[column.id]
				else
					local label = column.label or ""
					widest, hasValue = TextWidth(label) + 2, false
					if column.sortable ~= false then
						widest = math.max(widest, TextWidth("v  " .. label) + 2, TextWidth("^  " .. label) + 2)
					end
				end
				for _, row in ipairs(fresh) do
					local text = column.text and column.text(row)
					local badge = column.badge and column.badge(row)
					if text ~= nil and text ~= "" then
						hasValue = true
						widest = math.max(widest, TextWidth(text) + 2)
					end
					if badge ~= nil and badge ~= "" then
						hasValue = true
						widest = math.max(widest, TextWidth(badge, true) + 8)
					end
					-- A column of icons alone is blank when no row has one.
					if not hasValue and column.icon and not column.text and column.icon(row) ~= nil then
						hasValue = true
					end
				end
				fitted[column.id] = column.fit and widest or nil
				hidden[column.id] = column.hideEmpty and not hasValue
			end
			if column.live and column.hideEmpty then
				local hasValue = false
				if column.anyValue then
					hasValue = column.anyValue()
				else
					for _, row in ipairs(rows) do
						local text = column.text and column.text(row)
						if text ~= nil and text ~= "" then
							hasValue = true
							break
						end
					end
				end
				hidden[column.id] = not hasValue
			end
		end
	end

	-- Where each column sits, worked out from the list's width by the column
	-- layout (ui\column-layout.lua) from what each column is:
	--   flex      grows into the room left (the name column)
	--   fit       as wide as its text, and keeps it
	--   fixed     its width, not resizable (unless it fits its text)
	--   others    their width, shrinking when short
	-- A width the player set replaces all that: it stays as set, and gives
	-- way only when the others cannot.
	local left, width = {}, {}
	local specs = {}
	local function Spec(column)
		local spec = { hidden = hidden[column.id] == true, priority = column.priority }
		local set = Resizable(column) and pinned[column.id]
		if not Resizable(column) then
			local fixed = column.fit and fitted[column.id] or column.width or 0
			spec.basis, spec.min, spec.max, spec.fixed = fixed, fixed, fixed, true
		elseif set then
			spec.basis, spec.min, spec.shrink, spec.shrinkLast = set, Theme.columnMin, 1, true
		elseif column.flex then
			spec.basis = column.width or Theme.flexMin
			spec.min = column.min or Theme.flexMin
			spec.grow, spec.shrink = column.grow or 1, 1
		elseif column.fit then
			local fits = fitted[column.id] or column.width or 0
			spec.basis, spec.min = fits, fits
		else
			spec.basis = column.width or 0
			spec.min, spec.max, spec.shrink = column.min or Theme.columnMin, column.max or Theme.columnMax, 1
		end
		return spec
	end
	local function Specs()
		for index, column in ipairs(columns) do
			specs[index] = Spec(column)
		end
		return specs
	end
	local function Layout()
		local gap = options.gap or 8
		local widths, dropped = ns.ColumnLayout.Solve(Specs(), scrollBox:GetWidth() or 0, gap)
		local x = gap
		for index, column in ipairs(columns) do
			squeezed[column.id] = dropped[index] or nil
			left[index] = x
			width[index] = widths[index]
			if widths[index] > 0 then
				x = x + widths[index] + gap
			end
		end
	end

	local headers, grips = {}, {}
	local PaintHeaders, Repaint
	local shownRows = {} -- the rows last set, for fitting a column to its text

	-- The width a column's text needs: its heading (with room for the sort
	-- marker) and every row's text, plus its icon. Measured when asked (a
	-- grip is pressed or double clicked), kept until the rows or data change.
	local needs, needsKey = {}, nil
	local function TextNeeds(index)
		local key = tostring(shownRows) .. ":" .. tostring(ns.VersionOf(options.reads))
		if key ~= needsKey then
			needs, needsKey = {}, key
		end
		if needs[index] then
			return needs[index]
		end
		local column = columns[index]
		local widest = 0
		local function Measure(text)
			measure:SetText(tostring(text or ""))
			widest = math.max(widest, math.ceil(measure:GetStringWidth() or 0))
		end
		Measure("v  " .. (column.label or ""))
		local seen = {}
		for _, row in ipairs(shownRows) do
			local text = column.text and column.text(row)
			if text and text ~= "" and not seen[text] then
				seen[text] = true
				Measure(text)
			end
		end
		if column.icon then
			widest = widest + rowHeight - 1
		end
		needs[index] = widest + 4
		return needs[index]
	end

	-- A grip on each line between two columns. Dragging it moves that line
	-- and no other: the column on its left takes the change, and the one on
	-- its right gives it (the stretchy column when it is on that side), so
	-- the line follows the mouse (ns.ColumnLayout.MoveEdge). Near the width
	-- its text needs, the left column snaps to it; a double click sizes it to
	-- its text. A right click on any heading puts every width back.
	-- Sets the widths a move gives. Every other column keeps the width it had
	-- when the move began (`from`), so only the two at the line change; the
	-- stretchy column stays stretchy unless it was one of them.
	local function Pin(set, from)
		if not set then
			return
		end
		for index, column in ipairs(columns) do
			local spec = specs[index]
			if from[index] and from[index] > 0 and Resizable(column) and not ((spec.grow or 0) > 0) then
				pinned[column.id] = pinned[column.id] or from[index]
			end
		end
		for index, size in pairs(set) do
			pinned[columns[index].id] = size
		end
		Repaint()
	end
	local function BuildGrip(index)
		local start, fits -- the widths when the grip was pressed, and the text's
		local grip = Kit.Sizer(header, {
			min = -4000,
			max = 4000,
			get = function()
				start = {}
				for at = 1, #columns do
					start[at] = width[at]
				end
				fits = TextNeeds(index)
				return 0 -- the drag is measured as a change from here
			end,
			set = function(moved)
				Pin((ns.ColumnLayout.MoveEdge(specs, start, index, moved, fits, Theme.columnSnap)), start)
			end,
			onDoubleClick = function()
				local now = {}
				for at = 1, #columns do
					now[at] = width[at]
				end
				local set = ns.ColumnLayout.MoveEdge(specs, now, index, TextNeeds(index) - now[index])
				Pin(set, now)
			end,
		})
		grip:SetHeight(Theme.headerHeight)
		Kit.Tip(grip, { ns.L.LIST_GRIP, ns.L.LIST_GRIP_TIP })
		return grip
	end

	-- Every width back to how the list was made.
	local function ResetWidths()
		for id in pairs(pinned) do
			pinned[id] = nil
		end
		Repaint()
	end

	function PaintHeaders()
		-- A grip after every column in the row but the last.
		local lastInRow = 0
		for index, column in ipairs(columns) do
			if not Out(column) then
				lastInRow = index
			end
		end
		for index = 1, #columns do
			if grips[index] == nil then
				grips[index] = BuildGrip(index) or false
			end
			local grip = grips[index]
			if grip then
				grip:SetShown(not Out(columns[index]) and index < lastInRow)
				grip:ClearAllPoints()
				grip:SetPoint("LEFT", left[index] + width[index] + (options.gap or 8) / 2 - Theme.sizerWidth / 2, 0)
			end
		end
		for index, column in ipairs(columns) do
			local cell = headers[index]
			if not cell then
				cell = CreateFrame("Button", nil, header)
				cell:SetHeight(Theme.headerHeight)
				cell.label = Kit.Text(cell, "normal", C.accent, column.align)
				cell.label:SetAllPoints()
				-- A sortable heading lights up under the mouse, so it reads as a button.
				if column.sortable ~= false and options.onSort then
					local glow = cell:CreateTexture(nil, "HIGHLIGHT")
					glow:SetColorTexture(C.accent[1], C.accent[2], C.accent[3], 0.12)
					glow:SetPoint("TOPLEFT", -3, 0)
					glow:SetPoint("BOTTOMRIGHT", 3, 0)
				end
				cell:RegisterForClicks("LeftButtonUp", "RightButtonUp")
				cell:SetScript("OnClick", function(_, button)
					if button == "RightButton" then
						return ResetWidths() -- every width back as it was made
					end
					if column.sortable ~= false and options.onSort then
						options.onSort(column.id)
					end
				end)
				if column.headerTip then
					Kit.Tip(cell, column.headerTip)
				end
				headers[index] = cell
			end
			cell:SetShown(not Out(column))
			cell:ClearAllPoints()
			cell:SetPoint("LEFT", left[index], 0)
			cell:SetWidth(width[index])
			local arrow = ""
			if sort.id == column.id then
				arrow = sort.descending and "v  " or "^  "
			end
			cell.label:SetTextColor(unpack(column.labelColor or C.accent))
			-- Put the marker before the heading, keeping its right edge aligned
			-- with the values underneath in number columns.
			cell.label:SetText(arrow .. (column.label or ""))
		end
	end

	-- The game's second tooltip, the one it compares gear in.
	local function HideTips()
		GameTooltip:Hide()
		if ShoppingTooltip1 then
			ShoppingTooltip1:Hide()
		end
	end
	local function AddLines(tooltip, lines)
		for _, line in ipairs(lines or {}) do
			tooltip:AddLine(line, 0.95, 0.91, 0.84, true)
		end
	end
	-- An item's own tooltip with lines under it, and another item beside it
	-- when tip.compare names one. False when the game cannot show the item.
	local function ShowItemTip(owner, tip)
		GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
		if not pcall(GameTooltip.SetHyperlink, GameTooltip, tip.link) then
			return false
		end
		AddLines(GameTooltip, tip.lines)
		GameTooltip:Show()
		local other, beside = tip.compare, ShoppingTooltip1
		if other and beside then
			beside:SetOwner(GameTooltip, "ANCHOR_NONE")
			beside:ClearAllPoints()
			beside:SetPoint("TOPLEFT", GameTooltip, "TOPRIGHT", 0, 0)
			if pcall(beside.SetHyperlink, beside, other.link) then
				AddLines(beside, other.lines)
				beside:Show()
			end
		end
		return true
	end

	local function BuildRow(row)
		row.hover = Kit.Fill(row, C.rowHover, "BACKGROUND")
		row.hover:Hide()
		row.selected = Kit.Fill(row, C.rowSelected, "BACKGROUND")
		row.selected:Hide()
		row.line = Kit.Rule(row)
		row.line:SetPoint("BOTTOMLEFT")
		row.line:SetPoint("BOTTOMRIGHT")
		row.cells = {}
		row:EnableMouse(true)
		-- The column under the mouse, when it has a tip of its own.
		local function TipColumn(self)
			local cursor = GetCursorPosition() / (self:GetEffectiveScale() or 1) - (self:GetLeft() or 0)
			for index, column in ipairs(columns) do
				if column.tip and left[index] and cursor >= left[index] and cursor < left[index] + (width[index] or 0) then
					return column
				end
			end
		end
		local function ShowTip(self, column)
			HideTips()
			local lines = column and column.tip(self.data)
			if lines and lines.link then
				if ShowItemTip(self, lines) then
					return
				end
				lines = nil
			end
			if lines then
				GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
				GameTooltip:SetText(lines[1], 1, 0.82, 0)
				for index = 2, #lines do
					GameTooltip:AddLine(lines[index], 0.95, 0.91, 0.84, true)
				end
				GameTooltip:Show()
				return
			end
			local link = options.link and options.link(self.data)
			lines = options.tip and options.tip(self.data)
			if link or lines then
				GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
				if not (link and pcall(GameTooltip.SetHyperlink, GameTooltip, link)) and lines then
					GameTooltip:SetText(lines[1], 1, 0.82, 0)
					for index = 2, #lines do
						GameTooltip:AddLine(lines[index], 0.95, 0.91, 0.84, true)
					end
				end
				GameTooltip:Show()
			end
		end
		local hasColumnTips = false
		for _, column in ipairs(columns) do
			hasColumnTips = hasColumnTips or column.tip ~= nil
		end
		row:SetScript("OnEnter", function(self)
			self.hover:Show()
			self.tipColumn = hasColumnTips and TipColumn(self) or nil
			ShowTip(self, self.tipColumn)
			if hasColumnTips then
				-- Moving between columns changes the tip.
				self:SetScript("OnUpdate", function()
					local column = TipColumn(self)
					if column ~= self.tipColumn then
						self.tipColumn = column
						ShowTip(self, column)
					end
				end)
			end
		end)
		row:SetScript("OnLeave", function(self)
			self.hover:Hide()
			self:SetScript("OnUpdate", nil)
			HideTips()
		end)
		row:SetScript("OnMouseUp", function(self, button)
			if button == "RightButton" and options.menu then
				Kit.Menu(options.menu(self.data))
				return
			end
			if options.onClick then
				options.onClick(self.data)
			end
		end)
		row.built = true
	end

	local function BuildCell(row, column)
		local cell = { text = Kit.Text(row, "normal", C.text, column.align) }
		if column.icon then
			cell.icon = Kit.Icon(row, column.iconSize or rowHeight - 7, column.iconEdge and 2 or 1)
		end
		if column.drip then
			cell.drip = Kit.CoinDrip(row)
			cell.drip:Hide()
		end
		if column.meter then
			cell.meter = Kit.Meter(row, column.pips or 5)
		end
		if column.badge then
			cell.badge = CreateFrame("Frame", nil, row)
			cell.badge:SetHeight(15)
			cell.badgeFill = Kit.Fill(cell.badge, C.dealBadge)
			cell.badgeText = Kit.Text(cell.badge, "small", C.good, "CENTER")
			cell.badgeText:SetAllPoints()
		end
		return cell
	end

	local function PaintRow(row, data)
		if not row.built then
			BuildRow(row)
		end
		row.data = data
		row.selected:SetShown(options.isSelected ~= nil and options.isSelected(data) == true)
		for index, column in ipairs(columns) do
			local cell = row.cells[index]
			if not cell then
				cell = BuildCell(row, column)
				row.cells[index] = cell
			end
			local x, w = left[index], width[index]
			local visible = not Out(column)
			cell.text:SetShown(visible)
			if cell.icon then
				cell.icon:ClearAllPoints()
				-- An icon-only column (no text) centers its icon under the heading.
				if not column.text and column.align == "CENTER" then
					cell.icon:SetPoint("CENTER", row, "LEFT", x + w / 2, 0)
				else
					cell.icon:SetPoint("LEFT", x, 0)
				end
				-- No icon, no box: an empty square looks like something to click.
				local art = column.icon(data)
				cell.icon:SetIcon(art)
				if column.iconEdge then
					cell.icon:SetEdge(column.iconEdge(data))
				end
				if column.iconFaded then
					cell.icon:SetFaded(column.iconFaded(data) == true)
				end
				cell.icon:SetShown(visible and art ~= nil)
				x = x + rowHeight - 1
				w = w - (rowHeight - 1)
			end
			cell.text:ClearAllPoints()
			cell.text:SetPoint("LEFT", x, 0)
			cell.text:SetWidth(math.max(1, w))
			cell.text:SetText(column.text and column.text(data) or "")
			if cell.drip then
				-- Being fetched: coins drop where the text would be.
				local dripping = visible and column.drip(data) == true
				cell.drip:SetShown(dripping)
				if dripping then
					cell.drip:ClearAllPoints()
					cell.drip:SetPoint("CENTER", row, "LEFT", x + w / 2, 0)
					cell.text:SetText("")
				end
			end
			cell.text:SetTextColor(unpack(column.color and column.color(data) or C.text))
			if cell.meter then
				cell.meter:SetShown(visible)
				cell.meter:ClearAllPoints()
				cell.meter:SetPoint("LEFT", x, 0)
				cell.meter:SetReading(column.meter(data))
			end
			if cell.badge then
				local label = column.badge(data)
				cell.badge:SetShown(visible and label ~= nil)
				if label then
					cell.badge:ClearAllPoints()
					cell.badge:SetPoint("RIGHT", row, "LEFT", x + w, 0)
					cell.badge:SetWidth(w - 4)
					cell.badgeText:SetText(label)
					if column.badgeColor then
						local color = column.badgeColor(data) or C.good
						cell.badgeText:SetTextColor(color[1], color[2], color[3])
						cell.badgeFill:SetColorTexture(color[1], color[2], color[3], 0.18)
					end
				end
			end
		end
	end

	-- Lays the columns out again and redraws what is on screen.
	function Repaint()
		Layout()
		PaintHeaders()
		pcall(scrollBox.ForEachFrame, scrollBox, function(row)
			if row.data then
				PaintRow(row, row.data)
			end
		end)
	end

	-- The window can be resized, and the stretchy column follows.
	local lastWidth
	list:SetScript("OnSizeChanged", function(_, newWidth)
		if left[1] and newWidth ~= lastWidth then
			lastWidth = newWidth
			Repaint()
		end
	end)

	local view = CreateScrollBoxListLinearView()
	view:SetElementExtent(rowHeight)
	view:SetElementInitializer("Frame", PaintRow)
	ScrollUtil.InitScrollBoxListWithScrollBar(scrollBox, scrollBar, view)

	function list:Refit()
		fitState = nil
	end

	function list:SetRows(rows, keepScroll)
		shownRows = rows
		Fit(rows)
		Layout()
		PaintHeaders()
		scrollBox:SetDataProvider(CreateDataProvider(rows), keepScroll and ScrollBoxConstants.RetainScrollPosition or nil)
		empty:SetShown(#rows == 0)
	end

	function list:SetSort(id, descending)
		sort.id, sort.descending = id, descending
	end

	function list:SetEmptyText(text)
		empty:SetText(text)
	end
	return list
end

-- Sorts rows in place by a value function. Empty values always go last.
-- Each row's value is read once, not on every comparison: a sort of 20,000
-- rows compares them some 300,000 times. Rows with the same value keep no
-- particular order, as before.
function Kit.SortRows(rows, read, descending)
	local values = {}
	local MISSING = values -- stands in for a missing value; no row value is this table
	for _, row in ipairs(rows) do
		local value = read(row)
		if value == nil then
			value = MISSING
		end
		values[row] = value
	end
	table.sort(rows, function(a, b)
		local x, y = values[a], values[b]
		if x == MISSING or y == MISSING then
			return y == MISSING and x ~= MISSING
		end
		if type(x) ~= type(y) then
			x, y = tostring(x), tostring(y)
		end
		if descending then
			return x > y
		end
		return x < y
	end)
end

-- A quality's text color, from the game's own table.
function Kit.QualityColor(quality)
	local color = quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
	if color and color.r then
		return { color.r, color.g, color.b, 1 }
	end
	return C.text
end

-- ========= Layout helpers ==================================================
-- A label on the left and a value on the right, on one line.
function Kit.Pair(parent, size, leftColor)
	local pair = CreateFrame("Frame", nil, parent)
	pair:SetHeight(18)
	pair.left = Kit.Text(pair, size or "normal", leftColor or C.muted)
	pair.left:SetPoint("LEFT")
	pair.right = Kit.Text(pair, size or "normal", C.text, "RIGHT")
	pair.right:SetPoint("RIGHT")
	function pair:Set(left, right)
		self.left:SetText(left or "")
		self.right:SetText(right or "")
	end
	return pair
end

-- A paragraph that wraps to its width. :SetBody(text) returns its height.
function Kit.Note(parent, size, color, justify)
	local note = CreateFrame("Frame", nil, parent)
	note.text = Kit.Text(note, size or "small", color or C.muted, justify)
	note.text:SetWordWrap(true)
	note.text:SetPoint("TOPLEFT")
	note.text:SetPoint("TOPRIGHT")
	-- Remember the width asked for: until the frame has been laid out the game
	-- can report a width of zero, which would wrap the text one letter a line.
	local setWidth = note.SetWidth
	function note:SetWidth(width)
		self.wrapWidth = width
		setWidth(self, width)
	end
	function note:SetBody(text, tint)
		local width = self:GetWidth()
		if not width or width < 20 then
			width = self.wrapWidth or 200
		end
		self.text:SetWidth(width)
		self.text:SetText(text or "")
		self.text:SetTextColor(unpack(tint or color or C.muted))
		local height = math.max(12, math.ceil(self.text:GetStringHeight() or 12))
		self:SetHeight(height)
		return height
	end
	return note
end

-- Stacks frames down a column. :Paint(draw, ...) calls draw(...), which
-- calls :Add(frame, gap) for each frame that should show this time; frames
-- not added are hidden afterwards. A frame that stays is never hidden, even
-- for a moment, since hiding an edit box takes its keyboard focus and the
-- next key typed would go to the game.
function Kit.Stack(parent, inset)
	local stack = { y = inset or 8, known = {} }
	function stack:Paint(draw, ...)
		self.y = inset or 8
		local added, outer = {}, self.added
		self.added = added
		draw(...)
		self.added = outer
		if outer then
			-- Drawn again from inside a draw: the outer draw finishes the job.
			for frame in pairs(added) do
				outer[frame] = true
			end
			return
		end
		for frame in pairs(self.known) do
			if not added[frame] then
				frame:Hide()
			end
		end
	end
	function stack:Add(frame, gap, indent)
		self.known[frame] = true
		if self.added then
			self.added[frame] = true
		end
		self.y = self.y + (gap or 0)
		frame:ClearAllPoints()
		frame:SetPoint("TOPLEFT", parent, "TOPLEFT", (inset or 8) + (indent or 0), -self.y)
		frame:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -(inset or 8), -self.y)
		frame:Show()
		self.y = self.y + frame:GetHeight()
		return frame
	end
	return stack
end
