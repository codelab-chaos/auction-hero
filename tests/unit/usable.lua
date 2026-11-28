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
