local GoonTools = LibStub("AceAddon-3.0"):GetAddon("GoonTools")



function GoonTools:PLAYER_LOGIN()
    --self:UnregisterEvent("PLAYER_LOGIN")

    GoonTools:SetupGoonToolsEvents()

    C_Timer.NewTicker(10, function()
        if IsInGuild() then
            C_GuildInfo.GuildRoster()
        end
    end)
end

function GoonTools:PLAYER_LEVEL_UP(_, level)
    if not GoonTools:GetDingScreenshot() then
        return
    end

    -- Two seconds seems to capture the level up banner!
    C_Timer.After(2, function()
        Screenshot()
    end)
end

function GoonTools:PARTY_INVITE_REQUEST(_, name, isTank, isHealer, isDamage, isNativeRealm, allowMultipleRoles,
                                        questSessionActive, inviterGUID)
    if not GoonTools:GetPartyInvite() then
        return
    end

    self:Print(name .. ": " .. tostring(inviterGUID))

    if not IsGuildMember(inviterGUID) and self:GetGuildPartyInvite() then
        return
    end

    for i = 1, 4 do
        local popup = _G["StaticPopup" .. i]

        if popup and popup:IsShown() then
            if popup.which == "PARTY_INVITE" then
                _G["StaticPopup" .. i .. "Button1"]:Click()

                break
            end
        end
    end
end

function GoonTools:CHAT_MSG_WHISPER(_, text, playerName, _, _, _, _, _, _, _, _, _, guid)
    if issecretvalue(text) or issecretvalue(playerName) or issecretvalue(guid) or IsRestricted() then
        return
    end

    if MatchKeyword("!goonstone", text) then
        self:SendGoonStone(playerName, "report")

        return
    end

    if not GoonTools:GetWhisperInvite() then
        return
    end

    if not IsGuildMember(guid) and self:GetGuildWhisperInvite() then
        return
    end

    if guid == self.playerGUID then
        return
    end

    for _, keyword in ipairs(self.inviteKeywords) do
        if keyword == GetKeyword(text) then
            C_PartyInfo.InviteUnit(playerName)

            break
        end
    end
end

function GoonTools:PLAYER_GUILD_UPDATE()
    --self:Print("PLAYER_GUILD_UPDATE")

    self:SetupGoonToolsEvents()
end

function GoonTools:GUILD_ROSTER_UPDATE()
    --self:Print("GUILD_ROSTER_UPDATE: " .. tostring(self.rosterInitialized))

    if IsRestricted() then
        return
    end

    if next(self.guildMembers) == nil then
        self.rosterInitialized = false
    end

    if self.rosterInitialized then
        if GoonTools.commsRegistered and GoonTools.eventsRegistered then
            local restricted = GoonTools:GetGratzGuild() == false

            -- Broadcast registration
            self:SendCommMessage(
                "GT_PING",
                GoonTools.playerGUID .. "@" .. tostring(floor(GetServerTime())) .. "@" .. tostring(restricted), "GUILD"
            )
        else
            self:RegisterCommsDeferred()
        end

        -- Check roster for changes, defer updating levels.
        self:UpdateGuildRoster()

        -- TODO: Do something here with the zones, helper function to count goons in a zone for example.

        -- Check members if they leveled up
        self:CheckLevelUp()
    else
        self:InitializeRoster()
    end
end

function GoonTools:CHAT_MSG_GUILD(_, text, playerName)
    if issecretvalue(text) or issecretvalue(playerName) or IsRestricted() then
        return
    else
        --self:HandleGuildMessage(text, playerName)

        self:HandleGuildMessage(text, playerName)
    end
end

function GoonTools:RegisterCommsDeferred()
    -- TODO: Why is this not registered when a player has just joined a guild?
    self:RegisterComm("GT_REG", "OnGoonToolsRegister")
    self:RegisterComm("GT_PING", "OnGoonToolsPing")
    self:RegisterComm("GT_ROLL", "OnGoonToolsRoll")

    GoonTools.commsRegistered = true
end

function GoonTools:SetupGoonToolsEvents()
    --self:Print("SetupGoonToolsEvents:" .. tostring(IsInGuild()))

    self:RegisterEvent("PLAYER_GUILD_UPDATE")
    self:RegisterEvent("PARTY_INVITE_REQUEST")
    self:RegisterEvent("CHAT_MSG_WHISPER")
    self:RegisterEvent("PLAYER_LEVEL_UP")

    if IsInGuild() then
        self:CreateGuildEvents()
    else
        self:DestroyGuildEvents()
    end
end

function GoonTools:CreateGuildEvents()
    if not GoonTools.eventsRegistered then
        --self:Print("CreateGuildEvents")

        self:RegisterEvent("GUILD_ROSTER_UPDATE")
        self:RegisterEvent("CHAT_MSG_GUILD")

        self:SendCommMessage(
            "GT_REG",
            self.playerGUID,
            "GUILD"
        )

        GoonTools.eventsRegistered = true
    end
