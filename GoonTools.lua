local GoonTools = LibStub("AceAddon-3.0"):NewAddon(
    "GoonTools",
    "AceConsole-3.0",
    "AceEvent-3.0",
    "AceComm-3.0"
)


GoonTools.inviteKeywords = {
    "inv",
    "invite",
    "poopsock",
}


GoonTools.guildMessages = {
    joined = {
        "%n just joined the guild!",
        "%n has joined the guild!",
        "%n welcome to the guild!",
        "Welcome to the guild %n!",
        "Everyone say hello to our newest member %n!",
    },

    levelUp = {
        "Gratz %n on level %l!",
        "%n just reached level %l!",
        "Congratulations to %n for reaching level %l!",
        "A warm applause for %n who just leveled up to %l!",
        "A small celebration for %n who just dinged %l!",
    },
}


GoonTools.playerGUID = UnitGUID("player")

GoonTools.guildMembers = {}
GoonTools.zoneNames = {}

GoonTools.rosterInitialized = false
GoonTools.eventsRegistered = false
GoonTools.commsRegistered = false
GoonTools.recentlyAnnounced = {}

GoonTools.version = C_AddOns.GetAddOnMetadata("GoonTools", "Version")


function GoonTools:OnInitialize()
    ---self:Print("OnInitialize")

    GoonTools:InitializeUI()

    self:RegisterEvent("PLAYER_LOGIN")
end

function GoonTools:HandleSlashCommand(input)
    -- Handle possible commands fed to /gt
    self:Print(input)
end

function GoonTools:RandomMessage(category, values)
    local options = self.guildMessages[category]

    if not options or #options == 0 then
        self:Print(category .. " " .. tostring(values))

        return ""
    end

    return FormatMessage(options[math.random(#options)], values)
end

function GoonTools:InitializeRoster()
    local numMembers, _ = GetNumGuildMembers()

    if numMembers == 0 then -- TODO: why does this happen at first login?
        return
    end

    for i = 1, numMembers do
        local entry = GetGuildRosterEntry(i)

        if entry.guid and entry.level > 0 then
            self.guildMembers[entry.guid] = CreateGuildMember(
                entry.online,
                entry.name,
                entry.level,
                entry.zone, self:GenerateGoonStone(entry.guid)
            )
        end
    end

    self.rosterInitialized = true
end

function GoonTools:UpdateGuildRoster()
    --self:Print("UpdateGuildRoster")

    local numMembers, _ = GetNumGuildMembers()

    for i = 1, numMembers do
        local entry = GetGuildRosterEntry(i)

        if self.db.global.zoneNames[entry.zone] == nil and entry.zone then
            self.db.global.zoneNames[entry.zone] = {
                id = 0,
                temperature = 0,
                goons = 0
            }
        end

        if entry.guid and entry.level > 0 then
            if not self.guildMembers[entry.guid] then
                --self:Print("NewMember!")
                -- A new guild member to be added!
                local goonStone = self:GenerateGoonStone(entry.guid)
                --local goonStone = self:AugmentGoonStone(baseStone, level, zone)

                self.guildMembers[entry.guid] = CreateGuildMember(entry.online, entry.name, entry.level,
                    entry.zone, goonStone)

                if not GoonTools:GetGratzGuild() then
                    break
                end

                self:SendGoonStone(entry.name, "new")
                -- NO SPAM IN GUILD CHAT :(
                --C_ChatInfo.SendChatMessage(self:RandomMessage("joined", { n = entry.name }), "GUILD")
            else
                ---self:Print("OldMember!")
                -- Update guild member name/zone/isOnline
                if self.guildMembers[entry.guid].name ~= entry.name then
                    self.guildMembers[entry.guid].name = entry.name
                end

                if self.guildMembers[entry.guid].zone ~= entry.zone then
                    self.guildMembers[entry.guid].zone = entry.zone
                end

                if self.guildMembers[entry.guid].online ~= entry.online then
                    self.guildMembers[entry.guid].online = entry.online
                end
            end
        end
    end
end

function GoonTools:SendRoll(dingGuid, roll, level)
    local message =
        self.playerGUID
        .. "@" ..
        roll
        .. "@" ..
        floor(GetServerTime())
        .. "@" ..
        dingGuid
        .. "@" ..
        level

    self:SendCommMessage(
        "GT_ROLL",
        message,
        "GUILD"
    )
end

function GoonTools:CheckLevelUp()
    --self:Print("CheckLevelUp")

    local numMembers = GetNumGuildMembers()

    for i = 1, numMembers do
        local entry = GetGuildRosterEntry(i)

        if entry.online then
            if entry.guid and entry.level > 0 then
                local previousLevel = self.guildMembers[entry.guid].level

                if entry.level > previousLevel and entry.level % 1 == 0 then
                    self.guildMembers[entry.guid].level = entry.level

                    if GoonTools:GetGratzGuild() then
                        if entry.guid == self.playerGUID then
                            if entry.level % 10 == 0 then
                                self:SendRoll(entry.guid, -1, entry.level)
                                self.recentlyAnnounced[entry.guid] = entry.level

                                C_ChatInfo.SendChatMessage("Ding, level " .. entry.level .. "!", "GUILD")
                            end
                        else
                            local roll = math.random(1, 100) + UnitLevel("player") +
                                self:GenerateGoonStone(self.playerGUID)

                            self:SendRoll(entry.guid, roll, entry.level)
                        end
                    end
                end
            end
        end
    end
end
