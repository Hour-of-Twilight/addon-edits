local icon = CreateFrame("Button", "HoTMarketMinimapButton", Minimap)
icon:SetSize(32,32)
icon:SetFrameStrata("MEDIUM")
icon:SetFrameLevel(Minimap:GetFrameLevel()+8)
icon:SetPoint("CENTER",Minimap,"BOTTOMLEFT",17,17)
icon:SetNormalTexture("Interface\\Icons\\INV_Misc_Gem_Amethyst_02")
icon:SetHighlightTexture("Interface\\AddOns\\HoT_Market\\Art\\FilterGlow","ADD")
icon:SetScript("OnClick",function() SlashCmdList.HOTMARKET() end)
icon:SetScript("OnEnter",function(self)
    GameTooltip:SetOwner(self,"ANCHOR_LEFT")
    GameTooltip:SetText("HoT Market")
    GameTooltip:AddLine("Click to open the market.")
    GameTooltip:Show()
end)
icon:SetScript("OnLeave",function() GameTooltip:Hide() end)

local panel=CreateFrame("Frame","HoTMarketOptions",UIParent)
panel.name="HoT Market"
panel:Hide()
local function centeredLine(text,size,offset)
    local line=panel:CreateFontString(nil,"ARTWORK","GameFontHighlight")
    local font,_,flags=line:GetFont()
    if font then line:SetFont(font,size,flags) end
    line:SetPoint("TOP",panel,"TOP",0,-offset)
    line:SetText(text)
end
centeredLine("|cffffd477HoT Market|r",28,38)
centeredLine("Version "..GetAddOnMetadata("HoT_Market","Version"),17,76)
centeredLine("Created by",16,130)
local authors=GetAddOnMetadata("HoT_Market","Author") or "Phil and OpenAI Codex"
centeredLine(authors:gsub("Phil","|cffffcf70Phil|r"):gsub("OpenAI Codex","|cff65e2d5OpenAI Codex|r"),22,157)

local function action(parent,x,y,w,text,fn)
    local b=CreateFrame("Button",nil,parent,"UIPanelButtonTemplate")
    b:SetHighlightTexture("Interface\\AddOns\\HoT_Market\\Art\\FilterGlow","ADD")
    b:SetSize(w,26)
    b:SetPoint("TOPLEFT",x,-y)
    b:SetText(text)
    b:SetScript("OnClick",fn)
    return b
end
InterfaceOptions_AddCategory(panel)
local function subpage(frameName,name)
    local page=CreateFrame("Frame",frameName,UIParent)
    page.name=name
    page.parent=panel.name
    page:Hide()
    local heading=page:CreateFontString(nil,"ARTWORK","GameFontNormalLarge")
    heading:SetPoint("TOPLEFT",18,-18)
    heading:SetText(name)
    InterfaceOptions_AddCategory(page)
    return page
end
local settings=subpage("HoTMarketSettingsPage","Settings")
local market=subpage("HoTMarketTradingPage","HoT Market")

local toggle=CreateFrame("CheckButton",nil,settings,"UICheckButtonTemplate")
toggle:SetSize(28,28)
toggle:SetPoint("TOPLEFT",18,-52)
local caption=settings:CreateFontString(nil,"ARTWORK","GameFontHighlight")
caption:SetPoint("LEFT",toggle,"RIGHT",4,0)
caption:SetText("Show minimap button")
local slider=CreateFrame("Slider","HoTMarketScaleSlider",settings,"OptionsSliderTemplate")
slider:SetPoint("TOPLEFT",24,-124)
slider:SetSize(250,16)
slider:SetMinMaxValues(70,150)
slider:SetValueStep(5)
HoTMarketScaleSliderLow:SetText("70%")
HoTMarketScaleSliderHigh:SetText("150%")
local function setMarketScale(percent)
    HoTMarketWindow:SetScale(percent/100)
    HoTMarketScaleSliderText:SetText("Market window size: "..percent.."%")
end
slider:SetScript("OnValueChanged",function(self,value)
    HoTMarketScalePercent=math.floor(value/5+0.5)*5
    setMarketScale(HoTMarketScalePercent)
end)
local function apply()
    toggle:SetChecked(not HoTMarketHideButton)
    if HoTMarketHideButton then icon:Hide() else icon:Show() end
    local percent=math.max(70,math.min(150,math.floor((tonumber(HoTMarketScalePercent) or 100)/5+0.5)*5))
    slider:SetValue(percent)
    setMarketScale(percent)
end
toggle:SetScript("OnClick",function(self)
    HoTMarketHideButton=not self:GetChecked()
    apply()
end)
local function openMarket()
    if DHOptionsFrame and DHOptionsFrame:IsShown() then DHOptionsFrame:Hide() end
    if InterfaceOptionsFrame and InterfaceOptionsFrame:IsShown() then HideUIPanel(InterfaceOptionsFrame) end
    if not HoTMarketWindow:IsShown() then SlashCmdList.HOTMARKET() end
    HoTMarketWindow:Raise()
