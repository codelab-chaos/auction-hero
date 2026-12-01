-- PriceRange: whether a price is inside a least and a most, and how the
-- range reads. The Buy tab's price filter. Nothing of the game's is called,
-- so it can be tested on its own (tests/unit/price-range.lua).
local _, ns = ...

local PriceRange = {}
ns.PriceRange = PriceRange

-- What a box holding nothing, or zero, means: no limit.
function PriceRange.Limit(copper)
	return copper and copper > 0 and copper or nil
end

-- Whether a price is no less than low and no more than high. A limit that is
-- nil is no limit; no price at all is inside nothing.
function PriceRange.Within(price, low, high)
	return price ~= nil and (not low or price >= low) and (not high or price <= high)
end

-- The range in words, from texts: { none, from, upTo, both }, each a format
-- taking the limits as money already written out.
function PriceRange.Label(low, high, texts, money)
	if low and high then
		return texts.both:format(money(low), money(high))
	elseif low then
		return texts.from:format(money(low))
	elseif high then
		return texts.upTo:format(money(high))
	end
	return texts.none
end
