local addon = ...
local frame = CreateFrame("Frame")
local function say(s) print("|cff80c0ffRPAX:|r " .. s) end
local function safe(v)
    if issecretvalue and issecretvalue(v) then return nil end
    local t = type(v)
    if t == "string" or t == "number" or t == "boolean" then return v end
end
local function export()
    if InCombatLockdown() then say("Export outside combat."); return end
    local guid = UnitGUID("player")
    if not guid then say("Character unavailable."); return end
    local spec = GetSpecialization()
    local specID = spec and GetSpecializationInfo(spec) or 0
    local loadout = C_ClassTalents and C_ClassTalents.GetActiveConfigID and C_ClassTalents.GetActiveConfigID() or 0
    local snapshot = { schema = 1, timestamp = time(), character = UnitName("player"),
        realm = GetRealmName(), guid = guid, specialization = safe(specID), loadout = safe(loadout),
        slots = {}, slotCount = 180 }
    local occupied = 0
    for slot = 1, snapshot.slotCount do
        local ok, kind, id, subtype = pcall(GetActionInfo, slot)
        if not ok or (issecretvalue and (issecretvalue(kind) or issecretvalue(id))) then
            say("Slot " .. slot .. " unavailable; snapshot not saved."); return
        end
        local a = { kind = safe(kind) or "empty", id = safe(id), subtype = safe(subtype) }
        if kind then
            occupied = occupied + 1
            if kind == "macro" and a.id then
                local success, name, icon, body = pcall(GetMacroInfo, a.id)
                if success then a.name, a.icon, a.body = safe(name), safe(icon), safe(body) end
            end
        end
        snapshot.slots[slot] = a
    end
    if occupied == 0 then say("No occupied slots found; snapshot not saved."); return end
    snapshot.occupied = occupied
    local key = guid .. ":" .. tostring(snapshot.specialization) .. ":" .. tostring(snapshot.loadout)
    RPAXDB.snapshots[key] = RPAXDB.snapshots[key] or {}
    table.insert(RPAXDB.snapshots[key], snapshot)
    say("Saved " .. occupied .. " occupied slots out of " .. snapshot.slotCount .. ". Reload or log out to write to disk.")
end
frame:RegisterEvent("ADDON_LOADED")
frame:SetScript("OnEvent", function(self, event, name)
    if name ~= addon then return end
    RPAXDB = RPAXDB or { schema = 1, snapshots = {} }
    RPAXDB.snapshots = RPAXDB.snapshots or {}
    SLASH_RPAX1 = "/rpax"
    SlashCmdList.RPAX = function(msg)
        msg = msg:lower():match("^%s*(.-)%s*$")
        if msg == "export" then export()
        elseif msg == "list" then
            for _, history in pairs(RPAXDB.snapshots) do
                local s = history[#history]
                if s then say(s.character .. " - " .. s.realm .. " / spec " .. tostring(s.specialization) .. " / loadout " .. tostring(s.loadout) .. ": " .. #history .. " snapshots") end
            end
        elseif msg == "import" then say("Restoration is not implemented in this export-only build.")
        else say("/rpax export | /rpax list | /rpax import") end
    end
    self:UnregisterEvent("ADDON_LOADED")
end)
