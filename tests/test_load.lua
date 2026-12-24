-- The addon loaded offline: with EasyFind and AuctionMaster, without
-- either, on an older EasyFind, and beside an AuctionMaster without its API.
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
    H.assertTrue(api.minor and api.minor >= 11, "EasyFind's API MINOR holds RegisterItemSources: " .. tostring(api.minor))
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
    H.assertEq(table.concat(kinds, ","), "title,choice,checkbox", "title, the row price choice, the craft cost switch")
    H.assertEq(kit.made[2].default, "market", "market value by default")
    H.assertEq(#kit.made[2].choices, 3, "market, lowest, off")
end

function tests.noEasyFind_nothingRegistered_noError()
    local w = H.load({ api = false })
    H.assertEq(#w.frames, 0, "no frames")
    H.assertEq(#w.printed, 0, "nothing said")
end

function tests.noAuctionMaster_nothingRegistered_nothingSaid()
    local w = H.load({ am = false })
    H.assertEq(#w.frames, 0, "no frames")
    H.assertEq(Count(w.api.extensions), 0, "no extension")
    H.assertEq(#w.printed, 0, "a player without AuctionMaster hears nothing")
end

function tests.olderEasyFind_saysToUpdate_registersNothing()
    local w = H.load({ minor = 6 }):login()
    H.assertEq(Count(w.api.extensions), 0, "no extension")
    H.assertTrue(Printed(w, "newer EasyFind"), "says EasyFind needs an update")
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
