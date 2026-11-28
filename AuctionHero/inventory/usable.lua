-- Usable: whether this character can use an item for sale. The Buy tab's
-- "Use" toggle, and what "Picks" leaves out.
--
-- The answer is the character's, so it is worked out from the character each
-- time it is asked: the item's required level against theirs, and for gear,
-- what their class wears and wields (data\gear.lua). Anything else passes on
-- its level alone; a recipe's profession is not told here.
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
local ARMOR, WEAPON = 4, 2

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

-- who: { class, level }.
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
	end
	return true
end

-- A test for the character as they stand now: build one per pass over the
-- list.
function Usable:Test()
	local _, class = UnitClass("player")
	local who = { class = class, level = UnitLevel("player") or 1 }
	return function(item)
		return Usable.For(item, who)
	end
end