end
local launch=action(panel,0,0,165,"Open Market",openMarket)
launch:ClearAllPoints()
launch:SetPoint("TOP",panel,"TOP",0,-215)
local guideButton=CreateFrame("Button",nil,market)
guideButton:SetSize(152,32)
guideButton:SetPoint("TOPRIGHT",-20,-10)
guideButton:SetNormalTexture("Interface\\AddOns\\HoT_Market\\Art\\Button")
guideButton:SetHighlightTexture("Interface\\AddOns\\HoT_Market\\Art\\FilterGlow","ADD")
guideButton:SetNormalFontObject(GameFontNormal)
guideButton:SetText("Open Market")
guideButton:SetScript("OnClick",openMarket)

local divider=market:CreateTexture(nil,"ARTWORK")
divider:SetPoint("TOPLEFT",18,-52)
divider:SetPoint("TOPRIGHT",-20,-52)
divider:SetHeight(1)
divider:SetTexture(0.65,0.50,0.25,0.65)

local scroll=CreateFrame("ScrollFrame","HoTMarketGuideScroll",market,"UIPanelScrollFrameTemplate")
scroll:SetPoint("TOPLEFT",18,-68)
scroll:SetPoint("BOTTOMRIGHT",-38,18)
local content=CreateFrame("Frame",nil,scroll)
content:SetSize(1,1)
scroll:SetScrollChild(content)
local sections={
    {"Find a trade",
     "Open the market here, from the minimap button, or with /hotmarket. Browse shows barter offers shared by online HoT Market players through a background channel. Each row pairs the item a player offers with the item and quantity they want in return. The number on each icon is the quantity."},
    {"How offers stay in sync",
     "HoT Market shares offer changes through a hidden chat channel. While online, sellers repeat their active offers about once a minute, so a newly joined market fills in gradually. Withdrawing an offer sends a removal message. An offer also expires after 190 seconds without an update. Browsing, searching, and filtering use the list on your computer."},
    {"Search and contact a seller",
     "Search by item or seller name. Choose Artifacts, Gems, or Crafting to filter by the offered item. Click the active filter again to show all categories. Hover over an icon to inspect the item. If the exchange suits you, click Whisper to arrange a meeting and complete the trade in the game's trade window."},
    {"Post or withdraw your offer",
     "In My Offer, use Choose offered item and Choose wanted item to pick both sides of the exchange. Both buttons use the same catalog, so you can list an item before you have it in your bags. Set both quantities and click Save Offer. Each character can have up to 3 active offers at once. Choose Offer 1, Offer 2, or Offer 3 before editing. Saving updates only that slot. Use Delete Offer on its Browse row or Withdraw Offer in the selected slot to remove it."},
    {"Discover artifacts in the Codex of Legends",
     "Open the Codex of Legends in the world and view its Artifacts page. HoT Market reads the discovered entries and also picks up visible rows as you scroll. It remembers their names across characters on this account. You can then search for those artifacts on either side of a trade. Undiscovered pages marked ??? have no name to list."},
    {"Why an artifact tooltip can be short",
     "A book entry can supply a name and icon before your client knows the actual item link. In that case the market tooltip reads 'Artifact - Codex of Legends'. Inspect the real item or click its item link in chat, then hover over the market entry again. Once the client can match the name to a link, the regular item tooltip shows its stats and effects. You can keep your existing offer."},
    {"When new artifacts are added",
     "The catalog grows from the live Codex. If the developers add an artifact through the same Codex system, open the book after the realm discovers it. HoT Market can learn the new entry without waiting for an addon update to a fixed item list."},
}
local blocks={}
for i,section in ipairs(sections) do
    local heading=content:CreateFontString(nil,"ARTWORK","GameFontNormalLarge")
    heading:SetText(section[1])
    local body=content:CreateFontString(nil,"ARTWORK","GameFontHighlight")
    body:SetJustifyH("LEFT")
    body:SetSpacing(2)
    body:SetText(section[2])
    blocks[i]={heading,body}
end
local function layoutGuide()
    local width=math.max(1,scroll:GetWidth()-8)
    content:SetWidth(width)
    local y=0
    for _,block in ipairs(blocks) do
        local heading,body=unpack(block)
        heading:SetPoint("TOPLEFT",0,-y)
        body:SetWidth(width)
        body:SetPoint("TOPLEFT",heading,"BOTTOMLEFT",0,-5)
        y=y+heading:GetStringHeight()+5+body:GetStringHeight()+18
    end
    content:SetHeight(y)
end
scroll:SetScript("OnSizeChanged",layoutGuide)
market:HookScript("OnShow",layoutGuide)
panel:RegisterEvent("PLAYER_LOGIN")
panel:SetScript("OnEvent",apply)
