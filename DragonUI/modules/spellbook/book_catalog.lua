-- Copyright (c) 2026 NeticSoul. Licensed under the MIT License; see LICENSE.

local addon = select(2, ...)
local Book = addon.SpellbookModule

local ipairs, tonumber, char = ipairs, tonumber, string.char

-- Filters and search ------------------------------------------------------------------------------

-- string.lower folds ASCII only; Latin-1 and Cyrillic capitals are lowered here by their bytes.
local TWO_BYTE_LOWER = { ["\208\129"] = "\209\145" }
for byte = 128, 158 do
    if byte ~= 151 then TWO_BYTE_LOWER["\195" .. char(byte)] = "\195" .. char(byte + 32) end
end
for byte = 144, 159 do
    TWO_BYTE_LOWER["\208" .. char(byte)] = "\208" .. char(byte + 32)
end
for byte = 160, 175 do
    TWO_BYTE_LOWER["\208" .. char(byte)] = "\209" .. char(byte - 32)
end

function Book.FoldCase(text)
    local folded = text:gsub("[\195\208][\128-\191]", TWO_BYTE_LOWER)
    return folded:lower()
end

function Book.NormalizeQuery(text)
    if text == nil or text == "" then return nil end
    return Book.FoldCase(text)
end

-- Plain find: "(", "[" and "%" are typed text, never pattern syntax.
function Book.NameMatches(name, query)
    if query == nil then return true end
    return name ~= nil and Book.FoldCase(name):find(query, 1, true) ~= nil
end

local function kept(entry, filters)
    if filters.hidePassives and entry.passive then return false end
    return Book.NameMatches(entry.name, filters.query)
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
    local sections = {}
    for tab = 1, GetNumSpellTabs() do
        local spells = onlyKept(Book.ReadTab(tab), filters)
        if #spells > 0 then sections[#sections + 1] = { title = (GetSpellTabInfo(tab)), entries = spells } end
    end
    return sections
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
