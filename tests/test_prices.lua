-- Prices on item rows, on Notes' shopping lists and on the sources page,
-- and what a finished scan repaints.
local H = require("Harness")
local tests = {}

-- ==== item rows =============================================================

function tests.row_showsMarketValue_byDefault()
    local w = H.load():login()
    H.assertEq(w:decorator().text({ itemID = 2589 }, "item:2589"), 120, "market value")
end

function tests.row_lowestPrice_whenChosen()
    local w = H.load({ saved = { rowPrice = "lowest" } }):login()
    H.assertEq(w:decorator().text({ itemID = 2589 }, "item:2589"), 99, "lowest price")
end

function tests.row_off_showsNothing()
    local w = H.load({ saved = { rowPrice = "off" } }):login()
    H.assertNil(w:decorator().text({ itemID = 2589 }, "item:2589"), "no price")
end

-- Gear is priced per item level: the bag row's own link, not its id.
function tests.row_gear_pricedByItsLink()
    local w = H.load():login()
    H.assertEq(w:decorator().text({ itemID = H.GEAR }, H.GEAR_LINK), 5000, "the bag item's level")
end

function tests.row_withoutLink_usesItsId()
    local w = H.load():login()
    H.assertEq(w:decorator().text({ itemID = 2592 }), 300, "by id")
    H.assertNil(w:decorator().text({ name = "Not an item" }), "a row without an item")
end

