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
            if kind == "summonmount" and a.id then
                local success, mountID, spellID = pcall(mountIdentity, a.id)
                if success then a.mountID, a.mountSpellID = safe(mountID), safe(spellID) end
            elseif kind == "summonpet" and a.id then
                local success, _, species = pcall(petIdentity, a.id)
                if success then a.petSpeciesID = safe(species) end
            elseif kind == "item" and a.id and PlayerHasToy then
                local success, owned = pcall(PlayerHasToy, a.id)
                if success then a.toy = safe(owned) == true end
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
local function readSlot(slot)
    local ok, kind, id, subtype = pcall(GetActionInfo, slot)
    if not ok or (issecretvalue and (issecretvalue(kind) or issecretvalue(id) or issecretvalue(subtype))) then return nil end
    return {kind=kind or "empty", id=id, subtype=subtype}
end
local function matches(a, b)
    return a and b and a.kind == b.kind and a.id == b.id and a.subtype == b.subtype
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
local function cursorIdentity()
    local ok, kind, id, bookType, spellID = pcall(GetCursorInfo)
    if not ok then return nil, nil, false end
    if issecretvalue and (issecretvalue(kind) or issecretvalue(id) or issecretvalue(spellID)) then
        return nil, nil, false
    end
    if kind == "spell" then id = spellID end
    return kind, id, true
end
local function pickupMountAction(actionID, mountID, spellID)
    if actionID == 268435455 then C_MountJournal.Pickup(0); return end
    for i = 1, C_MountJournal.GetNumDisplayedMounts() do
        if C_MountJournal.GetDisplayedMountID(i) == mountID then
            C_MountJournal.Pickup(i)
            if GetCursorInfo() then return end
            break
        end
    end
    local pickupSpell = C_Spell and C_Spell.PickupSpell or PickupSpell
    if pickupSpell and spellID then pickupSpell(spellID) end
end
local function collectionPickup(a)
    if a.kind == "summonmount" then
        if a.id == 268435455 then return function() C_MountJournal.Pickup(0) end, a.id end
        local id, spellID = mountIdentity(a.mountID or a.id)
        if not id and a.mountSpellID and C_MountJournal.GetMountFromSpell then
            local mapped = C_MountJournal.GetMountFromSpell(a.mountSpellID)
            if mapped then id, spellID = mountIdentity(mapped) end
        end
        if not id then return nil, nil, "mount not collected or unresolved" end
        return function() pickupMountAction(a.id, id, spellID) end, id
    elseif a.kind == "summonpet" then
        local id = petIdentity(a.id, a.petSpeciesID)
        if not id then return nil, nil, "pet not collected or unresolved" end
        return C_PetJournal.PickupPet, id
    elseif a.kind == "item" and (a.toy or (PlayerHasToy and PlayerHasToy(a.id))) then
        if not PlayerHasToy or not PlayerHasToy(a.id) then return nil, nil, "toy not collected" end
        return function(id)
            if C_ToyBox and C_ToyBox.PickupToyBoxItem then
                local ok = pcall(C_ToyBox.PickupToyBoxItem, id)
                if ok and GetCursorInfo() then return end
            end
            local fallback = C_Item and C_Item.PickupItem or PickupItem
            if fallback then fallback(id) end
        end, a.id
    end
