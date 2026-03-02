FlipForge = FlipForge or {}

local Scanner = {
    queue            = {},
    active           = nil,
    scanning         = false,
    expectingResults = false,
    prices           = {},
    listings         = {},
    freshIDs         = {},
    totalItems       = 0,
    scannedItems     = 0,
    lastQueryTime    = 0,
    queryTimer       = nil,
    retryCount       = 0,
    -- Scan context
    scanType         = nil,
    scanOreID        = nil,
    scanCatIdx       = nil,
    scannedItemIDs   = {},
    -- Flip opportunities
    opportunities    = {},
    -- Buy engine
    buying           = false,
    buyTarget        = nil,
    buyCallback      = nil,
    buyCount         = 0,
}
FlipForge.Scanner = Scanner

local QUERY_TIMEOUT_SEC = 6
local MAX_QUERY_RETRIES = 3
local MAX_PRICE_SAMPLES = 10

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------
local function SetupAHSort()
    if not (GetAuctionSort and SortAuctionItems) then return end
    local sortType, sortReversed = GetAuctionSort("list", 1)
    if sortType ~= "unitprice" then
        SortAuctionItems("list", "unitprice")
        sortType, sortReversed = GetAuctionSort("list", 1)
    end
    if sortType == "unitprice" and sortReversed then
        SortAuctionItems("list", "unitprice")
    end
end

local function EnsureItemName(itemID)
    local name = GetItemInfo(itemID)
    if name then return name end
    if GameTooltip then
        GameTooltip:SetOwner(UIParent, "ANCHOR_NONE")
        GameTooltip:SetHyperlink("item:" .. itemID)
        GameTooltip:Hide()
    end
    return GetItemInfo(itemID)
end
FlipForge.EnsureItemName = EnsureItemName

---------------------------------------------------------------------------
-- External addon price sources (Auctionator / TSM)
---------------------------------------------------------------------------
function Scanner:TryExternalPrices(itemIDs)
    local prices = {}
    local source = nil
    local ADDON_NAME = "FlipForge"

    if Auctionator and Auctionator.API and Auctionator.API.v1
       and Auctionator.API.v1.GetAuctionPriceByItemID then
        local ok = pcall(function()
            for _, id in ipairs(itemIDs) do
                local p = Auctionator.API.v1.GetAuctionPriceByItemID(ADDON_NAME, id)
                if p and p > 0 then prices[id] = p end
            end
        end)
        if ok and next(prices) then source = "Auctionator" end
    end

    if not source and TSM_API and TSM_API.GetCustomPriceValue then
        local ok = pcall(function()
            for _, id in ipairs(itemIDs) do
                local p = TSM_API.GetCustomPriceValue("DBMarket", "i:" .. id)
                if p and p > 0 then prices[id] = p end
            end
        end)
        if ok and next(prices) then source = "TSM" end
    end

    return prices, source
end

---------------------------------------------------------------------------
-- Queue building
---------------------------------------------------------------------------
local function ResetScanState(self)
    self.queue = {}
    self.freshIDs = {}
    self.scannedItems = 0
    self.active = nil
    self.expectingResults = false
    self.lastQueryTime = 0
    self.retryCount = 0
    self.scannedItemIDs = {}
    if self.queryTimer then self.queryTimer:Cancel(); self.queryTimer = nil end
end

local function EnqueueItems(self, items)
    self.totalItems = #items
    for _, item in ipairs(items) do
        table.insert(self.queue, {
            itemID = item.itemID,
            name   = item.name,
            page   = 0,
            pagesScanned = 0,
            stalePages   = 0,
            auctionsSeen = 0,
            _totalPrice  = 0,
            _totalCount  = 0,
        })
        table.insert(self.scannedItemIDs, item.itemID)
    end
end

local function BuildItemEntry(itemID, name)
    return { itemID = itemID, name = name or EnsureItemName(itemID) or ("item:" .. itemID) }
end

