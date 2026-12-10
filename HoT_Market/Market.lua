local channel = "HoTMarketSync"
local received = {}
local channelID, elapsed, retry, heartbeat = 0, 0, 0, 0
local pending, online, refresh
local browseDirty=true

local function number(value, limit)
    local n = tonumber(value)
    return n and n >= 1 and n <= limit and n == math.floor(n) and n
end

local function codexName(key)
    if type(key)=="string" and key:sub(1,1)=="@" then return key:sub(2) end
end
local function itemKey(value)
    local name=codexName(value)
    if name and #name>0 and #name<=100 and not name:find("[~|%c]") then return value end
    return number(value,2147483647)
end
local maxAlternatives=3
local function decode(data)
    if type(data)~="string" or #data>240 then return end
    local wanted,qty,rest=data:match("^L~([^~]+)~(%d+)(.*)$")
    if wanted then
        wanted,qty=itemKey(wanted),number(qty,9999)
        if not wanted or not qty then return end
        local alternatives={}
        while rest~="" do
            local id,count,tail=rest:match("^~([^~]+)~(%d+)(.*)$")
            id,count=itemKey(id),number(count,9999)
            if not id or not count or #alternatives>=maxAlternatives then return end
            alternatives[#alternatives+1]={id,count}
            rest=tail
        end
        return {wanted=wanted,qty=qty,alternatives=alternatives}
    end
    local a,b,c,d=data:match("^O:(%d+):(%d+):(%d+):(%d+)$")
    if not a then a,b,c,d=data:match("^N~([^~]+)~(%d+)~([^~]+)~(%d+)$") end
    a,c=itemKey(a),itemKey(c)
    b,d=number(b,9999),number(d,9999)
    if a and b and c and d then return {wanted=c,qty=d,alternatives={{a,b}}} end
end
local function marketInfo(key)
    local name=codexName(key)
    if name then
        local cached,link=GetItemInfo(name)
        return name,cached==name and link or nil
    end
    return GetItemInfo(key)
end
local function marketTooltip(key)
    local name=codexName(key)
    if name then
        local _,link=marketInfo(key)
        if link then GameTooltip:SetHyperlink(link) else
            GameTooltip:SetText(name)
            GameTooltip:AddLine("Artifact - Codex of Legends",1,0.82,0.4)
        end
    else GameTooltip:SetHyperlink("item:"..key) end
end

local selectedSlot=1
local slotCount=3
local function offers()
    if type(HoTMarketOffer)~="table" then
        local old=HoTMarketOffer
        HoTMarketOffer={}
        if decode(old) then HoTMarketOffer[1]=old end
    end
    return HoTMarketOffer
end
local function share(slot)
    pending=pending or {}
    pending[slot]=true
end
local function announceOffers()
    for slot=1,slotCount do
        if offers()[slot] then share(slot) end
    end
end
local function wireMessage(slot)
    local prefix=slot==1 and "HM1 " or ("HM2 "..slot.." ")
    return prefix..(offers()[slot] or "X")
end
local function receiveOffer(sender,data)
    local slot,payload=data:match("^HM2 ([23]) (.+)$")
    if slot then slot=tonumber(slot) else slot,payload=1,data:match("^HM1 (.+)$") end
    local key=sender.."#"..slot
    local previous=received[key]
    if previous and previous.payload==payload then
        previous.time=GetTime()
        return
    end
    local offer=decode(payload)
    if offer then
        received[key]={owner=sender,slot=slot,offer=offer,time=GetTime(),payload=payload}
        browseDirty=true
    elseif previous and payload=="X" then
        received[key]=nil
        browseDirty=true
    end
end

local function detachChannel()
    for i=1,NUM_CHAT_WINDOWS do
        local frame = _G["ChatFrame"..i]
        if frame and frame.channelList then
            for _,name in pairs(frame.channelList) do
                if type(name) == "string" and name:lower() == channel:lower() then
                    ChatFrame_RemoveChannel(frame,name)
                    break
                end
            end
        end
    end
end

local function clearMarketTarget(box)
    if not box or box:GetAttribute("chatType") ~= "CHANNEL" or box:GetText() ~= "" then return end
    local target = box:GetAttribute("channelTarget")
    if not target then return end
    local _,name = GetChannelName(target)
    if not name or name:lower() ~= channel:lower() then return end
    if box:GetAttribute("stickyType") == "CHANNEL" then box:SetAttribute("stickyType","SAY") end
    box:SetAttribute("chatType","SAY")
    ChatEdit_UpdateHeader(box)
end
hooksecurefunc("ChatEdit_UpdateHeader",clearMarketTarget)

local function syncChannel()
    local id = GetChannelName(channel) or 0
    if id ~= channelID then
        channelID = id
        if id > 0 then
            detachChannel()
            for i=1,NUM_CHAT_WINDOWS do
                local frame = _G["ChatFrame"..i]
                if frame then clearMarketTarget(frame.editBox) end
            end
        end
        wipe(received)
        browseDirty=true
        announceOffers()
    end
    if id == 0 and GetTime() >= retry then
        retry = GetTime() + 30
        JoinTemporaryChannel(channel,nil,nil,1)
    end
end

local function hideMarketMessage(_, _, _, _, _, display, _, _, _, _, base)
    if base and base:lower() == channel:lower() then return true end
    return display and display:lower():gsub("^%d+%.%s*","") == channel:lower()
end
for _,event in ipairs({"CHAT_MSG_CHANNEL","CHAT_MSG_CHANNEL_NOTICE","CHAT_MSG_CHANNEL_NOTICE_USER","CHAT_MSG_CHANNEL_JOIN","CHAT_MSG_CHANNEL_LEAVE"}) do
    ChatFrame_AddMessageEventFilter(event, hideMarketMessage)
end

local f = CreateFrame("Frame", "HoTMarketWindow", UIParent)
f:SetSize(793,496)
f:SetClampedToScreen(true)
f:SetPoint("CENTER")
f:SetFrameStrata("DIALOG")
local art="Interface\\AddOns\\HoT_Market\\Art\\"
local function artwork(owner,name,x,y,w,h,layer)
    local t=owner:CreateTexture(nil,layer or "ARTWORK")
    t:SetTexture(art..name)
    t:SetPoint("TOPLEFT",owner,"TOPLEFT",x,-y)
    t:SetSize(w,h)
    return t
end
-- Keep the logo and footer at their native scale in both window heights.
local middle,bottom={},{}
local split=200
for i=1,2 do
    local x=(i-1)*396.5
    local texture="Frame"..(i-1)
    local top=artwork(f,texture,x,0,396.5,split,"BACKGROUND")
    top:SetTexCoord(0,1,0,split/496)
    middle[i]=artwork(f,texture,x,split,396.5,80,"BACKGROUND")
    middle[i]:SetTexCoord(0,1,split/496,(split+1)/496)
    bottom[i]=artwork(f,texture,x,split,396.5,496-split,"BACKGROUND")
    bottom[i]:SetTexCoord(0,1,split/496,1)
end
local function sizeMarket(isBrowse)
    local extra=isBrowse and 0 or 80
    f:SetHeight(496+extra)
    for i=1,2 do
        if isBrowse then middle[i]:Hide() else middle[i]:Show() end
        bottom[i]:SetPoint("TOPLEFT",f,"TOPLEFT",(i-1)*396.5,-split-extra)
    end
end
f:SetMovable(true)
f:EnableMouse(true)
f:RegisterForDrag("LeftButton")
f:SetScript("OnDragStart", f.StartMoving)
f:SetScript("OnDragStop", f.StopMovingOrSizing)
f:Hide()
tinsert(UISpecialFrames, "HoTMarketWindow")

local parent = f
local function label(x, y, value, font)
    local t = parent:CreateFontString(nil, "OVERLAY", font or "GameFontNormal")
    t:SetPoint("TOPLEFT", x, -y)
    t:SetText(value)
    return t
end
local function hit(owner,x,y,w,h,click)
    local b=CreateFrame("Button",nil,owner)
    b:SetSize(w,h)
    b:SetPoint("TOPLEFT",owner,"TOPLEFT",x,-y)
    b:SetScript("OnClick",click)
    b:SetHighlightTexture(art.."FilterGlow","ADD")
    return b
end
local function button(x,y,w,caption,click)
    local b=hit(parent,x,y,w,23,click)
    b:SetNormalTexture(art.."Button")
    b:SetNormalFontObject(GameFontNormal)
    b:SetDisabledFontObject(GameFontDisable)
    b:SetText(caption)
    return b
end
local function field(x,y,w)
    local e = CreateFrame("EditBox", nil, parent)
    e:SetSize(w,24)
    e:SetPoint("TOPLEFT",x,-y)
    local pixel = "Interface\\Buttons\\WHITE8X8"
    e:SetBackdrop({bgFile=pixel, edgeFile=pixel, edgeSize=1, insets={left=1,right=1,top=1,bottom=1}})
    e:SetBackdropColor(0.04,0.04,0.06,1)
    e:SetBackdropBorderColor(0.48,0.43,0.34,1)
    e:SetFontObject(ChatFontNormal)
    e:SetTextInsets(5,5,0,0)
    e:SetScript("OnEditFocusGained",function(self) self:SetBackdropBorderColor(1,0.82,0.25,1) end)
    e:SetScript("OnEditFocusLost",function(self) self:SetBackdropBorderColor(0.48,0.43,0.34,1) end)
    e:SetAutoFocus(false)
    e:SetScript("OnEscapePressed",e.ClearFocus)
    e:SetScript("OnEnterPressed",e.ClearFocus)
    return e
end
local close=hit(f,736,82,24,26,function() f:Hide() end)
local function content()
    local panel=CreateFrame("Frame",nil,f)
    panel:SetPoint("TOPLEFT",0,0)
    panel:SetPoint("BOTTOMRIGHT")
    return panel
end
local browse,editor=content(),content()
editor:ClearAllPoints()
editor:SetPoint("TOPLEFT",f,"TOPLEFT",16,-113)
editor:SetPoint("BOTTOMRIGHT",f,"BOTTOMRIGHT",-16,0)
local surface=editor:CreateTexture(nil,"BACKGROUND")
surface:SetTexture(0.016,0.06,0.06,1)
surface:SetPoint("TOPLEFT",16,-28)
surface:SetPoint("BOTTOMRIGHT",-16,42)
local offerTabs=artwork(f,"OfferTabs",32,102.5,230,37.5,"ARTWORK")
local browseTab,offerTab
local function selectTab(isBrowse)
    sizeMarket(isBrowse)
    if isBrowse then
        editor:Hide()
        browse:Show()
        browseTab:Disable()
        offerTab:Enable()
        offerTabs:Hide()
    else
        browse:Hide()
        editor:Show()
        offerTab:Disable()
        browseTab:Enable()
        offerTabs:Show()
    end
end
browseTab=hit(f,40,110.5,107,29,function() selectTab(true) end)
offerTab=hit(f,150.5,113,102,26.5,function() selectTab(false) end)
parent=editor
local function sectionBox(x,y,w,h)
    local bg=editor:CreateTexture(nil,"BORDER")
    bg:SetPoint("TOPLEFT",x,-y)
    bg:SetSize(w,h)
    bg:SetTexture(0.035,0.105,0.105,1)
    local rule=editor:CreateTexture(nil,"ARTWORK")
    rule:SetPoint("TOPLEFT",bg,"TOPLEFT")
    rule:SetPoint("TOPRIGHT",bg,"TOPRIGHT")
    rule:SetHeight(1)
    rule:SetTexture(0.54,0.43,0.24,0.8)
    return box
end
sectionBox(26,42,110,134)
sectionBox(146,42,282,134)
sectionBox(442,42,292,134)
label(38,52,"My offers")
label(160,54,"Offer alternatives","GameFontNormalLarge")
label(456,54,"Wanted item","GameFontNormalLarge")
local function itemFields(x,y,width,qtyX,qtyWidth)
    local e, qty = field(x,y,width), field(qtyX,y,qtyWidth)
    qty:SetJustifyH("CENTER")
    qty:SetNumeric(true)
    qty:SetMaxLetters(4)
    qty:SetText("1")
    e:SetScript("OnReceiveDrag",function()
        local kind,id,link = GetCursorInfo()
        if kind == "item" then e:SetText(link or tostring(id)) ClearCursor() end
    end)
    return e,qty
end
label(160,73,"Item (optional)","GameFontHighlightSmall")
label(315,73,"Qty","GameFontHighlightSmall")
local giveFields={}
for i=1,maxAlternatives do
    local item,qty=itemFields(160,88+(i-1)*27,148,315,38)
    giveFields[i]={item=item,qty=qty}
end
label(456,82,"Item","GameFontHighlightSmall")
label(660,82,"Qty","GameFontHighlightSmall")
local want,wantQty = itemFields(456,99,194,660,49)

local status = label(38,400,"","GameFontHighlightSmall")
local function itemID(e)
    local s = e:GetText()
    if s==e.selectedName then return e.selectedID end
    return number(s:match("item:(%d+)") or s:match("^%s*(%d+)%s*$"),2147483647)
end
button(603,392,130,"Save Offer",function()
    local wanted,qty=itemID(want),number(wantQty:GetText(),9999)
    if not wanted or not qty then
        status:SetText("Choose a wanted item and enter a quantity from 1 to 9999.")
        return
    end
    local alternatives={}
    for i,fields in ipairs(giveFields) do
        if fields.item:GetText():find("%S") then
            local id,count=itemID(fields.item),number(fields.qty:GetText(),9999)
            if not id or not count then
                status:SetText("Check the offered item and quantity in row "..i..".")
                return
            end
            alternatives[#alternatives+1]={id,count}
        end
    end
    local payload
    if #alternatives==1 then
        local id,count=unpack(alternatives[1])
        if codexName(id) or codexName(wanted) then
            payload=table.concat({"N",id,count,wanted,qty},"~")
        else
            payload=string.format("O:%d:%d:%d:%d",id,count,wanted,qty)
        end
    else
        local parts={"L",wanted,qty}
        for _,option in ipairs(alternatives) do
            parts[#parts+1]=option[1]
            parts[#parts+1]=option[2]
        end
        payload=table.concat(parts,"~")
    end
    if #payload>240 then
        status:SetText("Listing too long. Use fewer alternatives or item links.")
        return
    end
    offers()[selectedSlot]=payload
    share(selectedSlot)
    refresh()
    status:SetText(#alternatives==0 and "Your wanted listing has been saved." or "Your offer has been saved.")
end)
local loadSlot
local function withdrawOffer(slot)
    offers()[slot]=nil
    share(slot)
    if slot==selectedSlot then loadSlot(slot) end
    refresh()
    status:SetText("Your offer has been withdrawn.")
end
button(458,392,134,"Withdraw Offer",function() withdrawOffer(selectedSlot) end)
local catalog = {
    Artifacts = {
        [98124] = "Underlight Angler",
        [1001883] = "Everhowl",
        [1002941] = "Blade of Wizardry",
        [1003372] = "Edgemaster's Handguards",
        [1005827] = "Nagelring",
        [1007630] = "Martyr's Ash",
        [1008371] = "Lucky Fishing Hat",
        [1008711] = "Arrowsong",
        [1023934] = "Hands of Reckoning",
        [1023936] = "Gallywix's Weighted Die",
        [1029470] = "Everhowl",
        [1030101] = "Timeless Lotus",
        [1040596] = "Nagelring",
        [1050739] = "Blade of Eternal Darkness",
        [1054237] = "Thousand Cuts",
        [1056921] = "Edgemaster's Handguards",
        [1057572] = "Ironfoe",
        [1059469] = "The Barbed Heart",
        [1064904] = "Everhowl",
        [1069670] = "Gallywix's Weighted Die",
        [1094509] = "Thousand Cuts",
        [1096751] = "Pendulum Band",
        [1098580] = "Siphonweave Vestments",
        [1098815] = "Ironfoe",
        [1100813] = "Hurricane",
        [1102715] = "Gallywix's Weighted Die",
        [1110330] = "Edgemaster's Handguards",
        [1112953] = "Blade of Wizardry",
        [1153645] = "Flurry Axe",
        [1163949] = "Overflowing Chalice",
        [1165251] = "Briarbound Hauberk",
    },
    Gems = {
        [70002] = "Gem of Curse of the Elements",
        [70016] = "Gem of Shield Wall",
        [70039] = "Gem of Bloodlust",
        [70046] = "Gem of Wrath of Air Totem",
        [70064] = "Gem of Windfury Totem",
        [70115] = "Gem of Seal of Wisdom",
        [70133] = "Gem of Innervate",
        [70145] = "Gem of Avenging Wrath",
        [70149] = "Gem of Pain Suppression",
        [70192] = "Gem of Bladestorm",
        [70206] = "Gem of Frostfire Bolt",
        [70213] = "Gem of Hellfire",
        [70255] = "Gem of Tranquility",
        [70262] = "Gem of Hemorrhage",
        [70291] = "Gem of Hysteria",
        [70321] = "Gem of Hunger For Blood",
        [70322] = "Gem of Killing Spree",
        [70329] = "Gem of Mind Sear",
        [70339] = "Gem of Judgement of Wisdom",
        [70347] = "Gem of Vampiric Blood",
        [70356] = "Gem of Tricks of the Trade",
        [70360] = "Gem of Wind Shear",
        [70371] = "Gem of Thunderstorm",
        [70373] = "Gem of Chaos Bolt",
        [70374] = "Gem of Lava Burst",
        [70405] = "Gem of Starfire",
        [70708] = "Gem of Aura of Haste",
        [70710] = "Gem of Aura of Eternity",
        [98178] = "Gem of Aura of Pride",
        [98185] = "Gem of Chaos Strike",
        [98191] = "Gem of Citadel Breaker",
        [98192] = "Gem of Hand of Guidance",
        [98196] = "Gem of Cataclysm",
        [99080] = "Gem of Death Strike",
    },
    -- Only explicitly listed materials belong to the Crafting picker and browse filter.
    Crafting = {
        [59986] = "Curious Gemstone",
        [59987] = "Exceptional Gemstone",
        [59988] = "Majestic Gemstone",
        [59989] = "Fabled Gemstone",
        [63000] = "Chromatic Sphere",
        [63002] = "Chromatic Sphere",
        [80008] = "Hourglass Dust",
        [80007] = "Orb of Unmaking",
        [59996] = "Fabled Shard",
        [59998] = "Curious Shard",
        [59999] = "Exceptional Shard",
        [60000] = "Majestic Shard",
    },
}
local picker=CreateFrame("Frame",nil,editor)
picker:SetPoint("TOPLEFT",0,-190)
picker:SetPoint("BOTTOMRIGHT")
local target, choices, category, first
local categories={"Artifacts","Gems","Crafting"}
local function showSelection(box,id,name)
    local _,link=marketInfo(id)
    if not name and not link then
        for _,items in pairs(catalog) do
            if items[id] then name=items[id] break end
        end
    end
    box.selectedID=id
    box.selectedName=link or name or tostring(id)
    box:SetText(box.selectedName)
end
local slotButtons={}
loadSlot=function(slot)
    selectedSlot=slot
    local v=decode(offers()[slot])
    for i,tab in ipairs(slotButtons) do
        if i==slot then tab:LockHighlight() else tab:UnlockHighlight() end
    end
    picker:Hide()
    status:SetText("")
    for i,fields in ipairs(giveFields) do
        local option=v and v.alternatives[i]
        if option then
            showSelection(fields.item,option[1])
        else
            fields.item.selectedName,fields.item.selectedID=nil,nil
            fields.item:SetText("")
        end
        fields.qty:SetText(option and option[2] or "1")
    end
    if v then
        showSelection(want,v.wanted)
        wantQty:SetText(v.qty)
    else
        want.selectedName,want.selectedID=nil,nil
        want:SetText("")
        wantQty:SetText("1")
    end
end
for slot=1,slotCount do
    slotButtons[slot]=button(37,76+(slot-1)*31,88,"Offer "..slot,function()
        if slot~=selectedSlot then loadSlot(slot) end
    end)
end
local prismaticNames={}
local prismaticCategory
local function rememberGem(id,name)
    if type(id)~="number" or type(name)~="string" or name=="" or catalog.Crafting[id] or catalog.Gems[id] then return false end
    catalog.Gems[id]=name
    HoTMarketKnownPrismaticGems[id]=name
    return true
end
local function loadPrismaticGems()
    if not prismaticCategory then
        for _,id in ipairs(GetCategoryList() or {}) do
            if GetCategoryInfo(id)=="Prismatic Gems" then
                prismaticCategory=id
                break
            end
        end
    end
    if not prismaticCategory then return end
    for index=1,GetCategoryNumAchievements(prismaticCategory) do
        local achievement,name=GetAchievementInfo(prismaticCategory,index)
        if achievement and name then
            prismaticNames[name]=true
            local found=false
            for i=1,GetAchievementNumCriteria(achievement) do
                local _,kind,_,_,_,_,_,asset=GetAchievementCriteriaInfo(achievement,i)
                -- Own Item (36) and Loot Item (42) store the item ID as their asset.
                local id=number(asset,2147483647)
                if id and not catalog.Crafting[id] and (kind==36 or kind==42) then
                    rememberGem(id,GetItemInfo(id) or name)
                    found=true
                end
            end
            if not found then
                local itemName,link=GetItemInfo(name)
                local id=link and tonumber(link:match("item:(%d+)"))
                if id and itemName==name then rememberGem(id,name) end
            end
        end
    end
end
local function categoryOf(id,name,kind,subtype,quality)
    if catalog.Crafting[id] then return "Crafting" end
    if catalog.Gems[id] or prismaticNames[name] or
       ((kind=="Gem" or kind=="Gems") and subtype=="Prismatic" and name and name:match("^Gem of ")) then
        return "Gems"
    end
    if catalog.Artifacts[id] or codexName(id) then return "Artifacts" end

    if quality==6 or (quality==7 and (kind=="Armor" or kind=="Weapon")) then return "Artifacts" end
end
local function rememberArtifact(id,name,kind,subtype,quality)
    if not name or not HoTMarketKnownArtifacts or catalog.Artifacts[id] then return end
    if categoryOf(id,name,kind,subtype,quality)=="Artifacts" then
        catalog.Artifacts[id]=name
        HoTMarketKnownArtifacts[id]=name
    end
end

local discovery=CreateFrame("Frame")
discovery:RegisterEvent("ADDON_LOADED")
discovery:SetScript("OnEvent",function(self,event,addon)
    if event=="PLAYER_LOGIN" then
        self:UnregisterEvent("PLAYER_LOGIN")
        loadPrismaticGems()
        return
    end
    if addon~="HoT_Market" then return end
    self:UnregisterEvent("ADDON_LOADED")
    self:RegisterEvent("PLAYER_LOGIN")
    if type(HoTMarketKnownPrismaticGems)~="table" then HoTMarketKnownPrismaticGems={} end
    for id,name in pairs(HoTMarketKnownPrismaticGems) do
        if type(id)=="number" and type(name)=="string" and not catalog.Crafting[id] then catalog.Gems[id]=name end
    end
    if type(HoTMarketKnownArtifacts)~="table" then HoTMarketKnownArtifacts={} end
    for id,name in pairs(HoTMarketKnownArtifacts) do
        if type(name)=="string" and (type(id)=="number" or codexName(id)==name) then catalog.Artifacts[id]=name end
    end
end)

local codexIcons={}
local onCatalogChange
local function recordCodexArtifact(name,icon)
    if type(name)~="string" or name=="" or name=="???" or name==UNKNOWN then return false end
    local key=itemKey("@"..name)
    if not key then return false end
    local added=not catalog.Artifacts[key]
    catalog.Artifacts[key]=name
    HoTMarketKnownArtifacts[key]=name
    if icon then codexIcons[key]=icon end
    return added
end

local function readCodexEntries(count)
    local changed=false
    for index=1,count do
        local name,_,display,_,_,effects=GetCodexEntryInfo(2,index)
        if name=="" and (effects or 0)>0 and GetSpellNameById and GetCodexEntryEffect then
            local spell=GetCodexEntryEffect(2,index,1)
            if spell then name=GetSpellNameById(spell) end
        end
        local icon
        if display and display>0 and TransmogGetDisplayIcon then icon=TransmogGetDisplayIcon(display) end
        if recordCodexArtifact(name,icon) then changed=true end
    end
    return changed
end

-- CodexUI creates its named rows lazily and reuses them when scrolling.
local bookWatcher=CreateFrame("Frame")
local bookElapsed,lastCount=0,nil
bookWatcher:SetScript("OnUpdate",function(_,dt)
    bookElapsed=bookElapsed+dt
    if bookElapsed<0.25 then return end
    bookElapsed=0
    if not CodexFrame or not CodexFrame:IsVisible() then lastCount=nil return end
    if type(HoTMarketKnownArtifacts)~="table" then return end
    local changed=false
    for index=1,9 do
        local row=_G["CodexFrameRow"..index]
        local entry=row and row.entry
        if row and row:IsVisible() and entry and entry.category==2 and not entry.unknown then
            if recordCodexArtifact(entry.name,entry.icon) then changed=true end
        end
    end
    if type(GetCodexInfo)=="function" and type(GetCodexEntryInfo)=="function" then
        local ok,_,count=pcall(GetCodexInfo)
        if ok and type(count)=="number" and count>0 and count~=lastCount then
            local success,added=pcall(readCodexEntries,count)
            if success then lastCount=count end
            if success and added then changed=true end
        end
    end
    if changed and onCatalogChange then onCatalogChange() end
end)
local awaiting={}
local function inspectLink(link)
    local id=type(link)=="string" and tonumber(link:match("item:(%d+)"))
    if not id or catalog.Artifacts[id] then return end
    local name,_,quality,_,_,kind,subtype=GetItemInfo(id)
    if name then
        if categoryOf(id,name,kind,subtype,quality)=="Gems" then
            if rememberGem(id,name) and onCatalogChange then onCatalogChange() end
        else
            rememberArtifact(id,name,kind,subtype,quality)
        end
        awaiting[id]=nil
    elseif not awaiting[id] then
        awaiting[id]=GetTime()+10
        discovery:Show()
    end
end
local elapsedSinceCheck=0
discovery:Hide()
discovery:SetScript("OnUpdate",function(self,dt)
    elapsedSinceCheck=elapsedSinceCheck+dt
    if elapsedSinceCheck<0.5 then return end
    elapsedSinceCheck=0
    for id,deadline in pairs(awaiting) do
        if GetTime()>=deadline then awaiting[id]=nil else inspectLink("item:"..id) end
    end
    if not next(awaiting) then self:Hide() end
end)
local function observeTooltip(tip)
    local _,link=tip:GetItem()
    inspectLink(link)
end
for _,tip in ipairs({GameTooltip,ItemRefTooltip}) do
    tip:HookScript("OnTooltipSetItem",observeTooltip)
    hooksecurefunc(tip,"SetHyperlink",function(_,link) inspectLink(link) end)
end

local function loadChoices()
    choices={Artifacts={},Gems={},Crafting={}}
    for group,items in pairs(catalog) do
        for id,name in pairs(items) do choices[group][id]=name end
    end
    local function add(id,bagLink)
        if not id then return end
        local name,_,quality,_,_,kind,subtype=marketInfo(bagLink or id)
        name=name or (bagLink and bagLink:match("|h%[(.-)%]|h"))
        local group=categoryOf(id,name,kind,subtype,quality)
        if group=="Artifacts" then rememberArtifact(id,name,kind,subtype,quality) end
        if group=="Gems" then rememberGem(id,name) end
        if group and name then choices[group][id]=name end
    end
    for bag=0,NUM_BAG_SLOTS do
        for slot=1,GetContainerNumSlots(bag) do
            local link=GetContainerItemLink(bag,slot)
            if link then add(tonumber(link:match("item:(%d+)")),link) end
        end
    end
    for _,entry in pairs(received) do
        add(entry.offer.wanted)
        for _,option in ipairs(entry.offer.alternatives) do add(option[1]) end
    end
end
parent=picker
local catalogBackground=picker:CreateTexture(nil,"BACKGROUND")
catalogBackground:SetPoint("TOPLEFT",26,0)
catalogBackground:SetSize(708,198)
catalogBackground:SetTexture(0.028,0.088,0.088,1)
local tabs,lines={},{}
label(38,6,"Item catalog","GameFontNormalLarge")
local searchBox=field(546,40,174)
label(500,46,"Search")
local message=label(38,82,"","GameFontHighlightSmall")
local repaint
for i,group in ipairs(categories) do
    tabs[group]=button(38+(i-1)*105,40,97,group,function()
        if category==group then return end
        category=group
        first=1
        repaint()
    end)
end
local function showChoiceTooltip(line)
    if not line.id then return end
    GameTooltip:SetOwner(line,"ANCHOR_CURSOR")
    marketTooltip(line.id)
    GameTooltip:Show()
end
local function hideChoiceTooltip(line)
    if GameTooltip:GetOwner()==line then GameTooltip:Hide() end
end
for i=1,6 do
    local x=38+((i-1)%2)*346
    local y=76+math.floor((i-1)/2)*29
    lines[i]=button(x,y,336,"",function(self)
        showSelection(target,self.id,self:GetText())
        target:ClearFocus()
        picker:Hide()
    end)
    lines[i]:SetScript("OnEnter",showChoiceTooltip)
    lines[i]:SetScript("OnLeave",hideChoiceTooltip)
    lines[i]:SetScript("OnHide",hideChoiceTooltip)
end
local back=button(536,168,88,"Previous",function() first=first-#lines repaint() end)
local forward=button(632,168,88,"Next",function() first=first+#lines repaint() end)
local catalogPage=picker:CreateFontString(nil,"OVERLAY","GameFontHighlight")
catalogPage:SetPoint("RIGHT",back,"LEFT",-12,0)
repaint=function()
    if not choices then return end
    local matches={}
    local query=searchBox:GetText():lower()
    local byName={}
    for id,name in pairs(choices[category]) do
        local key=name:lower()
        if key:find(query,1,true) or tostring(id):find(query,1,true) then
            local current=byName[key]
            if not current or (type(id)=="number" and (type(current.id)~="number" or id<current.id)) then
                byName[key]={id=id,name=name}
            end
        end
    end
    for _,item in pairs(byName) do matches[#matches+1]=item end
    table.sort(matches,function(a,b)
        if a.name==b.name then return a.id<b.id end
        return a.name<b.name
    end)
    for group,tab in pairs(tabs) do
        if group==category then tab:LockHighlight() else tab:UnlockHighlight() end
    end
    message:SetText(#matches==0 and "No matching items in the catalog." or "")
    local pages=math.ceil(#matches/#lines)
    local current=math.min(pages,math.floor((first-1)/#lines)+1)
    first=math.max(1,(current-1)*#lines+1)
    catalogPage:SetFormattedText("Page %d of %d",current,pages)
    for i,line in ipairs(lines) do
        local item=matches[first+i-1]
        if item then
            local changed=line.id~=item.id
            line.id=item.id
            line:SetText(item.name)
            line:Show()
            if changed and GameTooltip:GetOwner()==line then showChoiceTooltip(line) end
        else line:Hide() end
    end
    if first>1 then back:Enable() else back:Disable() end
    if current<pages then forward:Enable() else forward:Disable() end
end
onCatalogChange=function()
    browseDirty=true
    if picker:IsVisible() then
        loadChoices()
        repaint()
    end
end
searchBox:SetScript("OnTextChanged",function() first=1 repaint() end)
local pickerButtons={}
local function markPickerTarget()
    for box,b in pairs(pickerButtons) do
        if picker:IsVisible() and box==target then b:LockHighlight() else b:UnlockHighlight() end
    end
end
local function openPicker(box)
    target=box
    loadPrismaticGems()
    loadChoices()
    first=1
    category=categories[1]
    for _,group in ipairs(categories) do
        if next(choices[group]) then category=group break end
    end
    searchBox:SetText("")
    repaint()
    picker:Show()
    markPickerTarget()
end
picker:Hide()
picker:RegisterEvent("BAG_UPDATE")
picker:SetScript("OnEvent",function(self)
    if self:IsVisible() then
        loadChoices()
        first=1
        repaint()
    end
end)
parent=editor
local function pickerButton(box,x,y,width,caption)
    local b=button(x,y,width,caption,function() openPicker(box) end)
    pickerButtons[box]=b
end
for i,fields in ipairs(giveFields) do
    pickerButton(fields.item,360,88+(i-1)*27,57,"Choose")
end
pickerButton(want,456,136,182,"Choose wanted item")
label(456,161,"Leave offers blank to list a wanted item.","GameFontHighlightSmall")
picker:HookScript("OnShow",markPickerTarget)
picker:HookScript("OnHide",markPickerTarget)
parent=browse
artwork(browse,"BrowseHeader",30,140,733,79,"BACKGROUND")
local search=field(73,153,309)
search:SetBackdrop(nil)
local searchCover=search:CreateTexture(nil,"BACKGROUND")
searchCover:SetAllPoints()
searchCover:SetTexture(0.02,0.06,0.06,1)
searchCover:Hide()
local activeFilter
local filterButtons={}
-- Interior bounds in the 1024 x 128 BrowseHeader texture, inset past the bevels.
local filterBounds={Artifacts={524,677},Gems={707,839},Crafting={868,1010}}
for _,group in ipairs(categories) do
    local bounds=filterBounds[group]
    local btn=hit(browse,30+bounds[1]*733/1024,140+21*79/128,
        (bounds[2]-bounds[1])*733/1024,32*79/128,function()
        if activeFilter==group then activeFilter=nil else activeFilter=group end
        refresh()
    end)
    local rim=btn:GetHighlightTexture()
    rim:ClearAllPoints()
    rim:SetPoint("TOPLEFT",-5,4)
    rim:SetPoint("BOTTOMRIGHT",5,-4)
    filterButtons[group]=btn
end
local rows,offset={},0
local page=label(388,450,"","GameFontHighlightSmall")
local empty=label(140,249,"","GameFontHighlight")
local function cell(x,y,width)
    local text=label(x,y,"","GameFontHighlight")
    local font,_,flags=text:GetFont()
    text:SetFont(font,15,flags)
    text:SetWidth(width)
    text:SetJustifyH("LEFT")
    text:SetWordWrap(true)
    text:SetHeight(36)
    text:SetJustifyV("MIDDLE")
    return text
end
local function itemCell(x,y,width)
    local icon=CreateFrame("Button",nil,browse)
    icon:SetSize(32,32)
    local image=icon:CreateTexture(nil,"ARTWORK")
    image:SetPoint("TOPLEFT",3,-3)
    image:SetPoint("BOTTOMRIGHT",-3,3)
    image:SetTexCoord(0,1,0,1)
    artwork(icon,"Slot",0,0,32,32,"OVERLAY")
    local count=icon:CreateFontString(nil,"OVERLAY","GameFontHighlight")
    count:SetPoint("BOTTOMRIGHT",-4,3)
    icon:SetPoint("TOPLEFT",x,-y-2)
    icon:SetScript("OnEnter",function(self)
        if self.id then
            GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
            marketTooltip(self.id)
            GameTooltip:Show()
        end
    end)
    icon:SetScript("OnLeave",function() GameTooltip:Hide() end)
    return {icon=icon,image=image,count=count,text=cell(x+40,y,width+22)}
end
local function displayItem(slot,id,qty)
    slot.icon.id=id
    if not id then slot.icon:Hide() slot.text:SetText("") return end
    local name,_,quality=marketInfo(id)
    slot.image:SetTexture(codexIcons[id] or GetItemIcon(codexName(id) or id) or "Interface\\Icons\\INV_Misc_QuestionMark")
    slot.icon:Show()
    slot.count:SetText(qty)
    slot.text:SetText(name or ("Item #"..id))
    slot.text:SetTextColor(0.96,0.96,0.91)
end
local perPage=6
for i=1,perPage do
    local y=221+(i-1)*36
    -- The frame art already separates each pair of compact rows.
    if i%2==1 then
        local divider=browse:CreateTexture(nil,"BACKGROUND")
        divider:SetPoint("TOPLEFT",37,-y-36)
        divider:SetSize(725,1)
        divider:SetTexture(0.30,0.49,0.46,0.45)
    end
    local whisper=hit(browse,657,y+5,92,26,function(self)
        if self.owner then ChatFrame_SendTell(self.owner) end
    end)
    whisper:SetNormalTexture(art.."Whisper")
    local remove=button(657,y+5,92,"Delete Offer",function(self) if self.slot then withdrawOffer(self.slot) end end)
    remove:SetHeight(26)
    remove:Hide()
    rows[i]={give=itemCell(57,y,143),want=itemCell(325,y,170),seller=cell(570,y,83),
        arrow=artwork(browse,"Exchange",265,y+9,24,18),
        option=cell(253,y,64),whisper=whisper,remove=remove}
end
local prev=button(285,443,77,"Previous",function() offset=math.max(0,offset-perPage) refresh() end)
local nextPage=button(429,443,77,"Next",function() offset=offset+perPage refresh() end)
local missingNames={}
refresh=function()
    if not browse:IsVisible() then browseDirty=true return end
    browseDirty=false
    wipe(missingNames)
    local entries={}
    local query=search:GetText():lower()
    local function collect(owner,v,slot)
        if not v then return end
        local wanted=marketInfo(v.wanted)
        if not wanted then missingNames[v.wanted]=true end
        local function collectOption(id,qty,index)
            local filterID=id or v.wanted
            local name,_,quality,_,_,kind,subtype=marketInfo(filterID)
            if not name then missingNames[filterID]=true end
            if activeFilter and categoryOf(filterID,name,kind,subtype,quality)~=activeFilter then return end
            local terms=table.concat({name or "",wanted or "",owner,filterID,v.wanted,id and "" or "wanted"}," "):lower()
            if terms:find(query,1,true) then
                local sortName=#v.alternatives>1 and wanted or name
                entries[#entries+1]={owner=owner,slot=slot,name=sortName or "",id=id,qty=qty,listing=v,index=index}
            end
        end
        if #v.alternatives==0 then
            collectOption(nil,nil,0)
        else
            for i,option in ipairs(v.alternatives) do collectOption(option[1],option[2],i) end
        end
    end
    local me=UnitName("player")
    for slot=1,slotCount do collect(me,decode(offers()[slot]),slot) end
    for _,entry in pairs(received) do collect(entry.owner,entry.offer,entry.slot) end
    table.sort(entries,function(a,b)
        if a.name==b.name and a.owner==b.owner then
            if a.slot==b.slot then return a.index<b.index end
            return a.slot<b.slot
        end
        if a.name==b.name then return a.owner<b.owner end
        return a.name<b.name
    end)
    offset=math.min(offset,math.max(0,math.floor((#entries-1)/perPage)*perPage))
    for i,row in ipairs(rows) do
        local entry=entries[offset+i]
        local v=entry and entry.listing
        displayItem(row.give,entry and entry.id,entry and entry.qty)
        displayItem(row.want,v and v.wanted,v and v.qty)
        if entry and not entry.id then
            row.give.text:SetText("Wanted - whisper to negotiate")
            row.give.text:SetTextColor(1,0.82,0.25)
        end
        if entry and #v.alternatives==1 then row.arrow:Show() else row.arrow:Hide() end
        row.option:SetText(entry and #v.alternatives>1 and ("Alt "..entry.index.."/"..#v.alternatives) or "")
        row.seller:SetText(entry and entry.owner or "")
        row.whisper.owner=entry and entry.owner
        if entry and entry.owner~=me then row.whisper:Show() else row.whisper:Hide() end
        row.remove.slot=entry and entry.owner==me and entry.slot
        if entry and entry.owner==me then row.remove:Show() else row.remove:Hide() end
    end
    empty:SetText(#entries==0 and (query=="" and "No offers yet." or "No matching offers.") or "")
    page:SetText((offset/perPage+1).." / "..math.max(1,math.ceil(#entries/perPage)))
    if offset>0 then prev:Enable() else prev:Disable() end
    if offset+perPage<#entries then nextPage:Enable() else nextPage:Disable() end
    for group,btn in pairs(filterButtons) do
        if group==activeFilter then btn:LockHighlight() else btn:UnlockHighlight() end
    end
    if #entries>perPage then prev:Show() nextPage:Show() page:Show()
    else prev:Hide() nextPage:Hide() page:Hide() end
    if query~="" or search:HasFocus() then searchCover:Show() else searchCover:Hide() end
end
search:SetScript("OnTextChanged",function() offset=0 refresh() end)
search:HookScript("OnEditFocusGained",function() searchCover:Show() end)
search:HookScript("OnEditFocusLost",function() if search:GetText()=="" then searchCover:Hide() end end)
browse:HookScript("OnShow",function() refresh() end)
selectTab(true)
SLASH_HOTMARKET1="/hotmarket"
SlashCmdList.HOTMARKET=function()
    if f:IsShown() then f:Hide() else
        loadPrismaticGems()
        loadSlot(selectedSlot)
        f:Show()
    end
end

local events=CreateFrame("Frame")
for _,event in ipairs({"PLAYER_ENTERING_WORLD","CHAT_MSG_CHANNEL"}) do
    events:RegisterEvent(event)
end
events:SetScript("OnEvent",function(_,event,data,sender,_,_,_,_,_,_,base)
    if event=="CHAT_MSG_CHANNEL" then
        if not base or base:lower()~=channel:lower() or sender==UnitName("player") then return end
        receiveOffer(sender,data)
    else
        -- Give the client's normal login channels time to claim their slots.
        if not online then retry=GetTime()+15 end
        online=true
        syncChannel()
    end
end)
events:SetScript("OnUpdate",function(_,dt)
    if not online then return end
    elapsed=elapsed+dt
    if elapsed<1 then return end
    heartbeat=heartbeat-elapsed
    elapsed=0
    syncChannel()
    if heartbeat<=0 then
        heartbeat=45+math.random(15)
        announceOffers()
    end
    if pending and channelID>0 then
        local slot=next(pending)
        if slot then
            SendChatMessage(wireMessage(slot),"CHANNEL",nil,channelID)
            pending[slot]=nil
        end
        if not next(pending) then pending=nil end
    end
    for owner,entry in pairs(received) do
        if GetTime()-entry.time>=190 then received[owner]=nil browseDirty=true end
    end
    if browse:IsVisible() then
        if not browseDirty then
            for id in pairs(missingNames) do
                if marketInfo(id) then browseDirty=true break end
            end
        end
        if browseDirty then refresh() end
    end
end)
