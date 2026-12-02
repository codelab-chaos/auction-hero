-- AfterBuy: what is still for sale once goods were bought.
--
-- The auction house answers a search sent right after a purchase with what
-- it had before the purchase (seen on Forever: the units just bought are
-- still in the answer). What was bought is known to be gone, cheapest first,
-- so it is taken off an answer that has not caught up yet.
--
-- Nothing of the game's is called, so it can be tested on its own
-- (tests/unit/after-buy.lua).
--
-- spent: { units, listings, time }
--   units     bought since the last answer that had caught up
--   listings  what was for sale before the first of those purchases:
--             { { unit, quantity } }
--   time      when the last of them was bought
local _, ns = ...

local AfterBuy = {}
ns.AfterBuy = AfterBuy

-- Units for sale at a price or under it.
local function UnitsUpTo(listings, price)
	local units = 0
	for _, listing in ipairs(listings) do
		if listing.unit <= price then
			units = units + listing.quantity
		end
	end
	return units
end

-- The dearest price a purchase of `units` reached into, cheapest first.
local function TopPrice(listings, units)
	local sorted = {}
	for index, listing in ipairs(listings) do
		sorted[index] = listing
	end
	table.sort(sorted, function(a, b)
		return a.unit < b.unit
	end)
	local left, top = units, nil
	for _, listing in ipairs(sorted) do
		if left <= 0 then
			break
		end
		left, top = left - listing.quantity, listing.unit
	end
	return top
end

-- How many of the units bought an answer still lists. answer: the listings
-- the auction house answered with. Only the prices bought from are counted,
-- so goods listed above them meanwhile are not mistaken for what was bought.
-- An answer past trustSeconds is taken as it is: by then units still at
-- those prices mean someone listed more.
function AfterBuy.Owed(spent, answer, now, trustSeconds)
	if not spent or now - spent.time > trustSeconds then
		return 0
	end
	local top = TopPrice(spent.listings, spent.units)
	if not top then
		return 0
	end
	local expected = math.max(0, UnitsUpTo(spent.listings, top) - spent.units)
	return math.max(0, math.min(spent.units, UnitsUpTo(answer, top) - expected))
end

-- listings less `units`, taken from the cheapest up, as a purchase takes
-- them. listings: { { unit, quantity } }. Returns a new list, cheapest first.
function AfterBuy.Deduct(listings, units)
	local sorted = {}
	for index, listing in ipairs(listings) do
		sorted[index] = { unit = listing.unit, quantity = listing.quantity }
	end
	table.sort(sorted, function(a, b)
		return a.unit < b.unit
	end)
	local left, kept = units or 0, {}
	for _, listing in ipairs(sorted) do
		local take = math.min(left, listing.quantity)
		left = left - take
		listing.quantity = listing.quantity - take
		if listing.quantity > 0 then
			kept[#kept + 1] = listing
		end
	end
	return kept
end