function Scanner:BuildQueueProspectSingle(oreID)
    ResetScanState(self)
    self.scanType = "prospect_single"
    self.scanOreID = oreID
    self.scanCatIdx = nil
    self.prices = {}
    self.listings = {}

    local ids = FlipForge:GetProspectItemsForOre(oreID)
    local items = {}
    local DB = FlipForgeDB or {}
    local overrides = DB.priceOverrides or {}
    local cacheTTL = DB.config and DB.config.cacheTTL or 0
    local cacheAge = DB.priceCacheTime and (time() - DB.priceCacheTime) or 999999
    local cache = DB.priceCache or {}

    for _, id in ipairs(ids) do
        if overrides[id] then
            if cache[id] then self.prices[id] = cache[id] end
        elseif cacheTTL > 0 and cacheAge < cacheTTL and cache[id] ~= nil then
            if cache[id] then self.prices[id] = cache[id] end
        else
            local t = FlipForge.ProspectData[id]
            local name = t and t.name or EnsureItemName(id) or ("item:" .. id)
            table.insert(items, BuildItemEntry(id, name))
        end
    end
    EnqueueItems(self, items)
end

function Scanner:BuildQueueProspectAll()
    ResetScanState(self)
    self.scanType = "prospect_all"
    self.scanOreID = nil
    self.scanCatIdx = nil
    self.prices = {}
    self.listings = {}

    local DB = FlipForgeDB or {}
    local overrides = DB.priceOverrides or {}

    local idSet = {}
    for oreID, t in pairs(FlipForge.ProspectData) do
        idSet[oreID] = true
        for gemID in pairs(t.common) do idSet[gemID] = true end
        for gemID in pairs(t.rare)   do idSet[gemID] = true end
    end

    local ids = {}
    for id in pairs(idSet) do table.insert(ids, id) end
    table.sort(ids)

    local items = {}
    for _, id in ipairs(ids) do
        if overrides[id] then
            local cache = DB.priceCache or {}
            if cache[id] then self.prices[id] = cache[id] end
        else
            local t = FlipForge.ProspectData[id]
            local name = t and t.name or EnsureItemName(id) or ("item:" .. id)
            table.insert(items, BuildItemEntry(id, name))
        end
    end
    EnqueueItems(self, items)
end

function Scanner:BuildQueueFlipPair(pair, catIdx)
    ResetScanState(self)
    self.scanType = "flip_pair"
    self.scanOreID = nil
    self.scanCatIdx = catIdx
    EnqueueItems(self, {
        BuildItemEntry(pair.small.id, pair.small.name),
        BuildItemEntry(pair.big.id, pair.big.name),
    })
end

function Scanner:BuildQueueFlipCategory(catIdx)
    ResetScanState(self)
    self.scanType = "flip_category"
    self.scanOreID = nil
    self.scanCatIdx = catIdx

    local cat = FlipForge.FlipCategories[catIdx]
    if not cat then return end
    local items = {}
    for _, pair in ipairs(cat.pairs) do
        table.insert(items, BuildItemEntry(pair.small.id, pair.small.name))
        table.insert(items, BuildItemEntry(pair.big.id, pair.big.name))
    end
    EnqueueItems(self, items)
end

function Scanner:BuildQueueFlipAll()
    ResetScanState(self)
    self.scanType = "flip_all"
    self.scanOreID = nil
    self.scanCatIdx = nil

    local items = {}
    for _, cat in ipairs(FlipForge.FlipCategories) do
        for _, pair in ipairs(cat.pairs) do
            table.insert(items, BuildItemEntry(pair.small.id, pair.small.name))
            table.insert(items, BuildItemEntry(pair.big.id, pair.big.name))
        end
    end
    EnqueueItems(self, items)
end

function Scanner:BuildQueueAll()
    ResetScanState(self)
    self.scanType = "all"
    self.scanOreID = nil
    self.scanCatIdx = nil
    self.prices = {}
    self.listings = {}

    local items = {}
    local DB = FlipForgeDB or {}
    local overrides = DB.priceOverrides or {}

    local idSet = {}
    for oreID, t in pairs(FlipForge.ProspectData) do
        idSet[oreID] = true
        for gemID in pairs(t.common) do idSet[gemID] = true end
        for gemID in pairs(t.rare)   do idSet[gemID] = true end
    end
    local prospectIDs = {}
    for id in pairs(idSet) do table.insert(prospectIDs, id) end
    table.sort(prospectIDs)

    for _, id in ipairs(prospectIDs) do
        if not overrides[id] then
            local t = FlipForge.ProspectData[id]
            local name = t and t.name or EnsureItemName(id) or ("item:" .. id)
            table.insert(items, BuildItemEntry(id, name))
        end
    end

    for _, cat in ipairs(FlipForge.FlipCategories) do
        for _, pair in ipairs(cat.pairs) do
            table.insert(items, BuildItemEntry(pair.small.id, pair.small.name))
            table.insert(items, BuildItemEntry(pair.big.id, pair.big.name))
        end
    end
    EnqueueItems(self, items)
