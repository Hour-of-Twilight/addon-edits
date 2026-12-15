-- Copyright (c) 2026 NeticSoul. Licensed under the MIT License; see LICENSE.

local addon = select(2, ...)
local Book = addon.SpellbookModule

local ipairs, tonumber = ipairs, tonumber

-- Filters and search ------------------------------------------------------------------------------

-- HoT: HoT's spell search (FrameXML SpellBookSearch.lua) in place of the name-only match, so this book searches
-- like HoT's own: names, tags, tabs and descriptions, field prefixes, -word, "phrases", best match first.
local W = { name = {100, 70, 50, 30}, tag = {35, 22, 22, 10}, cat = {30, 20, 20, 10}, desc = {12, 8, 8, 4} }
local FIELDS = { name = "name", tag = "tag", tags = "tag", cat = "cat", category = "cat", tab = "cat",
    desc = "desc", description = "desc" }

local function norm(s) -- " lower words " or nil
    s = (s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("'", ""):lower():gsub("[%s%p%c]+", " ")
    s = s:match("^%s*(.-)%s*$")
    return s ~= "" and " " .. s .. " " or nil
end

-- Searchable text of one spellbook slot. Build these when the book changes, not per keystroke.
local function SearchEntry(slot, book, tabName)
    local name, sub = GetSpellName(slot, book)
    local id = tonumber((GetSpellLink(slot, book) or ""):match("spell:(%d+)"))
    local e = { slot = slot, name = norm(name) or " ", tags = {}, cats = {},
        desc = id and GetSpellDescription and norm(GetSpellDescription(id)) or " " }
    local info = id and GetSpellCategoryInfo and GetSpellCategoryInfo(id)
    for tag in (info and info.category or ""):gmatch("[^,]+") do e.tags[#e.tags + 1] = norm(tag) end
    e.cats[#e.cats + 1] = norm(tabName)
    e.cats[#e.cats + 1] = norm(sub)
    if IsPassiveSpell(slot, book) then e.cats[#e.cats + 1] = " passive " end
    return e
end

local function parse(text)
    local terms, pos = {}, 1
    while true do
        local s = text:find("[^%s,]", pos)
        if not s then break end
        local neg = text:sub(s, s) == "-"
        if neg then s = s + 1 end
        local p, rest = text:match("^(%a+):()", s)
        local field = p and FIELDS[p:lower()]
        if field then s = rest end
        local word, stop
        if text:sub(s, s) == '"' then
            stop = text:find('"', s + 1, true)
            word, pos = text:sub(s + 1, (stop or #text + 1) - 1), (stop or #text) + 1
        else
            stop = text:find("[%s,]", s)
            word, pos = text:sub(s, (stop or #text + 1) - 1), stop or #text + 1
        end
        word = norm(word)
        if word then terms[#terms + 1] = { exact = word, lead = word:sub(1, -2), text = word:sub(2, -2), field = field, neg = neg } end
    end
    return terms
end

local function score(hay, t, w)
    if hay == t.exact then return w[1] end
    if hay:sub(1, #t.lead) == t.lead then return w[2] end
    if hay:find(t.lead, 1, true) then return w[3] end
    return hay:find(t.text, 1, true) and w[4] or 0
end

local function best(list, t, w)
    local b = 0
    for _, hay in ipairs(list) do b = math.max(b, score(hay, t, w)) end
    return b
end

local function fuzzy(hay, text) -- letters of text in order
    local p = 1
    for c in text:gmatch("[^ ]") do
        p = hay:find(c, p, true)
        if not p then return false end
        p = p + 1
    end
    return true
end

local function termScore(e, t, fz)
    local f, b = t.field, 0
    if not f or f == "name" then
        b = score(e.name, t, W.name)
        if b == 0 and fz and #t.text >= 3 and fuzzy(e.name, t.text) then b = 5 end
    end
    if not f or f == "tag" then b = math.max(b, best(e.tags, t, W.tag)) end
    if not f or f == "cat" then b = math.max(b, best(e.cats, t, W.cat)) end
    if not f or f == "desc" then b = math.max(b, score(e.desc, t, W.desc)) end
    return b
end

local function collect(entries, terms, fz)
    local found = {}
    for i, e in ipairs(entries) do
        local total = 0
        for _, t in ipairs(terms) do
            local s = termScore(e, t, fz and not t.neg)
            if (s > 0) == t.neg then total = nil break end
            total = total + s
        end
        if total then e.score, e.order = total, i; found[#found + 1] = e end
    end
    return found
end

-- Matches for `text` among `entries` (in book order), best first; nil when the text has no search words.
local function SearchSpells(entries, text)
    local terms = parse(text or "")
    if #terms == 0 then return nil end
    local found = collect(entries, terms, false)
    if #found == 0 then found = collect(entries, terms, true) end
    table.sort(found, function(a, b) if a.score ~= b.score then return a.score > b.score end return a.order < b.order end)
    return found
end

-- Search box tooltip, as on HoT's spellbook.
Book.SEARCH_HELP = { "Matches spell names, tags, spellbook tabs and descriptions.", " ",
    "name: tag: cat: desc:  one field only", "-word  exclude", "\"two words\"  exact phrase", " ",
    "Example: tag:fire tag:aoe -channel" }

-- HoT: nil when the text has no search words, so the book shows its tabs.
function Book.NormalizeQuery(text)
    if text == nil or #parse(text) == 0 then return nil end
    return text
end

-- HoT: search text per slot, kept until the book changes or closes (descriptions are slow to read).
local searchTexts, searchEpoch = {}, nil

function Book.ForgetSearchTexts()
    searchTexts, searchEpoch = {}, nil
end

local function searchable(entry, tabName)
    if searchEpoch ~= Book.epoch then searchTexts, searchEpoch = {}, Book.epoch end
    local id = entry.book .. ":" .. entry.index .. ":" .. (tabName or "")
    local text = searchTexts[id]
    if not text then
        text = SearchEntry(entry.index, entry.book, tabName)
        searchTexts[id] = text
    end
    text.entry = entry
    return text
end

-- HoT: matches split into sections (one per tab), sections in order of their best match, spells best first.
local function rankedSections(candidates, query, titleOf)
    local sections, byGroup = {}, {}
    for _, text in ipairs(SearchSpells(candidates, query) or {}) do
        local section = byGroup[text.group]
        if not section then
            section = { title = titleOf(text.group), entries = {} }
            byGroup[text.group] = section
            sections[#sections + 1] = section
        end
        section.entries[#section.entries + 1] = text.entry
    end
    return sections
end

local function kept(entry, filters)
    return not (filters.hidePassives and entry.passive)
end

local function onlyKept(list, filters)
    local survivors = {}
    for _, entry in ipairs(list) do
        if kept(entry, filters) then survivors[#survivors + 1] = entry end
    end
    return survivors
end

-- The game's book ---------------------------------------------------------------------------------

function Book.LinkSpellID(link)
    return link and tonumber(link:match("spell:(%d+)"))
end

function Book.PetBook()
    local count, token = HasPetSpells()
    if count and count > 0 then return count, token end
end

function Book.ReadSlot(index, book)
    local name, sub = GetSpellName(index, book)
    local texture = name and GetSpellTexture(index, book)
    if not texture then return nil end
    local entry = {
        book = book,
        index = index,
        name = name,
        sub = sub or "",
        icon = texture,
        passive = IsPassiveSpell(index, book) and true or false,
        spellID = Book.LinkSpellID(GetSpellLink(index, book)),
    }
    if not entry.passive then
        -- Pet abilities go by name: casting them by ID is unverified on this client.
        if book == "pet" then entry.cast = name else entry.cast = entry.spellID end
        if book == "pet" and GetSpellAutocast(index, book) then
            entry.autocast = SLASH_PET_AUTOCASTTOGGLE1 .. " " .. name
        end
    end
    entry.key = book .. ":" .. (entry.spellID or name)
    return entry
end

function Book.ReadTab(tab)
    local _, _, offset, count = GetSpellTabInfo(tab)
    local shelf = {}
    for slot = offset + 1, offset + count do
        shelf[#shelf + 1] = Book.ReadSlot(slot, "spell")
    end
    return shelf
end

-- Categories --------------------------------------------------------------------------------------

local function searchSections(filters)
    local candidates = {}
    for tab = 1, GetNumSpellTabs() do
        local title = (GetSpellTabInfo(tab))
        for _, entry in ipairs(onlyKept(Book.ReadTab(tab), filters)) do
            local text = searchable(entry, title)
            text.group = tab
            candidates[#candidates + 1] = text
        end
    end
    return rankedSections(candidates, filters.query, function(tab) return (GetSpellTabInfo(tab)) end)
end

local function tabSections(tab, filters)
    if GetNumSpellTabs() < tab then return {} end
    local spells = onlyKept(Book.ReadTab(tab), filters)
    if #spells == 0 then return {} end
    return { { entries = spells } }
end

local function petSections(filters)
    local abilities = {}
    for index = 1, Book.PetBook() or 0 do
        local entry = Book.ReadSlot(index, "pet")
        if entry and kept(entry, filters) then abilities[#abilities + 1] = entry end
    end
    if #abilities == 0 then return {} end
    if filters.query then
        local candidates, label = {}, Book.CategoryLabel(Book.PET)
        for position, entry in ipairs(abilities) do
            candidates[position] = searchable(entry, label)
            candidates[position].group = 1
        end
        return rankedSections(candidates, filters.query, function() return UnitName("pet") end)
    end
    return { { title = UnitName("pet"), entries = abilities } }
end

function Book.CategoryExists(cat)
    if cat == Book.PET then return Book.PetBook() ~= nil end
    return cat == 1 or cat <= GetNumSpellTabs()
end

function Book.BuildSections(cat, filters)
    if cat == Book.PET then return petSections(filters) end
    if filters.query then return searchSections(filters) end
    return tabSections(cat, filters)
end

function Book.CategoryLabel(cat)
    if cat ~= Book.PET then return (GetSpellTabInfo(cat)) end
    local _, token = Book.PetBook()
    return _G["PET_TYPE_" .. (token or "PET")]
end

function Book.CategoryIcon(cat)
    if cat == Book.PET then return "Interface\\Icons\\Ability_Hunter_BeastCall" end
    return (select(2, GetSpellTabInfo(cat)))
end
