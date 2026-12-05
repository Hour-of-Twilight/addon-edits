local addonName, addon = ...

local LibSerialize = LibStub("LibSerialize")
local LibDeflate = LibStub("LibDeflate")

function addon:GetExportString()
    local data = addon.db.profile.bindings
    local serialized = LibSerialize:Serialize(data)
    local compressed = LibDeflate:CompressDeflate(serialized)
    local encoded = LibDeflate:EncodeForPrint(compressed)

    return string.format("CL01:%s", encoded)
end

function addon:DecodeExportString(text)
    local header = string.sub(text, 1, 5)
    if header ~= "CL01:" then return end

    local payload = string.sub(text, 6, string.len(text))
    local decoded = LibDeflate:DecodeForPrint(payload)
    if not decoded then return end
    local decompressed = LibDeflate:DecompressDeflate(decoded)
    if not decompressed then return end
    local success, data = LibSerialize:Deserialize(decompressed)
    if not success then return end
    return addon:ValidateImportBindings(data)
end

-- HoT: an import is copied field by field, anything malformed rejects the whole string
local IMPORT_TYPES = {spell = true, macro = true, target = true, menu = true}
local IMPORT_SETS = {
    default = true, friend = true, enemy = true, ooc = true,
    pritalent = true, sectalent = true, hovercast = true, global = true,
}

local function optionalString(value)
    return value == nil or type(value) == "string"
end

local function validateEntry(entry)
    if type(entry) ~= "table" or type(entry.sets) ~= "table" or not IMPORT_TYPES[entry.type] then return end
    local key = entry.key
    if type(key) ~= "string" or key == "" or #key > 64 or key:find('["\\%c]') then return end
    if not optionalString(entry.icon) or not optionalString(entry.spellSubName) then return end
    if entry.type == "spell" and type(entry.spell) ~= "string" then return end
    if entry.type == "macro" and type(entry.macrotext) ~= "string" then return end

    local sets = {}
    for set, value in pairs(entry.sets) do
        if not IMPORT_SETS[set] or value ~= true then return end
        sets[set] = true
    end

    return {
        key = key,
        type = entry.type,
        sets = sets,
        icon = entry.icon,
        spell = entry.type == "spell" and entry.spell or nil,
        spellSubName = entry.type == "spell" and entry.spellSubName or nil,
        macrotext = entry.type == "macro" and entry.macrotext or nil,
    }
end

function addon:ValidateImportBindings(data)
    if type(data) ~= "table" then return end
    local bindings = {}
    for _, entry in pairs(data) do
        local clean = validateEntry(entry)
        if not clean then return end
        bindings[#bindings + 1] = clean
    end
    for _, entry in ipairs(bindings) do
        if entry.type == "macro" then
            addon:Printf("Imported binding %s runs this macro: %s", entry.key, (entry.macrotext:gsub("\n", " | ")))
        end
    end
    return bindings
end

function addon:ImportBindings(importBindings)
    self.db.profile.bindings = importBindings
    self.bindings = self.db.profile.bindings
    addon:Printf("Importing new bindings into current profile")
    self:FireMessage("BINDINGS_CHANGED")
end