end

---------------------------------------------------------------------------
-- Public start / stop
---------------------------------------------------------------------------
function Scanner:StartProspectSingle(oreID)
    if self.scanning or self.buying then return end
    self:BuildQueueProspectSingle(oreID)
    self:RunScan()
end

function Scanner:StartProspectAll()
    if self.scanning or self.buying then return end
    self:BuildQueueProspectAll()
    self:RunScan()
end

function Scanner:StartFlipPair(pair, catIdx)
    if self.scanning or self.buying then return end
    self:BuildQueueFlipPair(pair, catIdx)
    self:RunScan()
end

function Scanner:StartFlipCategory(catIdx)
    if self.scanning or self.buying then return end
    self:BuildQueueFlipCategory(catIdx)
    self:RunScan()
end

function Scanner:StartFlipAll()
    if self.scanning or self.buying then return end
    self:BuildQueueFlipAll()
    self:RunScan()
end

function Scanner:StartAll()
    if self.scanning or self.buying then return end
    self:BuildQueueAll()
    self:RunScan()
end

function Scanner:RunScan()
    if #self.queue == 0 then
        FlipForge:OnScanComplete()
        return
    end
    SetupAHSort()
    self.scanning = true
    self:RegisterEvents()
    self:StartNextQuery()
end

function Scanner:Stop()
    self.scanning = false
    self.buying = false
    self.active = nil
    self.expectingResults = false
    self.buyTarget = nil
    self.buyCallback = nil
    if self.queryTimer then self.queryTimer:Cancel(); self.queryTimer = nil end
    self:UnregisterEvents()
end

---------------------------------------------------------------------------
-- Core scan loop
---------------------------------------------------------------------------
function Scanner:StartNextQuery()
    if not self.scanning then return end
    if not AuctionFrame or not AuctionFrame:IsShown() then
        self:Stop()
        FlipForge:OnScanAborted()
        return
    end

    if not CanSendAuctionQuery() then
        local elapsed = GetTime() - self.lastQueryTime
        local wait = math.max(0.5, 14 - elapsed)
        C_Timer.After(wait, function() self:StartNextQuery() end)
        return
    end

    if self.active == nil then
        self.active = table.remove(self.queue, 1)
        self.retryCount = 0
        if not self.active then
            self:Stop()
            FlipForge:OnScanComplete()
            return
        end
    end

    local name = EnsureItemName(self.active.itemID) or self.active.name
    if not name then
        C_Timer.After(0.2, function() self:StartNextQuery() end)
        return
    end

    self.expectingResults = true
    self.lastQueryTime = GetTime()
    QueryAuctionItems(name, nil, nil, self.active.page, false, nil, false, true, nil)

    if self.queryTimer then self.queryTimer:Cancel() end
    self.queryTimer = C_Timer.NewTimer(QUERY_TIMEOUT_SEC, function()
        if not self.scanning or not self.expectingResults then return end
        self.expectingResults = false
        self.retryCount = self.retryCount + 1
        if self.retryCount <= MAX_QUERY_RETRIES then
            C_Timer.After(0.5, function() self:StartNextQuery() end)
        else
            self.active = nil
            self.scannedItems = self.scannedItems + 1
            FlipForge:OnScanProgress(self.scannedItems, self.totalItems)
            self.retryCount = 0
            C_Timer.After(0.5, function() self:StartNextQuery() end)
        end
    end)
end

