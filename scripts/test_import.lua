local file=assert(io.open("RPActionbarExport/RPActionbarExport.lua"))
local source=file:read("*a"); file:close()
local start=assert(source:find("local function readSlot",1,true))
local finish=assert(source:find("local function preview",start,true))
local restore=assert(loadstring(source:sub(start,finish-1).."\nreturn restoreSlot"))()
local slot, cursor, mode, combat
function InCombatLockdown() return combat end
function GetActionInfo(n) assert(n==42); return slot.kind,slot.id,slot.subtype end
function GetCursorInfo() if cursor then
    if cursor.kind=="spell" then return "spell",90,"spell",cursor.id,nil end
    if cursor.kind=="item" then return "item",cursor.id,"[Winged Stalk]" end
    return cursor.kind,cursor.id
end end
function ClearCursor() cursor=nil end
function PickupSpell(id) if mode~="unavailable" then cursor={kind="spell",id=id,subtype="spell"} end end
function PlaceAction(n)
 assert(n==42)
 if mode=="reject" then return end
 local old=slot
 slot=cursor
 cursor=old.kind and old or nil
 if mode=="wrong" then slot={kind="spell",id=999,subtype="spell"}; mode=nil end
end
function PickupAction(n) assert(n==42); cursor=slot; slot={} end
local function test(label,m,initial,expected,success)
 mode=m; slot=initial; cursor=nil; combat=false
 local before={kind=initial.kind or "empty",id=initial.id,subtype=initial.subtype}
 local ok,why=restore(42,{kind="spell",id=20,subtype="spell"},before)
 assert(ok==success,label..": "..tostring(why))
 assert(slot.id==expected,label..": wrong slot")
 assert(cursor==nil,label..": cursor not cleared")
 print("PASS "..label)
end
test("empty destination",nil,{},20,true)
test("occupied destination",nil,{kind="spell",id=10,subtype="spell"},20,true)
test("unavailable spell","unavailable",{kind="spell",id=10,subtype="spell"},10,false)
test("rejected placement","reject",{kind="spell",id=10,subtype="spell"},10,false)
test("rollback wrong placement","wrong",{kind="spell",id=10,subtype="spell"},10,false)
test("rollback empty destination","wrong",{},nil,false)
combat=true
assert(not restore(42,{kind="spell",id=20,subtype="spell"},{kind="empty"}))
print("PASS combat")
combat=false; cursor={kind="item",id=1}
assert(not restore(42,{kind="spell",id=20,subtype="spell"},{kind="empty"}))
assert(cursor.id==1)
print("PASS busy cursor")
