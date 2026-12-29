-- Run from the repository root with Lua 5.1.
local event, combat, cursor, last, clears
local frame = {}
function CreateFrame() return frame end
function frame:RegisterEvent() end
function frame:UnregisterEvent() end
function frame:SetScript(_, handler) event = handler end
SlashCmdList = {}
local log = print
function print(msg) last = msg end
function InCombatLockdown() return combat end
function ClearCursor() cursor = nil; clears = clears + 1 end
function PickupSpell(id) cursor = id end
local dest, writes
function GetActionInfo(slot) return "spell", dest[slot] end
function PlaceAction(slot)
    writes = writes + 1
    dest[slot] = assert(cursor)
end
assert(loadfile("RPActionbarExport/RPActionbarExport.lua"))("RPAX")
event(frame, "ADDON_LOADED", "RPAX")
local run = SlashCmdList.RPAX
local saved = {character="Vextiel", slots={}, slotIDs={}, slotCount=180}
RPAXDB.snapshots.source = {saved}
local function reset()
    dest, writes, clears = {}, 0, 0
    for i=1,180 do
        dest[i] = -i
        saved.slots[i] = {kind="spell", id=i}
    end
end
for i=1,180 do saved.slotIDs[i]=181-i end
for _, legacy in ipairs({false,true}) do
    if legacy then saved.slotIDs=nil end
    for bar, first in ipairs({1,61,49,25,37,145,157,169,13,109}) do
        reset()
        saved.slots[first+1] = {kind="empty"}
        saved.slots[first+2] = nil
        run("preview 1 bar "..bar)
        assert(last:find("10/12") and clears==0 and writes==0)
        run(" IMPORT 1 BAR "..bar.." ")
        assert(writes==10)
        for i=1,180 do
            local copy = i>=first and i<first+12 and i~=first+1 and i~=first+2
            assert(dest[i]==(copy and i or -i), "bar "..bar.." slot "..i)
        end
    end
end
reset()
for _, arg in ipairs({"1 bar 0","1 bar 11","1 bar","1 bar 2 extra","2 bar 3","1 bar -1"}) do
    run("import "..arg)
end
combat=true
run("import 1 bar 4")
assert(writes==0 and clears==0)
combat=false
run("import 1")
assert(writes==180)
reset()
saved.slotIDs={49,61}
run("import 1 confirm")
assert(writes==2 and dest[49]==49 and dest[61]==61)
log("PASS all ten bars, legacy snapshots, previews, empty slots, invalid input, combat and full restore")