---------------------------------------------------------------------------
-- Process AH results (supports multi-page for prospecting modes)
---------------------------------------------------------------------------
function Scanner:ConsumePageResults()
    local numBatch, totalAuctions = GetNumAuctionItems("list")
    local active = self.active
    if not active then return end

    local targetID = active.itemID
    local totalPrice = active._totalPrice or 0
    local totalCount = active._totalCount or 0
    local priceSamples = active._priceSamples or 0
    local prevAvg = self.prices[targetID]
    local itemListings = self.listings[targetID] or {}

    for i = 1, numBatch do
        local link = GetAuctionItemLink("list", i)
        local auctionID = link and tonumber(link:match("item:(%d+)"))
        if auctionID == targetID then
            local _, _, count, _, _, _, _, _, _, buyoutPrice = GetAuctionItemInfo("list", i)
            if buyoutPrice and buyoutPrice > 0 and count and count > 0 then
                if priceSamples < MAX_PRICE_SAMPLES then
                    totalPrice = totalPrice + buyoutPrice
                    totalCount = totalCount + count
                    priceSamples = priceSamples + 1
                end
                table.insert(itemListings, {
                    unitPrice = buyoutPrice / count,
                    buyout    = buyoutPrice,
                    count     = count,
                })
            end
        end
    end

    active._totalPrice = totalPrice
    active._totalCount = totalCount
    active._priceSamples = priceSamples
    local avg = totalCount > 0 and (totalPrice / totalCount) or prevAvg
    local improved = avg ~= prevAvg
    self.prices[targetID] = avg
    self.listings[targetID] = itemListings
    self.freshIDs[targetID] = true
    active.pagesScanned = (active.pagesScanned or 0) + 1
    active.auctionsSeen = (active.auctionsSeen or 0) + (numBatch or 0)
    if improved then active.stalePages = 0 else active.stalePages = (active.stalePages or 0) + 1 end

    -- Multi-page decision
    local pageSize = 50
    local page = active.page or 0
    local total = totalAuctions or 0
    local nextIndex = (page + 1) * pageSize
    local hasMorePages = total > nextIndex
    local stopReason = nil
    local DB = FlipForgeDB or {}
    local mode = DB.config and DB.config.scanMode or "first_page"

    if not hasMorePages then
        stopReason = "endOfList"
    elseif mode == "first_page" then
        stopReason = "firstPage"
    elseif mode == "full_scan" then
        active.page = page + 1
    else
        local minPages = DB.config and DB.config.minPagesBeforeStop or 2
        if active.pagesScanned < minPages then
            active.page = page + 1
        else
            local maxPages = DB.config and DB.config.maxPagesPerItem or 8
            local staleCap = DB.config and DB.config.stalePagesToStop or 2
            local maxAuctions = DB.config and DB.config.maxAuctionsToInspect or 300
            if active.stalePages >= staleCap then
                stopReason = "stale"
            elseif active.pagesScanned >= maxPages then
                stopReason = "maxPages"
            elseif active.auctionsSeen >= maxAuctions then
                stopReason = "maxAuctions"
            else
                active.page = page + 1
            end
        end
    end

    if stopReason then
        self.active = nil
        self.scannedItems = self.scannedItems + 1
        FlipForge:OnScanProgress(self.scannedItems, self.totalItems)
        self.retryCount = 0
    end

    local elapsed = GetTime() - self.lastQueryTime
    local wait = math.max(0.5, 14 - elapsed)
    C_Timer.After(wait, function() self:StartNextQuery() end)
end

