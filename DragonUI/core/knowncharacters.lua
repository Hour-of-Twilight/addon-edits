local addon = select(2, ...)

local playerName = UnitName("player")
local playerRealm = GetRealmName() or ""

local function AddKnownCharacter(list, realm, name)
    if realm and name and name ~= "" and not (realm == playerRealm and name == playerName) then
        list[realm .. "|" .. name] = name .. " - " .. realm
    end
end

function addon.GetKnownCharacters()
    local list = {}
    local global = addon.db and addon.db.global
    if not global then return list end
    if type(global.bagsterCache) == "table" then
        for key in pairs(global.bagsterCache) do
            if type(key) == "string" then
                AddKnownCharacter(list, string.match(key, "^(.-)|(.+)$"))
            end
        end
    end
    local owned = global.itemOwnership
    if type(owned) == "table" and type(owned.realms) == "table" then
        for realm, realmData in pairs(owned.realms) do
            if type(realmData) == "table" and type(realmData.characters) == "table" then
                for name in pairs(realmData.characters) do
                    AddKnownCharacter(list, realm, name)
                end
            end
        end
    end
    return list
end

function addon.ForgetCharacter(realm, name)
    if not realm or not name or (realm == playerRealm and name == playerName) then return false end
    local global = addon.db and addon.db.global
    if not global then return false end
    if type(global.bagsterCache) == "table" then global.bagsterCache[realm .. "|" .. name] = nil end
    local owned = global.itemOwnership
    local realmData = type(owned) == "table" and type(owned.realms) == "table" and owned.realms[realm]
    if type(realmData) == "table" and type(realmData.characters) == "table" then
        realmData.characters[name] = nil
    end
    return true
end
