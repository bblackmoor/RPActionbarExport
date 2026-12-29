-- lua scripts/test_toys.lua [optional path to WoW SavedVariables]
local handler, cursor, mode, calls, dest, last
local frame = {}
function frame:RegisterEvent() end
function frame:UnregisterEvent() end
function frame:SetScript(_, fn) handler = fn end
function CreateFrame() return frame end
local log = print
function print(s) last = s end
SlashCmdList = {}
function InCombatLockdown() return false end
function GetActionInfo(i)
    local a = dest[i]
    if a and a.kind ~= "empty" then return a.kind, a.id end
end
function ClearCursor() cursor = nil end
function GetCursorInfo() if cursor then return cursor.kind,cursor.id end end
function PlayerHasToy(id) return id == 99 end
C_ToyBox = {PickupToyBoxItem=function(id)
    if mode=="error" then error("cold") end
    if mode=="fallback" then return end
    cursor={kind="item",id=id}
end}
C_Item = {PickupItem=function(id) cursor={kind="item",id=id} end}
function PlaceAction(i)
    if not cursor or mode=="reject" then return end
    calls=calls+1
    if mode=="wrong" and cursor.id==42 then cursor.id=123 end
    dest[i],cursor=cursor,dest[i]
end
function PickupAction(i) cursor,dest[i]=dest[i],nil end
assert(loadfile("RPActionbarExport/RPActionbarExport.lua"))("RPAX")
handler(frame,"ADDON_LOADED","RPAX")
local run=SlashCmdList.RPAX
local saved={slots={},slotCount=180}
RPAXDB.snapshots.test={saved}
saved.slots[49]={kind="item",toy=true,id=42}
for _,m in ipairs({"normal","fallback","error","reject","wrong"}) do
    dest,calls,mode={[49]={kind="spell",id=7}},0,m
    run("toys 1")
    assert(calls==0)
    run("import 1 bar 3")
    local expected=m~="reject" and m~="wrong"
    assert(dest[49].id==(expected and 42 or 7) and not cursor,m)
    local logs=RPAXDB.toyImports
    assert(logs[#logs].entries[1].verified==expected)
    run("toylog")
    assert(last:find("Slot 49 toy 42"))
end
mode,dest="normal",{}
saved.slots[50]={kind="item",id=99}
saved.slots[51]={kind="toy",id=101}
saved.slots[52]={kind="item",id=12}
saved.slots[61]={kind="toy",id=88}
run("toys 1 bar 3")
assert(dest[49].id==42 and dest[50].id==99 and dest[51].id==101 and not dest[52] and not dest[61])
function UnitGUID() return "test" end
function UnitName() return "test" end
function GetRealmName() return "test" end
function GetSpecialization() return 1 end
function GetSpecializationInfo() return 250 end
function time() return 1 end
function EnumerateFrames() end
dest[51].kind="toy"
run("export")
local exported=RPAXDB.snapshots["test:250:0"][1]
assert(exported.slots[50].toy and exported.slots[51].toy)
log("PASS toy export, saved flags, legacy, bar filters, fallback, rejection, rollback and logs")
if arg[1] then
    local f=assert(loadfile(arg[1]))
    local env={}
    setfenv(f,env); f()
    local source,targets
    targets={}
    for _,history in pairs(env.RPAXDB.snapshots) do
        for _,s in ipairs(history) do
            if s.character=="Vextiel" then
                if s.specialization==250 and (not source or source.timestamp<s.timestamp) then source=s end
                if s.specialization==252 then table.insert(targets,s) end
            end
        end
    end
    RPAXDB.snapshots={source={assert(source)}}
    assert(#targets>0)
    for _,target in ipairs(targets) do
        dest,calls={},0
        for k,a in pairs(target.slots) do dest[k]=a end
        run("toys 1")
        local count=0
        for k,a in pairs(source.slots) do
            local old=target.slots[k]
            if a.toy and (not old or old.kind=="empty") then
                assert(dest[k].id==a.id); count=count+1
            else assert(dest[k]==old) end
        end
        assert(count==calls)
        run("toys 1")
        assert(count==calls)
        log("PASS snapshot replay",target.occupied,count)
    end
end
