-- Live check: brings one item's listings up to date.
--
-- A scan ages. When an item is chosen to buy and the scan is no longer fresh
-- (ns.LiveCheckRule), this asks the auction house for that one item as it is
-- now and patches the answer in: into the market the tabs read, and into the
-- saved scan, which notes that the item was patched and when.
--
-- It only reads. Nothing is bought here.
--
-- The state, published as LIVE_CHECK_CHANGED:
--   phase    "idle", "waiting" (about to ask), "sent" or "done"
--   itemID   the item asked about
-- MARKET_PATCHED (itemID) follows a check that changed the market.
local _, ns = ...
local Bus = ns.Bus

local LiveCheck = { state = { phase = "idle" } }
ns.LiveCheck = LiveCheck

local SOURCE = "replicate" -- the scan that is patched

local wanted -- { itemID, itemKey, commodity, name, request, owed } for the check in hand
local turn = 0 -- a newer check overtakes an older one still settling
-- Goods just bought, until an answer shows them gone (see trade\after-buy.lua):
-- { itemID, key, units, listings, time }
local spent
local later = 0 -- a newer look after a purchase overtakes an older one

local function Publish(phase)
	LiveCheck.state = { phase = phase, itemID = wanted and wanted.itemID }
	Bus:Fire("LIVE_CHECK_CHANGED", LiveCheck.state)
end

local function Finish()
	wanted = nil
	Publish("idle")
end

-- Whether an item's listings are old enough to be worth asking about.
function LiveCheck:IsStale(item)
	local snapshot = ns.Store:GetSourceSnapshot(SOURCE)
	local seen = item.checkedAt or (snapshot and snapshot.meta.time) or 0
	return GetServerTime() - seen >= ns.LiveCheckRule.staleMinutes * 60
end

-- Where an item's prices came from, as a key of ns.PriceFreshness, or nil
-- when they are the scan's or a check that has since gone stale.
function LiveCheck:Freshness(item)
	local state = self.state
	if state and state.itemID == item.itemID and (state.phase == "waiting" or state.phase == "sent") then
		return "checking"
	end
	if item.checkedAt and not self:IsStale(item) then
		return "live"
	end
	if self.problem and self.problem.itemID == item.itemID then
		return "failed"
	end
end

-- Whether any item has a mark at all: one being checked, one whose check
-- failed, or one checked live and not yet stale. Asked instead of every row.
function LiveCheck:AnyMarked()
	local state = self.state
	if self.problem or (state and (state.phase == "waiting" or state.phase == "sent")) then
		return true
	end
	local snapshot = ns.Store:GetSourceSnapshot(SOURCE)
	local fresh = GetServerTime() - ns.LiveCheckRule.staleMinutes * 60
	for _, entry in ipairs(snapshot and snapshot.meta.patched or {}) do
		if (entry.time or 0) > fresh then
			return true
		end
	end
	return false
end

-- Whether a check is recent enough to buy from without asking again.
function LiveCheck:FreshForBuying(item)
	return item.checkedAt ~= nil and GetServerTime() - item.checkedAt <= ns.LiveCheckRule.reuseSeconds
end

-- The game's time left bands run 0 to 3 in a search and 1 to 4 in a scan.
local function Band(info)
	return (info.timeLeft or 3) + 1
end

-- A scan row for one live auction: a copy of a row the scan already has for
-- the item (for its icon, quality and level), with the live details set.
local function Row(snapshot, template, details)
	return ns.MakeRow(snapshot, template, details)
end

-- The scan's rows for this item, by name, to copy from. A row whose details
-- never arrived has no name; copying it would make every live row nameless,
-- and the market leaves nameless rows out, so the item would vanish. A named
-- row is preferred, the one wanted first.
local function Templates(snapshot)
	local get = ns.RowReader(snapshot)
	local byName, named, nameless = {}, nil, nil
	for _, row in ipairs(snapshot.rows) do
		if get(row, "itemID") == wanted.itemID then
			local name = get(row, "name")
			if name and name ~= "" then
				byName[name] = byName[name] or row
				named = named or row
			else
				nameless = nameless or row
			end
		end
	end
	return byName, byName[wanted.name] or named or nameless
end

