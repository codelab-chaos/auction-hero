-- Pressing Post sends the price the form's boxes show, and reads neither the
-- market nor the price history on the way: the game blocks a post from a
-- press that has touched them (they are saved packed and read back with
-- loadstring, which the game does not trust).
local ns = Boot()
OpenAuctionHouse()
Scan()
ShowTab("sell")

local shown = ns.SellRequest()
checkTrue("the form has something to post", shown ~= nil)
checkTrue("at a price", shown.unit > 0)

-- The game as it behaved: the market and the price history are not trusted,
-- and a press that reads either has its post blocked.
local market = ns.Window:Market()
local touched = {}
local function Distrust(what)
	touched[#touched + 1] = what
	TAINTED = true
end
local items = {}
for key, item in pairs(market.byKey) do
	items[key] = item
	market.byKey[key] = nil
end
setmetatable(market.byKey, { __index = function(_, key)
	Distrust("market")
	return items[key]
end })
for name, fn in pairs(ns.History) do
	if type(fn) == "function" then
		ns.History[name] = function(...)
			Distrust("history " .. name)
			return fn(...)
		end
	end
end

-- A press starts clean, whatever was read while the form was drawn.
local function Press()
	touched, TAINTED = {}, false
	local request = ns.SellRequest()
	if request then
		ns.Posting:Post(request)
	end
	return request
end

local posted = #POSTS
local request = Press()
check("the press reads nothing of the market or the history", table.concat(touched, ", "), "")
checkTrue("and has a post to send", request ~= nil)
check("at the price the boxes show", request and request.unit, shown.unit)
check("for the same item", request and request.key, shown.key)
check("and the same quantity", request and request.quantity, shown.quantity)
check("the game takes the post", #POSTS, posted + 1)
Tick(2)
check("and it is posted", ns.Posting.state.phase, "done")

-- The failure itself: a press that did read the history is blocked, and the
-- form says so at once instead of waiting on an auction house that was never asked.
ShowTab("sell")
ns.Window:RefreshActive()
posted = #POSTS
touched, TAINTED = {}, false
local again = ns.SellRequest()
if again then
	ns.History:Usual(items[again.key] or {}) -- what the press used to do
	ns.Posting:Post(again)
	check("a press that read the history is blocked by the game", #POSTS, posted)
	check("the post fails at once", ns.Posting.state.phase, "failed")
	checkMatch("and says the game blocked it", ns.Posting.state.message, "blocked")
	checkTrue("not that the auction house did not answer", ns.Posting.state.message ~= ns.L.POST_NO_ANSWER)
end
checkTrue("there was something left to post for that", again ~= nil)
