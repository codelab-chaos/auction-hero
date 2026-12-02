-- loads: trade/after-buy.lua
-- AfterBuy: what is still for sale once goods were bought.
local A = NS.AfterBuy

-- Two at 90 and sixteen at 108 for sale, and one bought a second ago.
local before = { { unit = 108, quantity = 16 }, { unit = 90, quantity = 2 } }
local spent = { units = 1, listings = before, time = 100 }
local function owed(answer, now, bought)
	return A.Owed(bought or spent, answer, now or 101, 15)
end
check("an answer that has not caught up still lists what was bought", owed(before), 1)
check("one that has caught up lists none of it", owed({ { unit = 90, quantity = 1 }, { unit = 108, quantity = 16 } }), 0)
check("nor does one with less than expected: someone else bought too", owed({ { unit = 108, quantity = 16 } }), 0)
check("more listed at a higher price is not what was bought", owed({ { unit = 90, quantity = 1 }, { unit = 108, quantity = 30 }, { unit = 120, quantity = 5 } }), 0)
check("more at the price bought is never more than was bought", owed({ { unit = 90, quantity = 9 }, { unit = 108, quantity = 16 } }), 1)
check("a late answer is taken as it is", owed(before, 116), 0)
check("nothing bought, nothing owed", A.Owed(nil, before, 101, 15), 0)

-- Both at 90 bought, in two purchases.
local both = { units = 2, listings = before, time = 100 }
check("neither caught up", owed(before, 101, both), 2)
check("half caught up", owed({ { unit = 90, quantity = 1 }, { unit = 108, quantity = 16 } }, 101, both), 1)
check("caught up, with more listed above", owed({ { unit = 108, quantity = 16 }, { unit = 120, quantity = 5 } }, 101, both), 0)

-- Five bought reaches into the next price.
local five = { units = 5, listings = before, time = 100 }
check("a purchase across two prices, not caught up", owed(before, 101, five), 5)
check("and caught up", owed({ { unit = 108, quantity = 13 } }, 101, five), 0)

local function text(listings)
	local parts = {}
	for index, listing in ipairs(listings) do
		parts[index] = listing.quantity .. "@" .. listing.unit
	end
	return table.concat(parts, " ")
end
local listings = { { unit = 108, quantity = 16 }, { unit = 90, quantity = 2 }, { unit = 115, quantity = 12 } }
check("nothing bought leaves them all, cheapest first", text(A.Deduct(listings, 0)), "2@90 16@108 12@115")
check("one comes off the cheapest", text(A.Deduct(listings, 1)), "1@90 16@108 12@115")
check("a price bought out is gone", text(A.Deduct(listings, 2)), "16@108 12@115")
check("and the next price is cut into", text(A.Deduct(listings, 5)), "13@108 12@115")
check("more than there is leaves nothing", text(A.Deduct(listings, 99)), "")
check("the list given is not changed", text(listings), "16@108 2@90 12@115")
