-- Usable: whether this character can use an item for sale. The Buy tab's
-- "Use" toggle, and what "Picks" leaves out.
--
-- The answer is the character's, so it is worked out from the character each
-- time it is asked: the item's required level against theirs, and for gear,
-- what their class wears and wields (data\gear.lua). A recipe passes when
-- the character can learn it now: the game's own tooltip for the item says
-- "Already known" of one they know, and turns the skill it asks for red when
-- they lack the profession or the skill. That is the game's answer for this
-- character as they stand, so nothing is guessed and nothing kept from an
-- earlier look. Anything else passes on its level alone.
--
-- Nothing is read from the scan. The game does say, while a scan is read,
-- whether the item is usable, but that is for the character scanning, and a
-- scan is shared by every character on the account.
--
-- For is the rule and calls nothing of the game's (tests/unit/usable.lua).
local _, ns = ...

local Usable = {}
ns.Usable = Usable

local REQUIRED_LEVEL = "REQ_LEVEL_ABBR"
local ARMOR, WEAPON, RECIPE = 4, 2, 9

-- Weapon kinds some class has to learn. A kind none is listed with (a
-- fishing pole) is anyone's.
local learned
local function Learned(kind)
	if not learned then
		learned = {}
		for _, kinds in pairs(ns.GearWeapons) do
			for id in pairs(kinds) do
				learned[id] = true
			end
		end
	end
	return learned[kind] == true
end

-- who: { class, level, recipe }.
--   recipe  function(item) -> what the game says of a recipe item for this
--           character: "known", "cannot" (they lack the profession or the
--           skill), "can", or nil while it has no answer
function Usable.For(item, who)
	local required = item.levelType == REQUIRED_LEVEL and item.level or 0
	if required > who.level then
		return false
	end
	if item.classID == ARMOR then
		local from = (ns.GearArmor[who.class] or {})[item.subClassID]
		return from ~= nil and from <= who.level
	elseif item.classID == WEAPON and Learned(item.subClassID) then
		return (ns.GearWeapons[who.class] or {})[item.subClassID] == true
	elseif item.classID == RECIPE then
		local says = who.recipe and who.recipe(item)
		return says ~= "known" and says ~= "cannot"
	end
	return true
end

-- What the lines of a recipe item's tooltip say of the character looking:
-- "known", "cannot" or "can". lines: { { text, red } }. knownText is the
-- game's "Already known"; skillPattern matches its "Requires Cooking (100)".
-- Only a skill line counts when red: the thing the recipe makes has lines of
-- its own (its level), and those say nothing about learning the recipe.
function Usable.Verdict(lines, knownText, skillPattern)
	local cannot = false
	for _, line in ipairs(lines) do
		if line.text == knownText then
			return "known"
		elseif line.red and line.text:find(skillPattern) then
			cannot = true
		end
	end
	return cannot and "cannot" or "can"
end

-- The game's "Requires %s (%d)" as a pattern.
local function SkillPattern()
	return (ITEM_MIN_SKILL or "Requires %s (%d)"):gsub("[%(%)%.%+%-%*%?%[%]%^%$]", "%%%0"):gsub("%%%d?%$?s", ".+"):gsub("%%%d?%$?d", "%%d+")
end

-- What the game's tooltip says of a recipe item, kept until the character
-- learns something or gains skill. Nil while the game has no tooltip for it.
local said = {}
local skillPattern
local function Recipe(item)
	local itemID = item.itemID
	if not itemID then
		return nil
	elseif said[itemID] then
		return said[itemID]
	end
	if not (C_TooltipInfo and C_TooltipInfo.GetItemByID) then
		return nil
	end
	local ok, tip = pcall(C_TooltipInfo.GetItemByID, itemID)
	if not ok or type(tip) ~= "table" or type(tip.lines) ~= "table" or #tip.lines < 2 then
		return nil
	end
	local lines = {}
	for _, line in ipairs(tip.lines) do
		if type(line.leftText) == "string" then
			local color = line.leftColor
			local red = color ~= nil and (color.r or 0) > 0.9 and (color.g or 1) < 0.3 and (color.b or 1) < 0.3
			lines[#lines + 1] = { text = line.leftText, red = red }
		end
	end
	skillPattern = skillPattern or SkillPattern()
	said[itemID] = Usable.Verdict(lines, ITEM_SPELL_KNOWN or "Already known", skillPattern)
	return said[itemID]
end

-- What was said holds until the character changes.
local watcher = CreateFrame and CreateFrame("Frame")
if watcher then
	for _, event in ipairs({ "NEW_RECIPE_LEARNED", "SKILL_LINES_CHANGED", "CHAT_MSG_SKILL", "TRADE_SKILL_LIST_UPDATE", "PLAYER_LEVEL_UP" }) do
		pcall(watcher.RegisterEvent, watcher, event)
	end
	watcher:SetScript("OnEvent", function()
		said = {}
	end)
end

-- A test for the character as they stand now: build one per pass over the
-- list.
function Usable:Test()
	local _, class = UnitClass("player")
	local who = { class = class, level = UnitLevel("player") or 1, recipe = Recipe }
	return function(item)
		return Usable.For(item, who)
	end
end
