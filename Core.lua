FlipForge = FlipForge or {}

---------------------------------------------------------------------------
-- Default config
---------------------------------------------------------------------------
local MAX_HISTORY = 50

local defaultConfig = {
    ahCut                = 0.05,
    expectedCommonCount  = 1.0,
    throttleSeconds      = 0.35,
    scanMode             = "first_page",
    maxPagesPerItem      = 8,
    minPagesBeforeStop   = 2,
    stalePagesToStop     = 2,
    maxAuctionsToInspect = 300,
    cacheTTL             = 1800,
}

local defaults = {
    config         = {},
    priceOverrides = {},
    priceCache     = {},
    priceCacheTime = nil,
    history        = {},
    flipPrices     = {},
    flipScanTime   = nil,
}

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------
function FlipForge:GetEffectivePrices(prices)
    local out = {}
    if prices then for id, p in pairs(prices) do out[id] = p end end
    local DB = FlipForgeDB or {}
    if DB.priceOverrides then for id, p in pairs(DB.priceOverrides) do out[id] = p end end
    return out
end

function FlipForge:IsOverridden(itemID)
    local DB = FlipForgeDB or {}
    return DB.priceOverrides and DB.priceOverrides[itemID] ~= nil
end

---------------------------------------------------------------------------
-- EV / Profit calculation (prospecting)
---------------------------------------------------------------------------
function FlipForge:ComputeEVForOre(oreID, prices)
    local t = self.ProspectData[oreID]
    if not t then return nil end
    local DB = FlipForgeDB or {}

    local oreUnit = prices[oreID]
    if not oreUnit then return { ok = false, reason = "No ore price" } end

    local costPerProspect = 5 * oreUnit
    local expectedCommon = DB.config and DB.config.expectedCommonCount or 1.0

    local commonValue = 0
    for gemID, p in pairs(t.common) do
        local gp = prices[gemID]
        if gp then commonValue = commonValue + (p * gp) end
    end
    commonValue = commonValue * expectedCommon

    local rareValue = 0
    for gemID, p in pairs(t.rare) do
        local gp = prices[gemID]
        if gp then rareValue = rareValue + (p * gp) end
    end

    local evGross = commonValue + rareValue
    local ahCut = DB.config and DB.config.ahCut or 0.05
    local evNet = evGross * (1.0 - ahCut)
    local profit = evNet - costPerProspect
    local profitPct = costPerProspect > 0 and (profit / costPerProspect * 100) or 0

    return {
        ok = true,
        cost = costPerProspect,
        evGross = evGross,
        evNet = evNet,
        profit = profit,
        profitPct = profitPct,
    }
end

---------------------------------------------------------------------------
-- Scanner callbacks
---------------------------------------------------------------------------
function FlipForge:OnScanProgress(done, total)
    self.UI:UpdateProgress(done, total)
end