---------------------------------------------------------------------------
-- Flip opportunity detection
---------------------------------------------------------------------------
function Scanner:DetectFlipOpportunities()
    self.opportunities = {}
    local DB = FlipForgeDB or {}
    local ahCut = DB.config and DB.config.ahCut or 0.05

    for catIdx, cat in ipairs(FlipForge.FlipCategories) do
        self.opportunities[catIdx] = {}
        local ratio = cat.ratio

        for pairIdx, pair in ipairs(cat.pairs) do
            local avgSmall = self.prices[pair.small.id]
            local avgBig   = self.prices[pair.big.id]
            if avgSmall and avgBig then
                local smallListings = self.listings[pair.small.id] or {}
                local bigListings   = self.listings[pair.big.id]   or {}

                local combineThreshold = avgBig * (1 - ahCut) / ratio
                local combineUnits, combineCost, combineListingCount = 0, 0, 0
                for _, l in ipairs(smallListings) do
                    if l.unitPrice < combineThreshold then
                        combineUnits = combineUnits + l.count
                        combineCost  = combineCost + l.buyout
                        combineListingCount = combineListingCount + 1
                    end
                end
                local combineBigs    = math.floor(combineUnits / ratio)
                local combineRevenue = combineBigs * avgBig * (1 - ahCut)
                local combineProfit  = combineRevenue - combineCost

                local splitProfit, splitListingCount, splitUnits, splitCost, splitThreshold = 0, 0, 0, 0, 0
                if not cat.combineOnly then
                    splitThreshold = ratio * avgSmall * (1 - ahCut)
                    for _, l in ipairs(bigListings) do
                        if l.unitPrice < splitThreshold then
                            splitUnits = splitUnits + l.count
                            splitCost  = splitCost + l.buyout
                            splitListingCount = splitListingCount + 1
                        end
                    end
                    local splitSmalls  = splitUnits * ratio
                    local splitRevenue = splitSmalls * avgSmall * (1 - ahCut)
                    splitProfit = splitRevenue - splitCost
                end

                local opp = nil
                if combineProfit > 0 and combineListingCount > 0
                   and (combineProfit >= splitProfit or splitProfit <= 0) then
                    opp = {
                        side        = "small",
                        itemID      = pair.small.id,
                        itemName    = pair.small.name,
                        threshold   = combineThreshold,
                        numListings = combineListingCount,
                        totalUnits  = combineUnits,
                        totalCost   = combineCost,
                        profit      = combineProfit,
                    }
                elseif splitProfit > 0 and splitListingCount > 0 then
                    opp = {
                        side        = "big",
                        itemID      = pair.big.id,
                        itemName    = pair.big.name,
                        threshold   = splitThreshold,
                        numListings = splitListingCount,
                        totalUnits  = splitUnits,
                        totalCost   = splitCost,
                        profit      = splitProfit,
                    }
                end
                self.opportunities[catIdx][pairIdx] = opp
            end
        end
    end
end

---------------------------------------------------------------------------
-- Buy engine
---------------------------------------------------------------------------
function Scanner:BuyOpportunity(catIdx, pairIdx, callback)
    local catOpps = self.opportunities[catIdx]
    local opp = catOpps and catOpps[pairIdx]
    if not opp or self.scanning or self.buying then
        if callback then callback(0) end
        return
    end

    self.buying = true
    self.buyTarget = {
        itemID    = opp.itemID,
        itemName  = opp.itemName,
        threshold = opp.threshold,
        catIdx    = catIdx,
        pairIdx   = pairIdx,
    }
    self.buyCallback = callback
    self.buyCount = 0
    self.expectingResults = false
    self:RegisterEvents()
    SetupAHSort()
    self:BuyQueryItem()
end

function Scanner:BuyQueryItem()
    if not self.buying then return end
    if not AuctionFrame or not AuctionFrame:IsShown() then
        self:FinishBuying()
        return
    end

    if not CanSendAuctionQuery() then
        local elapsed = GetTime() - self.lastQueryTime
        local wait = math.max(0.5, 14 - elapsed)
        C_Timer.After(wait, function() self:BuyQueryItem() end)
        return
    end

    self.expectingResults = true
    self.lastQueryTime = GetTime()
    QueryAuctionItems(self.buyTarget.itemName, nil, nil, 0, false, nil, false, true, nil)

    if self.queryTimer then self.queryTimer:Cancel() end
    self.queryTimer = C_Timer.NewTimer(QUERY_TIMEOUT_SEC, function()
        if not self.buying or not self.expectingResults then return end
        self.expectingResults = false
        self:FinishBuying()
    end)
end

function Scanner:ProcessBuyResults()
    if not self.buying or not self.buyTarget then return end
    local numBatch = GetNumAuctionItems("list")
    local threshold = self.buyTarget.threshold
    local targetID  = self.buyTarget.itemID
    local toBuy = {}

    for i = 1, numBatch do
        local link = GetAuctionItemLink("list", i)
        local auctionID = link and tonumber(link:match("item:(%d+)"))
        if auctionID == targetID then
            local _, _, count, _, _, _, _, _, _, buyoutPrice = GetAuctionItemInfo("list", i)
            if buyoutPrice and buyoutPrice > 0 and count and count > 0 then
                if (buyoutPrice / count) < threshold then
                    table.insert(toBuy, { index = i, buyout = buyoutPrice })
                end
            end
        end
    end

    if #toBuy == 0 then
        self:FinishBuying()
        return
    end

    table.sort(toBuy, function(a, b) return a.index > b.index end)
    self:BuyNextInList(toBuy, 1)
