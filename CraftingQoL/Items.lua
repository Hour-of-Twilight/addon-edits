-- Gear Forge Extended's knowledge of items (its own copy, so the addon runs on its own, 5 Dec 2026):
--
--   Items:Lines(link): an item's tooltip text, line by line (the name line left out, colour codes removed),
--     remembered per item link.
--   Items:HasLine(link, text): does any line read exactly this?
--   Items:AcquiredAt(link): when an item new to you arrived in the bags (time()), or nil: loot, a purchase, mail, a
--     craft; not gear taken off, taken out of the bank or enchanted in the bag. Kept per item link for an hour in this
--     character's saved file (GearForgeExtendedDB.acquired), so a /reload doesn't forget it.
--   Items:IsNewCopy(bag, slot, link): of identical copies of an item that doesn't stack, is this one of those picked
--     up? (GearForgeExtendedDB.newCount keeps how many)

local _, GFE = ...

local _G = _G
local pairs, ipairs, time, tonumber, tinsert = pairs, ipairs, time, tonumber, table.insert
local gsub, match = string.gsub, string.match
local CreateFrame = CreateFrame
local GetContainerItemInfo = GetContainerItemInfo
local GetContainerItemLink = GetContainerItemLink
local GetContainerNumSlots = GetContainerNumSlots
local GetInventoryItemLink = GetInventoryItemLink

local Items = {}
GFE.Items = Items

-- this character's saved settings and records
function GFE:Saved()
	GearForgeExtendedDB = GearForgeExtendedDB or {}
	return GearForgeExtendedDB
end

-------------------------------------------------------------------------------
-- Tooltips
-------------------------------------------------------------------------------

local TIP_NAME = "GearForgeExtendedTooltip"
local tip = CreateFrame("GameTooltip", TIP_NAME, nil, "GameTooltipTemplate")
tip:SetOwner(WorldFrame, "ANCHOR_NONE")

local function Plain(text)
	return (gsub(gsub(text, "|c%x%x%x%x%x%x%x%x", ""), "|r", ""))
end

local linesCache = {}

function Items:Lines(link)
	local cached = linesCache[link]
	if cached then return cached end
	tip:ClearLines()
	tip:SetHyperlink(link)
	local lines = {}
	for i = 2, tip:NumLines() do
		local left = _G[TIP_NAME.."TextLeft"..i]
		local text = left and left:GetText()
		if text then tinsert(lines, Plain(text)) end
	end
	-- an item the game hasn't loaded yet has an empty tooltip: asked again next time
	if tip:NumLines() > 0 then linesCache[link] = lines end
	return lines
end

function Items:HasLine(link, text)
	for _, line in ipairs(self:Lines(link)) do
		if line == text then return true end
	end
	return false
end

-------------------------------------------------------------------------------
-- When items arrived in the bags
-------------------------------------------------------------------------------

local RECENT_SECONDS = 3600
Items.RECENT_SECONDS = RECENT_SECONDS

local counts, idCounts = {}, {} -- how many are in the bags now, by link and by item
local wornCounts = {}           -- item -> how many are worn now
local takenOffAt = {}           -- item -> when one was last taken off
local atBank = false            -- the bank (or guild bank) is open
local WORN_SECONDS = 5

local function Store()
	local saved = GFE:Saved()
	saved.acquired = saved.acquired or {}
	return saved.acquired
end

local function ItemId(link)
	return tonumber(match(link, "item:(%d+)"))
end

-- Pickups are kept by the item's code, not the link's text: an item the game hasn't loaded yet arrives with a blank
-- name and gets it a moment later, and the new text looked like a second item that had been there all along (the
-- player, 6 Dec 2026: gear from a Trinkets Locker stayed out of New)
local function Key(link)
	return match(link, "item:[%-%d:]+") or link
end
Items.Key = Key

-- a key's link with its name, for the messages
local function Shown(key)
	return select(2, _G.GetItemInfo(key)) or key
end

