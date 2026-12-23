local f=assert(io.open("RPActionbarExport/RPActionbarExport.lua"))
local s=f:read("*a"); f:close()
local a=assert(s:find("local function snapshotKeys",1,true))
local b=assert(s:find('frame:RegisterEvent("ADDON_LOADED")',a,true))
local keys,restore,preview=assert(loadstring('local function safe(v) return v end; local say=print; local function scan() return {frames={},effectiveBindings={}} end; '..s:sub(a,b-1).."\nreturn snapshotKeys,restoreSlot,preview"))()
local slots,cursor,available,placed
MAX_ACCOUNT_MACROS=120
local macros={[1]={"Attack","/cast A"},[2]={"Conflict","/cast B"},[121]={"Personal","/cast C"}}
function GetNumMacros() return 2,1 end
function GetMacroInfo(i) local m=macros[i]; if m then return m[1],nil,m[2] end end
function InCombatLockdown() return false end
function GetActionInfo(i) local x=slots[i] or {}; return x.kind,x.id,x.subtype end
function GetCursorInfo() if cursor then
    if cursor.kind=="spell" then return "spell",90,"spell",cursor.id,nil end
    if cursor.kind=="item" then return "item",cursor.id,"[Winged Stalk]" end
    return cursor.kind,cursor.id
end end
function ClearCursor() cursor=nil end
function PickupMacro(i) cursor={kind="macro",id=i} end
function PickupItem(i) if available then cursor={kind="item",id=i} end end
function PickupSpell(i) cursor={kind="spell",id=i,subtype="spell"} end
function PlaceAction(i) placed=i; local old=slots[i]; slots[i]=cursor; cursor=old end
function UnitGUID() return "hunter" end
function GetSpecialization() return 1 end
function GetSpecializationInfo() return 253 end
local function reset() slots={[42]={kind="spell",id=10,subtype="spell"}}; cursor=nil; placed=nil; available=true end
local function check(label,x,ok,id,reason)
 reset()
 if x.kind=="item" then available=false end
 local success,why=restore(42,x,{kind="spell",id=10,subtype="spell"})
 assert(success==ok,label..": "..tostring(why))
 assert(slots[42].id==id and cursor==nil,label)
 if reason then assert(why==reason,label) end
 print("PASS "..label)
end
check("account macro remapped",{kind="macro",id=99,name="Attack",body="/cast A"},true,1)
check("character macro remapped",{kind="macro",id=99,name="Personal",body="/cast C"},true,121)
check("conflicting macro",{kind="macro",name="Conflict",body="/cast X"},false,10,"conflicting macro name")
check("missing macro",{kind="macro",name="Missing",body="/cast X"},false,10,"matching macro not found")
check("missing macro identity",{kind="macro",name="Attack"},false,10,"macro identity unavailable")
check("unavailable item",{kind="item",id=99},false,10,"action unavailable or cursor identity mismatch")
reset()
assert(restore(42,{kind="item",id=99},{kind="spell",id=10,subtype="spell"}))
assert(slots[42].id==99 and placed==42)
print("PASS available item")
local function snap(id) return {slotCount=42,slots={[42]={kind="spell",id=id,subtype="spell"}},diagnostics={frames={},effectiveBindings={}}} end
RPAXDB={snapshots={["hunter:253:0"]={snap(30)},["dk:250:0"]={snap(20),snap(21)},["empty"]={}}}
reset()
assert(#keys()==2 and keys()[1]=="dk:250:0")
preview(1,false); assert(slots[42].id==10 and not placed)
print("PASS cross-character preview read only")
preview(99,true); assert(slots[42].id==10 and not placed)
print("PASS invalid snapshot selection")
preview(1,false); preview(1,true); assert(slots[42].id==21 and placed==42)
print("PASS cross-character latest snapshot exact slot")

local originalCount, originalInfo = GetNumMacros, GetMacroInfo
GetNumMacros=function() error("API failure") end
check("macro count API error",{kind="macro",name="Attack",body="/cast A"},false,10,"macro count unavailable")
GetNumMacros=function() return nil,1 end
check("invalid macro count",{kind="macro",name="Attack",body="/cast A"},false,10,"macro count unavailable")
GetNumMacros=originalCount
GetMacroInfo=function(i) if i==2 then error("API failure") end return originalInfo(i) end
check("macro info API error",{kind="macro",name="Attack",body="/cast A"},false,10,"macro lookup unavailable")
GetMacroInfo=function(i) if i==1 then return "Attack",nil,nil end return originalInfo(i) end
check("unreadable macro body",{kind="macro",name="Attack",body="/cast A"},false,10,"macro lookup unavailable")
GetMacroInfo=originalInfo

reset()
preview(1,true); assert(slots[42].id==10 and not placed)
print("PASS import requires fresh preview")
preview(1,false)
RPAXDB.snapshots["aaa:250:0"]={snap(99)}
preview(1,true); assert(slots[42].id==10 and not placed)
RPAXDB.snapshots["aaa:250:0"]=nil
print("PASS snapshot numbering changed")
preview(1,false)
table.insert(RPAXDB.snapshots["dk:250:0"],snap(22))
preview(1,true); assert(slots[42].id==10 and not placed)
print("PASS latest snapshot changed")
preview(1,false)
local originalGUID=UnitGUID
UnitGUID=function() return "other" end
preview(1,true); assert(slots[42].id==10 and not placed)
UnitGUID=originalGUID
print("PASS destination character changed")
preview(1,false); preview(1,true)
assert(slots[42].id==22 and placed==42)
print("PASS fresh preview permits updated snapshot")

reset()
local overlay = snap(23)
overlay.slots[41] = {kind="empty"}
overlay.slots[40] = {kind="spell",id=24,subtype="spell"}
slots[41] = {kind="spell",id=77,subtype="spell"}
RPAXDB.snapshots["dk:250:0"] = {overlay}
preview(1,false)
assert(slots[42].id==10 and slots[41].id==77 and slots[40]==nil)
preview(1,true)
assert(slots[42].id==23 and slots[41].id==77 and slots[40].id==24 and cursor==nil)
print("PASS overlay overwrites occupied slots, fills empty slots and preserves empty-source destinations")