end
local function restoreSlot(slot, a, before)
    if InCombatLockdown() or GetCursorInfo() then return false, "combat or busy cursor" end
    if not matches(readSlot(slot), before) then return false, "destination changed" end
    if a.kind == "macro" then
        local index, reason = resolveMacro(a)
        if not index then return false, reason end
        a = {kind="macro", id=index, subtype=a.subtype}
    end
    local resolved, pickup, pickupID, reason = pcall(collectionPickup, a)
    if not resolved then return false, "collection lookup unavailable" end
    if reason then return false, reason end
    if pickupID and not pickup then return false, "collection pickup API unavailable" end
    if not pickup and a.kind == "spell" then pickup = C_Spell and C_Spell.PickupSpell or PickupSpell
    elseif not pickup and a.kind == "item" then pickup = C_Item and C_Item.PickupItem or PickupItem
    elseif a.kind == "macro" then pickup = PickupMacro end
    if not pickup then return false, "pickup API unavailable" end
    local ok, err = pcall(pickup, pickupID or a.id)
    if not ok or not GetCursorInfo() then
        ClearCursor()
        return false, "pickup " .. tostring(a.kind) .. " ID " .. tostring(a.id) .. ": " .. (ok and "empty cursor" or tostring(err))
    end
    if pickupID and a.kind == "summonpet" then
        a = {kind=a.kind, id=pickupID, subtype=a.subtype}
    end
    if InCombatLockdown() or not matches(readSlot(slot), before) then
        ClearCursor()
        return false, "destination changed or combat started"
    end
    pcall(PlaceAction, slot)
    local after = readSlot(slot)
    if after and after.kind ~= "empty" and not matches(after, before) then ClearCursor(); return true end
    if matches(after, a) then ClearCursor(); return true end
    if matches(after, before) then ClearCursor(); return false, "placement rejected" end
    local oldKind, oldID, cursorReadable = cursorIdentity()
    if cursorReadable and before.kind ~= "empty" and oldKind == before.kind and oldID == before.id then
        pcall(PlaceAction, slot)
    elseif cursorReadable and before.kind == "empty" and after and after.kind ~= "empty" and not oldKind then
        pcall(PickupAction, slot)
    end
    if matches(readSlot(slot), before) then ClearCursor(); return false, "placement rolled back" end
    return false, "ROLLBACK UNVERIFIED; import stopped", true
