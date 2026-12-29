local addon = ...
local frame = CreateFrame("Frame")
local function say(s) print("|cff80c0ffRPAX:|r " .. s) end
local function safe(v)
    if issecretvalue and issecretvalue(v) then return nil end
    local t = type(v)
    if t == "string" or t == "number" or t == "boolean" then return v end
end
local function observe(fn, ...)
    local ok, value = pcall(fn, ...)
    if not ok then return { status = "INACCESSIBLE" } end
    if issecretvalue and issecretvalue(value) then return { status = "INACCESSIBLE" } end
    if value == nil then return { status = "ABSENT" } end
    local v = safe(value)
    if v == nil then return { status = "UNKNOWN", valueType = type(value) } end
    return { status = "READ", value = v }
end
local function scan()
    local result = { frames = {}, bindings = {}, sharedSlots = {}, duplicateNames = {}, coverage = "EnumerateFrames Button; readable action evidence or CLICK binding" }
    local clickNames, names, slots = {}, {}, {}
    result.effectiveBindings = {}
    local seenKeys = {}
    local function recordKey(key)
        if not safe(key) or seenKeys[key] then return end
        seenKeys[key] = true
        local ordinary = observe(GetBindingAction, key, false)
        local effective = observe(GetBindingAction, key, true)
        table.insert(result.effectiveBindings, { key = key, ordinary = ordinary, effective = effective })
        for _, binding in ipairs({ordinary, effective}) do
            local target = binding.value and binding.value:match("^CLICK (.-):[^:]+$")
            if target then clickNames[target] = true end
        end
    end
    for _, key in ipairs({"1","2","3","4","5","6","7","8","9","0","-","="}) do
        for _, prefix in ipairs({"","SHIFT-","CTRL-","ALT-","CTRL-SHIFT-","ALT-SHIFT-","ALT-CTRL-","ALT-CTRL-SHIFT-"}) do
            recordKey(prefix .. key)
        end
    end
    for i = 1, GetNumBindings() do
        local command, category, key1, key2 = GetBinding(i)
        if safe(command) then
            local keys = { GetBindingKey(command) }
            local record = { command = command, category = safe(category), keys = {} }
            for _, key in ipairs(keys) do
                if safe(key) then table.insert(record.keys, key); recordKey(key) end
            end
            table.insert(result.bindings, record)
            local name = command:match("^CLICK (.-):[^:]+$")
            if name then clickNames[name] = true end
        end
    end
    local f = EnumerateFrames()
    while f do
        if f:IsObjectType("Button") then
            local name = observe(function() return f:GetName() end)
            local parent = observe(function() local p = f:GetParent(); return p and p:GetName() end)
            local action = observe(function() return f.action end)
            local attrs = {}
            for _, attr in ipairs({"type","type1","type2","action","action1","action2","macro","macrotext","spell","item","unit","clickbutton","clickbutton1","clickbutton2","shift-type1","ctrl-type1","alt-type1"}) do
                attrs[attr] = observe(function()
                    local v = f:GetAttribute(attr)
                    if issecretvalue and issecretvalue(v) then return v end
                    if (type(v) == "table" or type(v) == "userdata") and v.GetName then return v:GetName() end
                    return v
                end)
            end
            local candidate = action.status == "READ" or attrs.action.status == "READ" or attrs.type.value == "action" or attrs.type.value == "click" or attrs.macrotext.status == "READ" or (name.value and clickNames[name.value])
            if candidate then
                local row = { index = #result.frames + 1, name = name, parent = parent, action = action, attributes = attrs, ownership = "UNKNOWN", state = "UNKNOWN" }
                local slot = attrs.action.value or action.value
                if type(slot) == "number" then
                    row.nativeSlot = observe(GetActionInfo, slot)
                    slots[slot] = slots[slot] or {}
                    table.insert(slots[slot], row.index)
                end
                if attrs.type.value == "click" or attrs.type1.value == "click" or attrs.macrotext.status == "READ" then row.state = "EXTERNAL"
                elseif row.nativeSlot and row.nativeSlot.status == "READ" then row.state = "ASSIGNED"
                elseif row.nativeSlot and row.nativeSlot.status == "INACCESSIBLE" then row.state = "INACCESSIBLE" end
                if name.value then
                    names[name.value] = names[name.value] or {}
                    table.insert(names[name.value], row.index)
                end
                table.insert(result.frames, row)
            end
        end
        f = EnumerateFrames(f)
    end
    for slot, ids in pairs(slots) do if #ids > 1 then result.sharedSlots[slot] = ids end end
    for name, ids in pairs(names) do if #ids > 1 then result.duplicateNames[name] = ids end end
    for _, binding in ipairs(result.effectiveBindings) do
        if binding.ordinary.status ~= "READ" or binding.effective.status ~= "READ" then
            binding.overrideStatus = "UNKNOWN"
        elseif binding.ordinary.value ~= binding.effective.value then
            binding.overrideStatus = "OVERRIDDEN"
        else
            binding.overrideStatus = "NO_DIFFERENCE_OBSERVED"
        end
        local target = binding.effective.value and binding.effective.value:match("^CLICK (.-):[^:]+$")
        if target then
            binding.targetName = target
            binding.targetFrames = names[target] or {}
            binding.targetStatus = #binding.targetFrames == 1 and "RESOLVED" or (#binding.targetFrames > 1 and "AMBIGUOUS" or "UNKNOWN")
        end
    end
    return result
end
local function mountIdentity(id)
    if not C_MountJournal or not C_MountJournal.GetMountInfoByID then return nil end
    local mountID = id
    if not C_MountJournal.GetMountInfoByID(mountID) then
        mountID = C_MountJournal.GetMountFromSpell and C_MountJournal.GetMountFromSpell(id)
    end
    if not mountID or mountID == 0 then return nil end
    local name, spellID, _, _, _, _, _, _, _, _, collected = C_MountJournal.GetMountInfoByID(mountID)
    if name and collected then return mountID, spellID end
end
local function petIdentity(id, species)
    if not C_PetJournal then return nil end
    if id and C_PetJournal.GetPetInfoByPetID then
        local found = C_PetJournal.GetPetInfoByPetID(id)
        if found and (not species or found == species) then return id, found end
    end
    if species and C_PetJournal.GetOwnedPetIDs then
        local ids = C_PetJournal.GetOwnedPetIDs()
        for _, guid in ipairs(ids or {}) do
            if C_PetJournal.GetPetInfoByPetID(guid) == species then return guid, species end
        end
    end
end
local function discoverActionSlots()
    local slots = {}
    local seen = {}
    local function add(slot)
        if type(slot) == "number" and slot > 0 and slot % 1 == 0 and not seen[slot] then
            seen[slot] = true
            slots[#slots + 1] = slot
        end
    end
    local bars = {"ActionButton", "MultiBarBottomLeftButton", "MultiBarBottomRightButton",
        "MultiBarRightButton", "MultiBarLeftButton", "MultiBar5Button", "MultiBar6Button",
        "MultiBar7Button", "MultiBar8Button", "MultiBar9Button"}
    for _, prefix in ipairs(bars) do
        for button = 1, 12 do
            local f = _G[prefix .. button]
            if f then
                add(safe(f.action))
                add(safe(f:GetAttribute("action")))
            end
        end
    end
    local f = EnumerateFrames()
    while f do
        if f:IsObjectType("Button") then
            local ok, action, attr = pcall(function() return safe(f.action), safe(f:GetAttribute("action")) end)
            if ok then add(action); add(attr) end
        end
        f = EnumerateFrames(f)
    end
    -- Preserve native paged slots even when their buttons are not visible.
    for slot = 1, 180 do add(slot) end
    return slots
end
local function isToy(a)
    if a.kind == "toy" then return true end
    if a.kind ~= "item" then return false end
    if a.toy == true then return true end
    if PlayerHasToy and a.id then
        local ok, owned = pcall(PlayerHasToy, a.id)
        if ok then return safe(owned) == true end
    end
end

local function restoreToy(slot, id)
    if type(id) ~= "number" or id <= 0 then return false, "invalid toy ID" end
    local before, oldID = GetActionInfo(slot)
    local function matches(kind, item)
        return (kind == "item" or kind == "toy") and item == id
    end
    if matches(before, oldID) then return true, "already present" end
    if C_Item and C_Item.RequestLoadItemDataByID then
        pcall(C_Item.RequestLoadItemDataByID, id)
    end
    local notes = {}
    local function attempt(label, pickup)
        if not pickup then return label .. " unavailable" end
        if InCombatLockdown() then return "combat", true end
        local ok, err = pcall(pickup, id)
        if not ok then return label .. " pickup error " .. tostring(err) end
        -- Some collection pickups do not report a cursor. Check the destination.
        if GetCursorInfo then
            local kind, item = GetCursorInfo()
            if (kind == "item" or kind == "toy") and type(item) == "number" and item ~= id then
                return label .. " wrong cursor ID " .. tostring(item)
            end
        end
        ok, err = pcall(PlaceAction, slot)
        local kind, item = GetActionInfo(slot)
        if matches(kind, item) then return label .. " verified", false, true end
        if kind == before and item == oldID then
            return label .. (ok and " no change" or " placement error " .. tostring(err))
        end
        -- Undo an unexpected swap before considering any further writes.
        if not InCombatLockdown() then
            if before then pcall(PlaceAction, slot)
            elseif PickupAction then pcall(PickupAction, slot) end
        end
        local restored, restoredID = GetActionInfo(slot)
        local rollback = restored == before and restoredID == oldID
        return label .. " unexpected " .. tostring(kind) .. "/" .. tostring(item) ..
            (rollback and " (restored)" or " (check slot, import stopped)"), not rollback
    end
    local note, stop, success = attempt("ToyBox", C_ToyBox and C_ToyBox.PickupToyBoxItem)
    notes[1] = note
    if not success and not stop then
        ClearCursor()
        note, stop, success = attempt("Item", C_Item and C_Item.PickupItem or PickupItem)
        notes[2] = note
    end
    return success == true, table.concat(notes, ", "), stop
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
    snapshot.slotIDs = discoverActionSlots()
    snapshot.slotCount = #snapshot.slotIDs
    for _, slot in ipairs(snapshot.slotIDs) do
        local ok, kind, id, subtype = pcall(GetActionInfo, slot)
        if not ok or (issecretvalue and (issecretvalue(kind) or issecretvalue(id))) then
            say("Slot " .. slot .. " unavailable; snapshot not saved."); return
        end
        local a = { kind = safe(kind) or "empty", id = safe(id), subtype = safe(subtype) }
        if kind then
            occupied = occupied + 1
            if kind == "summonmount" and a.id then
                local success, mountID, spellID = pcall(mountIdentity, a.id)
                if success then a.mountID, a.mountSpellID = safe(mountID), safe(spellID) end
            elseif kind == "summonpet" and a.id then
                local success, _, species = pcall(petIdentity, a.id)
                if success then a.petSpeciesID = safe(species) end
            elseif kind == "item" or kind == "toy" then
                a.toy = isToy(a)
            end
            if kind == "macro" and a.id then
                local success, name, icon, body = pcall(GetMacroInfo, a.id)
                if success then a.name, a.icon, a.body = safe(name), safe(icon), safe(body) end
            end
        end
        snapshot.slots[slot] = a
    end
    if occupied == 0 then say("No occupied slots found; snapshot not saved."); return end
    snapshot.occupied = occupied
    local ok, diagnostics = pcall(scan)
    snapshot.diagnostics = ok and diagnostics or { status = "INACCESSIBLE" }
    if not ok then say("Diagnostic scan failed; native slots preserved.") end
    snapshot.schema = 4
    local key = guid .. ":" .. tostring(snapshot.specialization) .. ":" .. tostring(snapshot.loadout)
    RPAXDB.snapshots[key] = RPAXDB.snapshots[key] or {}
    table.insert(RPAXDB.snapshots[key], snapshot)
    say("Saved " .. occupied .. " occupied slots out of " .. snapshot.slotCount .. ". Reload or log out to write to disk.")
end
local function snapshotKeys()
    local keys = {}
    for key, history in pairs(RPAXDB.snapshots) do
        if history[#history] then table.insert(keys, key) end
    end
    table.sort(keys)
    return keys
end
local function resolveMacro(a)
    if type(a.name) ~= "string" or type(a.body) ~= "string" then return nil, "macro identity unavailable" end
    local ok, global, personal = pcall(GetNumMacros)
    if not ok then return nil, "macro count unavailable" end
    global, personal = safe(global), safe(personal)
    local function validCount(n)
        return type(n) == "number" and n >= 0 and n % 1 == 0
    end
    local accountCapacity = MAX_ACCOUNT_MACROS
    if accountCapacity == nil then accountCapacity = 120 end
    if not validCount(global) or not validCount(personal) or not validCount(accountCapacity) or global > accountCapacity then
        return nil, "macro count unavailable"
    end
    local found, conflict, unavailable
    local function inspect(index)
        local success, name, _, body = pcall(GetMacroInfo, index)
        if not success then unavailable = true; return end
        name, body = safe(name), safe(body)
        if type(name) ~= "string" then unavailable = true; return end
        if name == a.name then
            if type(body) ~= "string" then unavailable = true
            elseif body == a.body then found = found or index
            else conflict = true end
        end
    end
    for i = 1, global do inspect(i) end
    for i = 1, personal do inspect(accountCapacity + i) end
    if unavailable then return nil, "macro lookup unavailable" end
    if found then return found end
    return nil, conflict and "conflicting macro name" or "matching macro not found"
end
local function pickupMountAction(actionID, mountID)
    if actionID == 268435455 then C_MountJournal.Pickup(0); return end
    C_MountJournal.SetDefaultFilters()
    C_MountJournal.SetSearch("")
    if LE_MOUNT_JOURNAL_FILTER_COLLECTED then
        C_MountJournal.SetCollectedFilterSetting(LE_MOUNT_JOURNAL_FILTER_COLLECTED, true)
    end
    if LE_MOUNT_JOURNAL_FILTER_UNUSABLE then
        C_MountJournal.SetCollectedFilterSetting(LE_MOUNT_JOURNAL_FILTER_UNUSABLE, true)
    end
    local name, spellID = C_MountJournal.GetMountInfoByID(mountID)
    for i = 1, C_MountJournal.GetNumDisplayedMounts() do
        local _, displayedSpell = C_MountJournal.GetDisplayedMountInfo(i)
        if C_MountJournal.GetDisplayedMountID(i) == mountID or (spellID and displayedSpell == spellID) then
            C_MountJournal.Pickup(i)
            return
        end
    end
    error("Mount not in journal display: " .. tostring(name) .. " ID " .. tostring(mountID))
end
local function collectionPickup(a)
    if a.kind == "summonmount" then
        if a.id == 268435455 then return function() C_MountJournal.Pickup(0) end, a.id end
        local id = mountIdentity(a.mountID or a.id)
        if not id and a.mountSpellID and C_MountJournal.GetMountFromSpell then
            local mapped = C_MountJournal.GetMountFromSpell(a.mountSpellID)
            if mapped then id = mountIdentity(mapped) end
        end
        if not id then return nil, nil, "mount not collected or unresolved" end
        return function() pickupMountAction(a.id, id) end, id
    elseif a.kind == "summonpet" then
        local id = petIdentity(a.id, a.petSpeciesID)
        if not id then return nil, nil, "pet not collected or unresolved" end
        return C_PetJournal.PickupPet, id
    end
end
local function restoreSlot(slot, a)
    if a.kind == "empty" then return false, "empty source" end
    local pickup, id, reason = collectionPickup(a)
    if reason then return false, reason end
    if not pickup then
        id = a.id
        if a.kind == "spell" then pickup = C_Spell and C_Spell.PickupSpell or PickupSpell
        elseif a.kind == "item" then pickup = C_Item and C_Item.PickupItem or PickupItem
        elseif a.kind == "macro" then
            id, reason = resolveMacro(a)
            if not id then return false, reason end
            pickup = PickupMacro
        end
    end
    if not pickup then return false, "unsupported action or missing pickup API" end
    pickup(id)
    -- Collection cursor payloads need not be represented by GetCursorInfo.
    -- PlaceAction is a no-op when there is no action to place.
    local beforeKind, beforeID = GetActionInfo(slot)
    PlaceAction(slot)
    local afterKind, afterID = GetActionInfo(slot)
    if afterKind == beforeKind and afterID == beforeID and
        not (afterKind == a.kind and afterID == a.id) then
        return false, "no placement"
    end
    return true
end
-- Edit Mode bars 1-8 and EllesmereUI bars 9-10. Always use the base
-- page for bar 1, even when a vehicle or another page is showing.
local barStarts = { 1, 61, 49, 25, 37, 145, 157, 169, 13, 109 }
local function preview(selection, apply, bar, toysOnly)
    local first = barStarts[bar]
    if bar and not first then say("Choose an action bar from 1 to 10."); return end
    if InCombatLockdown() then say("Import outside combat."); return end
    local key = selection and snapshotKeys()[selection]
    if not key then say("Use /rpax list to select a snapshot number."); return end
    local history = RPAXDB.snapshots[key]
    local saved = history and history[#history]
    if not saved or not saved.slots then say("No matching snapshot."); return end
    local slotIDs = saved.slotIDs
    if first then
        slotIDs = {}
        for slot = first, first + 11 do slotIDs[#slotIDs + 1] = slot end
    elseif not slotIDs then
        slotIDs = {}
        for slot = 1, saved.slotCount do slotIDs[#slotIDs + 1] = slot end
    end
    local scope = bar and ("Bar " .. bar .. " ") or ""
    if not apply and bar then
        local occupied = 0
        for _, slot in ipairs(slotIDs) do
            local a = saved.slots[slot]
            if a and a.kind ~= "empty" then occupied = occupied + 1 end
        end
        say("Snapshot " .. selection .. " (" .. tostring(saved.character) .. ") " .. scope ..
            occupied .. "/12 occupied, slots " .. first .. "-" .. (first + 11) .. ".")
        return
    end
    if not apply then
        say("Snapshot " .. selection .. ": " .. tostring(saved.character) .. ", " .. tostring(saved.occupied) .. " occupied slots.")
        return
    end
    if C_AddOns and C_AddOns.LoadAddOn then pcall(C_AddOns.LoadAddOn, "Blizzard_Collections") end
    if GetCursorInfo and GetCursorInfo() then say("Clear your cursor before importing."); return end
    local attempted, skipped, failed = 0, 0, 0
    local log = { timestamp = time and time(), source = key, bar = bar, toysOnly = toysOnly, entries = {} }
    local logs = RPAXDB.toyImports or {}
    RPAXDB.toyImports = logs
    table.insert(logs, log)
    while #logs > 20 do table.remove(logs, 1) end
    ClearCursor()
    for _, slot in ipairs(slotIDs) do
        if InCombatLockdown() then say("Combat started; import stopped."); break end
        local a = saved.slots[slot]
        local toy = a and isToy(a)
        if not a or a.kind == "empty" or (toysOnly and (not toy or GetActionInfo(slot))) then
            skipped = skipped + 1
        else
            local ok, placed, reason, stop
            if toy then
                ok, placed, reason, stop = pcall(restoreToy, slot, a.id)
                table.insert(log.entries, { slot = slot, id = a.id, verified = ok and placed == true,
                    detail = tostring(ok and reason or placed) })
            else
                ok, placed, reason = pcall(restoreSlot, slot, a)
            end
            ClearCursor()
            if ok and placed then attempted = attempted + 1
            else
                failed = failed + 1
                say("Slot " .. slot .. " " .. tostring(a.kind) .. " ID " .. tostring(a.id) .. ": " .. tostring(ok and reason or placed))
            end
            if stop then break end
        end
    end
    say(scope .. (toysOnly and "Toys: " or "Import: ") .. attempted .. " successful, " .. failed .. " failed, " .. skipped .. " skipped.")
end
frame:RegisterEvent("ADDON_LOADED")
frame:SetScript("OnEvent", function(self, event, name)
    if name ~= addon then return end
    RPAXDB = RPAXDB or { schema = 1, snapshots = {} }
    RPAXDB.snapshots = RPAXDB.snapshots or {}
    SLASH_RPAX1 = "/rpax"
    SlashCmdList.RPAX = function(msg)
        msg = msg:lower():match("^%s*(.-)%s*$")
        local command, selection, bar = msg:match("^(%a+)%s+(%d+)%s+bar%s+(%d+)$")
        if command == "toys" then
            preview(tonumber(selection), true, tonumber(bar), true)
        elseif msg:match("^toys %d+$") then
            preview(tonumber(msg:match("%d+$")), true, nil, true)
        elseif msg == "toylog" then
            local logs = RPAXDB.toyImports or {}
            local log = logs[#logs]
            if not log or #log.entries == 0 then say("No toy attempts in last import."); return end
            for _, entry in ipairs(log.entries) do
                say("Slot " .. entry.slot .. " toy " .. tostring(entry.id) .. " " .. entry.detail)
            end
        elseif command == "import" or command == "preview" then
            preview(tonumber(selection), command == "import", tonumber(bar))
        elseif msg == "export" or msg == "scan" then export()
        elseif msg == "list" then
            for i, key in ipairs(snapshotKeys()) do
                local history = RPAXDB.snapshots[key]
                local s = history[#history]
                if s then say(i .. ". " .. s.character .. " - " .. s.realm .. " / spec " .. tostring(s.specialization) .. " / loadout " .. tostring(s.loadout) .. ": " .. #history .. " snapshots") end
            end
        elseif msg == "preview" then preview()
        elseif msg:match("^preview %d+$") then preview(tonumber(msg:match("%d+$")))
        elseif msg:match("^import %d+$") or msg:match("^import %d+ confirm$") then preview(tonumber(msg:match("%d+")), true)
        elseif msg == "import" then say("Use /rpax list, then /rpax import NUMBER [bar 1-10].")
        else say("/rpax export | /rpax scan | /rpax list | /rpax preview NUMBER [bar 1-10] | /rpax import NUMBER [bar 1-10] | /rpax toys NUMBER [bar 1-10] | /rpax toylog") end
    end
    self:UnregisterEvent("ADDON_LOADED")
end)
