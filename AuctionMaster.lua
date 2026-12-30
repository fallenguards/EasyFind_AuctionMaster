-- AuctionMaster's prices in EasyFind: at the right of every item row, on
-- Notes' shopping lists and on an item's sources page. Read through
-- AuctionMaster.API, which only reads; nothing of AuctionMaster's is copied.
local _, ns = ...
local API = EasyFind and EasyFind.API
if ns.tooOld or not (API and API.VERSION == 1) then return end

local L = ns.L
local sformat, floor = string.format, math.floor

local function Print(text)
    print(sformat("|cff66ccff%s:|r %s", L["CHAT_PREFIX"], text))
end

-- Loaded beside AuctionMaster (OptionalDeps), nothing without it.
local IsAddOnLoaded = C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
if not (IsAddOnLoaded and IsAddOnLoaded("AuctionMaster")) then return end
local KEY = "auctionmaster"
local ICON = "Interface\\AddOns\\EasyFind_AuctionMaster\\icon"
local COIN_ICON = "Interface\\Icons\\INV_Misc_Coin_01"
local DEFAULT_ROW_PRICE = "market"

local GetCoinTextureString = C_CurrencyInfo and C_CurrencyInfo.GetCoinTextureString or GetCoinTextureString

-- AuctionMaster's functions, bound at login.
local AM = {}
local NEED = { market = "GetMarketPrice", lowest = "GetLowestPrice", age = "GetDataAge",
               count = "GetAvailableQuantity", listen = "AddDataChangeListener" }

local function DB()
    EasyFindAuctionMasterDB = EasyFindAuctionMasterDB or {}
    return EasyFindAuctionMasterDB
end

local function Bind()
    local host = AuctionMaster and AuctionMaster.API
    if type(host) ~= "table" then return false end
    for k, name in pairs(NEED) do
        if type(host[name]) ~= "function" then return false end
        AM[k] = host[name]
    end
    return true
end

local function Coins(copper)
    if GetCoinTextureString then return GetCoinTextureString(copper) end
    return tostring(copper)
end

-- Recipe rows (Crafts.lua): the row price's kind, market value while it is off.
-- By item string: a bare id prices no equipment.
local function CraftPrice(itemID)
    local kind = DB().rowPrice == "lowest" and "lowest" or "market"
    return AM[kind] and AM[kind]("item:" .. itemID) or nil
end

ns.Host = { KEY = KEY, DB = DB, Coins = Coins, UnitPrice = CraftPrice, MadePrice = CraftPrice,
            Ready = function() return AM.market ~= nil end }

-- How old the item's last scanned price is, nil when unknown.
local function AgeText(item)
    local age = AM.age(item)
    if not age then return nil end
    if age < 60 then return L["AGE_NOW"] end
    if age < 3600 then return sformat(L["AGE_MINUTES_FMT"], floor(age / 60)) end
    if age < 86400 then return sformat(L["AGE_HOURS_FMT"], floor(age / 3600)) end
    local days = floor(age / 86400)
    if days == 1 then return L["AGE_DAY"] end
    return sformat(L["AGE_DAYS_FMT"], days)
end

-- ==== EasyFind's item rows ===================================================

local function RowPriceKind()
    local kind = DB().rowPrice
    if kind == "lowest" or kind == "off" then return kind end
    return DEFAULT_ROW_PRICE
end

-- Seconds after which a price counts as old.
local OLD = 7 * 86400

-- The link when the row has one (gear is priced per item level), else
-- the id: copper, nil when AuctionMaster does not know it; orange when old.
local function RowText(row, link)
    local kind = RowPriceKind()
    if kind == "off" then return nil end
    local item = link or row.itemID
    if not item then return nil end
    local value = AM[kind](item)
    if not value then return nil end
    return value, (AM.age(item) or 0) >= OLD and "warn" or nil
end

-- Why a price is orange, under the row's tooltip.
local function OldLine(row, link, tooltip)
    local item = link or row.itemID
    if RowPriceKind() == "off" or not item or not AM[RowPriceKind()](item) then return end
    if (AM.age(item) or 0) < OLD then return end
    tooltip:AddLine(sformat(L["OLD_PRICE_FMT"], AgeText(item)), 1, 0.82, 0, true)
