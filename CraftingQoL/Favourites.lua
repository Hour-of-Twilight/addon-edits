-- Favourite items (the player, 6 Dec 2026: "the feature that diablo 4 has where you can favourite an item and it shows
-- a little banner on the item icon ... so they never get added to the scrapper"):
--
--   Alt + right-click an item in the bags or bank marks it as a favourite, or unmarks it. A favourite shows a small
--   Diablo 4-style banner in its icon's top-left corner, is never put in the scrapper, and if dragged in blocks
--   scrapping (the Scrap button greys out and its tooltip says why) until taken out.
--   Kept per character (GearForgeExtendedDB.favourites) by the item's exact code: WoW cannot tell identical copies
--   apart, so a copy identical in every way (enchant, gems, random stats) is a favourite too.
--
--   For other addons (HoT-UI's bags): GearForgeExtended:IsFavourite(link), GearForgeExtended:FavouriteBanner(button,
--   link) to show or hide the banner on any item button, and GearForgeExtended.OnFavouritesChanged, a function of
--   theirs called whenever a favourite is added or removed.

local _, GFE = ...

local _G = _G
local pairs = pairs
local GetContainerItemLink = GetContainerItemLink

local Favourites = {}
GFE.Favourites = Favourites

-- Diablo 4's favourite banner (6 Dec 2026, "can't you use the d4 banner?"): a short white pennant with a blue edge,
-- stitch lines down its sides and a dashed V over its swallowtail, its top on the icon's top border, near the left.
-- Set by the player on the "Favourite banner" page (tools/banner-editor), saved 6 Dec 2026 16.33: the picture
-- (32x64, the pennant in its top 40 rows) is the one the page drew, and its size and place are theirs. A new file
-- name for each new picture: the game keeps a loaded picture across /reload (an old name drew the old banner
-- stretched).
local BANNER = "Interface\\AddOns\\CraftingQoL\\Media\\FavouriteBanner"
local BANNER_WIDTH, BANNER_HEIGHT = 12, 22
local BANNER_LEFT, BANNER_UP = 2, 1        -- from the icon's top-left corner: 2 px in, 1 px up onto the border
local BANK = -1

local function Store()
	local saved = GFE:Saved()
	saved.favourites = saved.favourites or {}
	return saved.favourites
end

local function Key(link)
	return link and GFE.Items.Key(link)
end

function Favourites:Is(link)
	local key = Key(link)
	return key and Store()[key] and true or false
end

local function Say(text)
	_G.DEFAULT_CHAT_FRAME:AddMessage("|cffe8b63eCraftingQoL:|r "..text)
end

local refreshers = {}   -- what redraws the banners when the favourites change

local function Changed()
	for _, refresh in pairs(refreshers) do refresh() end
	local api = _G.GearForgeExtended
	if api and api.OnFavouritesChanged then api.OnFavouritesChanged() end
end

function Favourites:Toggle(link)
	local key = Key(link)
	if not key then return end
	local store = Store()
	if store[key] then
		store[key] = nil
		Say(link.." is no longer a favourite.")
	else
		store[key] = true
		Say(link.." is a favourite: it will never be scrapped.")
	end
	if GFE.Scrapper and GFE.Scrapper.DropFavourites then GFE.Scrapper:DropFavourites() end
	Changed()
	return store[key] and true or false
end

-- the banner on an item button: shown for a favourite, hidden otherwise
function Favourites:Banner(button, link)
	if not button then return end
	local banner = button.gfeFavourite
	if not self:Is(link) then
		if banner then banner:Hide() end
		return
	end
	if not banner then
		banner = button:CreateTexture(nil, "OVERLAY")
		banner:SetTexture(BANNER)
		banner:SetSize(BANNER_WIDTH, BANNER_HEIGHT)
		banner:SetPoint("TOPLEFT", button, "TOPLEFT", BANNER_LEFT, BANNER_UP)
		button.gfeFavourite = banner
	end
	banner:Show()
end

-- Alt + right-click on an item in the bags or the bank (the game sends any click with a modifier key here)
local function Clicked(button, which, bag)
	if which ~= "RightButton" or not _G.IsAltKeyDown or not IsAltKeyDown() then return end
	local slot = button:GetID()
	local link = GetContainerItemLink(bag, slot)
	if not link then return end
	Favourites:Toggle(link)
	Favourites:Banner(button, link)
end

-- the default bags and bank: banners drawn whenever they draw their items
local function DrawContainer(frame)
	if not frame or not frame.GetID then return end
	local bag = frame:GetID()
	local name = frame:GetName()
	for i = 1, frame.size or 0 do
		local button = _G[name.."Item"..i]
		if button then Favourites:Banner(button, GetContainerItemLink(bag, button:GetID())) end
	end
end

local function DrawBank()
	for i = 1, _G.NUM_BANKGENERIC_SLOTS or 28 do
		local button = _G["BankFrameItem"..i]
		if button then Favourites:Banner(button, GetContainerItemLink(BANK, i)) end
	end
end

local function DrawOpenBags()
	for i = 1, _G.NUM_CONTAINER_FRAMES or 13 do
		local frame = _G["ContainerFrame"..i]
		if frame and frame.IsShown and frame:IsShown() then DrawContainer(frame) end
	end
	if _G.BankFrame and BankFrame.IsShown and BankFrame:IsShown() then DrawBank() end
end
refreshers.default = DrawOpenBags

local hooks = CreateFrame("Frame")
hooks:RegisterEvent("PLAYER_LOGIN")
local hooked = false
hooks:SetScript("OnEvent", function()
	-- hooked once (a second hook would toggle a favourite twice per click)
	if hooked then return end
	hooked = true
	if _G.ContainerFrameItemButton_OnModifiedClick then
		hooksecurefunc("ContainerFrameItemButton_OnModifiedClick", function(button, which)
			Clicked(button, which, button:GetParent():GetID())
		end)
	end
	if _G.BankFrameItemButtonGeneric_OnModifiedClick then
		hooksecurefunc("BankFrameItemButtonGeneric_OnModifiedClick", function(button, which)
			Clicked(button, which, BANK)
		end)
	end
	if _G.ContainerFrame_Update then hooksecurefunc("ContainerFrame_Update", DrawContainer) end
	if _G.BankFrameItemButton_Update then
		hooksecurefunc("BankFrameItemButton_Update", function(button)
			if button and button.GetParent and button:GetParent() == _G.BankFrame then
				Favourites:Banner(button, GetContainerItemLink(BANK, button:GetID()))
			end
		end)
	end
end)

-- what other addons may ask
local api = _G.GearForgeExtended or {}
_G.GearForgeExtended = api
function api:IsFavourite(link) return Favourites:Is(link) end
function api:FavouriteBanner(button, link) return Favourites:Banner(button, link) end
