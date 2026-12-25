-- Offline harness: loads the toc's files into a sandbox with a stubbed
-- game, a fake AuctionMaster.API and a recording EasyFind.API.
--   local H = require("Harness")
--   local w = H.load():login()    -- EasyFind (API MINOR 14), AuctionMaster loaded
local H = {}

local source = debug.getinfo(1, "S").source:sub(2)
local ROOT = source:gsub("[/\\]?tests[/\\]Harness%.lua$", "")
if ROOT == "" or ROOT == source then ROOT = "." end
H.ROOT = ROOT
-- EasyFind's checkout, for its API's field lists: EASYFIND_ROOT, else beside this repo.
H.EASYFIND_ROOT = os.getenv("EASYFIND_ROOT") or (ROOT .. "/../EasyFind")
H.TOC = "EasyFind_AuctionMaster.toc"
H.ADDON = "EasyFind_AuctionMaster"
H.KEY = "auctionmaster"

local function Read(path)
    local f = io.open(path, "rb")
    if not f then return nil end
    local s = f:read("a")
    f:close()
    return s
end
H.Read = Read

-- The toc's fields and its Lua files in load order.
function H.Toc()
    local text = assert(Read(ROOT .. "/" .. H.TOC), "no " .. H.TOC)
    local fields, files = {}, {}
    for line in text:gmatch("[^\r\n]+") do
        local k, v = line:match("^## ([%w%-]+):%s*(.-)%s*$")
        if k then
            fields[k] = v
        elseif not line:match("^#") and line:match("%.lua$") then
            files[#files + 1] = line:gsub("\\", "/")
        end
    end
    return fields, files
end

-- The version in the EasyFind checkout's toc, nil when none is found.
function H.EasyFindVersion()
    local toc = Read(H.EASYFIND_ROOT .. "/EasyFind.toc")
    return toc and toc:match("## Version:%s*([^\r\n]+)")
end

-- EasyFind's own field lists and MINOR, read from its Core/API.lua; nil
-- when no checkout is found.
function H.EasyFindApi()
    local src = Read(H.EASYFIND_ROOT .. "/Core/API.lua")
    if not src then return nil end
    local function Fields(name)
        local body = assert(src:match("\nlocal " .. name .. " = (%b{})"), name .. " not found in Core/API.lua")
        local t = {}
        for k, v in body:gmatch('([%w_]+)%s*=%s*"(%w+)"') do t[k] = v end
        return t
    end
    return {
        minor = tonumber(src:match("local API = { VERSION = 1, MINOR = (%d+) }")),
        extension = Fields("FIELDS"),
        decorator = Fields("DECORATOR_FIELDS"),
    }
end

-- ==== fake AuctionMaster ====================================================
-- AuctionMaster.API's shape (API.md): an item is an id (number or digits),
-- an item string or a link; gear is priced per item level, so its id
-- alone answers nil. Values are keyed here by id, gear by "<id>:<link or string>".

H.GEAR = 4576
H.GEAR_LINK = "|cff1eff00|Hitem:4576::::::::74:::::|h[Big Bow]|h|r"

function H.AmData()
    return {
        market = { [2589] = 120, [2592] = 300, ["4576:" .. H.GEAR_LINK] = 5000, ["4576:item:4576"] = 4000 },
        lowest = { [2589] = 99, ["4576:" .. H.GEAR_LINK] = 4800 },
        count = { [2589] = 40, ["4576:" .. H.GEAR_LINK] = 2 },
        age = { [2589] = 7200, ["4576:" .. H.GEAR_LINK] = 30 },
        listeners = {},
    }
end

local function FakeAM(d)
    local function Key(item)
        local id
        if type(item) == "number" then id = item
        elseif type(item) == "string" and item:match("^%d+$") then id = tonumber(item)
        elseif type(item) == "string" then id = tonumber(item:match("item:(%d+)"))
        end
        if not id then return nil end
        if id == H.GEAR then
            if type(item) ~= "string" or item:match("^%d+$") then return nil end
            return id .. ":" .. item
        end
        return id
    end
    local function Get(tbl) return function(item) local k = Key(item) return k and tbl[k] end end
    local API = {
        GetMarketPrice = Get(d.market),
        GetLowestPrice = Get(d.lowest),
        GetAvailableQuantity = Get(d.count),
        GetDataAge = Get(d.age),
    }
    function API.AddDataChangeListener(fn)
        if type(fn) ~= "function" then return false end
        d.listeners[#d.listeners + 1] = fn
        return true
    end
    return { API = API }
end

-- ==== recording EasyFind.API ================================================
-- Fields checked against EasyFind's own lists: an unknown field, or one of
-- the wrong type, is recorded in w.api.bad.

local function NewAPI(w, minor, fields)
    local rec = { extensions = {}, decorators = {}, bad = {}, priceSources = {}, itemSources = {},
                  decorRefreshes = 0, priceRefreshes = 0, providerRefreshes = 0 }
    local API = { VERSION = 1, MINOR = minor }
    local function Check(what, list, def)
        if not list then return end
        for k, v in pairs(def) do
            local want = list[k]
            local ok = want == "any" or (want == "texture" and (type(v) == "string" or type(v) == "number"))
                       or type(v) == want
            if not ok then rec.bad[#rec.bad + 1] = string.format("%s.%s (%s, wants %s)", what, k, type(v), tostring(want)) end
        end
    end
    function API.RegisterExtension(def)
        Check("RegisterExtension", fields and fields.extension, def)
        assert(type(def.id) == "string" and def.name and def.icon, "RegisterExtension: id, name and icon")
        rec.extensions[def.id] = def
        return true
    end
    function API.RegisterRowDecorator(def)
        assert(minor >= 4, "RegisterRowDecorator came in MINOR 4")
        Check("RegisterRowDecorator", fields and fields.decorator, def)
        local owner = rec.extensions[def.extension or def.id]
        assert(owner and owner.icon, "RegisterRowDecorator: extension must be registered first, with its icon")
        rec.decorators[#rec.decorators + 1] = def
        return true
    end
    function API.RefreshRowDecorations() rec.decorRefreshes = rec.decorRefreshes + 1 end
    function API.RefreshSearchProvider() rec.providerRefreshes = rec.providerRefreshes + 1 end
    if minor >= 7 then
        function API.RegisterPriceSource(id, def)
            assert(type(def) == "table" and type(def.price) == "function", "RegisterPriceSource: def.price must be a function")
            rec.priceSources[id] = def
        end
        function API.RefreshPrices() rec.priceRefreshes = rec.priceRefreshes + 1 end
    end
    if minor >= 11 then
        function API.RegisterItemSources(id, fn)
            assert(rec.extensions[id], "RegisterItemSources: extension must be registered first")
            assert(type(fn) == "function", "RegisterItemSources: fn must be a function")
            rec.itemSources[id] = fn
            return true
        end
    end
    w.api = rec
    return API
end

-- ==== the game ==============================================================

local World = {}
World.__index = World

function World:fire(event, ...)
    for i = 1, #self.frames do
        local f = self.frames[i]
        if f.events[event] and f.scripts.OnEvent then f.scripts.OnEvent(f, event, ...) end
    end
end

-- Runs every timer due within the next `seconds`, earliest first.
function World:advance(seconds)
    local stop = self.now + (seconds or 0)
    while true do
        local due
        for i, t in ipairs(self.timers) do
            if t.at <= stop and (not due or t.at < self.timers[due].at) then due = i end
        end
        if not due then break end
        local t = table.remove(self.timers, due)
        self.now = t.at
        t.fn()
    end
    self.now = stop
end

-- Logs in: the login and entering-world events, then up to `seconds` of waiting.
function World:login(seconds)
    self.loggedIn = true
    self:fire("PLAYER_LOGIN")
    self:fire("PLAYER_ENTERING_WORLD", true, false)
    self:advance(seconds)
    return self
end

-- A /reload: the same events, the world entered with no login.
function World:reload(seconds)
    self.loggedIn = true
    self:fire("PLAYER_LOGIN")
    self:fire("PLAYER_ENTERING_WORLD", false, true)
    self:advance(seconds)
    return self
end

-- The names the newer EasyFind notice holds, and its lines in chat.
function World:newer()
    local need = rawget(self.env, "EasyFindNewerNeeded")
    local lines = {}
    for _, line in ipairs(self.printed) do
        if line:find("Update EasyFind to", 1, true) then lines[#lines + 1] = line end
    end
    return need and need.names or {}, lines
end

function World:extension() return self.api.extensions[H.KEY] end
function World:decorator() return self.api.decorators[1] end
function World:priceSource() return self.api.priceSources[H.KEY] end
function World:sources(itemID) return self.api.itemSources[H.KEY](itemID, "Item " .. itemID) end
function World:db() return self.env.EasyFindAuctionMasterDB end

-- AuctionMaster finished a scan: every listener told once.
function World:scanned()
    for _, fn in ipairs(self.am.listeners) do fn() end
end

local function NewFrame(w)
    local f = { scripts = {}, events = {} }
    function f:SetScript(which, fn) self.scripts[which] = fn end
    function f:RegisterEvent(e) self.events[e] = true end
    function f:UnregisterEvent(e) self.events[e] = nil end
    function f:UnregisterAllEvents() self.events = {} end
    function f:Hide() end
    w.frames[#w.frames + 1] = f
    return f
end

-- A settings kit that records the controls made.
function H.Kit()
    local kit = { made = {} }
    local function Control(kind, fields)
        fields.kind = kind
        function fields:SetPoint() end
        kit.made[#kit.made + 1] = fields
        return fields
    end
    function kit.Title(_, title, hint) return Control("title", { title = title, hint = hint }) end
    function kit.Choice(_, label, choices, get, set, tooltip, default)
        return Control("choice", { label = label, choices = choices, get = get, set = set, tooltip = tooltip, default = default })
    end
    function kit.Checkbox(_, label, get, set, tooltip)
        return Control("checkbox", { label = label, get = get, set = set, tooltip = tooltip })
    end
    return kit
end

-- opts: api = false (no EasyFind.API), minor (EasyFind's API MINOR, 14),
-- easyfind (the version in EasyFind's toc; none: one Guard.lua cannot read),
-- am = false (AuctionMaster not loaded), amData (H.AmData() changed),
-- strip = { names } (AuctionMaster.API functions left out), saved (EasyFindAuctionMasterDB),
-- schematics = true (a client with recipe schematics: retail, WoW Forever).
function H.load(opts)
    opts = opts or {}
    local w = setmetatable({ printed = {}, frames = {}, timers = {}, now = 0 }, World)
    local env = setmetatable({}, { __index = _G })
    env._G = env
    w.env = env

    env.print = function(...)
        local parts = {}
        for i = 1, select("#", ...) do parts[i] = tostring(select(i, ...)) end
        w.printed[#w.printed + 1] = table.concat(parts, " ")
    end
    env.CreateFrame = function() return NewFrame(w) end
    env.IsLoggedIn = function() return w.loggedIn == true end
    env.GetTime = function() return w.now end
    env.C_Timer = { After = function(sec, fn) w.timers[#w.timers + 1] = { at = w.now + sec, fn = fn } end }
    env.wipe = function(t) for k in pairs(t) do t[k] = nil end return t end
    env.C_CurrencyInfo = { GetCoinTextureString = function(copper) return copper .. "c" end }

    if opts.schematics then
        env.C_TradeSkillUI = { GetRecipeSchematic = function() error("no recipe") end }
    end
    local am = opts.amData or H.AmData()
    w.am = am
    local amLoaded = opts.am ~= false
    local title = H.Toc().Title
    env.C_AddOns = {
        IsAddOnLoaded = function(name) return name == "AuctionMaster" and amLoaded end,
        GetAddOnMetadata = function(addon, field)
            if addon == "EasyFind" and field == "Version" then return opts.easyfind end
            if addon == H.ADDON and field == "Title" then return title end
        end,
    }
    if amLoaded then
        env.AuctionMaster = FakeAM(am)
        for _, name in ipairs(opts.strip or {}) do env.AuctionMaster.API[name] = nil end
    end
    if opts.api ~= false then
        env.EasyFind = { API = NewAPI(w, opts.minor or 14, H.EasyFindApi()) }
    else
        w.api = { extensions = {}, decorators = {}, bad = {}, priceSources = {}, itemSources = {} }
    end
    env.EasyFindAuctionMasterDB = opts.saved

    local ns = {}
    w.ns = ns
    local _, files = H.Toc()
    for _, rel in ipairs(files) do
        local chunk = assert(loadfile(ROOT .. "/" .. rel, "t", env))
        chunk(H.ADDON, ns)
    end
    return w
end

-- ==== assertions and the runner =============================================

local function fmt(v)
    if type(v) == "string" then return string.format("%q", v) end
    return tostring(v)
end

function H.assertEq(actual, expected, label)
    if actual ~= expected then
        error(string.format("%s: expected %s, got %s", label or "assertEq", fmt(expected), fmt(actual)), 2)
    end
end

function H.assertTrue(cond, label)
    if not cond then error((label or "assertTrue") .. ": expected truthy, got " .. fmt(cond), 2) end
end

function H.assertNil(v, label)
    if v ~= nil then error((label or "assertNil") .. ": expected nil, got " .. fmt(v), 2) end
end

function H.runSuite(name, tests)
    print("== " .. name .. " ==")
    local names = {}
    for testName in pairs(tests) do names[#names + 1] = testName end
    table.sort(names)
    local pass, fail, failures = 0, 0, {}
    for _, testName in ipairs(names) do
        local ok, err = xpcall(tests[testName], debug.traceback)
        if ok then
            pass = pass + 1
            print("  ok   " .. testName)
        else
            fail = fail + 1
            failures[#failures + 1] = { name = testName, err = err }
            print("  FAIL " .. testName .. "\n       " .. tostring(err):gsub("\n", "\n       "))
        end
    end
    return { pass = pass, fail = fail, failures = failures }
end

return H
