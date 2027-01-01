-- Gem Recycler: which gems are new, i.e. picked up in the last hour (idea from Gear Forge Extended).
--
-- A gem counts as picked up when more of it are in the bags than before: loot, a purchase, mail, a trade or a
-- craft. Not: gems you had at login, gems taken out of the bank, gems taken out of a socket, or a stack that
-- left the bags for a moment and came back (a sort, selling and buying back).
-- Kept per character for an hour (GemRecyclerCharDB.newGems), so a /reload doesn't forget it.
--
--   ns.NewCount(itemID, inBags): how many of the gems in the bags are new (never more than inBags)

local ADDON, ns = ...

local RECENT_SECONDS = 3600   -- how long a gem stays new
local SETTLE_SECONDS = 3      -- at login, the bags must be quiet this long before the first count
local QUIET_SECONDS = 0.5     -- after a bag change, count once nothing has moved for this long
local HELD_SECONDS = 60       -- a gem back in the bags within this time is not new
local SOCKET_SECONDS = 5      -- a gem arriving this soon after a socket change came out of a socket

local counts = {}             -- itemID -> how many are in the bags (last count)
local held = {}               -- itemID -> { n, t }: the most held lately
local settled, settleLeft, quietLeft = false, nil, nil
local atBank = false
local socketChangedAt = 0

local function Store()
	local db = ns.db
	if not db then return nil end
	db.newGems = db.newGems or {}
	return db.newGems
end

function ns.NewCount(id, inBags)
	local store = Store()
	local entry = store and store[id]
	if not entry or time() - entry.t > RECENT_SECONDS then return 0 end
	return math.min(entry.n, inBags or entry.n)
end

-- every gem in the bags: itemID -> count
local function CountGems()
	local now = {}
	for bag = 0, NUM_BAG_SLOTS do
		for slot = 1, GetContainerNumSlots(bag) do
			local link = GetContainerItemLink(bag, slot)
			local id = link and tonumber(link:match("item:(%d+)"))
			if id and ns.IsSocketGem and ns.IsSocketGem(bag, slot, id) then
				local _, count = GetContainerItemInfo(bag, slot)
				now[id] = (now[id] or 0) + (count or 1)
			end
		end
	end
	return now
end

local function Learn(baselineOnly)
	local store = Store()
	if not store then return end
	local now, stamp = CountGems(), time()
	local changed = false

	if not baselineOnly and not atBank and stamp - socketChangedAt > SOCKET_SECONDS then
		for id, n in pairs(now) do
			local before = counts[id] or 0
			local most = held[id]
			if most and stamp - most.t <= HELD_SECONDS and most.n > before then before = most.n end
			if n > before then
				local entry = store[id]
				local old = (entry and stamp - entry.t <= RECENT_SECONDS) and entry.n or 0
				store[id] = { n = old + (n - before), t = stamp }
				changed = true
			end
		end
	end

	-- remember what left the bags, so it isn't new when it comes back
	for id, n in pairs(counts) do
		if (now[id] or 0) < n then
			local most = held[id]
			if not most or stamp - most.t > HELD_SECONDS or most.n <= n then held[id] = { n = n, t = stamp } end
		end
	end
	for id, most in pairs(held) do
		if stamp - most.t > HELD_SECONDS then held[id] = nil end
	end

	-- recycled, socketed or sold: fewer new ones; an hour old: forgotten
	for id, entry in pairs(store) do
		local n = now[id] or 0
		if stamp - entry.t > RECENT_SECONDS or n == 0 then
			store[id] = nil
			changed = true
		elseif entry.n > n then
			entry.n = n
			changed = true
		end
	end

	counts = now
	if changed and ns.RequestUpdate then ns.RequestUpdate() end
end

local function AnyLocked()
	for bag = 0, NUM_BAG_SLOTS do
		for slot = 1, GetContainerNumSlots(bag) do
			local _, _, locked = GetContainerItemInfo(bag, slot)
			if locked then return true end
		end
	end
	return CursorHasItem() and true or false
end

local timer = CreateFrame("Frame")
timer:SetScript("OnUpdate", function(_, elapsed)
	if settleLeft then
		settleLeft = settleLeft - elapsed
		if settleLeft <= 0 then
			settleLeft, settled = nil, true
			Learn(true)
		end
	end
	if quietLeft then
		quietLeft = quietLeft - elapsed
		if quietLeft <= 0 then
			if AnyLocked() then
				quietLeft = QUIET_SECONDS
			else
				quietLeft = nil
				Learn(false)
			end
		end
	end
end)

local events = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "BAG_UPDATE", "BANKFRAME_OPENED", "BANKFRAME_CLOSED",
	"GUILDBANKFRAME_OPENED", "GUILDBANKFRAME_CLOSED", "HOT_GEM_SOCKET_UPDATE", "HOT_GEM_LOADOUT_RESULT" }) do
	events:RegisterEvent(e)
end
events:SetScript("OnEvent", function(_, event)
	if event == "PLAYER_ENTERING_WORLD" then
		if not settled then settleLeft = SETTLE_SECONDS end
	elseif event == "BANKFRAME_OPENED" or event == "GUILDBANKFRAME_OPENED" then
		atBank = true
	elseif event == "BANKFRAME_CLOSED" or event == "GUILDBANKFRAME_CLOSED" then
		-- what the bank handed over is not new
		if settled then Learn(true) end
		atBank = false
	elseif event == "HOT_GEM_SOCKET_UPDATE" or event == "HOT_GEM_LOADOUT_RESULT" then
		socketChangedAt = time()
	elseif settled then
		quietLeft = QUIET_SECONDS
	elseif settleLeft then
		settleLeft = SETTLE_SECONDS
	end
end)