-- The goods the game's latest search holds for an item: { { unit, quantity } }
-- and how many units that is in all.
local function Goods(itemID)
	local listings, total = {}, 0
	local ok, count = pcall(C_AuctionHouse.GetNumCommoditySearchResults, itemID)
	for index = 1, ok and count or 0 do
		local found, info = pcall(C_AuctionHouse.GetCommoditySearchResultInfo, itemID, index)
		if found and info and info.unitPrice and (info.quantity or 0) > 0 then
			listings[#listings + 1] = { unit = info.unitPrice, quantity = info.quantity }
			total = total + info.quantity
		end
	end
	return listings, total
end

-- The live auctions as scan rows, or nil when they could not be read. For
-- single items it also returns the auctions themselves by item name, each
-- { auctionID, buyout, quantity, mine }, for the Buy button to use.
-- Goods come less wanted.owed units: bought, and still in the answer.
local function ReadRows(snapshot, skip)
	local byName, any = Templates(snapshot)
	if not any then
		return nil
	end
	local rows, auctions = {}, {}
	if wanted.commodity then
		for _, listing in ipairs(ns.AfterBuy.Deduct(Goods(wanted.itemID), wanted.owed or 0)) do
			-- Goods have one name per id: the one the player chose.
			rows[#rows + 1] = Row(snapshot, any, { name = wanted.name, count = listing.quantity, buyoutPrice = listing.unit * listing.quantity, minBid = 0, bidAmount = 0, timeLeft = 4 })
		end
		return rows
	end
	local ok, count = pcall(C_AuctionHouse.GetNumItemSearchResults, wanted.itemKey)
	for index = 1, ok and count or 0 do
		local found, info = pcall(C_AuctionHouse.GetItemSearchResultInfo, wanted.itemKey, index)
		local name = found and info and info.itemLink and info.itemLink:match("|h%[(.-)%]|h")
		if name and name ~= wanted.name then
			-- Another variant of the item. The search was for this one only.
		elseif found and info and skip and info.auctionID == skip then
			-- Just bought: the game may still list it a moment longer.
		elseif name then
			local units = ns.AuctionUnits(wanted.itemID, info.quantity)
			auctions[name] = auctions[name] or {}
			table.insert(auctions[name], {
				auctionID = info.auctionID,
				buyout = info.buyoutAmount or 0,
				quantity = units,
				mine = info.containsOwnerItem == true,
			})
			rows[#rows + 1] = Row(snapshot, byName[name] or any, {
				name = name,
				link = info.itemLink,
				count = units,
				buyoutPrice = info.buyoutAmount or 0,
				minBid = info.minBid or 0,
				bidAmount = info.bidAmount or 0,
				timeLeft = Band(info),
			})
		elseif found and info then
			-- An auction that cannot be named cannot be placed among the variants.
			return nil, nil, "an auction came back without a name"
		end
	end
	return rows, auctions
end

-- Puts what the auction house has now for an item into the market the tabs
-- read and into the saved scan. No rows takes the item off the list until a
-- scan sees it again.
local function Patch(snapshot, market, itemID, name, rows, auctions)
	local time = GetServerTime()
	ns.Store:PatchItem(SOURCE, itemID, rows, time, name)
	for _, item in ipairs(ns.Market:Patch(market, snapshot, itemID, rows, time, name)) do
		item.liveAuctions = auctions and auctions[item.name]
		ns.Signals:Rate(item)
		local cheapest = ns.Market.PricePoints(item)[1]
		if cheapest then
			ns.History:SawLow(item.key, cheapest.unit, cheapest.units, time)
		end
	end
	Bus:Fire("MARKET_PATCHED", itemID)
end

-- The auction house has none of an item by its name (a purchase looked and
-- found nothing listed at all): it comes off the list. Nothing is asked.
function LiveCheck:Gone(item)
	local snapshot = ns.Store:GetSourceSnapshot(SOURCE)
	local market = ns.Analysis and ns.Analysis.market
	if not (item and snapshot and market and ns.Schemas[snapshot.meta.schema]) then
		return
	end
	ns.EventLog:Note("live check gone", item.itemID, item.name)
	Patch(snapshot, market, item.itemID, item.name, {}, {})
end

-- Reads the answer once it is quiet. A long list comes a page at a time, and
-- patching in part of it would wipe out what is on the pages not yet read,
-- so the rest is asked for first.
local function Read(request, last)
	if not wanted.commodity and not last then
		local full = select(2, pcall(C_AuctionHouse.HasFullItemSearchResults, wanted.itemKey))
		if full == false then
			wanted.pages = (wanted.pages or 1) + 1
			if wanted.pages <= ns.LiveCheckRule.maxPages then
				return request:More(function()
					return C_AuctionHouse.RequestMoreItemSearchResults(wanted.itemKey)
				end)
			end
			LiveCheck.problem = { itemID = wanted.itemID, text = ns.L.STAT_CHECK_TOO_LONG }
			ns.EventLog:Note("live check gave up", wanted.itemID, "more than", ns.LiveCheckRule.maxPages, "pages")
			return { tooLong = true }
		end
	end
	return { read = true }
end

-- How many of the units just bought the game's answer for an item still
-- lists. An answer that lists none has caught up: the purchase is settled.
local function StillListed(itemID)
	if not (spent and spent.itemID == itemID) then
		return 0
	end
	local owed = ns.AfterBuy.Owed(spent, Goods(itemID), GetServerTime(), ns.LiveCheckRule.afterBuyTrustSeconds)
	if owed > 0 then
		ns.EventLog:Note("live check behind a purchase", itemID, "bought", spent.units, "still listed", owed)
	end
	return owed
end

-- Asks about goods again a moment after they were bought, and not across a
-- purchase or another item's check: those are waited out.
local function CheckLater(key)
	later = later + 1
	local mine = later
	C_Timer.After(ns.LiveCheckRule.afterBuySeconds, function()
		if mine ~= later or not ns.auctionHouseOpen then
			return
		end
		local buying = ns.Buying.state.phase
		if wanted or buying == "quoting" or buying == "confirm" or buying == "buying" then
			return CheckLater(key)
		end
		local market = ns.Analysis and ns.Analysis.market
		LiveCheck:Request(market and market.byKey[key], true)
	end)
end

local function Answered(gone)
	local snapshot = ns.Store:GetSourceSnapshot(SOURCE)
	local market = ns.Analysis and ns.Analysis.market
	local schema = snapshot and ns.Schemas[snapshot.meta.schema]
	if not (snapshot and market and schema) then
		return Finish()
	end
	local itemID = wanted.itemID
	local rows, auctions, problem
	if gone then
		rows, auctions = {}, {}
	else
		wanted.owed = wanted.commodity and StillListed(itemID) or 0
		rows, auctions, problem = ReadRows(snapshot)
	end
	local behind = (wanted.owed or 0) > 0 and spent.key
	if wanted.commodity and not behind and spent and spent.itemID == itemID then
		spent = nil
	end
	LiveCheck.problem = not rows and { itemID = itemID, text = ns.L.STAT_CHECK_UNREAD:format(problem or "") } or nil
	ns.EventLog:Note("live check answered", itemID, rows and #rows or "could not be read, so the scan stands")
	if not wanted.commodity and not gone then
		-- What the game handed back, for the log.
		local counted, count = pcall(C_AuctionHouse.GetNumItemSearchResults, wanted.itemKey)
		local _, whole = pcall(C_AuctionHouse.HasFullItemSearchResults, wanted.itemKey)
		local _, first = pcall(C_AuctionHouse.GetItemSearchResultInfo, wanted.itemKey, 1)
		first = type(first) == "table" and first or {}
		ns.EventLog:Note("live check saw", itemID, counted and count, whole, "first", first.auctionID, first.itemLink, first.buyoutAmount, first.quantity, first.itemKey)
	end
	if not rows then
		return Finish()
	end

	-- Goods are one item per id. A single item is patched by name: the search
	-- was for one variant, and the others are left as the scan saw them.
	Patch(snapshot, market, itemID, not wanted.commodity and wanted.name or nil, rows, auctions)
	Publish("done")
	wanted = nil
	if behind then
		CheckLater(behind)
	end
end

-- After buying goods: what was bought is gone, from the cheapest up. When the
-- game holds the item's search results they are read again less those units,
-- with nothing sent, so the list is right at once. A moment later the auction
-- house is asked what is left: asked at once, it answers as if nothing was bought.
function LiveCheck:Bought(item, units)
	local snapshot = ns.Store:GetSourceSnapshot(SOURCE)
	local market = ns.Analysis and ns.Analysis.market
	if not (item and (units or 0) > 0 and snapshot and market and ns.Schemas[snapshot.meta.schema]) then
		return
	end
	local holding = ns.Requests:Holding(item.itemID)
	if spent and spent.itemID == item.itemID then
		spent.units, spent.time = spent.units + units, GetServerTime()
	elseif holding then
		spent = { itemID = item.itemID, key = item.key, units = units, listings = Goods(item.itemID), time = GetServerTime() }
	else
		spent = nil -- nothing to compare an answer with: the next one is taken as it is
	end
	if holding and spent then
		if wanted then
			ns.Requests:Cancel(wanted.request)
		end
		turn = turn + 1
		wanted = { itemID = item.itemID, name = item.name, commodity = true, owed = StillListed(item.itemID) }
		local rows = ReadRows(snapshot)
		ns.EventLog:Note("live check less bought", item.itemID, rows and #rows or "could not be read", "less", wanted.owed)
		if rows then
			Patch(snapshot, market, item.itemID, nil, rows)
			Publish("done")
			wanted = nil
		else
			Finish()
		end
	end
	CheckLater(item.key)
end

-- After buying an auction of a single item: the game still holds that
-- item's search results (a purchase is not a search), less the auction just
-- bought. Reads them again, with nothing sent, so the next press can buy the
-- next auction at once instead of landing while a new search is out.
-- Returns false when the game no longer holds them, so a check must be asked.
function LiveCheck:Reread(item, bought)
	local holding = item and not ns.Orders.IsCommodity(item) and ns.Requests:Holding(item.itemID, ns.LiveCheckRule.reuseSeconds)
	local snapshot = ns.Store:GetSourceSnapshot(SOURCE)
	local market = ns.Analysis and ns.Analysis.market
	if not (holding and holding.itemKey and snapshot and market and ns.Schemas[snapshot.meta.schema]) then
		return false
	end
	if wanted then
		ns.Requests:Cancel(wanted.request)
	end
	turn = turn + 1
	wanted = { itemID = item.itemID, name = item.name, itemKey = holding.itemKey }
	local rows, auctions = ReadRows(snapshot, bought)
	ns.EventLog:Note("live check reread", item.itemID, rows and #rows or "could not be read", "less", bought)
	if not rows then
		wanted = nil
		return false
	end
	Patch(snapshot, market, item.itemID, item.name, rows, auctions)
	Publish("done")
	wanted = nil
	return true
end

-- Queues the search for the item. It goes when the auction house is free:
-- never across a purchase or another search (see trade\requests.lua).
local function Send()
	if not wanted or not ns.auctionHouseOpen then
		return Finish()
	end
	local mine = wanted
	local sorts = mine.commodity and {}
		or {
			{ sortOrder = Enum.AuctionHouseSortOrder.Buyout, reverseSort = false },
			{ sortOrder = Enum.AuctionHouseSortOrder.Bid, reverseSort = false },
		}
	mine.request = ns.Requests:Ask({
		kind = mine.commodity and "commoditySearch" or "itemSearch",
		label = "live check",
		itemID = mine.itemID,
		itemKey = mine.itemKey,
		send = function()
			return C_AuctionHouse.SendSearchQuery(mine.itemKey, sorts, false)
		end,
		onSend = function()
			if wanted == mine then
				Publish("sent")
			end
		end,
		read = function(request, last)
			return Read(request, last)
		end,
		done = function(outcome, result)
			if wanted ~= mine then
				return
			end
			if outcome ~= "answered" or not result or result.tooLong then
				if outcome ~= "answered" then
					ns.EventLog:Note("live check " .. outcome, mine.itemID)
				end
				return Finish()
			end
			Answered(false)
		end,
	})
end

-- Asks about an item of the market, if what is known about it is stale, or
-- whatever its age when forced (after buying some of it, say). Asking again
-- for another item drops the first. Returns true when a check is on its way.
function LiveCheck:Request(item, force)
	if not item or not ns.auctionHouseOpen or not (force or self:IsStale(item)) then
		return false
	end
	if wanted and wanted.itemID == item.itemID and wanted.name == item.name and self.state.phase ~= "idle" then
		return true
	end
	-- A newer item overtakes the one before: its search, if not yet sent, goes.
	if wanted then
		ns.Requests:Cancel(wanted.request)
	end
	local commodity = ns.Orders.IsCommodity(item)
	wanted = { itemID = item.itemID, name = item.name, commodity = commodity }
	Publish("waiting")
	turn = turn + 1
	local mine = turn

	-- Asks once the item's key is known and the player has settled on the row.
	local function Ready(itemKey)
		if mine ~= turn or not wanted then
			return
		end
		wanted.itemKey = itemKey
		Send()
	end

	C_Timer.After(ns.LiveCheckRule.settleSeconds, function()
		if mine ~= turn or not wanted then
			return
		end
		if commodity then
			-- Goods are known by their id alone.
			local made, itemKey = pcall(C_AuctionHouse.MakeItemKey, item.itemID)
			if not made or not itemKey then
				ns.EventLog:Note("live check dropped", item.itemID, "no item key", tostring(itemKey))
				return Finish()
			end
			return Ready(itemKey)
		end
		-- A single item is known by a fuller key, which has to be asked for.
		ns.ItemKey:Resolve(item.itemID, item.name, function(itemKey, problem, found)
			if mine ~= turn or not wanted then
				return
			end
			if itemKey then
				return Ready(itemKey)
			end
			-- Nothing at all listed by its name: it is gone, and comes off the
			-- list until a scan sees it again.
			if problem == "none" then
				return Answered(true)
			end
			-- Results that do not include it are not proof that it is gone: the
			-- lookup may be at fault. Nothing is removed on that alone. The
			-- scan's rows stand, and the panel says what the lookup found instead.
			local text = problem == "gone" and ns.L.STAT_CHECK_NOT_FOUND:format(found or "") or ns.L.STAT_CHECK_UNREAD:format(problem or "")
			LiveCheck.problem = { itemID = item.itemID, text = text }
			Finish()
		end)
	end)
	return true
end

Bus:On("AH_CLOSED", function()
	spent, later = nil, later + 1
	if wanted then
		Finish()
	end
end)
