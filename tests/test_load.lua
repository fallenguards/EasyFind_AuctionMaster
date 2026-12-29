-- The addon loaded offline: with EasyFind and AuctionMaster, without
-- either, on an EasyFind too old, and beside an AuctionMaster without its API.
local H = require("Harness")
local tests = {}

local function Count(t)
    local n = 0
    for _ in pairs(t) do n = n + 1 end
    return n
end

local function Printed(w, text)
    for _, line in ipairs(w.printed) do
        if line:find(text, 1, true) then return true end
    end
    return false
end

function tests.toc_requiresOnlyEasyFind_loadsBesideAuctionMaster()
    local f = H.Toc()
    H.assertEq(f.Dependencies, "EasyFind", "Dependencies")
    H.assertEq(f.OptionalDeps, "AuctionMaster", "OptionalDeps")
    H.assertNil(f.LoadWith, "LoadWith loads nothing for a third-party addon")
    H.assertNil(f.LoadOnDemand, "LoadOnDemand")
    H.assertEq(f.SavedVariables, "EasyFindAuctionMasterDB", "SavedVariables")
end

-- AuctionMaster's own toc lists retail, Mists Classic and Forever.
function tests.toc_interfaceLines_areAuctionMastersClients()
    local f = H.Toc()
    H.assertEq(f.Interface, "120107, 120105, 50504, 16001", "Interface")
end

function tests.easyFindApi_isFoundForTheFieldChecks()
    local api = H.EasyFindApi()
    H.assertTrue(api ~= nil, "EasyFind's Core/API.lua at " .. H.EASYFIND_ROOT .. " (set EASYFIND_ROOT)")
    H.assertTrue(api.minor and api.minor >= 7, "EasyFind's API MINOR holds RegisterPriceSource: " .. tostring(api.minor))
    H.assertEq(api.decorator.text, "function", "a decorator's text")
end