local function CountBags()
	local byLink, byId = {}, {}
	for bag = 0, 4 do
		for slot = 1, GetContainerNumSlots(bag) or 0 do
			local link = GetContainerItemLink(bag, slot)
			if link then
				local _, count = GetContainerItemInfo(bag, slot)
				count = count or 1
				local key = Key(link)
				byLink[key] = (byLink[key] or 0) + count
				local id = ItemId(link)
				if id then byId[id] = (byId[id] or 0) + count end
			end
		end
	end
	return byLink, byId
end

-- A gear swap puts an item worn a moment ago into the bags; the bag and the equipment change in either order. So an
-- item counts as taken off when fewer of it are worn than before, and a pickup of it noted a moment earlier is taken
-- back. Wearing an item doesn't hide a looted copy of it (the player, 6 Dec 2026: such gear never reached the
-- scrapper).
local function NoteWorn()
	local stamp = time()
	local now = {}
	for slot = 0, 19 do
		local link = GetInventoryItemLink("player", slot)
		local id = link and ItemId(link)
		if id then now[id] = (now[id] or 0) + 1 end
	end
	local acquired = Store()
	for id, count in pairs(wornCounts) do
		if (now[id] or 0) < count then
			takenOffAt[id] = stamp
			for link, when in pairs(acquired) do
				if ItemId(link) == id and stamp - when <= WORN_SECONDS then acquired[link] = nil end
			end
		end
	end
	wornCounts = now
end

function Items:AcquiredAt(link)
	return Store()[Key(link)]
end

-- How many copies of an item that doesn't stack were picked up (identical copies share one link, so a second one
-- looted must not make the one you kept count as new too, 6 Dec 2026): link -> count; nil for a stack
local function NewCountStore()
	local saved = GFE:Saved()
	saved.newCount = saved.newCount or {}
	return saved.newCount
end

local function Stacks(link)
	local maxStack = select(8, _G.GetItemInfo(link))
	return (maxStack or 1) > 1
end

