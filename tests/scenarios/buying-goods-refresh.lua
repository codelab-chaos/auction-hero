-- After goods are bought, what was bought comes off the list at once, and the
-- auction house is asked a moment later. Asked at once it answers with what
-- it had before the purchase, as seen on Forever.
local ns = Boot()
OpenAuctionHouse()
Scan()
MONEY = 1000000
local key = "2001:Copper Ore"
local function ore()
	return ns.Analysis.market.byKey[key]
end
local function prices()
	local parts = {}
	for index, point in ipairs(ns.Market.PricePoints(ore())) do
		parts[index] = point.units .. "@" .. point.unit
	end
	return table.concat(parts, " ")
end
local function buy(units)
	ns.Buying:Start({ key = key, itemID = 2001, quantity = units })
	Tick(2)
	ns.Buying:Confirm()
	Tick(2)
	check("bought", ns.Buying.state.phase, "done")
end
local wait = math.ceil((ns.LiveCheckRule.afterBuySeconds + ns.LiveCheckRule.settleSeconds) / 0.05) + 20

-- The item is checked live: two at 90, sixteen at 108.
SkipTime(ns.LiveCheckRule.staleMinutes * 60 + 1)
MOCK.liveGoods = { { 90, 2 }, { 108, 16 } }
ns.LiveCheck:Request(ore())
Tick(20)
check("what is for sale", prices(), "2@90 16@108")

-- One is bought. It is off the list before anything is asked.
local asked = #SEARCHES
buy(1)
check("the unit bought is off the list at once", prices(), "1@90 16@108")
check("with nothing asked yet", #SEARCHES, asked)

-- The auction house is asked a moment later, and has not caught up.
Tick(wait)
check("then it is asked", #SEARCHES, asked + 1)
check("an answer that still lists the unit bought does not bring it back", prices(), "1@90 16@108")

-- The other one at that price is bought before the answer catches up.
buy(1)
check("the price bought out is gone from the list", prices(), "16@108")
asked = #SEARCHES
Tick(wait)
checkTrue("it is asked again", #SEARCHES > asked)
check("and a stale answer still does not bring the price back", prices(), "16@108")

-- The auction house catches up, and someone has listed more meanwhile.
MOCK.liveGoods = { { 108, 16 }, { 120, 5 } }
Tick(wait)
check("an answer that has caught up is shown as it is", prices(), "16@108 5@120")
asked = #SEARCHES
Tick(wait * 3)
check("and nothing more is asked", #SEARCHES, asked)

-- A purchase straight off a scan has no live answer to take the units from:
-- the list waits for the auction house.
FireEvent("AUCTION_HOUSE_CLOSED")
OpenAuctionHouse()
MOCK.liveGoods = { { 108, 13 }, { 120, 5 } }
asked = #SEARCHES
buy(3)
check("nothing asked at once", #SEARCHES, asked)
Tick(wait)
check("asked a moment later", #SEARCHES, asked + 1)
check("and the answer is shown", prices(), "13@108 5@120")

-- A check that is late no longer has the purchase taken off it.
buy(1)
check("off at once", prices(), "12@108 5@120")
SkipTime(ns.LiveCheckRule.afterBuyTrustSeconds + 1)
Tick(wait)
check("a late answer is taken as it is", prices(), "13@108 5@120")