function FlipForge:OnScanComplete()
    local scanner = self.Scanner
    local scanType = scanner.scanType

    if scanType == "prospect_single" then
        local oreID = scanner.scanOreID
        local f = self.UI.frame
        local merged = f and f.lastProspectPrices or {}
        for id, p in pairs(scanner.prices) do merged[id] = p end
        self:SaveProspectCache(merged, scanner.scannedItemIDs, false)
        self:RecordHistory(scanner.prices, scanner.scannedItemIDs)
        if f then
            f.lastProspectPrices = merged
            f.lastOnlyOreID = oreID
            f.prospectButtons.detailBtn:Enable()
            f.prospectButtons.editBtn:Enable()
        end
        self.UI:ShowScanComplete()
        self.UI:ShowProspectResults(merged, oreID)

    elseif scanType == "prospect_all" then
        self:SaveProspectCache(scanner.prices, scanner.scannedItemIDs, true)
        self:RecordHistory(scanner.prices, scanner.scannedItemIDs)
        local f = self.UI.frame
        if f then
            f.lastProspectPrices = scanner.prices
            f.lastOnlyOreID = nil
            f.prospectButtons.detailBtn:Enable()
            f.prospectButtons.editBtn:Enable()
        end
        self.UI:ShowScanComplete()
        self.UI:ShowProspectResults(scanner.prices, nil)

    elseif scanType == "flip_pair" or scanType == "flip_category" or scanType == "flip_all" then
        scanner:DetectFlipOpportunities()
        self.UI:UpdateFlipResults()
        self.UI:ShowScanComplete()
        self:RecordHistory(scanner.prices, scanner.scannedItemIDs)
        self:SaveFlipPrices()

    elseif scanType == "all" then
        scanner:DetectFlipOpportunities()
        self:SaveProspectCache(scanner.prices, scanner.scannedItemIDs, true)
        self:RecordHistory(scanner.prices, scanner.scannedItemIDs)
        self:SaveFlipPrices()
        local f = self.UI.frame
        if f then
            f.lastProspectPrices = scanner.prices
            f.lastOnlyOreID = nil
            f.prospectButtons.detailBtn:Enable()
            f.prospectButtons.editBtn:Enable()
        end
        self.UI:UpdateFlipResults()
        self.UI:ShowScanComplete()
        self.UI:ShowProspectResults(scanner.prices, nil)
    end

    self.UI:RefreshFooter()
    print("|cff33ee55FlipForge:|r Scan complete.")
end

function FlipForge:OnScanAborted()
    self.UI:ShowAborted()
end

function FlipForge:OnBuyComplete(count, catIdx, pairIdx)
    self.UI:SetBuying(false)
    if count > 0 then
        local cat  = catIdx and self.FlipCategories[catIdx]
        local pair = cat and cat.pairs[pairIdx]
        local label = pair and pair.name or "?"
        print(string.format("|cff33ee55FlipForge:|r Bought %d %s auction(s).", count, label))
        self.UI.frame.footer:SetText("Bought " .. count .. " auction(s). Re-scan for updated prices.")
    else
        self.UI.frame.footer:SetText("No underpriced auctions found.")
    end
end

---------------------------------------------------------------------------
-- Price history
---------------------------------------------------------------------------
function FlipForge:RecordHistory(prices, scannedIDs)
    if not prices or not scannedIDs then return end
    local DB = FlipForgeDB
    if not DB then return end
    DB.history = DB.history or {}
    local now = time()
    for _, id in ipairs(scannedIDs) do
        if not self:IsOverridden(id) then
            local price = prices[id]
            if price and price ~= false then
                local h = DB.history[id] or {}
                table.insert(h, { t = now, p = price })
                while #h > MAX_HISTORY do table.remove(h, 1) end
                DB.history[id] = h
            end
        end
    end
end

---------------------------------------------------------------------------
-- Prospect price cache
---------------------------------------------------------------------------
function FlipForge:SaveProspectCache(prices, scannedIDs, wipe)
    local DB = FlipForgeDB
    if not DB then return end
    if wipe then
        DB.priceCache = {}
    else
        DB.priceCache = DB.priceCache or {}
    end
    for id, price in pairs(prices) do
        DB.priceCache[id] = price
    end
    if scannedIDs then
        for _, id in ipairs(scannedIDs) do
            if DB.priceCache[id] == nil then DB.priceCache[id] = false end
        end
    end
    DB.priceCacheTime = time()
end

function FlipForge:SaveFlipPrices()
    local DB = FlipForgeDB
    if not DB then return end
    DB.flipPrices = DB.flipPrices or {}
    DB.flipScanTime = time()
    local scanner = self.Scanner
    for _, cat in ipairs(self.FlipCategories) do
        for _, pair in ipairs(cat.pairs) do
            local sp = scanner:GetPrice(pair.small.id)
            local bp = scanner:GetPrice(pair.big.id)
            if sp then DB.flipPrices[pair.small.id] = sp end
            if bp then DB.flipPrices[pair.big.id]   = bp end
        end
    end
end

---------------------------------------------------------------------------
-- Pre-warm item cache
---------------------------------------------------------------------------
local function PreWarmItemCache()
    for _, id in ipairs(FlipForge:GetAllItemIDs()) do
        GetItemInfo(id)
    end