end

-- ==== Notes' shopping lists ==================================================

local PRICE_KINDS = {
    { key = "market", label = L["PRICE_MARKET"] },
    { key = "lowest", label = L["PRICE_LOWEST"] },
}

-- A lowest price says how old its scan is on the line's hover.
local function ListPrice(kind, itemID, link)
    local item = link or itemID
    if not (item and (kind == "market" or kind == "lowest")) then return nil end
    local value = AM[kind](item)
    if value and kind == "lowest" then return value, AgeText(item) end
    return value
end

-- ==== an item's sources page =================================================

-- The auction house as a place to get the item: how many are listed and
-- from what, then the market value. Nothing when AuctionMaster has neither.
local function SourceRows(itemID)
    local item = "item:" .. itemID
    local rows = {}
    local lowest, count = AM.lowest(item), AM.count(item)
    if lowest and count and count > 0 then
        local age = AgeText(item)
        rows[1] = { name = sformat(L["SOURCE_LISTED_FMT"], count),
                    note = age and sformat(L["SOURCE_FROM_FMT"], Coins(lowest), age) or Coins(lowest) }
    end
    local market = AM.market(item)
    if market then rows[#rows + 1] = { name = sformat(L["SOURCE_MARKET_FMT"], Coins(market)), icon = COIN_ICON } end
    if #rows > 0 then return rows end
    return nil
end

-- ==== registration ===========================================================

local function RefreshAll()
    if ns.Crafts then ns.Crafts.Forget() end
    API.RefreshRowDecorations()
    API.RefreshPrices(KEY)
end

local ROW_CHOICES = {
    { label = L["PRICE_MARKET"], value = "market" },
    { label = L["PRICE_LOWEST"], value = "lowest" },
    { label = L["PRICE_OFF"], value = "off" },
}

local function SetRowPrice(kind)
    if kind == DEFAULT_ROW_PRICE then DB().rowPrice = nil else DB().rowPrice = kind end
    RefreshAll()
end

local function Start()
    API.RegisterExtension({
        id = KEY,
        name = L["EXT_NAME"],
        description = L["EXT_DESC"],
        icon = ICON,
        keywords = { "auction", "auction house", "prices", "market value", "am" },
        settings = function(page, kit)
            local below = kit.Title(page, L["EXT_NAME"], L["SETTINGS_HINT"])
            local choice = kit.Choice(page, L["OPT_ROW_PRICE"], ROW_CHOICES, RowPriceKind, SetRowPrice,
                L["OPT_ROW_PRICE_TIP"], DEFAULT_ROW_PRICE)
            choice:SetPoint("TOPLEFT", below, "BOTTOMLEFT", -8, -8)   -- its label under the title's first letter
            local anchor = choice
            -- Another price extension on: whose price the rows show (EasyFind 5.17.0).
            local pick = kit.RowPriceFrom and kit.RowPriceFrom(page)
            if pick then
                pick:SetPoint("TOPLEFT", choice, "BOTTOMLEFT", 0, -4)
                anchor = pick
            end
            -- Only where recipe rows carry a cost.
            if ns.Crafts and ns.Crafts.Available() then
                local craft = kit.Checkbox(page, L["OPT_CRAFT"],
                    function() return DB().craftCost ~= false end,
                    function(on)
                        if on then DB().craftCost = nil else DB().craftCost = false end
                        RefreshAll()
                    end)
                craft:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -4)
            end
        end,
        resetSettings = function()
            local db = DB()
            db.rowPrice, db.craftCost = nil, nil
            RefreshAll()
        end,
    })
    API.RegisterRowDecorator({ id = KEY, slot = "price", label = L["DECOR_LABEL"], text = RowText, tooltip = OldLine })
    if ns.Crafts then ns.Crafts.Start() end
    API.RegisterPriceSource(KEY, { label = L["EXT_NAME"], sources = PRICE_KINDS, price = ListPrice })
    if API.RegisterItemSources then API.RegisterItemSources(KEY, SourceRows) end
    -- Told once per finished scan or search, never per auction.
    AM.listen(RefreshAll)
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function(self)
    self:UnregisterEvent("PLAYER_LOGIN")
    if not Bind() then return Print(L["NOT_READY"]) end
    Start()
end)