-- A price from a scan a week or more back stands out, and says why.
function tests.row_oldPrice_isOrange_andSaysHowOld()
    local data = H.AmData()
    local w = H.load({ amData = data }):login()
    local d = w:decorator()
    local lines = {}
    local tt = { AddLine = function(_, text) lines[#lines + 1] = text end }
    local _, state = d.text({ itemID = 2589 }, "item:2589")
    H.assertNil(state, "two hours old: as ever")
    d.tooltip({ itemID = 2589 }, "item:2589", tt)
    H.assertEq(#lines, 0)
    data.age[2589] = 9 * 86400
    local value, old = d.text({ itemID = 2589 }, "item:2589")
    H.assertEq(value, 120)
    H.assertEq(old, "warn")
    d.tooltip({ itemID = 2589 }, "item:2589", tt)
    H.assertEq(lines[1], "This AuctionMaster price is old: seen 9 days ago.")
    d.tooltip({ itemID = 999 }, "item:999", tt)
    H.assertEq(#lines, 1, "no price: no line")
end

function tests.row_unknownItem_showsNothing()
    local w = H.load():login()
    H.assertNil(w:decorator().text({ itemID = 999 }, "item:999"), "never a made-up price")
end

-- ==== settings ==============================================================

function tests.choice_storesOnlyWhatDiffersFromTheDefault()
    local w = H.load():login()
    local kit = H.Kit()
    w:extension().settings({}, kit)
    local choice = kit.made[2]
    H.assertEq(choice.get(), "market", "default")
    choice.set("lowest")
    H.assertEq(w:db().rowPrice, "lowest", "stored")
    H.assertEq(w.api.decorRefreshes, 1, "the shown rows repaint")
    choice.set("market")
    H.assertNil(w:db().rowPrice, "the default saves nothing")
end

function tests.resetToDefault_putsThePagesSettingsBack()
    local w = H.load({ saved = { rowPrice = "lowest", craftCost = false } }):login()
    local kit = H.Kit()
    w:extension().settings({}, kit)
    local before = w.api.decorRefreshes or 0
    w:extension().resetSettings()
    H.assertEq(kit.made[2].get(), "market", "the row price")
    H.assertNil(w:db().rowPrice)
    H.assertNil(w:db().craftCost, "craft cost on again")
    H.assertTrue((w.api.decorRefreshes or 0) > before, "the shown rows repaint")
end

function tests.savedJunk_fallsBackToMarket()
    local w = H.load({ saved = { rowPrice = 42 } }):login()
    H.assertEq(w:decorator().text({ itemID = 2589 }, "item:2589"), 120, "market value")
end

-- ==== Notes' shopping lists =================================================

function tests.listPrice_marketAndLowest()
    local w = H.load():login()
    local src = w:priceSource()
    H.assertEq(src.sources[1].key, "market", "market value first")
    H.assertEq(src.price("market", 2589, nil), 120, "market")
    local value, note = src.price("lowest", 2589, nil)
    H.assertEq(value, 99, "lowest")
    H.assertEq(note, "seen 2 h ago", "how old the scan is")
    H.assertNil(src.price("market", 999, nil), "unknown")
    H.assertNil(src.price("vendor", 2589, nil), "a kind it does not offer")
end

function tests.listPrice_gearByLink()
    local w = H.load():login()
    local value, note = w:priceSource().price("lowest", H.GEAR, H.GEAR_LINK)
    H.assertEq(value, 4800, "the line's link")
    H.assertEq(note, "seen just now", "fresh")
end

-- ==== the sources page ======================================================

function tests.sources_listedCountLowestAndMarket()
    local w = H.load():login()
    local rows = w:sources(2589)
    H.assertEq(#rows, 2, "listed, then market")
    H.assertEq(rows[1].name, "40 in the auction house", "how many")
    H.assertEq(rows[1].note, "From 99c, seen 2 h ago", "from what, how old")
    H.assertEq(rows[2].name, "Market value 120c", "market value")
end

-- EasyFind wears the extension's gavel on each; the market row adds a coin.
function tests.sources_marketRowCarriesACoin()
    local w = H.load():login()
    local rows = w:sources(2589)
    H.assertNil(rows[1].icon, "the listing: the gavel alone")
    H.assertEq(rows[2].icon, "Interface\\Icons\\INV_Misc_Coin_01", "a coin at the right")
end

function tests.sources_marketOnly_whenNotInTheLastScan()
    local w = H.load():login()
    local rows = w:sources(2592)
    H.assertEq(#rows, 1, "one row")
    H.assertEq(rows[1].name, "Market value 300c", "market value")
end

-- The page passes the id: gear takes its base item level ("item:<id>").
function tests.sources_gear_byItemString()
    local w = H.load():login()
    local rows = w:sources(H.GEAR)
    H.assertEq(rows[1].name, "Market value 4000c", "the base level's market value")
end

function tests.sources_unknownItem_noSection()
    local w = H.load():login()
    H.assertNil(w:sources(999), "nothing")
end

function tests.age_wording()
    local w = H.load():login()
    local cases = { { 30, "seen just now" }, { 600, "seen 10 min ago" }, { 7200, "seen 2 h ago" },
                    { 90000, "seen 1 day ago" }, { 300000, "seen 3 days ago" } }
    for _, c in ipairs(cases) do
        w.am.age[2589] = c[1]
        local _, note = w:priceSource().price("lowest", 2589, nil)
        H.assertEq(note, c[2], tostring(c[1]) .. " s")
    end
end

-- ==== recipe rows ===========================================================

-- What a recipe makes and takes, by item string: AuctionMaster prices
-- equipment per item level and answers nil to its bare id.
function tests.craftPrices_equipmentByItsItemString()
    local w = H.load():login()
    local Host = w.ns.Host
    H.assertEq(Host.MadePrice(H.GEAR), 4000, "crafted gear has its market value")
    H.assertEq(Host.UnitPrice(2589), 120, "a reagent")
    w:db().rowPrice = "lowest"
    H.assertEq(Host.UnitPrice(2589), 99, "the lowest price when the rows show it")
    H.assertNil(Host.MadePrice(424242), "an item AuctionMaster does not know")
end

-- ==== a finished scan =======================================================

-- One repaint per scan: shown rows and Notes' lists, never a row rebuild.
function tests.scan_repaintsRowsAndLists_once()
    local w = H.load():login()
    w:scanned()
    H.assertEq(w.api.decorRefreshes, 1, "rows repainted")
    H.assertEq(w.api.priceRefreshes, 1, "lists repriced")
    H.assertEq(w.api.providerRefreshes, 0, "no provider rebuilt")
end

return H.runSuite("Prices", tests)