-- the bag slots holding the new copies of an item: the last ones in the bags (identical, so which ones doesn't
-- matter); worked out once between bag changes
local newSlotsCache = {}
local function NewSlots(link)
	local cached = newSlotsCache[link]
	if cached then return cached end
	local slots = {}
	for bag = 0, 4 do
		for slot = 1, GetContainerNumSlots(bag) or 0 do
			local held = GetContainerItemLink(bag, slot)
			if held and Key(held) == link then tinsert(slots, bag * 100 + slot) end
		end
	end
	local set = {}
	for i = math.max(1, #slots - NewCountStore()[link] + 1), #slots do set[slots[i]] = true end
	newSlotsCache[link] = set
	return set
end

-- is this bag slot one of the copies picked up? (a stack, or a link with no count kept, counts whole)
function Items:IsNewCopy(bag, slot, link)
	local key = Key(link)
	if not NewCountStore()[key] then return true end
	return NewSlots(key)[bag * 100 + slot] == true
end

-- everything picked up in the last hour: link -> time
function Items:Recent()
	return Store()
end

-- An item is picked up when it is new to you (the bug audit, 5 Dec 2026): its count in the bags went up, there is
-- more of that item in the bags than before (an item enchanted or socketed in the bag changes its link, not its
-- number), it was not worn a moment ago (a gear swap), and the bank is closed (taken out of the bank). Anything
-- older than an hour is forgotten; one out of the bags for a while is not (a sort moves each item out and back in:
-- the player, 6 Dec 2026, saw sorted shoulders miss the scrapper).

-- Items leave the bags for a moment and come back when the bags are sorted (the player, 5 Dec 2026: sorting put
-- everything into New) or an item is moved, sold and bought back: the most of each item held in the last minute
-- is what "more than before" is measured against.
local HELD_SECONDS = 60
local held = {} -- item -> {count, when}: the most held lately

local function HeldBefore(id, stamp)
	local before = idCounts[id] or 0
	local most = held[id]
	if most and stamp - most.when <= HELD_SECONDS and most.count > before then before = most.count end
	return before
end

local function NoteHeld(nowIds, stamp)
	for id, count in pairs(idCounts) do
		if (nowIds[id] or 0) < count then
			local most = held[id]
			if not most or stamp - most.when > HELD_SECONDS or most.count <= count then
				held[id] = {count = count, when = stamp}
			end
		end
	end
	for id, most in pairs(held) do
		if stamp - most.when > HELD_SECONDS then held[id] = nil end
	end
end

function Items:Learn(first)
	NoteWorn()
	local now, nowIds = CountBags()
	local acquired, newCount, stamp = Store(), NewCountStore(), time()
	newSlotsCache = {}
	if not first and not atBank then
		for link, count in pairs(now) do
			local id = ItemId(link)
			local before = id and HeldBefore(id, stamp)
			if count > (counts[link] or 0) and id and (nowIds[id] or 0) > before
				and not (takenOffAt[id] and stamp - takenOffAt[id] <= WORN_SECONDS) then
				if Stacks(link) then
					newCount[link] = nil
				else
					local added = math.min(count - (counts[link] or 0), nowIds[id] - before)
					newCount[link] = (acquired[link] and newCount[link] or 0) + added
				end
				acquired[link] = stamp
			end
		end
	end
	NoteHeld(nowIds, stamp)
	counts, idCounts = now, nowIds
	for link, when in pairs(acquired) do
		if stamp - when > RECENT_SECONDS then
			acquired[link] = nil
		end
	end
	for link in pairs(newCount) do
		if not acquired[link] then newCount[link] = nil end
	end
end

-- At login the bags are handed over bit by bit after PLAYER_ENTERING_WORLD; whatever arrives in that time was
-- already owned, not picked up. So the first count is taken only once the bags have been quiet for 3 seconds.
local SETTLE_SECONDS = 3
local settleLeft, settled = nil, false
local settle = CreateFrame("Frame")
settle:SetScript("OnUpdate", function(_, elapsed)
	if not settleLeft then return end
	settleLeft = settleLeft - elapsed
	if settleLeft <= 0 then
		settleLeft = nil
		settled = true
		Items:Learn(true)
	end
end)

-- After the bags change, count only once they are quiet: no slot locked (an item mid-move) and no change for half a
-- second. A sort moves items one after another, and mid-move an item is still in its old slot (locked) while already
-- shown in its new one: counted at once, items read twice, and a dozen looked like second copies just picked up (the
-- player's bags, 6 Dec 2026: "sorting completely fucked with my bags again"; the log had "1->2 (held 1): new" for
-- each item the sort moved)
local QUIET_SECONDS = 0.5
local quietLeft
local function AnyLocked()
	for bag = 0, 4 do
		for slot = 1, GetContainerNumSlots(bag) or 0 do
			local _, _, locked = GetContainerItemInfo(bag, slot)
			if locked then return true end
		end
	end
	return _G.CursorHasItem and CursorHasItem() or false
end
local quiet = CreateFrame("Frame")
quiet:SetScript("OnUpdate", function(_, elapsed)
	if not quietLeft then return end
	quietLeft = quietLeft - elapsed
	if quietLeft > 0 then return end
	if AnyLocked() then quietLeft = QUIET_SECONDS return end
	quietLeft = nil
	Items:Learn(false)
end)

local BANK_OPENS = {BANKFRAME_OPENED = true, GUILDBANKFRAME_OPENED = true}
local BANK_CLOSES = {BANKFRAME_CLOSED = true, GUILDBANKFRAME_CLOSED = true}

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("BAG_UPDATE")
events:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
for event in pairs(BANK_OPENS) do events:RegisterEvent(event) end
for event in pairs(BANK_CLOSES) do events:RegisterEvent(event) end
events:SetScript("OnEvent", function(_, event)
	if event == "PLAYER_EQUIPMENT_CHANGED" then
		NoteWorn()
	elseif BANK_OPENS[event] then
		atBank = true
	elseif BANK_CLOSES[event] then
		-- what the bank handed over is in the counts by now: nothing of it is new
		if settled then Items:Learn(true) end
		atBank = false
	elseif event == "PLAYER_ENTERING_WORLD" then
		if not settled then settleLeft = SETTLE_SECONDS end
	elseif settled then
		quietLeft = QUIET_SECONDS -- counted once the bags are quiet (see above)
	elseif settleLeft then
		settleLeft = SETTLE_SECONDS -- still being handed over: wait for quiet
	end
end)
