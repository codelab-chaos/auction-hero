-- loads: locales/en-us.lua, data/gear.lua, inventory/usable.lua
-- Usable: worked out from the character, never from what a scan kept.
local For = NS.Usable.For
local REQ = "REQ_LEVEL_ABBR"
local bow = { classID = 2, subClassID = 2, level = 11, levelType = REQ, usable = false }
local hunter = { class = "HUNTER", level = 21 }
local mage = { class = "MAGE", level = 14 }

check("a hunter wields a bow, whatever the scan kept", For(bow, hunter), true)
check("a mage does not", For(bow, mage), false)
check("nor a hunter under its level", For(bow, { class = "HUNTER", level = 10 }), false)
check("mail waits for 40", For({ classID = 4, subClassID = 3, level = 20, levelType = REQ }, hunter), false)
check("and is worn from 40", For({ classID = 4, subClassID = 3, level = 20, levelType = REQ }, { class = "HUNTER", level = 40 }), true)
check("a shield is not a hunter's", For({ classID = 4, subClassID = 6 }, hunter), false)
check("a cloak is anyone's", For({ classID = 4, subClassID = 1 }, hunter), true)
check("a fishing pole is anyone's", For({ classID = 2, subClassID = 20 }, mage), true)
check("anything else passes on its level", For({ classID = 0, level = 15, levelType = REQ }, hunter), true)
check("and fails on it", For({ classID = 0, level = 25, levelType = REQ, usable = true }, hunter), false)
check("an item level is no required level", For({ classID = 7, level = 45, levelType = "ITEM_LEVEL_ABBR" }, mage), true)

-- Recipes: what is left with Use on is what can be learned now, as the
-- game's own tooltip says it for the character looking.
local says = { [1] = "known", [2] = "cannot", [3] = "can" }
local cook = { class = "MAGE", level = 30, recipe = function(item) return says[item.itemID] end }
local function recipe(itemID)
	return { classID = 9, subClassID = 5, itemID = itemID }
end
check("a recipe already known is not one to buy", For(recipe(1), cook), false)
check("nor one they lack the skill for", For(recipe(2), cook), false)
check("one they can learn is", For(recipe(3), cook), true)
check("one the game has no answer for yet shows", For(recipe(4), cook), true)
check("its level still counts", For({ classID = 9, itemID = 3, level = 40, levelType = REQ }, cook), false)

-- Reading the tooltip, as seen on Forever.
local V = NS.Usable.Verdict
local pattern = "Requires .+ %(%d+%)"
local function tip(...)
	local lines = {}
	for index, line in ipairs({ ... }) do
		lines[index] = { text = line[1], red = line[2] == true }
	end
	return lines
end
check("already known", V(tip({ "Recipe: Pincer Bites" }, { "Requires Cooking (35)" }, { "Already known", true }), "Already known", pattern), "known")
check("the skill in red: not yet", V(tip({ "Recipe: Crispy Lizard Tail" }, { "Requires Cooking (100)", true }), "Already known", pattern), "cannot")
check("the skill in white: can learn", V(tip({ "Recipe: Crispy Lizard Tail" }, { "Requires Cooking (100)" }), "Already known", pattern), "can")
check("a red level on what it makes is not about the recipe", V(tip({ "Pattern: Big Boots" }, { "Requires Level 40", true }, { "Requires Tailoring (150)" }), "Already known", pattern), "can")