end

---------------------------------------------------------------------------
-- Migration from old addons
---------------------------------------------------------------------------
local function MigrateFromOldAddons()
    local DB = FlipForgeDB
    local migrated = 0

    -- Migrate from ProspectingROI
    if ProspectingROI_DB then
        local old = ProspectingROI_DB

        if old.priceHistory then
            DB.history = DB.history or {}
            local count = 0
            for id, entries in pairs(old.priceHistory) do
                if type(entries) == "table" then
                    DB.history[id] = DB.history[id] or {}
                    for _, entry in ipairs(entries) do
                        table.insert(DB.history[id], entry)
                    end
                    count = count + 1
                end
            end
            migrated = migrated + count
            print(string.format("|cff33ee55FlipForge:|r Migrated %d item(s) from ProspectingROI history.", count))
        end

        if old.priceOverrides then
            DB.priceOverrides = DB.priceOverrides or {}
            for id, p in pairs(old.priceOverrides) do
                DB.priceOverrides[id] = p
            end
        end

        if old.config then
            for k, v in pairs(old.config) do
                if defaultConfig[k] ~= nil and DB.config[k] == defaultConfig[k] then
                    DB.config[k] = v
                end
            end
        end

        if old.priceCache then
            DB.priceCache = DB.priceCache or {}
            for id, p in pairs(old.priceCache) do
                if DB.priceCache[id] == nil then DB.priceCache[id] = p end
            end
            DB.priceCacheTime = old.priceCacheTime or DB.priceCacheTime
        end
    end

    -- Migrate from EssenceFlip
    if EssenceFlipDB then
        local old = EssenceFlipDB

        if old.history then
            DB.history = DB.history or {}
            local count = 0
            for id, entries in pairs(old.history) do
                if type(entries) == "table" then
                    DB.history[id] = DB.history[id] or {}
                    for _, entry in ipairs(entries) do
                        table.insert(DB.history[id], entry)
                    end
                    count = count + 1
                end
            end
            migrated = migrated + count
            print(string.format("|cff33ee55FlipForge:|r Migrated %d item(s) from EssenceFlip history.", count))
        end

        if old.prices then
            DB.flipPrices = DB.flipPrices or {}
            for id, p in pairs(old.prices) do
                if DB.flipPrices[id] == nil then DB.flipPrices[id] = p end
            end
            DB.flipScanTime = old.scanTime or DB.flipScanTime
        end
    end

    -- Deduplicate and cap history entries
    if DB.history then
        for id, entries in pairs(DB.history) do
            -- Sort by timestamp
            table.sort(entries, function(a, b) return a.t < b.t end)
            -- Deduplicate (same timestamp + price)
            local seen = {}
            local deduped = {}
            for _, e in ipairs(entries) do
                local key = e.t .. ":" .. math.floor(e.p + 0.5)
                if not seen[key] then
                    seen[key] = true
                    table.insert(deduped, e)
                end
            end
            while #deduped > MAX_HISTORY do table.remove(deduped, 1) end
            DB.history[id] = deduped
        end
    end

    if migrated > 0 then
        DB._migrated = true
        print("|cff33ee55FlipForge:|r Migration complete. You can now disable ProspectingROI and EssenceFlip.")
    end
end

---------------------------------------------------------------------------
-- Event frame
---------------------------------------------------------------------------
local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("PLAYER_LOGIN")
eventFrame:RegisterEvent("AUCTION_HOUSE_SHOW")
eventFrame:RegisterEvent("AUCTION_HOUSE_CLOSED")

