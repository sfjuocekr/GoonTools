local GoonTools = LibStub("AceAddon-3.0"):GetAddon("GoonTools")


function IsRestricted()
    local inInstance, instanceType = IsInInstance()
    local isPvP = inInstance and instanceType == "pvp"

    return IsEncounterInProgress() or isPvP
end


function GetKeyword(message)
    if message ~= nil then
        return message:lower():match("^%s*(.-)%s*$")
    end

    return nil
end


function MatchKeyword(keyword, message)
    if message ~= nil then
        if not (message:lower():match("^%s*" .. keyword .. "%s*$") == nil) then
            return true
        else
            return false
        end
    end

    return nil
end


function CreateGuildMember(isOnline, name, level, zone, goonStone)
    return {
        online = isOnline,
        name = name,
        level = level,
        zone = zone,
        goonStone = goonStone,
        addon = false,
        lastPing = 0,
        restricted = true,
    }
end


function GetGuildRosterEntry(index)
    local name, _, _, level, _, zone, _, _, isOnline, _, _, _, _, _, _, _, guid = GetGuildRosterInfo(index)

    return {
        name = name,
        level = level,
        zone = zone,
        online = isOnline,
        guid = guid,
    }
end


function FormatMessage(template, values)
    return (template:gsub("%%([a-z])", function(key)
        return tostring(values[key] or "%" .. key)
    end))
end


function AddGetSetters(setter, name)
    local capitalized = name:sub(1, 1):upper() .. name:sub(2)

    GoonTools["Get" .. capitalized] = function(self)
        return self.db.profile[name]
    end

    GoonTools["Set" .. capitalized] = function(_, value)
        setter.db.profile[name] = value
    end
end