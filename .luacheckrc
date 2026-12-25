std = "lua51"
max_line_length = false
exclude_files = { "dev/" }

globals = {
    "EasyFindAuctionMasterDB",
    "EasyFindNewerNeeded",
}

read_globals = {
    "EasyFind", "AuctionMaster",
    "C_AddOns", "IsAddOnLoaded", "GetAddOnMetadata", "IsLoggedIn", "C_CurrencyInfo", "GetCoinTextureString", "CreateFrame",
    "C_TradeSkillUI", "C_Timer", "GetTime", "C_Item", "wipe",
}

-- WoW callbacks have fixed signatures; unused args are normal.
unused_args = false

-- The tests run on the lua in PATH (5.4).
files["tests"] = { std = "max" }