end
local reviewedSnapshot
local function preview(selection, apply)
    if not apply then reviewedSnapshot = nil end
    if InCombatLockdown() then say("Preview outside combat."); return end
    local guid = UnitGUID("player")
    local spec = GetSpecialization()
    local specID = spec and GetSpecializationInfo(spec) or 0
    local loadout = C_ClassTalents and C_ClassTalents.GetActiveConfigID and C_ClassTalents.GetActiveConfigID() or 0
    if not guid or safe(specID) == nil or safe(loadout) == nil then say("Identity unavailable."); return end
    local history = RPAXDB.snapshots[guid .. ":" .. tostring(specID) .. ":" .. tostring(loadout)]
    local selectedKey
    if selection then
        local key = snapshotKeys()[selection]
        if not key then say("Invalid snapshot number; use /rpax list."); return end
        selectedKey = key
        history = RPAXDB.snapshots[key]
    end
    local saved = history and history[#history]
    if not saved or not saved.slots then say("No matching snapshot."); return end
    if apply then
        local reviewed = reviewedSnapshot
        reviewedSnapshot = nil
        if not reviewed or reviewed.number ~= selection or reviewed.key ~= selectedKey
            or reviewed.snapshot ~= saved or reviewed.guid ~= guid
            or reviewed.spec ~= specID or reviewed.loadout ~= loadout then
            say("Snapshot or destination changed; preview the numbered snapshot again before importing.")
            return
        end
    end
    local scanOK, current = pcall(scan)
    local protected = {}
    local uncertain = not scanOK or not saved.diagnostics or not saved.diagnostics.effectiveBindings
    local function protect(d)
        if not d or not d.effectiveBindings or not d.frames then uncertain = true; return end
        local byName = {}
        for _, f in ipairs(d.frames) do
            local name = f.name and f.name.value
            local slot = f.attributes and f.attributes.action and f.attributes.action.value
            local raw = f.action and f.action.value
            if name then
                byName[name] = byName[name] or {}
                if type(slot) == "number" then byName[name][slot] = true end
                if type(raw) == "number" then byName[name][raw] = true end
            end
            if f.state == "EXTERNAL" or f.state == "INACCESSIBLE" or (slot and raw and slot ~= raw) then
                if type(slot) == "number" then protected[slot] = true end
                if type(raw) == "number" then protected[raw] = true end
            end
        end
        for _, b in ipairs(d.effectiveBindings) do
            local ordinary = b.ordinary and b.ordinary.value
            local effective = b.effective and b.effective.value
            if ordinary ~= effective or b.targetStatus == "UNKNOWN" or b.targetStatus == "AMBIGUOUS" then
                for _, command in ipairs({ordinary or "", effective or ""}) do
                    local slot = tonumber(command:match("^ACTIONBUTTON(%d+)$"))
                    if slot then protected[slot] = true end
                    local name = command:match("^CLICK (.-):[^:]+$")
                    if name and byName[name] then
                        for n in pairs(byName[name]) do protected[n] = true end
                    end
                end
            end
        end
    end
    protect(saved.diagnostics)
    if scanOK then protect(current) end
    if apply and GetCursorInfo() then say("Clear your cursor before importing."); return end
    local counts = {same=0, different=0, unknown=0, blocked=0, candidate=0, applied=0, rejected=0}
    for slot = 1, saved.slotCount do
        local a = saved.slots[slot]
        local ok, kind, id, subtype = pcall(GetActionInfo, slot)
        if not a or not ok or (issecretvalue and (issecretvalue(kind) or issecretvalue(id) or issecretvalue(subtype))) then
            counts.unknown = counts.unknown + 1
        else
            local same = a.kind == (kind or "empty") and a.id == id and a.subtype == subtype
            if same and kind == "macro" then
                local success, name, icon, body = pcall(GetMacroInfo, id)
                same = success and safe(name) == a.name and safe(body) == a.body and a.body ~= nil
            end
            if same then counts.same = counts.same + 1
            else
                counts.different = counts.different + 1
                local reason
                if a.kind == "empty" then reason = "empty source"
                elseif a.kind == "summonmount" or a.kind == "summonpet" or (a.kind == "item" and a.toy) then
                    local success, pickup, _, why = pcall(collectionPickup, a)
                    if not success or not pickup then reason = success and (why or "collection pickup API unavailable") or "collection lookup unavailable" end
                elseif a.kind ~= "spell" and a.kind ~= "item" and a.kind ~= "macro" then reason = "unsupported action type"
                elseif a.kind == "macro" then
                    local index, why = resolveMacro(a)
                    if not index then reason = why end
                elseif type(a.id) ~= "number" then reason = "unresolved action identity"
                end
                if reason then counts.blocked = counts.blocked + 1
                else
                    counts.candidate = counts.candidate + 1
                    if apply then
                        local success, why, stop = restoreSlot(slot, a, {kind=kind or "empty", id=id, subtype=subtype})
                        if success then counts.applied = counts.applied + 1; reason = "applied"
                        else counts.rejected = counts.rejected + 1; reason = why end
                        if stop then say("Slot " .. slot .. ": " .. why); break end
                    end
                end
                say("Slot " .. slot .. ": " .. tostring(kind or "empty") .. " -> " .. tostring(a.kind) .. " (" .. (reason or (kind and "overwrite candidate; review only" or "restore candidate; review only")) .. ")")
            end
        end
    end
    if apply then
        say("Import: " .. counts.applied .. " applied, " .. counts.rejected .. " rejected, " .. counts.blocked .. " blocked, " .. counts.unknown .. " unavailable.")
        return
    end
    if selection then
        reviewedSnapshot = {number=selection, key=selectedKey, snapshot=saved,
            guid=guid, spec=specID, loadout=loadout}
    end
    say("Preview: " .. counts.same .. " unchanged, " .. counts.different .. " different, " .. counts.unknown .. " unavailable. No changes applied.")
    say("Planning: " .. counts.candidate .. " provisional candidates, " .. counts.blocked .. " blocked. No changes applied.")
end
frame:RegisterEvent("ADDON_LOADED")
frame:SetScript("OnEvent", function(self, event, name)
    if name ~= addon then return end
    RPAXDB = RPAXDB or { schema = 1, snapshots = {} }
    RPAXDB.snapshots = RPAXDB.snapshots or {}
    SLASH_RPAX1 = "/rpax"
    SlashCmdList.RPAX = function(msg)
        msg = msg:lower():match("^%s*(.-)%s*$")
        if msg == "export" or msg == "scan" then export()
        elseif msg == "list" then
            for i, key in ipairs(snapshotKeys()) do
                local history = RPAXDB.snapshots[key]
                local s = history[#history]
                if s then say(i .. ". " .. s.character .. " - " .. s.realm .. " / spec " .. tostring(s.specialization) .. " / loadout " .. tostring(s.loadout) .. ": " .. #history .. " snapshots") end
            end
        elseif msg == "preview" then preview()
        elseif msg:match("^preview %d+$") then preview(tonumber(msg:match("%d+$")))
        elseif msg:match("^import %d+ confirm$") then preview(tonumber(msg:match("%d+")), true)
        elseif msg == "import" then say("Use /rpax list, /rpax preview NUMBER, then /rpax import NUMBER confirm.")
        else say("/rpax export | /rpax scan | /rpax list | /rpax preview [number] | /rpax import") end
    end
    self:UnregisterEvent("ADDON_LOADED")
end)
