local _, ns = ...

-- Every string the player sees. Other locales override keys in files of
-- their own; a missing key falls back to this one.
local L = setmetatable({}, { __index = function(t, k) return k end })
ns.L = L

L["EXT_NAME"] = "AuctionMaster"
L["CHAT_PREFIX"] = "EasyFind [AuctionMaster]"
L["EXT_DESC"] = "AuctionMaster's prices on EasyFind's item rows."
L["DECOR_LABEL"] = "AuctionMaster price"
L["OLD_PRICE_FMT"] = "This AuctionMaster price is old: %s."
L["SETTINGS_HINT"] = "Prices from AuctionMaster's scans, on item rows, Notes' shopping lists and an item's sources."

L["OPT_ROW_PRICE"] = "Price on item rows"
L["OPT_ROW_PRICE_TIP"] = "Market value moves slowly over many scans; the lowest price is the last scan's cheapest buyout."
L["PRICE_MARKET"] = "Market value"
L["PRICE_LOWEST"] = "Lowest price"
L["PRICE_OFF"] = "Off"

L["SOURCE_LISTED_FMT"] = "%d in the auction house"
L["SOURCE_FROM_FMT"] = "From %s, %s"
L["SOURCE_MARKET_FMT"] = "Market value %s"
L["AGE_NOW"] = "seen just now"
L["AGE_MINUTES_FMT"] = "seen %d min ago"
L["AGE_HOURS_FMT"] = "seen %d h ago"
L["AGE_DAY"] = "seen 1 day ago"
L["AGE_DAYS_FMT"] = "seen %d days ago"

L["NEEDS_EASYFIND_FMT"] = "Needs EasyFind %s or later: update EasyFind."
L["NEWER_EASYFIND_FMT"] = "Update EasyFind to %s or later for the newest features of %s."
L["NOT_READY"] = "AuctionMaster's prices are not available. Update AuctionMaster."

L["OPT_CRAFT"] = "Craft cost on recipe rows"
L["CRAFT_MATS_FMT"] = "Mats %s"
L["CRAFT_PROFIT_FMT"] = "Mats %s, profit %s"
L["PROFIT_LABEL"] = "Profitable crafts"
L["CRAFT_LOSS_FMT"] = "Mats %s, loss %s"
L["CRAFT_PARTIAL_FMT"] = "Mats %s, %d without a price"
L["CRAFT_TOOLTIP_TITLE"] = "AuctionMaster: one craft"
L["CRAFT_PART_FMT"] = "%d x %s"
L["CRAFT_NO_PRICE"] = "no price"
L["CRAFT_SELLS"] = "Sells for, after the 5% cut"
L["CRAFT_SELLS_MANY_FMT"] = "%d made sell for, after the 5%% cut"
L["CRAFT_UNKNOWN_ITEM"] = "an item"