function tests.registers_extensionDecoratorPricesAndSources()
    local w = H.load():login()
    local ext = w:extension()
    H.assertTrue(ext and ext.name == "AuctionMaster" and ext.icon == "Interface\\AddOns\\EasyFind_AuctionMaster\\icon",
        "the extension")
    H.assertEq(type(ext.settings), "function", "its tile opens its settings page")
    local d = w:decorator()
    H.assertTrue(d and d.id == H.KEY and d.slot == "price", "the row decorator, price slot")
    H.assertTrue(w:priceSource() ~= nil, "Notes' price source")
    H.assertEq(type(w.api.itemSources[H.KEY]), "function", "the sources page")
    H.assertEq(#w.am.listeners, 1, "one listener on AuctionMaster's data")
    H.assertEq(table.concat(w.api.bad, "; "), "", "every field one EasyFind knows, of its type")
end

function tests.settingsPage_builds()
    local w = H.load():login()
    local kit = H.Kit()
    w:extension().settings({}, kit)
    local kinds = {}
    for _, c in ipairs(kit.made) do kinds[#kinds + 1] = c.kind end
    H.assertEq(table.concat(kinds, ","), "title,choice", "title and the row price choice")
    H.assertEq(kit.made[2].default, "market", "market value by default")
    H.assertEq(#kit.made[2].choices, 3, "market, lowest, off")
end

-- With another price extension on, EasyFind's pick of whose price the rows
-- show sits on the page too, among the dropdowns.
function tests.settingsPage_carriesThePricePick_whenEasyFindOffersIt()
    local w = H.load():login()
    local kit = H.Kit()
    function kit.RowPriceFrom()
        local control = { kind = "pricepick" }
        function control:SetPoint() end
        kit.made[#kit.made + 1] = control
        return control
    end
    w:extension().settings({}, kit)
    local kinds = {}
    for _, c in ipairs(kit.made) do kinds[#kinds + 1] = c.kind end
    H.assertEq(table.concat(kinds, ","), "title,choice,pricepick")
end

-- Recipe costs need the client's schematics (retail, WoW Forever) and
-- EasyFind's craft slot (MINOR 21): the decorator and its switch come together.
function tests.craftCost_decoratorAndSwitch_whereRecipeRowsCarryIt()
    local w = H.load({ minor = 21, schematics = true }):login()
    H.assertEq(#w.api.decorators, 3, "the price, the craft cost and the @profit list")
    local craft = w.api.decorators[2]
    H.assertTrue(w.api.decorators[3].id == "profit" and w.api.decorators[3].extension == "auctionmaster", "@profit, under the extension")
    H.assertTrue(craft.slot == "craft" and craft.extension == "auctionmaster", "the craft slot, under the extension")
    H.assertEq(table.concat(w.api.bad, "; "), "", "every field one EasyFind knows, of its type")
    local kit = H.Kit()
    w:extension().settings({}, kit)
    H.assertEq(kit.made[#kit.made].label, "Craft cost on recipe rows", "its switch closes the page")
    H.assertEq(#kit.made, 3, "title, the row price choice, the craft cost switch")
end

function tests.craftCost_olderEasyFind_orNoSchematics_noDecoratorNoSwitch()
    for _, opts in ipairs({ { minor = 20, schematics = true }, { minor = 21 } }) do
        local w = H.load(opts):login()
        H.assertEq(#w.api.decorators, 1, "the price alone")
        local kit = H.Kit()
        w:extension().settings({}, kit)
        H.assertEq(#kit.made, 2, "no switch for what the rows cannot show")
    end
end

function tests.noEasyFind_nothingRegistered_noError()
    local w = H.load({ api = false })
    H.assertEq(#w.frames, 1, "the newer EasyFind notice's frame alone")
    w:login(120)
    H.assertEq(#w.printed, 0, "nothing said")
end

function tests.noAuctionMaster_nothingRegistered_nothingSaid()
    local w = H.load({ am = false })
    H.assertEq(#w.frames, 1, "the newer EasyFind notice's frame alone")
    w:login(120)
    H.assertEq(Count(w.api.extensions), 0, "no extension")
    H.assertEq(#w.printed, 0, "a player without AuctionMaster hears nothing")
end

-- Guard.lua stops the files on an EasyFind older than the one it names.
function tests.olderEasyFind_saysToUpdate_registersNothing()
    local w = H.load({ easyfind = "4.2.0" })
    H.assertEq(#w.printed, 0, "nothing before the login")
    H.assertEq(#w.frames, 1, "the guard's wait for the login alone")
    w:login()
    H.assertEq(#w.printed, 1, "one line")
    H.assertEq(w.printed[1], "|cff66ccffEasyFind [AuctionMaster]:|r Needs EasyFind 4.3.0 or later: update EasyFind.")
    H.assertEq(Count(w.api.extensions), 0, "no extension")
    H.assertEq(#w.api.decorators, 0, "no row prices")
    H.assertEq(Count(w.api.priceSources), 0, "no Notes prices")
    H.assertNil(w.ns.Host, "nothing for Crafts.lua to start from")
end

-- EasyFind before 4.0.0 has no API table.
function tests.easyFindWithoutAnApi_saysToUpdate()
    local w = H.load({ api = false, easyfind = "3.4.4" }):login()
    H.assertEq(#w.printed, 1, "one line")
    H.assertTrue(Printed(w, "Needs EasyFind 4.3.0 or later"), "says which EasyFind")
end

-- The EasyFind the suite runs against (in CI also the release Guard.lua
-- names), by its toc's version and its API's MINOR.
function tests.theEasyFindCheckedOut_runsTheExtension()
    local version, api = H.EasyFindVersion(), H.EasyFindApi()
    H.assertTrue(version ~= nil, "EasyFind.toc at " .. H.EASYFIND_ROOT)
    local w = H.load({ easyfind = version, minor = api.minor }):login()
    H.assertEq(#w.printed, 0, "EasyFind " .. version .. ": nothing said")
    H.assertTrue(w:extension() ~= nil, "EasyFind " .. version .. ": registered")
    H.assertEq(#w.api.decorators, 1, "row prices")
    H.assertTrue(w:priceSource() ~= nil, "Notes' prices")
    H.assertEq(table.concat(w.api.bad, "; "), "", "every field one that EasyFind knows, of its type")
end

-- An EasyFind before the sources page (MINOR 11) still gets the prices.
function tests.easyFindWithoutSourcesPage_pricesStillRegister()
    local w = H.load({ minor = 7 }):login()
    H.assertEq(#w.api.decorators, 1, "row prices")
    H.assertTrue(w:priceSource() ~= nil, "Notes' prices")
    H.assertEq(Count(w.api.itemSources), 0, "no sources page to add to")
end

function tests.auctionMasterWithoutItsApi_saysSo_staysOff()
    local w = H.load({ strip = { "GetDataAge" } }):login()
    H.assertTrue(Printed(w, "not available"), "one line in chat")
    H.assertEq(Count(w.api.extensions), 0, "no extension")
    H.assertEq(#w.api.decorators, 0, "no row prices")
end

return H.runSuite("Load", tests)