end

function Scanner:BuyNextInList(toBuy, pos)
    if not self.buying then return end
    if pos > #toBuy then
        self:FinishBuying()
        return
    end
    local entry = toBuy[pos]
    if GetMoney() < entry.buyout then
        print("|cffff5555FlipForge:|r Not enough gold.")
        self:FinishBuying()
        return
    end
    PlaceAuctionBid("list", entry.index, entry.buyout)
    self.buyCount = self.buyCount + 1
    C_Timer.After(0.5, function() self:BuyNextInList(toBuy, pos + 1) end)
end

function Scanner:FinishBuying()
    local count  = self.buyCount
    local cb     = self.buyCallback
    local target = self.buyTarget
    self.buying = false
    self.buyTarget = nil
    self.buyCallback = nil
    self.expectingResults = false
    if self.queryTimer then self.queryTimer:Cancel(); self.queryTimer = nil end
    self:UnregisterEvents()
    if cb then cb(count, target and target.catIdx, target and target.pairIdx) end
end

---------------------------------------------------------------------------
-- Event handling
---------------------------------------------------------------------------
function Scanner:RegisterEvents()
    if not self.eventFrame then
        self.eventFrame = CreateFrame("Frame")
        self.eventFrame:SetScript("OnEvent", function(_, event)
            if event == "AUCTION_ITEM_LIST_UPDATE" then
                if Scanner.buying and Scanner.expectingResults then
                    Scanner.expectingResults = false
                    if Scanner.queryTimer then Scanner.queryTimer:Cancel(); Scanner.queryTimer = nil end
                    Scanner:ProcessBuyResults()
                    return
                end

                if not Scanner.scanning then return end
                if not Scanner.expectingResults then return end
                Scanner.expectingResults = false
                if Scanner.queryTimer then Scanner.queryTimer:Cancel(); Scanner.queryTimer = nil end

                local numBatch, totalAuctions = GetNumAuctionItems("list")
                if (numBatch or 0) == 0 and (totalAuctions or 0) == 0 and Scanner.retryCount == 0 then
                    Scanner.retryCount = 1
                    local elapsed = GetTime() - Scanner.lastQueryTime
                    local wait = math.max(0.5, 14 - elapsed)
                    C_Timer.After(wait, function() Scanner:StartNextQuery() end)
                    return
                end

                Scanner:ConsumePageResults()

            elseif event == "AUCTION_HOUSE_CLOSED" then
                if Scanner.buying then Scanner:FinishBuying() end
                if Scanner.scanning then
                    Scanner:Stop()
                    FlipForge:OnScanAborted()
                end
            end
        end)
    end
    self.eventFrame:RegisterEvent("AUCTION_ITEM_LIST_UPDATE")
    self.eventFrame:RegisterEvent("AUCTION_HOUSE_CLOSED")
end

function Scanner:UnregisterEvents()
    if self.eventFrame then
        self.eventFrame:UnregisterEvent("AUCTION_ITEM_LIST_UPDATE")
        self.eventFrame:UnregisterEvent("AUCTION_HOUSE_CLOSED")
    end
end

---------------------------------------------------------------------------
-- Accessors
---------------------------------------------------------------------------
function Scanner:GetPrice(itemID)      return self.prices[itemID] end
function Scanner:GetListings(itemID)   return self.listings[itemID] end
function Scanner:GetOpportunity(catIdx, pairIdx)
    local catOpps = self.opportunities[catIdx]
    return catOpps and catOpps[pairIdx]
end
function Scanner:IsScanning()  return self.scanning end
function Scanner:IsBuying()    return self.buying end
function Scanner:IsBusy()      return self.scanning or self.buying end
function Scanner:GetProgress()
    if self.totalItems == 0 then return 1 end
    return self.scannedItems / self.totalItems
end