eventFrame:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGIN" then
        -- Initialize saved variables
        if not FlipForgeDB then FlipForgeDB = {} end
        local DB = FlipForgeDB
        for k, v in pairs(defaults) do
            if DB[k] == nil then
                if type(v) == "table" then
                    DB[k] = {}
                else
                    DB[k] = v
                end
            end
        end
        DB.config = DB.config or {}
        for k, v in pairs(defaultConfig) do
            if DB.config[k] == nil then DB.config[k] = v end
        end

        -- Validate scan mode
        local mode = DB.config.scanMode
        if mode ~= "first_page" and mode ~= "early_stop" and mode ~= "full_scan" then
            DB.config.scanMode = "first_page"
        end

        -- Migrate from old addons (only on first run or if not yet migrated)
        if not DB._migrated then
            if ProspectingROI_DB or EssenceFlipDB then
                MigrateFromOldAddons()
            end
        end

        PreWarmItemCache()

    elseif event == "AUCTION_HOUSE_SHOW" then
        FlipForge.UI:Show()
        C_Timer.After(0.2, function()
            if GetAuctionSort and SortAuctionItems then
                local sortType, sortReversed = GetAuctionSort("list", 1)
                if sortType ~= "unitprice" then
                    SortAuctionItems("list", "unitprice")
                    sortType, sortReversed = GetAuctionSort("list", 1)
                end
                if sortType == "unitprice" and sortReversed then
                    SortAuctionItems("list", "unitprice")
                end
            end
        end)

    elseif event == "AUCTION_HOUSE_CLOSED" then
        FlipForge.UI:Hide()
    end
end)

---------------------------------------------------------------------------
-- Slash commands
---------------------------------------------------------------------------
SLASH_FLIPFORGE1 = "/ff"
SLASH_FLIPFORGE2 = "/flipforge"
SlashCmdList["FLIPFORGE"] = function(msg)
    msg = (msg or ""):lower()
    local cmd, arg = msg:match("^(%S+)%s*(.-)$")

    if msg == "config" then
        local DB = FlipForgeDB or {}
        local cfg = DB.config or {}
        print("|cff33ee55FlipForge|r config:")
        print(string.format("  Mode: |cffffff00%s|r", cfg.scanMode or "first_page"))
        print(string.format("  AH cut: |cffffff00%.0f%%|r", (cfg.ahCut or 0.05) * 100))
        print(string.format("  Expected common/prospect: |cffffff00%.2f|r", cfg.expectedCommonCount or 1.0))
        print("  /ff mode first_page|early_stop|full_scan")
        print("  /ff resetprices  -- clear all price overrides")
        print("  /ff prospect     -- open auto-prospect window")
        print("  /ff copy         -- export all data for analysis")

    elseif cmd == "mode" then
        if arg == "first_page" or arg == "early_stop" or arg == "full_scan" then
            FlipForgeDB.config.scanMode = arg
            print("|cff33ee55FlipForge|r: mode -> |cffffff00" .. arg .. "|r")
            FlipForge.UI:RefreshFooter()
        else
            print("Usage: /ff mode first_page|early_stop|full_scan")
        end

    elseif msg == "resetprices" then
        FlipForgeDB.priceOverrides = {}
        print("|cff33ee55FlipForge|r: all price overrides cleared.")
        FlipForge.UI:RefreshFooter()
        local f = FlipForge.UI.frame
        if f and f.lastProspectPrices then
            if f.prospectViewMode == "details" then
                FlipForge.UI:ShowProspectDetails(f.selectedOre)
            else
                FlipForge.UI:ShowProspectResults(f.lastProspectPrices, f.lastOnlyOreID)
            end
        end

    elseif msg == "prospect" or msg == "auto" then
        if FlipForge.UI.autoFrame then
            if FlipForge.UI.autoFrame:IsShown() then
                FlipForge.UI.autoFrame:Hide()
            else
                FlipForge.UI.autoFrame:Show()
            end
        end

    elseif msg == "scan" then
        if AuctionFrame and AuctionFrame:IsShown() then
            FlipForge.Scanner:StartAll()
        else
            print("|cffff5555FlipForge:|r Open the Auction House first.")
        end

    elseif msg == "copy" or msg == "export" then
        FlipForge.UI:ShowCopyFrame()

    else
        FlipForge.UI:Toggle()
    end
end

print("|cff33ee55FlipForge|r loaded. Use |cffffd700/ff|r to toggle.")
