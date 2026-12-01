-- loads: price-range.lua
-- PriceRange: whether a price is in a range, and how the range reads.
local R = NS.PriceRange
check("a box holding zero is no limit", R.Limit(0), nil)
check("nor one holding nothing", R.Limit(nil), nil)
check("anything else is the limit", R.Limit(2000), 2000)

local W = R.Within
check("inside both limits", W(500, 100, 1000), true)
check("the limits themselves are inside", W(100, 100, 100), true)
check("under the least", W(99, 100, nil), false)
check("over the most", W(1001, nil, 1000), false)
check("no limits take any price", W(5, nil, nil), true)
check("no price is inside nothing", W(nil, nil, 1000), false)

local texts = { none = "Price", from = "from %s", upTo = "up to %s", both = "%s to %s" }
local function money(copper) return copper .. "c" end
check("no range", R.Label(nil, nil, texts, money), "Price")
check("a least only", R.Label(10, nil, texts, money), "from 10c")
check("a most only", R.Label(nil, 20, texts, money), "up to 20c")
check("both", R.Label(10, 20, texts, money), "10c to 20c")