end

function GoonTools:DestroyGuildEvents()
    if GoonTools.eventsRegistered then
        --self:Print("DestroyGuildEvents")

        self:UnregisterEvent("GUILD_ROSTER_UPDATE")
        self:UnregisterEvent("CHAT_MSG_GUILD")

        GoonTools.eventsRegistered = false

        self:UnregisterComm("GT_REG")
        self:UnregisterComm("GT_PING")
        self:UnregisterComm("GT_ROLL")

        GoonTools.commsRegistered = false
    end
end

function GoonTools:OnCommReceived(...)
    --self:Print("OnCommReceived")

    for i = 1, select("#", ...) do
        local value = select(i, ...)
        self:Print(i .. ": " .. tostring(value))
    end
end

function GoonTools:OnGoonToolsRegister(_, guid)
    --self:Print("OnGoonToolsRegister")

    if guid and self.rosterInitialized and self.guildMembers[guid] then
        self.guildMembers[guid].addon = true
    end
end

function GoonTools:OnGoonToolsPing(_, message)
    --self:Print("OnGoonToolsPing")

    local guid, time, restricted = strsplit("@", message)

    time = tonumber(time)

    --self:Print(message)

    if guid and self.rosterInitialized and self.guildMembers[guid] then
        self.guildMembers[guid].addon = true
        self.guildMembers[guid].lastPing = time
        self.guildMembers[guid].restricted = restricted == "true"
    end

    --[[for k, v in pairs(self.guildMembers) do
        local currentTime = floor(GetServerTime())

        if v.lastPing and (currentTime - v.lastPing) > 20 then
            v.restricted = true
        end
    end]]
end

local dingTimers = {}
local levelUps = {}
function GoonTools:OnGoonToolsRoll(_, message)
    --self:Print("OnGoonToolsRoll")

    --self:Print(message)

    local addonGuid, roll, time, dingGuid, level = strsplit("@", message)

    roll = tonumber(roll)
    time = tonumber(time)
    level = tonumber(level)

    if not levelUps[dingGuid] then
        levelUps[dingGuid] = {}
    end

    if roll == -1 then
        if dingTimers[dingGuid] then
            dingTimers[dingGuid]:Cancel()
            dingTimers[dingGuid] = nil
        end

        levelUps[dingGuid] = nil

        self.recentlyAnnounced[dingGuid] = level

        return
    end

    if not levelUps[dingGuid][self.playerGUID] then
        levelUps[dingGuid][self.playerGUID] = {
            roll = -1,
            time = floor(GetServerTime())
        }
    end

    if self.recentlyAnnounced[dingGuid] == level then
        if addonGuid ~= self.playerGUID then
            self:SendRoll(dingGuid, -1, level)
        end

        return
    end

    levelUps[dingGuid][addonGuid] = {
        roll = roll,
        time = time
    }

    if dingTimers[dingGuid] then
        dingTimers[dingGuid]:Cancel()
    end

    dingTimers[dingGuid] = C_Timer.NewTimer(10, function()
        local winners = {}
        local myRoll = levelUps[dingGuid][self.playerGUID].roll
        local myTime = levelUps[dingGuid][self.playerGUID].time

        --self:Print(myRoll .. " " .. myTime)

        for guid, roll in pairs(levelUps[dingGuid]) do
            --self:Print(guid .. " " .. roll.roll)

            if roll.roll > myRoll then
                levelUps[dingGuid] = nil

                return
            end

            if roll.roll == myRoll then
                winners[guid] = roll
            end
        end

        for guid, roll in pairs(winners) do
            if roll.time > myTime then
                winners[guid] = nil
            end
        end

        for guid, roll in pairs(winners) do
            self:Print(guid .. " " .. roll.roll .. " " .. roll.time)

            if guid == self.playerGUID then
                local entry = self.guildMembers[dingGuid]
                local goonStone = self:AugmentGoonStone(entry.goonStone, entry.level, entry.zone)

                --self:Print(entry.name .. " " .. entry.level .. " " .. goonStone)

                if entry.addon == true and entry.restricted == false then
                    break
                end

                self.recentlyAnnounced[dingGuid] = entry.level

                if entry.level % 10 == 0 then
                    C_ChatInfo.SendChatMessage(self:RandomMessage("levelUp", { n = entry.name, l = entry.level }),
                        "GUILD")
                    --C_ChatInfo.SendChatMessage("The light touched your stone and now it ranks a " .. goonStone,
                    --    "WHISPER", nil, entry.name)
                end
            end
        end

        levelUps[dingGuid] = nil
    end)
end
