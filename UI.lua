FlipForge = FlipForge or {}

local UI = {}
FlipForge.UI = UI

local FRAME_WIDTH  = 540
local FRAME_HEIGHT = 520
local ROW_HEIGHT   = 48
local ICON_SIZE    = 22
local FLIP_COL     = { 14, 110, 210, 310 }

local COLOR_GREEN = { r = 0.2, g = 0.9, b = 0.3 }
local COLOR_RED   = { r = 0.9, g = 0.2, b = 0.2 }

---------------------------------------------------------------------------
-- Shared helpers
---------------------------------------------------------------------------
local COIN_G = "|TInterface\\MoneyFrame\\UI-GoldIcon:0:0:2:0|t"
local COIN_S = "|TInterface\\MoneyFrame\\UI-SilverIcon:0:0:2:0|t"
local COIN_C = "|TInterface\\MoneyFrame\\UI-CopperIcon:0:0:2:0|t"

local function FormatMoney(copper)
    if not copper or copper == 0 then return "|cff888888--|r" end
    copper = math.floor(copper + 0.5)
    local negative = copper < 0
    if negative then copper = -copper end
    local gold   = math.floor(copper / 10000)
    local silver = math.floor((copper % 10000) / 100)
    local cop    = copper % 100
    local parts = {}
    if gold > 0 then table.insert(parts, string.format("|cffffd700%d|rg", gold)) end
    if silver > 0 or gold > 0 then table.insert(parts, string.format("|cffc7c7cf%d|rs", silver)) end
    if cop > 0 or #parts == 0 then table.insert(parts, string.format("|cffeda55f%d|rc", cop)) end
    local str = table.concat(parts, " ")
    if negative then str = "|cffff4444-|r" .. str end
    return str
end
FlipForge.FormatMoney = FormatMoney

local function MoneyToCoins(copper)
    if not copper then return "?" end
    local neg = copper < 0
    if neg then copper = -copper end
    copper = math.floor(copper + 0.5)
    local g = math.floor(copper / 10000)
    local s = math.floor((copper % 10000) / 100)
    local c = copper % 100
    local str = neg and "-" or ""
    if g > 0 then str = str .. g .. COIN_G .. " " end
    if s > 0 or g > 0 then str = str .. s .. COIN_S .. " " end
    str = str .. c .. COIN_C
    return str
end
FlipForge.MoneyToCoins = MoneyToCoins

local function MoneyToString(copper)
    if not copper then return "?" end
    copper = math.floor(copper + 0.5)
    local g = math.floor(copper / 10000)
    local s = math.floor((copper % 10000) / 100)
    local c = copper % 100
    return string.format("%dg %ds %dc", g, s, c)
end
FlipForge.MoneyToString = MoneyToString

local function ParseMoneyInput(str)
    if not str or str == "" then return nil end
    str = str:lower():gsub("%s+", ""):gsub(",", ".")
    local num = tonumber(str)
    if num then return math.floor(num) end
    local total = 0
    local g = str:match("(%d+%.?%d*)g")
    local s = str:match("(%d+%.?%d*)s")
    local c = str:match("(%d+%.?%d*)c")
    if g then total = total + tonumber(g) * 10000 end
    if s then total = total + tonumber(s) * 100 end
    if c then total = total + tonumber(c) end
    if total > 0 then return math.floor(total) end
    return nil
end

local function FormatAge(seconds)
    if seconds < 60 then return seconds .. "s ago" end
    if seconds < 3600 then return math.floor(seconds / 60) .. "m ago" end
    if seconds < 86400 then return math.floor(seconds / 3600) .. "h ago" end
    return math.floor(seconds / 86400) .. "d ago"
end

local function ItemIcon(itemID, size)
    size = size or 14
    local icon = GetItemIcon(itemID)
    if icon then return string.format("|T%s:%d:%d:0:0|t", icon, size, size) end
    return ""
end
FlipForge.ItemIcon = ItemIcon

local function ItemLink(itemID)
    local _, link = GetItemInfo(itemID)
    if link then return link end
    local name = GetItemInfo(itemID) or ("item:" .. itemID)
    return string.format("|Hitem:%d|h[%s]|h", itemID, name)
end
FlipForge.ItemLink = ItemLink

local EnsureItemName = FlipForge.EnsureItemName

---------------------------------------------------------------------------
-- Flip row tooltip
---------------------------------------------------------------------------
local function ShowFlipTooltip(owner, cat, pair, catIdx, pairIdx)
    local scanner = FlipForge.Scanner
    local smallPrice = scanner:GetPrice(pair.small.id)
    local bigPrice   = scanner:GetPrice(pair.big.id)
    local ratio      = cat.ratio
    local sL, bL     = cat.smallLabel, cat.bigLabel
    local DB = FlipForgeDB or {}
    local ahCut = DB.config and DB.config.ahCut or 0.05

    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    GameTooltip:ClearLines()
    GameTooltip:AddLine(pair.name .. " (" .. cat.name .. ")", 1, 0.82, 0)
    GameTooltip:AddLine(" ")

    local sp = smallPrice and FormatMoney(smallPrice) or "|cff888888no data|r"
    local bp = bigPrice   and FormatMoney(bigPrice)   or "|cff888888no data|r"
    GameTooltip:AddDoubleLine(sL .. " avg (each):", sp, 1,1,1, 1,1,1)
    GameTooltip:AddDoubleLine(bL .. " avg (each):", bp, 1,1,1, 1,1,1)

    if smallPrice and bigPrice then
        local costN = smallPrice * ratio
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Raw comparison (no AH cut):", 0.7, 0.7, 0.7)
        GameTooltip:AddDoubleLine("  Buy " .. ratio .. " " .. sL .. ":", FormatMoney(costN), 1,1,1, 1,1,1)
        GameTooltip:AddDoubleLine("  Buy 1 " .. bL .. ":", FormatMoney(bigPrice), 1,1,1, 1,1,1)

        local diff = costN - bigPrice
        if diff > 0 then
            GameTooltip:AddDoubleLine("  " .. bL .. " is cheaper by:", FormatMoney(diff), 0.6,0.6,0.6, COLOR_GREEN.r, COLOR_GREEN.g, COLOR_GREEN.b)
        elseif diff < 0 then
            GameTooltip:AddDoubleLine("  " .. ratio .. " " .. sL .. " cheaper by:", FormatMoney(-diff), 0.6,0.6,0.6, COLOR_GREEN.r, COLOR_GREEN.g, COLOR_GREEN.b)
        else
            GameTooltip:AddLine("  Same price", 0.6, 0.6, 0.6)
        end

        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Flip profit (after 5% AH cut):", 0.7, 0.7, 0.7)

        local combineProfit = bigPrice * (1 - ahCut) - costN
        local cc = combineProfit >= 0 and COLOR_GREEN or COLOR_RED
        GameTooltip:AddDoubleLine(
            string.format("  Buy %d%s, sell 1%s:", ratio, sL:sub(1,1), bL:sub(1,1)),
            FormatMoney(combineProfit), 1,1,1, cc.r, cc.g, cc.b)

        if not cat.combineOnly then
            local splitProfit = smallPrice * ratio * (1 - ahCut) - bigPrice
            local sc = splitProfit >= 0 and COLOR_GREEN or COLOR_RED
            GameTooltip:AddDoubleLine(
                string.format("  Buy 1%s, sell %d%s:", bL:sub(1,1), ratio, sL:sub(1,1)),
                FormatMoney(splitProfit), 1,1,1, sc.r, sc.g, sc.b)
        end

        local opp = scanner:GetOpportunity(catIdx, pairIdx)
        if opp then
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine("Underpriced opportunity:", 1, 0.5, 0)
            local sideLabel = opp.side == "small" and sL or bL
            GameTooltip:AddDoubleLine("  Buy " .. opp.totalUnits .. " " .. sideLabel .. ":", FormatMoney(opp.totalCost), 1,1,1, 1,1,1)
            GameTooltip:AddDoubleLine("  Expected profit:", FormatMoney(opp.profit), 1,1,1, COLOR_GREEN.r, COLOR_GREEN.g, COLOR_GREEN.b)
            GameTooltip:AddLine("  " .. opp.numListings .. " underpriced listing(s) on AH", 0.6, 0.6, 0.6)
        end
    end

    if FlipForgeDB and FlipForgeDB.history then
        local now = time()
        local shown = false
        for _, side in ipairs({ { label = sL, id = pair.small.id }, { label = bL, id = pair.big.id } }) do
            local h = FlipForgeDB.history[side.id]
            if h and #h > 1 then
                if not shown then
                    GameTooltip:AddLine(" ")
                    GameTooltip:AddLine("Price history:", 0.7, 0.7, 0.7)
                    shown = true
                end
                GameTooltip:AddLine("  " .. side.label .. ":", 0.85, 0.85, 0.85)
                local count = 0
                for i = #h - 1, 1, -1 do
                    if count >= 3 then break end
                    local entry = h[i]
                    GameTooltip:AddDoubleLine("    " .. FormatAge(now - entry.t), FormatMoney(entry.p), 0.6,0.6,0.6, 1,1,1)
                    count = count + 1
                end
            end
        end
    end
    GameTooltip:Show()
end

---------------------------------------------------------------------------
-- History tooltip (shared for all items)
---------------------------------------------------------------------------
local function ShowHistoryTooltip(owner, itemID)
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    GameTooltip:ClearLines()
    GameTooltip:SetHyperlink("item:" .. itemID)
    if FlipForgeDB and FlipForgeDB.history then
        local h = FlipForgeDB.history[itemID]
        if h and #h > 0 then
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine("Price history (" .. #h .. " scans):", 1, 0.82, 0)
            local shown = 0
            for i = #h, 1, -1 do
                if shown >= 15 then
                    GameTooltip:AddLine("  ... " .. (#h - shown) .. " older entries", 0.5, 0.5, 0.5)
                    break
                end
                local entry = h[i]
                local dateStr = date("%b %d  %H:%M", entry.t)
                GameTooltip:AddDoubleLine("  " .. dateStr, MoneyToCoins(entry.p), 0.6,0.6,0.6, 1,1,1)
                shown = shown + 1
            end
        end
    end
    GameTooltip:Show()
end

---------------------------------------------------------------------------
-- Main frame builder
---------------------------------------------------------------------------
function UI:CreateMainFrame()
    if self.frame then return self.frame end

    local f = CreateFrame("Frame", "FlipForgeFrame", UIParent, "BasicFrameTemplateWithInset")
    f:SetSize(FRAME_WIDTH, FRAME_HEIGHT)
    f:SetPoint("TOPLEFT", AuctionFrame, "TOPRIGHT", 4, 0)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:SetFrameStrata("HIGH")
    f:Hide()

    f.title = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    f.title:SetPoint("LEFT", f.TitleBg, "LEFT", 10, 0)
    f.title:SetText("|TInterface\\Icons\\INV_Misc_Gem_02:16:16:0:0|t FlipForge")

    ---------------------------------------------------------------------------
    -- Button bar
    ---------------------------------------------------------------------------
    local pBtns = CreateFrame("Frame", nil, f)
    pBtns:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -28)
    pBtns:SetSize(FRAME_WIDTH, 32)
    f.prospectButtons = pBtns

    pBtns.oreIcon = pBtns:CreateTexture(nil, "ARTWORK")
    pBtns.oreIcon:SetSize(24, 24)
    pBtns.oreIcon:SetPoint("TOPLEFT", pBtns, "TOPLEFT", 16, -4)

    pBtns.oreText = pBtns:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    pBtns.oreText:SetPoint("LEFT", pBtns.oreIcon, "RIGHT", 6, 0)

    pBtns.scanOne = CreateFrame("Button", nil, pBtns, "UIPanelButtonTemplate")
    pBtns.scanOne:SetSize(70, 22)
    pBtns.scanOne:SetPoint("LEFT", pBtns.oreText, "RIGHT", 10, 0)
    pBtns.scanOne:SetText("Scan Ore")

    pBtns.scanAll = CreateFrame("Button", nil, pBtns, "UIPanelButtonTemplate")
    pBtns.scanAll:SetSize(70, 22)
    pBtns.scanAll:SetPoint("LEFT", pBtns.scanOne, "RIGHT", 3, 0)
    pBtns.scanAll:SetText("Scan All")

    pBtns.detailBtn = CreateFrame("Button", nil, pBtns, "UIPanelButtonTemplate")
    pBtns.detailBtn:SetSize(60, 22)
    pBtns.detailBtn:SetPoint("LEFT", pBtns.scanAll, "RIGHT", 3, 0)
    pBtns.detailBtn:SetText("Details")
    pBtns.detailBtn:Disable()

    pBtns.editBtn = CreateFrame("Button", nil, pBtns, "UIPanelButtonTemplate")
    pBtns.editBtn:SetSize(52, 22)
    pBtns.editBtn:SetPoint("LEFT", pBtns.detailBtn, "RIGHT", 3, 0)
    pBtns.editBtn:SetText("Edit")
    pBtns.editBtn:Disable()

    f.selectedOre = 23425
    f.prospectViewMode = "results"
    f.lastProspectPrices = nil
    f.lastOnlyOreID = nil

    local oreID = 23425
    local oreT = FlipForge.ProspectData[oreID]
    pBtns.oreText:SetText("|cff00ccff" .. (EnsureItemName(oreID) or oreT.name) .. "|r")
    local icon = GetItemIcon(oreID)
    if icon then pBtns.oreIcon:SetTexture(icon) end

    f.RefreshOreSelector = function() end

    pBtns.scanOne:SetScript("OnClick", function()
        if FlipForge.Scanner:IsBusy() then return end
        UI:SetScanning(true)
        f.prospectViewMode = "results"
        pBtns.detailBtn:SetText("Details")
        FlipForge.Scanner:StartProspectSingle(23425)
    end)
    pBtns.scanAll:SetScript("OnClick", function()
        if FlipForge.Scanner:IsBusy() then return end
        UI:SetScanning(true)
        f.prospectViewMode = "results"
        pBtns.detailBtn:SetText("Details")
        FlipForge.Scanner:StartAll()
    end)
    pBtns.detailBtn:SetScript("OnClick", function()
        if f.prospectViewMode == "details" then
            f.prospectViewMode = "results"
            pBtns.detailBtn:SetText("Details")
            if f.lastProspectPrices then
                UI:ShowProspectResults(f.lastProspectPrices, f.lastOnlyOreID)
            end
        else
            if not f.lastProspectPrices then return end
            f.prospectViewMode = "details"
            pBtns.detailBtn:SetText("Summary")
            UI:ShowProspectDetails(f.selectedOre)
        end
    end)
    pBtns.editBtn:SetScript("OnClick", function()
        if f.lastProspectPrices then
            UI.priceEditor:Open(f.selectedOre, f.lastProspectPrices)
        end
    end)

    ---------------------------------------------------------------------------
    -- Progress bar
    ---------------------------------------------------------------------------
    f.progressBar = CreateFrame("StatusBar", nil, f)
    f.progressBar:SetSize(FRAME_WIDTH - 32, 14)
    f.progressBar:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -62)
    f.progressBar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
    f.progressBar:SetStatusBarColor(0.26, 0.65, 1.0, 0.9)
    f.progressBar:SetMinMaxValues(0, 1)
    f.progressBar:SetValue(0)
    f.progressBar:Hide()

    local pbBg = f.progressBar:CreateTexture(nil, "BACKGROUND")
    pbBg:SetAllPoints()
    pbBg:SetColorTexture(0.1, 0.1, 0.1, 0.8)

    f.progressText = f.progressBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.progressText:SetPoint("CENTER")
    f.progressText:SetText("")

    ---------------------------------------------------------------------------
    -- Prospecting panel
    ---------------------------------------------------------------------------
    local pp = CreateFrame("Frame", nil, f)
    pp:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -62)
    pp:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, -62)
    pp:SetHeight(198)
    f.prospectPanel = pp

    f.prospectOut = CreateFrame("ScrollingMessageFrame", nil, pp)
    f.prospectOut:SetPoint("TOPLEFT", pp, "TOPLEFT", 16, -16)
    f.prospectOut:SetPoint("BOTTOMRIGHT", pp, "BOTTOMRIGHT", -16, 0)
    f.prospectOut:SetFontObject(GameFontHighlightSmall)
    f.prospectOut:SetJustifyH("LEFT")
    f.prospectOut:SetFading(false)
    f.prospectOut:SetMaxLines(500)
    f.prospectOut:SetInsertMode(SCROLLING_MESSAGE_FRAME_INSERT_MODE_TOP)
    f.prospectOut:SetHyperlinksEnabled(true)
    f.prospectOut:SetScript("OnHyperlinkClick", function(self, link, text, button)
        SetItemRef(link, text, button)
    end)
    f.prospectOut:SetScript("OnHyperlinkEnter", function(self, link)
        GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
        GameTooltip:SetHyperlink(link)
        GameTooltip:Show()
    end)
    f.prospectOut:SetScript("OnHyperlinkLeave", function() GameTooltip:Hide() end)
    f.prospectOut:EnableMouseWheel(true)
    f.prospectOut:SetScript("OnMouseWheel", function(self, delta)
        if delta > 0 then self:ScrollUp() else self:ScrollDown() end
    end)
    f.prospectOut:Clear()
    f.prospectOut:AddMessage("|cff888888Open the AH, then click Scan.|r")

    ---------------------------------------------------------------------------
    -- Flip section: Planar Essences
    ---------------------------------------------------------------------------
    local flipY = -260

    local flipSep = f:CreateTexture(nil, "ARTWORK")
    flipSep:SetSize(FRAME_WIDTH - 28, 1)
    flipSep:SetPoint("TOPLEFT", f, "TOPLEFT", 14, flipY)
    flipSep:SetColorTexture(0.4, 0.4, 0.4, 0.6)

    local flipTitle = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    flipTitle:SetPoint("TOPLEFT", f, "TOPLEFT", 16, flipY - 4)
    flipTitle:SetText("|cffffff00Planar Essences|r |cff888888(3:1)|r")

    local flipHeaderY = flipY - 20
    local flipHeaderFrame = CreateFrame("Frame", nil, f)
    flipHeaderFrame:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
    flipHeaderFrame:SetSize(FRAME_WIDTH, 20)
    f.flipHeaders = flipHeaderFrame

    f.flipHeaderName = flipHeaderFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    f.flipHeaderName:SetPoint("TOPLEFT", f, "TOPLEFT", FLIP_COL[1], flipHeaderY)
    f.flipHeaderName:SetText("Name")
    f.flipHeaderName:SetTextColor(1, 0.82, 0)

    f.flipHeaderSmall = flipHeaderFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    f.flipHeaderSmall:SetPoint("TOPLEFT", f, "TOPLEFT", FLIP_COL[2], flipHeaderY)
    f.flipHeaderSmall:SetText("Lesser")
    f.flipHeaderSmall:SetTextColor(1, 0.82, 0)

    f.flipHeaderBig = flipHeaderFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    f.flipHeaderBig:SetPoint("TOPLEFT", f, "TOPLEFT", FLIP_COL[3], flipHeaderY)
    f.flipHeaderBig:SetText("Greater")
    f.flipHeaderBig:SetTextColor(1, 0.82, 0)

    local flipHeaderFlip = flipHeaderFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    flipHeaderFlip:SetPoint("TOPLEFT", f, "TOPLEFT", FLIP_COL[4], flipHeaderY)
    flipHeaderFlip:SetText("Best Flip")
    flipHeaderFlip:SetTextColor(1, 0.82, 0)

    local flipHeaderSepLine = flipHeaderFrame:CreateTexture(nil, "ARTWORK")
    flipHeaderSepLine:SetSize(FRAME_WIDTH - 28, 1)
    flipHeaderSepLine:SetPoint("TOPLEFT", f, "TOPLEFT", 14, flipHeaderY - 14)
    flipHeaderSepLine:SetColorTexture(0.4, 0.4, 0.4, 0.6)

    local flipRowY = flipHeaderY - 18
    f.flipCatRows = {}
    local cat = FlipForge.FlipCategories[1]
    f.flipCatRows[1] = {}
    for pi, pair in ipairs(cat.pairs) do
        local row = self:CreateFlipRow(f, cat, pair, 1, pi, flipRowY - (pi - 1) * ROW_HEIGHT)
        f.flipCatRows[1][pi] = row
    end

    ---------------------------------------------------------------------------
    -- History panel
    ---------------------------------------------------------------------------
    self:CreateHistoryPanel(f)

    ---------------------------------------------------------------------------
    -- Footer
    ---------------------------------------------------------------------------
    f.footer = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    f.footer:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 16, 8)
    f.footer:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -70, 8)
    f.footer:SetJustifyH("LEFT")
    f.footer:SetText("Open the AH and click Scan to begin.")

    f.copyBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    f.copyBtn:SetSize(52, 18)
    f.copyBtn:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -14, 6)
    f.copyBtn:SetText("Copy")
    f.copyBtn:GetFontString():SetFont(GameFontNormalSmall:GetFont())
    f.copyBtn:SetScript("OnClick", function() UI:ShowCopyFrame() end)
    f.copyBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Export all data for AI analysis", 1, 1, 1)
        GameTooltip:AddLine("Ctrl+A then Ctrl+C in the popup", 0.7, 0.7, 0.7)
        GameTooltip:Show()
    end)
    f.copyBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

    self.frame = f

    self:CreatePriceEditor()
    self:CreateAutoProspectWindow()

    self:UpdateHistory()
    return f
end

---------------------------------------------------------------------------
-- Flip row
---------------------------------------------------------------------------
function UI:CreateFlipRow(parent, cat, pair, catIdx, pairIdx, yOffset)
    local row = CreateFrame("Frame", nil, parent)
    row:SetSize(FRAME_WIDTH, ROW_HEIGHT)
    row:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, yOffset)
    row.cat      = cat
    row.pair     = pair
    row.catIdx   = catIdx
    row.pairIdx  = pairIdx

    local hl = row:CreateTexture(nil, "BACKGROUND")
    hl:SetPoint("TOPLEFT", row, "TOPLEFT", 14, 0)
    hl:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -14, 0)
    hl:SetColorTexture(1, 1, 1, 0.04)
    hl:Hide()

    row:EnableMouse(true)
    row:SetScript("OnEnter", function(self) hl:Show(); ShowFlipTooltip(self, cat, pair, catIdx, pairIdx) end)
    row:SetScript("OnLeave", function() hl:Hide(); GameTooltip:Hide() end)

    local sep = row:CreateTexture(nil, "ARTWORK")
    sep:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 14, 0)
    sep:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -14, 0)
    sep:SetHeight(1)
    sep:SetColorTexture(0.25, 0.25, 0.25, 0.4)

    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(ICON_SIZE, ICON_SIZE)
    row.icon:SetPoint("LEFT", row, "LEFT", FLIP_COL[1], 4)

    local _, _, _, _, _, _, _, _, _, tex = GetItemInfo(pair.small.id)
    if tex then
        row.icon:SetTexture(tex)
    else
        row.icon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
        local item = Item:CreateFromItemID(pair.small.id)
        item:ContinueOnItemLoad(function()
            local _, _, _, _, _, _, _, _, _, t = GetItemInfo(pair.small.id)
            if t then row.icon:SetTexture(t) end
        end)
    end

    row.nameText = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    row.nameText:SetPoint("LEFT", row.icon, "RIGHT", 5, 0)
    row.nameText:SetWidth(FLIP_COL[2] - FLIP_COL[1] - ICON_SIZE - 10)
    row.nameText:SetJustifyH("LEFT")
    row.nameText:SetText(pair.name)

    local line1Y = 8
    row.smallText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.smallText:SetPoint("LEFT", row, "LEFT", FLIP_COL[2], line1Y)
    row.smallText:SetWidth(FLIP_COL[3] - FLIP_COL[2] - 5)
    row.smallText:SetJustifyH("LEFT")
    row.smallText:SetText("|cff888888--|r")

    row.bigText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.bigText:SetPoint("LEFT", row, "LEFT", FLIP_COL[3], line1Y)
    row.bigText:SetWidth(FLIP_COL[4] - FLIP_COL[3] - 5)
    row.bigText:SetJustifyH("LEFT")
    row.bigText:SetText("|cff888888--|r")

    row.actionText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.actionText:SetPoint("LEFT", row, "LEFT", FLIP_COL[4], line1Y)
    row.actionText:SetWidth(FRAME_WIDTH - FLIP_COL[4] - 40)
    row.actionText:SetJustifyH("LEFT")
    row.actionText:SetText("")

    local line2Y = -8
    row.oppText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.oppText:SetPoint("LEFT", row, "LEFT", FLIP_COL[2], line2Y)
    row.oppText:SetWidth(FRAME_WIDTH - FLIP_COL[2] - 80)
    row.oppText:SetJustifyH("LEFT")
    row.oppText:SetText("")
    row.oppText:Hide()

    row.buyBtn = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
    row.buyBtn:SetSize(42, 16)
    row.buyBtn:SetPoint("RIGHT", row, "RIGHT", -30, line2Y)
    row.buyBtn:SetText("Buy")
    row.buyBtn:GetFontString():SetFont(GameFontNormalSmall:GetFont())
    row.buyBtn:Hide()
    row.buyBtn:SetScript("OnClick", function()
        if FlipForge.Scanner:IsBusy() then return end
        UI:SetBuying(true)
        FlipForge.Scanner:BuyOpportunity(catIdx, pairIdx, function(count, ci, pi)
            FlipForge:OnBuyComplete(count, ci, pi)
        end)
    end)

    row.refreshBtn = CreateFrame("Button", nil, row)
    row.refreshBtn:SetSize(14, 14)
    row.refreshBtn:SetPoint("RIGHT", row, "RIGHT", -14, 4)
    row.refreshBtn:SetNormalTexture("Interface\\Buttons\\UI-RefreshButton")
    row.refreshBtn:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
    row.refreshBtn:SetScript("OnClick", function()
        if FlipForge.Scanner:IsBusy() then return end
        UI:SetScanning(true)
        FlipForge.Scanner:StartFlipPair(pair, catIdx)
    end)
    row.refreshBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("Refresh " .. pair.name, 1, 1, 1)
        GameTooltip:Show()
    end)
    row.refreshBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

    -- Shift-click overlays
    row.smallLink = CreateFrame("Button", nil, row)
    row.smallLink:SetPoint("TOPLEFT", row, "TOPLEFT", FLIP_COL[1], 0)
    row.smallLink:SetPoint("BOTTOMRIGHT", row, "TOPLEFT", FLIP_COL[3], -ROW_HEIGHT / 2)
    row.smallLink.itemID = pair.small.id
    row.smallLink:RegisterForClicks("LeftButtonUp")
    row.smallLink:SetScript("OnEnter", function(self)
        hl:Show()
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetHyperlink("item:" .. self.itemID)
        GameTooltip:Show()
    end)
    row.smallLink:SetScript("OnLeave", function() hl:Hide(); GameTooltip:Hide() end)
    row.smallLink:SetScript("OnClick", function(self)
        if IsModifiedClick("CHATLINK") then HandleModifiedItemClick(ItemLink(self.itemID)) end
    end)

    row.bigLink = CreateFrame("Button", nil, row)
    row.bigLink:SetPoint("TOPLEFT", row, "TOPLEFT", FLIP_COL[3], 0)
    row.bigLink:SetPoint("BOTTOMRIGHT", row, "TOPLEFT", FLIP_COL[4], -ROW_HEIGHT / 2)
    row.bigLink.itemID = pair.big.id
    row.bigLink:RegisterForClicks("LeftButtonUp")
    row.bigLink:SetScript("OnEnter", function(self)
        hl:Show()
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetHyperlink("item:" .. self.itemID)
        GameTooltip:Show()
    end)
    row.bigLink:SetScript("OnLeave", function() hl:Hide(); GameTooltip:Hide() end)
    row.bigLink:SetScript("OnClick", function(self)
        if IsModifiedClick("CHATLINK") then HandleModifiedItemClick(ItemLink(self.itemID)) end
    end)

    return row
end

---------------------------------------------------------------------------
-- History panel (unified: ores, gems, essences, primals)
---------------------------------------------------------------------------
local HIST_ROW_HEIGHT = 22
local HIST_COL = { 0, 26, 240, 380 }

function UI:CreateHistoryPanel(parent)
    local hp = CreateFrame("Frame", nil, parent)
    hp:SetPoint("TOPLEFT", parent, "TOPLEFT", 14, -350)
    hp:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -14, 22)
    parent.historyPanel = hp

    local histSep = hp:CreateTexture(nil, "ARTWORK")
    histSep:SetPoint("TOPLEFT", hp, "TOPLEFT", 0, 2)
    histSep:SetPoint("TOPRIGHT", hp, "TOPRIGHT", 0, 2)
    histSep:SetHeight(1)
    histSep:SetColorTexture(0.4, 0.4, 0.4, 0.6)

    local histTitle = hp:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    histTitle:SetPoint("TOPLEFT", hp, "TOPLEFT", 2, 0)
    histTitle:SetText("|cffffff00History|r")

    local hy = -16
    local hItem = hp:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    hItem:SetPoint("TOPLEFT", hp, "TOPLEFT", HIST_COL[2], hy)
    hItem:SetText("Item"); hItem:SetTextColor(1, 0.82, 0)

    local hPrice = hp:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    hPrice:SetPoint("TOPLEFT", hp, "TOPLEFT", HIST_COL[3], hy)
    hPrice:SetText("Last Price"); hPrice:SetTextColor(1, 0.82, 0)

    local hWhen = hp:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    hWhen:SetPoint("TOPLEFT", hp, "TOPLEFT", HIST_COL[4], hy)
    hWhen:SetText("Last Scan"); hWhen:SetTextColor(1, 0.82, 0)

    local hSep = hp:CreateTexture(nil, "ARTWORK")
    hSep:SetPoint("TOPLEFT", hp, "TOPLEFT", 0, hy - 12)
    hSep:SetPoint("TOPRIGHT", hp, "TOPRIGHT", 0, hy - 12)
    hSep:SetHeight(1)
    hSep:SetColorTexture(0.4, 0.4, 0.4, 0.6)

    local scroll = CreateFrame("ScrollFrame", "FlipForgeHistScroll", hp, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", hp, "TOPLEFT", 0, hy - 16)
    scroll:SetPoint("BOTTOMRIGHT", hp, "BOTTOMRIGHT", -22, 0)

    local child = CreateFrame("Frame")
    child:SetWidth(scroll:GetWidth() or (FRAME_WIDTH - 50))
    scroll:SetScrollChild(child)

    -- Build all items: ores (sorted by skill), their gems, then flip pairs
    local allItems = {}
    local seen = {}
    for _, oreID in ipairs(FlipForge.OreOrder) do
        local t = FlipForge.ProspectData[oreID]
        if not seen[oreID] then
            seen[oreID] = true
            table.insert(allItems, { id = oreID, name = t.name, cat = "Ore" })
        end
        local commonList = {}
        for gemID, pct in pairs(t.common) do
            if not seen[gemID] then table.insert(commonList, { id = gemID, pct = pct }) end
        end
        table.sort(commonList, function(a, b) return a.pct > b.pct end)
        for _, g in ipairs(commonList) do
            seen[g.id] = true
            table.insert(allItems, { id = g.id, name = EnsureItemName(g.id) or ("item:" .. g.id), cat = "Common" })
        end
        local rareList = {}
        for gemID, pct in pairs(t.rare) do
            if not seen[gemID] then table.insert(rareList, { id = gemID, pct = pct }) end
        end
        table.sort(rareList, function(a, b) return a.pct > b.pct end)
        for _, g in ipairs(rareList) do
            seen[g.id] = true
            table.insert(allItems, { id = g.id, name = EnsureItemName(g.id) or ("item:" .. g.id), cat = "Rare" })
        end
    end
    for _, flipCat in ipairs(FlipForge.FlipCategories) do
        for _, pair in ipairs(flipCat.pairs) do
            if not seen[pair.small.id] then
                seen[pair.small.id] = true
                table.insert(allItems, { id = pair.small.id, name = pair.small.name, cat = flipCat.name })
            end
            if not seen[pair.big.id] then
                seen[pair.big.id] = true
                table.insert(allItems, { id = pair.big.id, name = pair.big.name, cat = flipCat.name })
            end
        end
    end

    parent.histAllItems = allItems
    parent.histRows = {}
    for i, item in ipairs(allItems) do
        parent.histRows[i] = self:CreateHistoryRow(child, item, -(i - 1) * HIST_ROW_HEIGHT)
    end
    child:SetHeight(#allItems * HIST_ROW_HEIGHT + 4)
end

function UI:CreateHistoryRow(parent, item, yOffset)
    local row = CreateFrame("Button", nil, parent)
    row:SetSize(parent:GetWidth() or (FRAME_WIDTH - 50), HIST_ROW_HEIGHT)
    row:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, yOffset)
    row.itemID   = item.id
    row.itemName = item.name
    row:RegisterForClicks("LeftButtonUp")

    local hl = row:CreateTexture(nil, "BACKGROUND")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.04)
    hl:Hide()

    row:SetScript("OnEnter", function(self) hl:Show(); ShowHistoryTooltip(self, self.itemID) end)
    row:SetScript("OnLeave", function() hl:Hide(); GameTooltip:Hide() end)
    row:SetScript("OnClick", function(self)
        if IsModifiedClick("CHATLINK") then HandleModifiedItemClick(ItemLink(self.itemID)) end
    end)

    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(16, 16)
    row.icon:SetPoint("LEFT", row, "LEFT", HIST_COL[1], 0)
    local _, _, _, _, _, _, _, _, _, tex = GetItemInfo(item.id)
    if tex then
        row.icon:SetTexture(tex)
    else
        row.icon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
        local it = Item:CreateFromItemID(item.id)
        it:ContinueOnItemLoad(function()
            local _, _, _, _, _, _, _, _, _, t = GetItemInfo(item.id)
            if t then row.icon:SetTexture(t) end
        end)
    end

    local catColor = "|cffffff00"
    if item.cat == "Ore" then catColor = "|cff00ccff"
    elseif item.cat == "Rare" then catColor = "|cff9966ff"
    elseif item.cat == "Essences" or item.cat == "Primals" then catColor = "|cff88ccff" end

    row.nameText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.nameText:SetPoint("LEFT", row, "LEFT", HIST_COL[2], 0)
    row.nameText:SetWidth(HIST_COL[3] - HIST_COL[2] - 5)
    row.nameText:SetJustifyH("LEFT")
    row.nameText:SetText(catColor .. item.name .. "|r")

    row.priceText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.priceText:SetPoint("LEFT", row, "LEFT", HIST_COL[3], 0)
    row.priceText:SetWidth(HIST_COL[4] - HIST_COL[3] - 5)
    row.priceText:SetJustifyH("LEFT")
    row.priceText:SetText("|cff888888--|r")

    row.whenText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.whenText:SetPoint("LEFT", row, "LEFT", HIST_COL[4], 0)
    row.whenText:SetWidth(70)
    row.whenText:SetJustifyH("LEFT")
    row.whenText:SetText("")

    row.chartBtn = CreateFrame("Button", nil, row)
    row.chartBtn:SetSize(16, 16)
    row.chartBtn:SetPoint("RIGHT", row, "RIGHT", -4, 0)
    row.chartBtn:SetNormalTexture("Interface\\Buttons\\UI-GuildButton-PublicNote-Up")
    row.chartBtn:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
    row.chartBtn:SetScript("OnClick", function()
        UI:ShowChart(item.id)
    end)
    row.chartBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Show price history chart", 1, 1, 1)
        GameTooltip:Show()
    end)
    row.chartBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

    return row
end

function UI:UpdateHistory()
    if not self.frame or not self.frame.histRows then return end
    local now = time()
    for i, row in ipairs(self.frame.histRows) do
        local item = self.frame.histAllItems[i]
        local h = FlipForgeDB and FlipForgeDB.history and FlipForgeDB.history[item.id]
        if h and #h > 0 then
            local last = h[#h]
            row.priceText:SetText(MoneyToCoins(last.p))
            row.whenText:SetText(FormatAge(now - last.t))
        else
            row.priceText:SetText("|cff888888--|r")
            row.whenText:SetText("|cff888888never|r")
        end
    end
end

---------------------------------------------------------------------------
-- Prospecting results display
---------------------------------------------------------------------------
function UI:ShowProspectResults(rawPrices, onlyOreID)
    if not self.frame then return end
    local out = self.frame.prospectOut
    out:Clear()
    local prices = FlipForge:GetEffectivePrices(rawPrices)

    local function PrintOne(oreID)
        local res = FlipForge:ComputeEVForOre(oreID, prices)
        local oreLink = ItemLink(oreID)
        local oreUnit = prices[oreID]
        local icon = ItemIcon(oreID, 16)
        local DB = FlipForgeDB or {}
        local oreOv = (DB.priceOverrides and DB.priceOverrides[oreID]) and " |cffffcc00*|r" or ""

        if not oreUnit then
            out:AddMessage(string.format("%s %s  -  |cffff5555No price found on AH|r", icon, oreLink))
            return
        end
        if not res or not res.ok then
            out:AddMessage(string.format("%s %s  -  |cffff5555%s|r", icon, oreLink, res and res.reason or "?"))
            return
        end

        local pColor
        if res.profitPct >= 20 then pColor = "|cff00ff00"
        elseif res.profitPct >= 5 then pColor = "|cff88dd00"
        elseif res.profitPct >= 0 then pColor = "|cffcccc00"
        elseif res.profitPct >= -10 then pColor = "|cffffaa00"
        else pColor = "|cffff4444" end
        local sign = res.profit >= 0 and "+" or ""

        out:AddMessage(string.format("%s %s%s   |cff666666(skill %d)|r",
            icon, oreLink, oreOv, FlipForge.ProspectData[oreID].skill))
        out:AddMessage(string.format("      Cost (5 ore): %s   |   EV (net): %s",
            MoneyToCoins(res.cost), MoneyToCoins(res.evNet)))
        out:AddMessage(string.format("      Profit: %s%s%s|r   %s(%s%.1f%%)|r",
            pColor, sign, MoneyToCoins(res.profit), pColor, sign, res.profitPct))
        out:AddMessage(" ")
    end

    if onlyOreID then
        PrintOne(onlyOreID)
    else
        for _, oreID in ipairs(FlipForge.OreOrder) do PrintOne(oreID) end
    end
end

function UI:ShowProspectDetails(oreID)
    if not self.frame or not self.frame.lastProspectPrices then return end
    local prices = FlipForge:GetEffectivePrices(self.frame.lastProspectPrices)
    local t = FlipForge.ProspectData[oreID]
    if not t then return end
    local out = self.frame.prospectOut
    out:Clear()

    local DB = FlipForgeDB or {}
    local oreLink = ItemLink(oreID)
    local oreUnit = prices[oreID]
    local icon = ItemIcon(oreID, 18)

    out:AddMessage(string.format("%s  %s   |cff666666(Jewelcrafting %d)|r", icon, oreLink, t.skill))
    out:AddMessage("|cff444444" .. string.rep("-", 60) .. "|r")

    if oreUnit then
        local oreOvTag = (DB.priceOverrides and DB.priceOverrides[oreID]) and "  |cffffcc00(edited)|r" or ""
        out:AddMessage(string.format("  Ore unit price:  %s%s", MoneyToCoins(oreUnit), oreOvTag))
        out:AddMessage(string.format("  Cost per prospect (5 ore):  %s", MoneyToCoins(5 * oreUnit)))
    else
        out:AddMessage("  |cffff5555No ore price found on AH|r")
        return
    end
    out:AddMessage(" ")

    out:AddMessage("|cffffff00  Common gems|r  |cff888888(guaranteed 1 per prospect)|r")
    local commonGems = {}
    for gemID, pct in pairs(t.common) do table.insert(commonGems, { id = gemID, pct = pct }) end
    table.sort(commonGems, function(a, b) return a.pct > b.pct end)
    for _, gem in ipairs(commonGems) do
        local gLink = ItemLink(gem.id)
        local gIcon = ItemIcon(gem.id, 14)
        local gPrice = prices[gem.id]
        local expectedCount = DB.config and DB.config.expectedCommonCount or 1.0
        local ev = gPrice and (gem.pct * gPrice * expectedCount) or 0
        local gOv = (DB.priceOverrides and DB.priceOverrides[gem.id]) and " |cffffcc00(edited)|r" or ""
        out:AddMessage(string.format("    %s %s%s", gIcon, gLink, gOv))
        out:AddMessage(string.format("         Drop: |cffffff00%.0f%%|r   Price: %s   EV: |cff88ccff%s|r",
            gem.pct * 100, gPrice and MoneyToCoins(gPrice) or "|cff555555--|r", MoneyToCoins(ev)))
    end
    out:AddMessage(" ")

    out:AddMessage("|cff9966ff  Rare gems|r  |cff888888(bonus roll on top of common)|r")
    local rareGems = {}
    for gemID, pct in pairs(t.rare) do table.insert(rareGems, { id = gemID, pct = pct }) end
    table.sort(rareGems, function(a, b) return a.pct > b.pct end)
    for _, gem in ipairs(rareGems) do
        local gLink = ItemLink(gem.id)
        local gIcon = ItemIcon(gem.id, 14)
        local gPrice = prices[gem.id]
        local ev = gPrice and (gem.pct * gPrice) or 0
        local gOv = (DB.priceOverrides and DB.priceOverrides[gem.id]) and " |cffffcc00(edited)|r" or ""
        out:AddMessage(string.format("    %s %s%s", gIcon, gLink, gOv))
        out:AddMessage(string.format("         Drop: |cffffff00%.1f%%|r   Price: %s   EV: |cff88ccff%s|r",
            gem.pct * 100, gPrice and MoneyToCoins(gPrice) or "|cff555555--|r", MoneyToCoins(ev)))
    end
    out:AddMessage(" ")

    out:AddMessage("|cff444444" .. string.rep("-", 60) .. "|r")
    local res = FlipForge:ComputeEVForOre(oreID, prices)
    if res and res.ok then
        out:AddMessage(string.format("  EV (gross): %s", MoneyToCoins(res.evGross)))
        out:AddMessage(string.format("  EV (net, after %.0f%% AH cut): %s",
            (DB.config and DB.config.ahCut or 0.05) * 100, MoneyToCoins(res.evNet)))
        local pColor = res.profit >= 0 and "|cff00ff00" or "|cffff4444"
        local sign = res.profit >= 0 and "+" or ""
        out:AddMessage(string.format("  Profit per prospect: %s%s%s|r  %s(%s%.1f%%)|r",
            pColor, sign, MoneyToCoins(res.profit), pColor, sign, res.profitPct))
    end
    out:AddMessage(" ")
    out:AddMessage("|cff666666Click 'Summary' to go back. 'Edit' to override prices.|r")
end

---------------------------------------------------------------------------
-- Update flip results + opportunities
---------------------------------------------------------------------------
function UI:UpdateFlipResults()
    if not self.frame then return end
    local scanner = FlipForge.Scanner
    local DB = FlipForgeDB or {}
    local ahCut = DB.config and DB.config.ahCut or 0.05

    for ci, cat in ipairs(FlipForge.FlipCategories) do
        local ratio = cat.ratio
        local sAbbr = cat.smallLabel:sub(1, 1)
        local bAbbr = cat.bigLabel:sub(1, 1)

        for pi, pair in ipairs(cat.pairs) do
            local row = self.frame.flipCatRows[ci][pi]
            local sp = scanner:GetPrice(pair.small.id)
            local bp = scanner:GetPrice(pair.big.id)

            row.smallText:SetText(sp and FormatMoney(sp) or "|cff888888--|r")
            row.bigText:SetText(bp and FormatMoney(bp) or "|cff888888--|r")

            if sp and bp then
                local costN = sp * ratio
                local combineProfit = bp * (1 - ahCut) - costN

                if cat.combineOnly then
                    if combineProfit > 0 then
                        local pct = math.floor(combineProfit / costN * 100 + 0.5)
                        row.actionText:SetText("|cff33ee55" .. ratio .. sAbbr .. "->1" .. bAbbr .. "|r +" .. FormatMoney(combineProfit) .. " |cff88ff88(" .. pct .. "%)|r")
                    else
                        row.actionText:SetText("|cffcc3333No flip|r")
                    end
                else
                    local splitProfit = sp * ratio * (1 - ahCut) - bp
                    if combineProfit > 0 and combineProfit >= splitProfit then
                        local pct = math.floor(combineProfit / costN * 100 + 0.5)
                        row.actionText:SetText("|cff33ee55" .. ratio .. sAbbr .. "->1" .. bAbbr .. "|r +" .. FormatMoney(combineProfit) .. " |cff88ff88(" .. pct .. "%)|r")
                    elseif splitProfit > 0 then
                        local pct = math.floor(splitProfit / bp * 100 + 0.5)
                        row.actionText:SetText("|cff33ee551" .. bAbbr .. "->" .. ratio .. sAbbr .. "|r +" .. FormatMoney(splitProfit) .. " |cff88ff88(" .. pct .. "%)|r")
                    else
                        row.actionText:SetText("|cffcc3333No flip|r")
                    end
                end
            else
                row.actionText:SetText(sp == nil and bp == nil and "|cff888888No data|r" or "|cff888888Partial|r")
            end

            local opp = scanner:GetOpportunity(ci, pi)
            if opp then
                local pct = math.floor(opp.profit / opp.totalCost * 100 + 0.5)
                local sideAbbr = opp.side == "small" and sAbbr or bAbbr
                row.oppText:SetText("|cffffa000" .. opp.totalUnits .. sideAbbr .. "|r " .. FormatMoney(opp.totalCost) .. " -> |cff33ee55+" .. FormatMoney(opp.profit) .. " (" .. pct .. "%)|r")
                row.oppText:Show()
                row.buyBtn:Show()
            else
                row.oppText:SetText("")
                row.oppText:Hide()
                row.buyBtn:Hide()
            end
        end
    end
end

---------------------------------------------------------------------------
-- Scanning / buying state
---------------------------------------------------------------------------
function UI:SetAllButtons(enabled)
    if not self.frame then return end
    local f = self.frame
    if enabled then
        f.prospectButtons.scanOne:Enable(); f.prospectButtons.scanAll:Enable()
        for _, rows in ipairs(f.flipCatRows) do
            for _, row in ipairs(rows) do row.refreshBtn:Enable(); row.buyBtn:Enable() end
        end
    else
        f.prospectButtons.scanOne:Disable(); f.prospectButtons.scanAll:Disable()
        for _, rows in ipairs(f.flipCatRows) do
            for _, row in ipairs(rows) do row.refreshBtn:Disable(); row.buyBtn:Disable() end
        end
    end
end

function UI:SetScanning(active)
    if not self.frame then return end
    if active then
        self:SetAllButtons(false)
        self.frame.progressBar:Show()
        self.frame.progressBar:SetValue(0)
        self.frame.progressBar:SetStatusBarColor(0.26, 0.65, 1.0, 0.9)
        self.frame.progressText:SetText("Scanning...")
        self.frame.footer:SetText("Querying live AH prices...")
    else
        self:SetAllButtons(true)
        self.frame.progressBar:Hide()
    end
end

function UI:SetBuying(active)
    if not self.frame then return end
    if active then
        self:SetAllButtons(false)
        self.frame.footer:SetText("Purchasing underpriced auctions...")
    else
        self:SetAllButtons(true)
    end
end

function UI:UpdateProgress(done, total)
    if not self.frame then return end
    if total == 0 then return end
    self.frame.progressBar:SetValue(done / total)
    self.frame.progressText:SetText(string.format("Scanning... %d / %d", done, total))
end

function UI:ShowScanComplete()
    if not self.frame then return end
    self:SetScanning(false)
    self.frame.progressBar:Show()
    self.frame.progressBar:SetValue(1)
    self.frame.progressBar:SetStatusBarColor(0.2, 0.8, 0.2, 0.9)
    self.frame.progressText:SetText("Scan complete!")
    self.frame.footer:SetText("Scan complete. Hover a row for details.")
    C_Timer.After(5, function()
        if not FlipForge.Scanner:IsScanning() and self.frame then
            self.frame.progressBar:Hide()
        end
    end)
    self:UpdateHistory()
end

function UI:ShowAborted()
    if not self.frame then return end
    self:SetScanning(false)
    self.frame.footer:SetText("Scan cancelled (AH closed).")
end

function UI:RefreshFooter()
    if not self.frame then return end
    local DB = FlipForgeDB or {}
    local ts = DB.priceCacheTime
    local cacheStr = ts and ("Last scan: " .. FormatAge(time() - ts)) or "No cached data"
    local ovCount = 0
    if DB.priceOverrides then for _ in pairs(DB.priceOverrides) do ovCount = ovCount + 1 end end
    local ovStr = ovCount > 0 and string.format("  |  |cffffcc00%d override(s)|r", ovCount) or ""
    self.frame.footer:SetText(string.format("Mode: %s  |  AH cut: %.0f%%  |  %s%s  |  /ff",
        DB.config and DB.config.scanMode or "first_page",
        (DB.config and DB.config.ahCut or 0.05) * 100,
        cacheStr, ovStr))
end

---------------------------------------------------------------------------
-- Show / hide / toggle
---------------------------------------------------------------------------
function UI:Show()
    if not self.frame then self:CreateMainFrame() end
    self.frame:Show()

    if FlipForgeDB and FlipForgeDB.flipPrices then
        for id, price in pairs(FlipForgeDB.flipPrices) do
            if not FlipForge.Scanner:GetPrice(id) then
                FlipForge.Scanner.prices[id] = price
            end
        end
        self:UpdateFlipResults()
    end

    if FlipForgeDB and FlipForgeDB.priceCache then
        local cached = FlipForgeDB.priceCache
        local prices = {}
        for id, p in pairs(cached) do
            if p then prices[id] = p end
        end
        if next(prices) then
            self.frame.lastProspectPrices = self.frame.lastProspectPrices or prices
            self.frame.prospectButtons.detailBtn:Enable()
            self.frame.prospectButtons.editBtn:Enable()
        end
    end

    self:UpdateHistory()
    self:RefreshFooter()
end

function UI:Hide()
    if self.frame then self.frame:Hide() end
end

function UI:Toggle()
    if self.frame and self.frame:IsShown() then self:Hide() else self:Show() end
end

---------------------------------------------------------------------------
-- Price editor (for prospecting items)
---------------------------------------------------------------------------
function UI:CreatePriceEditor()
    local editor = CreateFrame("Frame", "FlipForgePriceEditor", UIParent, "BasicFrameTemplateWithInset")
    editor:SetSize(400, 100)
    editor:SetPoint("CENTER", UIParent, "CENTER", 260, 0)
    editor:Hide()
    editor:SetFrameStrata("DIALOG")
    editor:SetMovable(true)
    editor:EnableMouse(true)
    editor:RegisterForDrag("LeftButton")
    editor:SetScript("OnDragStart", editor.StartMoving)
    editor:SetScript("OnDragStop", editor.StopMovingOrSizing)

    editor.title = editor:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    editor.title:SetPoint("LEFT", editor.TitleBg, "LEFT", 10, 0)
    editor.title:SetText("Edit Prices")

    editor.content = CreateFrame("Frame", nil, editor)
    editor.content:SetPoint("TOPLEFT", editor, "TOPLEFT", 12, -30)
    editor.content:SetPoint("RIGHT", editor, "RIGHT", -12, 0)

    editor.rows = {}
    editor.saveBtn = CreateFrame("Button", nil, editor, "UIPanelButtonTemplate")
    editor.saveBtn:SetSize(110, 22)
    editor.saveBtn:SetText("Save & Close")

    editor.resetBtn = CreateFrame("Button", nil, editor, "UIPanelButtonTemplate")
    editor.resetBtn:SetSize(100, 22)
    editor.resetBtn:SetText("Reset All")

    local function MakeEditorRow(parent, idx)
        local row = {}
        row.frame = CreateFrame("Frame", nil, parent)
        row.frame:SetSize(370, 28)

        row.icon = row.frame:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(18, 18)
        row.icon:SetPoint("LEFT", row.frame, "LEFT", 0, 0)

        row.name = row.frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.name:SetPoint("LEFT", row.icon, "RIGHT", 4, 0)
        row.name:SetWidth(140)
        row.name:SetJustifyH("LEFT")

        row.linkBtn = CreateFrame("Button", nil, row.frame)
        row.linkBtn:SetPoint("LEFT", row.frame, "LEFT", 0, 0)
        row.linkBtn:SetSize(162, 22)
        row.linkBtn:SetScript("OnEnter", function(self)
            if self.itemID then
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:SetHyperlink("item:" .. self.itemID)
                GameTooltip:Show()
            end
        end)
        row.linkBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
        row.linkBtn:SetScript("OnClick", function(self)
            if self.itemID and IsModifiedClick("CHATLINK") then
                ChatEdit_InsertLink(ItemLink(self.itemID))
            end
        end)
        row.linkBtn:RegisterForClicks("LeftButtonUp")

        row.pctText = row.frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        row.pctText:SetPoint("LEFT", row.frame, "LEFT", 166, 0)
        row.pctText:SetWidth(50)
        row.pctText:SetJustifyH("RIGHT")

        row.editBox = CreateFrame("EditBox", "FlipForgeEditBox" .. idx, row.frame, "InputBoxTemplate")
        row.editBox:SetSize(100, 18)
        row.editBox:SetPoint("LEFT", row.frame, "LEFT", 224, 0)
        row.editBox:SetAutoFocus(false)
        row.editBox:SetFontObject(GameFontHighlightSmall)

        row.resetBtn = CreateFrame("Button", nil, row.frame, "UIPanelButtonTemplate")
        row.resetBtn:SetSize(44, 18)
        row.resetBtn:SetPoint("LEFT", row.editBox, "RIGHT", 4, 0)
        row.resetBtn:SetText("x")

        return row
    end

    function editor:Open(oreID, rawPrices)
        local t = FlipForge.ProspectData[oreID]
        if not t then return end
        self.oreID = oreID
        self.rawPrices = rawPrices
        local DB = FlipForgeDB or {}

        local items = {{ id = oreID, pct = nil, cat = "Ore" }}
        for gemID, pct in pairs(t.common) do
            table.insert(items, { id = gemID, pct = pct, cat = "Common" })
        end
        for gemID, pct in pairs(t.rare) do
            table.insert(items, { id = gemID, pct = pct, cat = "Rare" })
        end
        table.sort(items, function(a, b)
            local ord = { Ore = 1, Common = 2, Rare = 3 }
            if ord[a.cat] ~= ord[b.cat] then return ord[a.cat] < ord[b.cat] end
            return a.id < b.id
        end)
        self.items = items

        local yOff = 0
        local lastCat = nil
        for i, item in ipairs(items) do
            if item.cat ~= lastCat then
                lastCat = item.cat
                local hdr = self.rows["hdr_" .. item.cat]
                if not hdr then
                    hdr = self.content:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                    hdr:SetJustifyH("LEFT"); hdr:SetWidth(370)
                    self.rows["hdr_" .. item.cat] = hdr
                end
                hdr:SetPoint("TOPLEFT", self.content, "TOPLEFT", 0, yOff)
                local catColor = item.cat == "Rare" and "|cff9966ff" or item.cat == "Common" and "|cffffff00" or "|cff00ccff"
                hdr:SetText(catColor .. item.cat .. "|r")
                hdr:Show()
                yOff = yOff - 18
            end

            local row = self.rows[i]
            if not row then
                row = MakeEditorRow(self.content, i)
                self.rows[i] = row
            end

            local itemName = EnsureItemName(item.id) or ("item:" .. item.id)
            local iconTex = GetItemIcon(item.id)
            if iconTex then row.icon:SetTexture(iconTex) end
            row.name:SetText(itemName)
            row.pctText:SetText(item.pct and string.format("%.1f%%", item.pct * 100) or "")

            local scanned = rawPrices and rawPrices[item.id] or nil
            local override = DB.priceOverrides and DB.priceOverrides[item.id]
            local current = override or scanned
            row.editBox:SetText(current and MoneyToString(current) or "")
            if override then row.name:SetText("|cffffcc00" .. itemName .. "|r") end

            row.frame:SetPoint("TOPLEFT", self.content, "TOPLEFT", 4, yOff)
            row.frame:Show()
            row.itemID = item.id
            row.linkBtn.itemID = item.id

            local theRow = row
            row.resetBtn:SetScript("OnClick", function()
                if DB.priceOverrides then DB.priceOverrides[item.id] = nil end
                local sp = rawPrices and rawPrices[item.id] or nil
                theRow.editBox:SetText(sp and MoneyToString(sp) or "")
                theRow.name:SetText(itemName)
            end)

            yOff = yOff - 28
        end

        for k, row in pairs(self.rows) do
            if type(k) == "number" and k > #items then row.frame:Hide() end
        end

        local totalH = math.abs(yOff) + 60
        self:SetHeight(math.min(totalH + 40, 600))
        self.saveBtn:SetPoint("BOTTOMRIGHT", self, "BOTTOMRIGHT", -12, 10)
        self.resetBtn:SetPoint("BOTTOMLEFT", self, "BOTTOMLEFT", 12, 10)

        local oreName = EnsureItemName(oreID) or t.name
        self.title:SetText(ItemIcon(oreID, 16) .. " Edit: " .. oreName)
        self:Show()
    end

    editor.saveBtn:SetScript("OnClick", function()
        local DB = FlipForgeDB or {}
        DB.priceOverrides = DB.priceOverrides or {}
        for i, item in ipairs(editor.items or {}) do
            local row = editor.rows[i]
            if row and row.frame:IsShown() then
                local parsed = ParseMoneyInput(row.editBox:GetText())
                if parsed then
                    local scanned = editor.rawPrices and editor.rawPrices[item.id] or nil
                    if scanned and parsed == math.floor(scanned + 0.5) then
                        DB.priceOverrides[item.id] = nil
                    else
                        DB.priceOverrides[item.id] = parsed
                    end
                else
                    DB.priceOverrides[item.id] = nil
                end
            end
        end
        editor:Hide()
        UI:RefreshFooter()
        local f = UI.frame
        if f and f.lastProspectPrices then
            if f.prospectViewMode == "details" then
                UI:ShowProspectDetails(f.selectedOre)
            else
                UI:ShowProspectResults(f.lastProspectPrices, f.lastOnlyOreID)
            end
        end
    end)

    editor.resetBtn:SetScript("OnClick", function()
        local DB = FlipForgeDB or {}
        for _, item in ipairs(editor.items or {}) do
            if DB.priceOverrides then DB.priceOverrides[item.id] = nil end
        end
        editor:Open(editor.oreID, editor.rawPrices)
    end)

    self.priceEditor = editor
end

---------------------------------------------------------------------------
-- Auto-prospect window
---------------------------------------------------------------------------
function UI:CreateAutoProspectWindow()
    local _getNumSlots = (C_Container and C_Container.GetContainerNumSlots) or GetContainerNumSlots
    local _useNewAPI = C_Container and C_Container.GetContainerItemInfo and true or false

    local function CountItemInBags(itemID)
        local count = 0
        for bag = 0, 4 do
            local numSlots = _getNumSlots(bag) or 0
            for slot = 1, numSlots do
                local slotID, qty
                if _useNewAPI then
                    local info = C_Container.GetContainerItemInfo(bag, slot)
                    if info then slotID = info.itemID; qty = info.stackCount end
                else
                    slotID = GetContainerItemID(bag, slot)
                    if slotID then
                        local _, c = GetContainerItemInfo(bag, slot)
                        qty = c
                    end
                end
                if slotID == itemID then count = count + (qty or 0) end
            end
        end
        return count
    end

    local function GetOresInBags()
        local ores = {}
        for oreID, t in pairs(FlipForge.ProspectData) do
            local c = CountItemInBags(oreID)
            if c >= 5 then
                table.insert(ores, { id = oreID, count = c, name = t.name, skill = t.skill })
            end
        end
        table.sort(ores, function(a, b) return a.skill < b.skill end)
        return ores
    end

    local AP = { running = false, oreID = nil, prospected = 0, savedAutoLoot = nil, session = { gems = {}, startTime = 0 } }
    local prospectingName = GetSpellInfo(31252) or "Prospecting"

    local frame = CreateFrame("Frame", "FlipForgeAutoFrame", UIParent, "BasicFrameTemplateWithInset")
    frame:SetSize(320, 260)
    frame:SetPoint("CENTER", UIParent, "CENTER", 0, 50)
    frame:Hide()
    frame:SetMovable(true); frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    frame:SetFrameStrata("DIALOG")

    frame.title = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    frame.title:SetPoint("LEFT", frame.TitleBg, "LEFT", 10, 0)
    frame.title:SetText("|TInterface\\Icons\\INV_Misc_Gem_02:16:16:0:0|t Auto-Prospect")

    frame.oreIdx = 1; frame.oreList = {}
    frame.oreIcon = frame:CreateTexture(nil, "ARTWORK")
    frame.oreIcon:SetSize(28, 28)
    frame.oreIcon:SetPoint("TOPLEFT", frame, "TOPLEFT", 16, -36)

    frame.prevOre = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    frame.prevOre:SetSize(28, 28); frame.prevOre:SetPoint("LEFT", frame.oreIcon, "RIGHT", 6, 0); frame.prevOre:SetText("<")

    frame.oreText = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    frame.oreText:SetPoint("LEFT", frame.prevOre, "RIGHT", 6, 0); frame.oreText:SetWidth(160); frame.oreText:SetJustifyH("CENTER")

    frame.nextOre = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    frame.nextOre:SetSize(28, 28); frame.nextOre:SetPoint("LEFT", frame.oreText, "RIGHT", 6, 0); frame.nextOre:SetText(">")

    frame.countText = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    frame.countText:SetPoint("TOP", frame, "TOP", 0, -70)

    local btn = CreateFrame("Button", "FlipForgeProspectBtn", frame, "SecureActionButtonTemplate")
    btn:RegisterForClicks("AnyDown", "AnyUp")
    btn:SetSize(260, 44); btn:SetPoint("TOP", frame, "TOP", 0, -95)
    btn:SetNormalFontObject(GameFontNormalLarge); btn:SetHighlightFontObject(GameFontHighlightLarge); btn:SetDisabledFontObject(GameFontDisableLarge)

    do
        local nt = btn:CreateTexture(); nt:SetTexture("Interface\\Buttons\\UI-Panel-Button-Up"); nt:SetTexCoord(0, 0.625, 0, 0.6875); nt:SetAllPoints(); btn:SetNormalTexture(nt)
        local ht = btn:CreateTexture(); ht:SetTexture("Interface\\Buttons\\UI-Panel-Button-Highlight"); ht:SetTexCoord(0, 0.625, 0, 0.6875); ht:SetAllPoints(); btn:SetHighlightTexture(ht)
        local pt = btn:CreateTexture(); pt:SetTexture("Interface\\Buttons\\UI-Panel-Button-Down"); pt:SetTexCoord(0, 0.625, 0, 0.6875); pt:SetAllPoints(); btn:SetPushedTexture(pt)
    end
    btn:SetText("Prospect!"); btn:Disable()
    frame.prospectBtn = btn

    frame.progressText = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    frame.progressText:SetPoint("TOP", btn, "BOTTOM", 0, -10); frame.progressText:SetText("")

    frame.statusText = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    frame.statusText:SetPoint("TOP", frame.progressText, "BOTTOM", 0, -6); frame.statusText:SetWidth(280)
    frame.statusText:SetText("Select an ore, then spam-click the button.\nAuto-loot is enabled while prospecting.")

    frame.stopBtn = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    frame.stopBtn:SetSize(90, 22); frame.stopBtn:SetPoint("BOTTOM", frame, "BOTTOM", 0, 10); frame.stopBtn:SetText("Stop"); frame.stopBtn:Hide()

    local function RefreshSelector()
        if #frame.oreList == 0 then return end
        local ore = frame.oreList[frame.oreIdx]
        if not ore then return end
        local name = EnsureItemName(ore.id) or ore.name
        local icon = GetItemIcon(ore.id)
        frame.oreText:SetText("|cff00ccff" .. name .. "|r")
        if icon then frame.oreIcon:SetTexture(icon) end
        local prospects = math.floor(ore.count / 5)
        frame.countText:SetText(string.format("|cffffff00%d|r in bags  =  |cff00ff00%d|r prospects", ore.count, prospects))
        AP.oreID = ore.id
        if not InCombatLockdown() then
            if prospects >= 1 then
                btn:SetAttribute("type", "macro")
                btn:SetAttribute("macrotext", "/cast " .. prospectingName .. "\n/use " .. name)
                btn:Enable()
            else
                btn:SetAttribute("macrotext", ""); btn:Disable()
            end
        end
    end

    local function RefreshOreList()
        frame.oreList = GetOresInBags()
        if #frame.oreList == 0 then
            frame.oreText:SetText("|cffff8888No ore (need 5+)|r")
            frame.oreIcon:SetTexture(nil); frame.countText:SetText("")
            if not InCombatLockdown() then btn:SetAttribute("macrotext", ""); btn:Disable() end
            AP.oreID = nil
            return false
        end
        if frame.oreIdx > #frame.oreList then frame.oreIdx = 1 end
        return true
    end

    local function PrintSessionSummary()
        if AP.prospected < 1 then return nil end
        local prices = UI.frame and UI.frame.lastProspectPrices and FlipForge:GetEffectivePrices(UI.frame.lastProspectPrices) or {}
        local orePrice = prices[AP.oreID] or 0
        local oreCount = AP.prospected * 5
        local oreCost  = oreCount * orePrice
        local elapsed  = time() - (AP.session.startTime or time())
        local DB = FlipForgeDB or {}

        print(" ")
        print("|cff00ccff== FlipForge - Session Summary ==|r")
        print(string.format("  %s %s  x%d   Cost: %s", ItemIcon(AP.oreID, 14), ItemLink(AP.oreID), oreCount, MoneyToCoins(oreCost)))
        if orePrice == 0 then print("  |cffff8888(ore price unknown - scan AH first for accurate ROI)|r") end
        if elapsed > 0 then
            print(string.format("  Prospects: %d  |  Time: %dm%02ds", AP.prospected, math.floor(elapsed / 60), elapsed % 60))
        end

        local totalValue = 0
        local gemList = {}
        for gemID, count in pairs(AP.session.gems) do
            local gp = prices[gemID] or 0
            local val = count * gp
            totalValue = totalValue + val
            table.insert(gemList, { id = gemID, count = count, value = val, unit = gp })
        end
        table.sort(gemList, function(a, b) return a.value > b.value end)

        if #gemList > 0 then
            print("  |cffffff00Gems looted:|r")
            for _, g in ipairs(gemList) do
                print(string.format("    %s %s  x%d  @ %s  =  %s", ItemIcon(g.id, 14), ItemLink(g.id), g.count, MoneyToCoins(g.unit), MoneyToCoins(g.value)))
            end
        else
            print("  |cff888888No gems tracked.|r")
        end

        local cut = DB.config and DB.config.ahCut or 0.05
        local netValue = totalValue * (1 - cut)
        local profit = netValue - oreCost
        local pct = oreCost > 0 and (profit / oreCost * 100) or 0
        local col = profit >= 0 and "|cff00ff00" or "|cffff4444"
        local sign = profit >= 0 and "+" or ""
        print(string.format("  Gross: %s  |  Net (-%.0f%% AH): %s", MoneyToCoins(totalValue), cut * 100, MoneyToCoins(netValue)))
        print(string.format("  %sProfit: %s%s  (%s%.1f%%)|r", col, sign, MoneyToCoins(profit), sign, pct))
        print("|cff00ccff====================================|r")
        return profit, col, sign
    end

    local function FinishSession()
        if not AP.running then return end
        local profit, col, sign = PrintSessionSummary()
        AP.running = false
        if AP.savedAutoLoot ~= nil then SetCVar("autoLootDefault", AP.savedAutoLoot); AP.savedAutoLoot = nil end
        frame.stopBtn:Hide()
        if AP.prospected > 0 and profit then
            frame.statusText:SetText(string.format("|cff00ff00Done!|r %d prospect(s)  %s%s%s|r", AP.prospected, col, sign, MoneyToCoins(profit)))
        elseif AP.prospected > 0 then
            frame.statusText:SetText(string.format("|cff00ff00Done!|r %d prospect(s).", AP.prospected))
        else
            frame.statusText:SetText("Select an ore, then spam-click the button.\nAuto-loot is enabled while prospecting.")
        end
        if RefreshOreList() then RefreshSelector() end
    end

    local function UpdateProgress()
        if not AP.oreID then return end
        local remaining = CountItemInBags(AP.oreID)
        local prospectsLeft = math.floor(remaining / 5)
        frame.progressText:SetText(string.format("Done: |cff00ff00%d|r   |   Remaining: |cffffff00%d|r ore (%d left)", AP.prospected, remaining, prospectsLeft))
        local ore = frame.oreList[frame.oreIdx]
        if ore then ore.count = remaining end
        if prospectsLeft < 1 and AP.running then FinishSession() else RefreshSelector() end
    end

    frame.prevOre:SetScript("OnClick", function()
        if AP.running or #frame.oreList == 0 then return end
        frame.oreIdx = ((frame.oreIdx - 2) % #frame.oreList) + 1
        local ore = frame.oreList[frame.oreIdx]
        if ore then ore.count = CountItemInBags(ore.id) end
        RefreshSelector()
    end)
    frame.nextOre:SetScript("OnClick", function()
        if AP.running or #frame.oreList == 0 then return end
        frame.oreIdx = (frame.oreIdx % #frame.oreList) + 1
        local ore = frame.oreList[frame.oreIdx]
        if ore then ore.count = CountItemInBags(ore.id) end
        RefreshSelector()
    end)

    btn:SetScript("PreClick", function()
        if InCombatLockdown() or not AP.oreID then return end
        if not AP.running then
            AP.savedAutoLoot = GetCVar("autoLootDefault")
            SetCVar("autoLootDefault", "1")
        end
    end)
    btn:SetScript("PostClick", function()
        if not AP.oreID then return end
        if not AP.running then
            AP.running = true; AP.prospected = 0; AP.session = { gems = {}, startTime = time() }
            frame.stopBtn:Show()
            frame.statusText:SetText("|cff00ff00Prospecting...|r Keep clicking!")
        end
    end)

    frame.stopBtn:SetScript("OnClick", function() FinishSession() end)

    frame:SetScript("OnShow", function()
        AP.running = false; AP.prospected = 0; AP.session = { gems = {}, startTime = 0 }
        frame.progressText:SetText("")
        frame.statusText:SetText("Select an ore, then spam-click the button.\nAuto-loot is enabled while prospecting.")
        frame.stopBtn:Hide()
        if RefreshOreList() then RefreshSelector() end
    end)
    frame:SetScript("OnHide", function()
        if AP.running then FinishSession() end
    end)

    local ev = CreateFrame("Frame")
    ev:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED")
    ev:RegisterEvent("LOOT_CLOSED")
    ev:RegisterEvent("CHAT_MSG_LOOT")
    ev:RegisterEvent("BAG_UPDATE")
    ev:RegisterEvent("PLAYER_REGEN_ENABLED")
    ev:SetScript("OnEvent", function(_, event, ...)
        if event == "UNIT_SPELLCAST_SUCCEEDED" then
            if not AP.running then return end
            local unit = ...
            if unit ~= "player" then return end
            for i = 2, select('#', ...) do
                if select(i, ...) == 31252 then AP.prospected = AP.prospected + 1; break end
            end
        elseif event == "LOOT_CLOSED" then
            if not AP.running then return end
            C_Timer.After(0.4, function() if frame:IsShown() then UpdateProgress() end end)
        elseif event == "CHAT_MSG_LOOT" then
            if not AP.running then return end
            local msg = ...
            local itemID = tonumber(msg:match("|Hitem:(%d+)"))
            if itemID and FlipForge.GemIDs[itemID] then
                local qty = tonumber(msg:match("x(%d+)")) or 1
                AP.session.gems[itemID] = (AP.session.gems[itemID] or 0) + qty
            end
        elseif event == "BAG_UPDATE" then
            if frame:IsShown() and not AP.running then
                if RefreshOreList() then RefreshSelector() end
            end
        elseif event == "PLAYER_REGEN_ENABLED" then
            if frame:IsShown() then RefreshSelector() end
        end
    end)

    self.autoFrame = frame
end

---------------------------------------------------------------------------
-- Price History Chart (v2)
---------------------------------------------------------------------------
local CHART_W  = 560
local CHART_H  = 400
local PLOT_PAD = { left = 70, right = 18, top = 82, bottom = 56 }
local MONTHS = { "Jan","Feb","Mar","Apr","May","Jun","Jul","Aug","Sep","Oct","Nov","Dec" }

local CHART_RANGES = {
    { key = "24h",  label = "24h",     secs = 86400 },
    { key = "7d",   label = "7 days",  secs = 604800 },
    { key = "30d",  label = "30 days", secs = 2592000 },
    { key = "all",  label = "All",     secs = nil },
}

local function PoolGet(pool, idx, factory)
    if not pool[idx] then pool[idx] = factory() end
    pool[idx]:Show()
    return pool[idx]
end

local function PoolHideAll(pool)
    for _, obj in ipairs(pool) do obj:Hide() end
end

local function AddEdgeBorder(frame, r, g, b, a, inset)
    inset = inset or 0
    local e = {}
    for i = 1, 4 do
        e[i] = frame:CreateTexture(nil, "BORDER")
        e[i]:SetColorTexture(r, g, b, a)
    end
    e[1]:SetPoint("TOPLEFT", frame, "TOPLEFT", inset, -inset)
    e[1]:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -inset, -inset)
    e[1]:SetHeight(1)
    e[2]:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", inset, inset)
    e[2]:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -inset, inset)
    e[2]:SetHeight(1)
    e[3]:SetPoint("TOPLEFT", frame, "TOPLEFT", inset, -inset)
    e[3]:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", inset, inset)
    e[3]:SetWidth(1)
    e[4]:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -inset, -inset)
    e[4]:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -inset, inset)
    e[4]:SetWidth(1)
end

local function FormatChartPrice(copper)
    copper = math.floor(copper + 0.5)
    local g = math.floor(copper / 10000)
    local s = math.floor((copper % 10000) / 100)
    local c = copper % 100
    if g > 0 then
        return string.format("|cffffd700%d|rg |cffc7c7cf%02d|rs", g, s)
    else
        return string.format("|cffc7c7cf%d|rs |cffeda55f%02d|rc", s, c)
    end
end

---------------------------------------------------------------------------
function UI:CreateChartWindow()
    if self.chartFrame then return end

    local f = CreateFrame("Frame", "FlipForgeChartFrame", UIParent)
    f:SetSize(CHART_W, CHART_H)
    f:SetPoint("CENTER")
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:SetFrameStrata("DIALOG")
    f:SetClampedToScreen(true)
    f:Hide()
    tinsert(UISpecialFrames, "FlipForgeChartFrame")

    local bg = f:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.06, 0.06, 0.10, 0.97)
    AddEdgeBorder(f, 0.35, 0.30, 0.15, 0.70)
    AddEdgeBorder(f, 0.55, 0.45, 0.15, 0.30, 1)

    -- Title bar
    local tBar = f:CreateTexture(nil, "ARTWORK", nil, -1)
    tBar:SetPoint("TOPLEFT", f, "TOPLEFT", 2, -2)
    tBar:SetPoint("TOPRIGHT", f, "TOPRIGHT", -2, -2)
    tBar:SetHeight(30)
    tBar:SetColorTexture(0.10, 0.10, 0.14, 1.0)

    f.titleIcon = f:CreateTexture(nil, "ARTWORK")
    f.titleIcon:SetSize(20, 20)
    f.titleIcon:SetPoint("LEFT", tBar, "LEFT", 10, 0)

    f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.title:SetPoint("LEFT", f.titleIcon, "RIGHT", 6, 0)
    f.title:SetTextColor(1.0, 0.92, 0.60)

    local close = CreateFrame("Button", nil, f)
    close:SetSize(20, 20)
    close:SetPoint("TOPRIGHT", f, "TOPRIGHT", -6, -7)
    close.text = close:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    close.text:SetPoint("CENTER", 1, 0)
    close.text:SetText("x")
    close.text:SetTextColor(0.55, 0.55, 0.55)
    close:SetScript("OnClick", function() f:Hide() end)
    close:SetScript("OnEnter", function() close.text:SetTextColor(1, 0.35, 0.35) end)
    close:SetScript("OnLeave", function() close.text:SetTextColor(0.55, 0.55, 0.55) end)

    -- Range filter buttons
    f.rangeButtons = {}
    f.selectedRange = "all"

    for i, r in ipairs(CHART_RANGES) do
        local btn = CreateFrame("Button", nil, f)
        btn:SetSize(56, 20)
        if i == 1 then
            btn:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -38)
        else
            btn:SetPoint("LEFT", f.rangeButtons[i - 1], "RIGHT", 4, 0)
        end
        btn.bg = btn:CreateTexture(nil, "BACKGROUND")
        btn.bg:SetAllPoints()
        btn.bg:SetColorTexture(0.14, 0.14, 0.19, 0.9)
        AddEdgeBorder(btn, 0.28, 0.26, 0.16, 0.50)

        btn.label = btn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        btn.label:SetPoint("CENTER")
        btn.label:SetText(r.label)
        btn.rangeKey = r.key

        btn:SetScript("OnClick", function()
            f.selectedRange = r.key
            UI:RefreshChartRange()
        end)
        btn:SetScript("OnEnter", function(self)
            if f.selectedRange ~= self.rangeKey then
                self.bg:SetColorTexture(0.22, 0.22, 0.28, 0.9)
            end
        end)
        btn:SetScript("OnLeave", function(self)
            if f.selectedRange ~= self.rangeKey then
                self.bg:SetColorTexture(0.14, 0.14, 0.19, 0.9)
            end
        end)

        f.rangeButtons[i] = btn
    end

    -- Data count label (right side of range row)
    f.countLabel = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    f.countLabel:SetPoint("LEFT", f.rangeButtons[#f.rangeButtons], "RIGHT", 12, 0)
    f.countLabel:SetTextColor(0.45, 0.45, 0.50)

    -- Plot area
    local plotW = CHART_W - PLOT_PAD.left - PLOT_PAD.right
    local plotH = CHART_H - PLOT_PAD.top - PLOT_PAD.bottom

    f.plotBg = f:CreateTexture(nil, "ARTWORK", nil, -2)
    f.plotBg:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", PLOT_PAD.left, PLOT_PAD.bottom)
    f.plotBg:SetSize(plotW, plotH)
    f.plotBg:SetColorTexture(0.03, 0.04, 0.07, 1.0)

    f.plotArea = CreateFrame("Frame", nil, f)
    f.plotArea:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", PLOT_PAD.left, PLOT_PAD.bottom)
    f.plotArea:SetSize(plotW, plotH)
    AddEdgeBorder(f.plotArea, 0.20, 0.20, 0.26, 0.50)

    f.noData = f:CreateFontString(nil, "OVERLAY", "GameFontDisable")
    f.noData:SetPoint("CENTER", f.plotArea, "CENTER")
    f.noData:SetText("Not enough data")
    f.noData:SetTextColor(0.40, 0.40, 0.45)
    f.noData:Hide()

    -- Stats bar
    f.statsText = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    f.statsText:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", PLOT_PAD.left, 10)
    f.statsText:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -PLOT_PAD.right, 10)
    f.statsText:SetJustifyH("LEFT")
    f.statsText:SetTextColor(0.50, 0.50, 0.55)

    -- Hover: use plotArea directly (no overlay -- avoids frame-level issues)
    f.plotArea:EnableMouse(true)

    local hitBg = f.plotArea:CreateTexture(nil, "BACKGROUND", nil, -8)
    hitBg:SetAllPoints()
    hitBg:SetColorTexture(0, 0, 0, 0.01)

    f.hoverDot = f:CreateTexture(nil, "OVERLAY", nil, 7)
    f.hoverDot:SetSize(10, 10)
    f.hoverDot:SetColorTexture(1, 1, 1, 0.90)
    f.hoverDot:Hide()

    f.hoverGlow = f:CreateTexture(nil, "OVERLAY", nil, 6)
    f.hoverGlow:SetSize(18, 18)
    f.hoverGlow:SetColorTexture(1, 0.85, 0.2, 0.20)
    f.hoverGlow:Hide()

    f.hoverVLine = f:CreateTexture(nil, "ARTWORK", nil, 3)
    f.hoverVLine:SetWidth(1)
    f.hoverVLine:SetColorTexture(0.7, 0.6, 0.2, 0.35)
    f.hoverVLine:Hide()

    f.hoverLabel = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.hoverLabel:SetTextColor(1, 0.95, 0.70)
    f.hoverLabel:Hide()

    f.hoverDate = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    f.hoverDate:SetTextColor(0.55, 0.55, 0.60)
    f.hoverDate:Hide()

    local function HideHover()
        f.hoverDot:Hide()
        f.hoverGlow:Hide()
        f.hoverVLine:Hide()
        f.hoverLabel:Hide()
        f.hoverDate:Hide()
    end

    f.plotArea:SetScript("OnEnter", function(self)
        self:SetScript("OnUpdate", function(self)
            if not f.chartPts or #f.chartPts == 0 then HideHover(); return end
            local scale = self:GetEffectiveScale()
            local cx = GetCursorPosition() / scale
            local px = self:GetLeft()
            if not px then return end
            local mx = cx - px

            local bestI, bestD = 1, math.abs(f.chartPts[1].x - mx)
            for i = 2, #f.chartPts do
                local d = math.abs(f.chartPts[i].x - mx)
                if d < bestD then bestI = i; bestD = d end
            end
            local pt = f.chartPts[bestI]
            local entry = f.chartEntries[bestI]

            f.hoverDot:ClearAllPoints()
            f.hoverDot:SetPoint("CENTER", f.plotArea, "BOTTOMLEFT", pt.x, pt.y)
            f.hoverDot:Show()
            f.hoverGlow:ClearAllPoints()
            f.hoverGlow:SetPoint("CENTER", f.plotArea, "BOTTOMLEFT", pt.x, pt.y)
            f.hoverGlow:Show()

            f.hoverVLine:ClearAllPoints()
            f.hoverVLine:SetPoint("BOTTOM", f.plotArea, "BOTTOMLEFT", pt.x, 0)
            f.hoverVLine:SetHeight(math.max(1, pt.y))
            f.hoverVLine:Show()

            local labelAnchor = (pt.x > f.plotArea:GetWidth() * 0.65) and "RIGHT" or "LEFT"
            local xOff = (labelAnchor == "RIGHT") and -10 or 10
            f.hoverLabel:ClearAllPoints()
            f.hoverLabel:SetPoint(labelAnchor, f.plotArea, "BOTTOMLEFT", pt.x + xOff, pt.y + 14)
            f.hoverLabel:SetText(MoneyToCoins(entry.p))
            f.hoverLabel:Show()
            f.hoverDate:ClearAllPoints()
            f.hoverDate:SetPoint(labelAnchor, f.plotArea, "BOTTOMLEFT", pt.x + xOff, pt.y + 1)
            local dt = date("*t", entry.t)
            f.hoverDate:SetText(string.format("%s %d, %02d:%02d", MONTHS[dt.month], dt.day, dt.hour, dt.min))
            f.hoverDate:Show()
        end)
    end)
    f.plotArea:SetScript("OnLeave", function(self)
        self:SetScript("OnUpdate", nil)
        HideHover()
    end)

    -- Object pools
    f.linePx = {}
    f.dots = {}
    f.yLabels = {}
    f.xLabels = {}
    f.gridLines = {}
    f.chartPts = {}
    f.chartEntries = {}

    self.chartFrame = f
end

---------------------------------------------------------------------------
function UI:ShowChart(itemID)
    self:CreateChartWindow()
    local f = self.chartFrame
    f.chartItemID = itemID

    local name = EnsureItemName(itemID) or ("Item " .. itemID)
    local icon = GetItemIcon(itemID)
    if icon then f.titleIcon:SetTexture(icon) end
    f.title:SetText(name)

    local best = "all"
    local entries = FlipForgeDB and FlipForgeDB.history and FlipForgeDB.history[itemID]
    if entries and #entries > 0 then
        local span = time() - entries[1].t
        if span <= 86400 then best = "24h"
        elseif span <= 604800 then best = "7d"
        elseif span <= 2592000 then best = "30d"
        end
    end
    f.selectedRange = best

    self:RefreshChartRange()
    f:Show()
end

---------------------------------------------------------------------------
function UI:RefreshChartRange()
    local f = self.chartFrame
    if not f then return end

    for _, btn in ipairs(f.rangeButtons) do
        if btn.rangeKey == f.selectedRange then
            btn.bg:SetColorTexture(0.50, 0.42, 0.10, 0.9)
            btn.label:SetTextColor(1, 0.95, 0.75)
        else
            btn.bg:SetColorTexture(0.14, 0.14, 0.19, 0.9)
            btn.label:SetTextColor(0.50, 0.50, 0.55)
        end
    end

    self:RenderChart()
end

---------------------------------------------------------------------------
function UI:RenderChart()
    local f = self.chartFrame
    if not f or not f.chartItemID then return end

    local allEntries = FlipForgeDB and FlipForgeDB.history and FlipForgeDB.history[f.chartItemID]

    PoolHideAll(f.linePx)
    PoolHideAll(f.dots)
    PoolHideAll(f.yLabels)
    PoolHideAll(f.xLabels)
    PoolHideAll(f.gridLines)
    f.hoverDot:Hide()
    f.hoverGlow:Hide()
    f.hoverVLine:Hide()
    f.hoverLabel:Hide()
    f.hoverDate:Hide()
    f.statsText:SetText("")
    f.countLabel:SetText("")

    local rangeSecs
    for _, r in ipairs(CHART_RANGES) do
        if r.key == f.selectedRange then rangeSecs = r.secs; break end
    end

    local entries = {}
    if allEntries then
        local cutoff = rangeSecs and (time() - rangeSecs) or 0
        for _, e in ipairs(allEntries) do
            if e.t >= cutoff then table.insert(entries, e) end
        end
    end

    if #entries < 2 then
        f.noData:Show()
        f.chartPts = {}
        f.chartEntries = {}
        f.countLabel:SetText(#entries .. " scan" .. (#entries == 1 and "" or "s"))
        return
    end
    f.noData:Hide()

    local plotW = f.plotArea:GetWidth()
    local plotH = f.plotArea:GetHeight()
    local n = #entries

    local dataMin, dataMax = entries[1].p, entries[1].p
    local minT, maxT = entries[1].t, entries[n].t
    local sumP = 0
    for _, e in ipairs(entries) do
        if e.p < dataMin then dataMin = e.p end
        if e.p > dataMax then dataMax = e.p end
        sumP = sumP + e.p
    end
    local avgP = sumP / n

    local pad = math.max((dataMax - dataMin) * 0.12, 100)
    local minP = math.max(0, dataMin - pad)
    local maxP = dataMax + pad
    local priceRange = maxP - minP
    if priceRange == 0 then priceRange = 1 end
    local timeRange = maxT - minT
    if timeRange == 0 then timeRange = 1 end

    local function priceToY(p) return ((p - minP) / priceRange) * plotH end
    local function timeToX(t) return ((t - minT) / timeRange) * plotW end

    -- Horizontal grid + Y labels
    local gIdx = 1
    local yTicks = 5
    for i = 0, yTicks - 1 do
        local p = minP + (priceRange * i / (yTicks - 1))
        local y = priceToY(p)

        local gl = PoolGet(f.gridLines, gIdx, function()
            local t = f:CreateTexture(nil, "ARTWORK", nil, -1)
            t:SetHeight(1)
            return t
        end)
        gIdx = gIdx + 1
        gl:SetColorTexture(0.16, 0.18, 0.22, 0.50)
        gl:ClearAllPoints()
        gl:SetPoint("LEFT", f.plotArea, "BOTTOMLEFT", 0, y)
        gl:SetWidth(plotW)

        local lbl = PoolGet(f.yLabels, i + 1, function()
            local t = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
            t:SetJustifyH("RIGHT")
            return t
        end)
        lbl:ClearAllPoints()
        lbl:SetPoint("RIGHT", f.plotArea, "BOTTOMLEFT", -6, y)
        lbl:SetTextColor(0.45, 0.45, 0.50)
        lbl:SetText(FormatChartPrice(p))
    end

    -- X labels (adapt format to time range)
    local xTicks = math.min(6, n)
    if xTicks < 2 then xTicks = 2 end
    for i = 0, xTicks - 1 do
        local t = minT + (timeRange * i / (xTicks - 1))
        local x = timeToX(t)

        local lbl = PoolGet(f.xLabels, i + 1, function()
            local t = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
            t:SetJustifyH("CENTER")
            return t
        end)
        lbl:ClearAllPoints()
        lbl:SetPoint("TOP", f.plotArea, "BOTTOMLEFT", x, -5)
        lbl:SetTextColor(0.45, 0.45, 0.50)

        local d = date("*t", t)
        if timeRange <= 86400 then
            lbl:SetText(string.format("%02d:%02d", d.hour, d.min))
        elseif timeRange <= 604800 then
            lbl:SetText(string.format("%s %d\n%02d:%02d", MONTHS[d.month], d.day, d.hour, d.min))
        else
            lbl:SetText(string.format("%s %d", MONTHS[d.month], d.day))
        end
    end

    -- Compute pixel positions
    local pts = {}
    for i, e in ipairs(entries) do
        pts[i] = { x = timeToX(e.t), y = priceToY(e.p) }
    end
    f.chartPts = pts
    f.chartEntries = entries

    -- Data lines (texture strips -- CreateLine doesn't render in TBC Anniversary)
    local pxIdx = 1
    for i = 1, n - 1 do
        local dx = pts[i + 1].x - pts[i].x
        local dy = pts[i + 1].y - pts[i].y
        local seg = math.sqrt(dx * dx + dy * dy)
        local steps = math.max(1, math.ceil(seg / 2))
        for s = 0, steps do
            local t = steps > 0 and (s / steps) or 0
            local tex = PoolGet(f.linePx, pxIdx, function()
                local px = f:CreateTexture(nil, "ARTWORK", nil, 2)
                px:SetSize(3, 3)
                return px
            end)
            tex:SetColorTexture(0.95, 0.78, 0.10, 1.0)
            tex:ClearAllPoints()
            tex:SetPoint("CENTER", f.plotArea, "BOTTOMLEFT", pts[i].x + dx * t, pts[i].y + dy * t)
            pxIdx = pxIdx + 1
        end
    end

    -- Data dots
    for i = 1, n do
        local d = PoolGet(f.dots, i, function()
            local dot = f:CreateTexture(nil, "OVERLAY")
            dot:SetSize(5, 5)
            return dot
        end)
        d:SetColorTexture(1.0, 0.90, 0.30, 1.0)
        d:ClearAllPoints()
        d:SetPoint("CENTER", f.plotArea, "BOTTOMLEFT", pts[i].x, pts[i].y)
    end

    -- Stats
    f.countLabel:SetText(n .. " scan" .. (n == 1 and "" or "s"))
    f.statsText:SetText(string.format(
        "Min: %s    Max: %s    Avg: %s    Now: %s",
        MoneyToCoins(dataMin), MoneyToCoins(dataMax),
        MoneyToCoins(avgP), MoneyToCoins(entries[n].p)
    ))
end

---------------------------------------------------------------------------
-- Data export for AI analysis
---------------------------------------------------------------------------
function UI:BuildExportText()
    local lines = {}
    local function add(s) table.insert(lines, s) end
    local DB = FlipForgeDB or {}
    local cfg = DB.config or {}
    local now = time()
    local ahCut = cfg.ahCut or 0.05

    add("=== FlipForge Data Export ===")
    add("Exported: " .. date("%Y-%m-%d %H:%M:%S", now))
    add("Prices in copper (1g = 10000c, 1s = 100c)")
    add("")

    add("[CONFIG]")
    add("ah_cut=" .. (ahCut * 100) .. "%")
    add("scan_mode=" .. (cfg.scanMode or "first_page"))
    add("expected_common_per_prospect=" .. string.format("%.2f", cfg.expectedCommonCount or 1.0))
    if DB.priceCacheTime then
        add("last_prospect_scan=" .. date("%Y-%m-%d %H:%M:%S", DB.priceCacheTime))
    end
    if DB.flipScanTime then
        add("last_flip_scan=" .. date("%Y-%m-%d %H:%M:%S", DB.flipScanTime))
    end
    add("")

    local rawPrices = {}
    if DB.priceCache then
        for id, p in pairs(DB.priceCache) do if p then rawPrices[id] = p end end
    end
    if DB.flipPrices then
        for id, p in pairs(DB.flipPrices) do if p then rawPrices[id] = p end end
    end
    for id, p in pairs(FlipForge.Scanner.prices or {}) do
        if p then rawPrices[id] = p end
    end
    local prices = FlipForge:GetEffectivePrices(rawPrices)

    add("[PRICES]")
    add("id | name | copper | display | source")
    local allIDs = FlipForge:GetAllItemIDs()
    table.sort(allIDs)
    local idSeen = {}
    for _, id in ipairs(allIDs) do
        if not idSeen[id] then
            idSeen[id] = true
            local p = prices[id]
            if p then
                local name = EnsureItemName(id) or ("item:" .. id)
                local copper = math.floor(p + 0.5)
                local source = (DB.priceOverrides and DB.priceOverrides[id]) and "override" or "scan"
                add(string.format("%d | %s | %d | %s | %s", id, name, copper, MoneyToString(copper), source))
            end
        end
    end
    add("")

    for _, oreID in ipairs(FlipForge.OreOrder) do
        local t = FlipForge.ProspectData[oreID]
        if t then
            local oreName = EnsureItemName(oreID) or t.name
            add("[PROSPECT: " .. oreName .. "]")
            local oreP = prices[oreID]
            if oreP then add("ore_unit_price=" .. math.floor(oreP + 0.5) .. "c") end

            local res = FlipForge:ComputeEVForOre(oreID, prices)
            if res and res.ok then
                add("cost_per_prospect=" .. math.floor(res.cost + 0.5) .. "c")
                add("ev_gross=" .. math.floor(res.evGross + 0.5) .. "c")
                add("ev_net=" .. math.floor(res.evNet + 0.5) .. "c")
                add(string.format("profit=%dc (%.1f%%)", math.floor(res.profit + 0.5), res.profitPct))
            else
                add("status=no_data")
            end
            add("")

            add("Gems:")
            add("id | name | type | drop_pct | price_copper | ev_copper")
            local expectedCommon = cfg.expectedCommonCount or 1.0
            local gemList = {}
            for gemID, pct in pairs(t.common) do
                table.insert(gemList, { id = gemID, pct = pct, rarity = "common" })
            end
            for gemID, pct in pairs(t.rare) do
                table.insert(gemList, { id = gemID, pct = pct, rarity = "rare" })
            end
            table.sort(gemList, function(a, b)
                if a.rarity ~= b.rarity then return a.rarity == "common" end
                return a.pct > b.pct
            end)
            for _, gem in ipairs(gemList) do
                local gName = EnsureItemName(gem.id) or ("item:" .. gem.id)
                local gp = prices[gem.id]
                local mult = gem.rarity == "common" and expectedCommon or 1
                local ev = gp and math.floor(gem.pct * gp * mult + 0.5) or 0
                local gpStr = gp and tostring(math.floor(gp + 0.5)) or "?"
                add(string.format("%d | %s | %s | %.1f%% | %s | %d",
                    gem.id, gName, gem.rarity, gem.pct * 100, gpStr, ev))
            end
            add("")
        end
    end

    add("[FLIPS]")
    for _, cat in ipairs(FlipForge.FlipCategories) do
        add("Category: " .. cat.name .. " (ratio=" .. cat.ratio .. ":1)")
        for _, pair in ipairs(cat.pairs) do
            local sp = prices[pair.small.id]
            local bp = prices[pair.big.id]
            add("  " .. pair.name .. ":")
            add("    " .. cat.smallLabel .. " (" .. pair.small.id .. "): " .. (sp and (math.floor(sp + 0.5) .. "c") or "no_data"))
            add("    " .. cat.bigLabel .. " (" .. pair.big.id .. "): " .. (bp and (math.floor(bp + 0.5) .. "c") or "no_data"))
            if sp and bp then
                local combineProfit = bp * (1 - ahCut) - sp * cat.ratio
                add(string.format("    combine_profit=%dc", math.floor(combineProfit + 0.5)))
                if not cat.combineOnly then
                    local splitProfit = sp * cat.ratio * (1 - ahCut) - bp
                    add(string.format("    split_profit=%dc", math.floor(splitProfit + 0.5)))
                end
            end
        end
    end
    add("")

    local scanner = FlipForge.Scanner
    if scanner.opportunities then
        local hasOpp = false
        for _, catOpps in pairs(scanner.opportunities) do
            for _, opp in pairs(catOpps) do if opp then hasOpp = true end end
        end
        if hasOpp then
            add("[OPPORTUNITIES]")
            for ci, cat in ipairs(FlipForge.FlipCategories) do
                for pi, pair in ipairs(cat.pairs) do
                    local opp = scanner:GetOpportunity(ci, pi)
                    if opp then
                        local sideLabel = opp.side == "small" and cat.smallLabel or cat.bigLabel
                        add(string.format("  %s %s: buy %d %s for %dc, profit %dc (%d listing(s))",
                            cat.name, pair.name,
                            opp.totalUnits, sideLabel,
                            math.floor(opp.totalCost + 0.5),
                            math.floor(opp.profit + 0.5),
                            opp.numListings))
                    end
                end
            end
            add("")
        end
    end

    if DB.history and next(DB.history) then
        add("[HISTORY]")
        add("id | name | timestamp | date | copper")
        local sortedIDs = {}
        for id in pairs(DB.history) do table.insert(sortedIDs, id) end
        table.sort(sortedIDs)
        for _, id in ipairs(sortedIDs) do
            local h = DB.history[id]
            if h and #h > 0 then
                local name = EnsureItemName(id) or ("item:" .. id)
                for _, entry in ipairs(h) do
                    add(string.format("%d | %s | %d | %s | %d",
                        id, name, entry.t,
                        date("%Y-%m-%d %H:%M", entry.t),
                        math.floor(entry.p + 0.5)))
                end
            end
        end
        add("")
    end

    if DB.priceOverrides and next(DB.priceOverrides) then
        add("[OVERRIDES]")
        add("id | name | copper")
        for id, p in pairs(DB.priceOverrides) do
            local name = EnsureItemName(id) or ("item:" .. id)
            add(string.format("%d | %s | %d", id, name, math.floor(p + 0.5)))
        end
    end

    return table.concat(lines, "\n")
end

---------------------------------------------------------------------------
-- Copy-to-clipboard dialog
---------------------------------------------------------------------------
function UI:CreateCopyFrame()
    if self.copyFrame then return end

    local cf = CreateFrame("Frame", "FlipForgeCopyFrame", UIParent, "BasicFrameTemplateWithInset")
    cf:SetSize(620, 440)
    cf:SetPoint("CENTER")
    cf:SetMovable(true)
    cf:EnableMouse(true)
    cf:RegisterForDrag("LeftButton")
    cf:SetScript("OnDragStart", cf.StartMoving)
    cf:SetScript("OnDragStop", cf.StopMovingOrSizing)
    cf:SetFrameStrata("DIALOG")
    cf:Hide()
    tinsert(UISpecialFrames, "FlipForgeCopyFrame")

    cf.title = cf:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    cf.title:SetPoint("LEFT", cf.TitleBg, "LEFT", 10, 0)
    cf.title:SetText("FlipForge - Export Data")

    local hint = cf:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    hint:SetPoint("TOPLEFT", cf, "TOPLEFT", 16, -30)
    hint:SetTextColor(0.7, 0.7, 0.7)
    hint:SetText("|cffffff00Ctrl+A|r to select all, then |cffffff00Ctrl+C|r to copy")

    local scroll = CreateFrame("ScrollFrame", "FlipForgeCopyScroll", cf, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", cf, "TOPLEFT", 12, -48)
    scroll:SetPoint("BOTTOMRIGHT", cf, "BOTTOMRIGHT", -30, 12)

    local editBox = CreateFrame("EditBox", "FlipForgeCopyEditBox", scroll)
    editBox:SetMultiLine(true)
    editBox:SetAutoFocus(false)
    editBox:SetFontObject(GameFontHighlightSmall)
    editBox:SetWidth(560)
    editBox:SetScript("OnEscapePressed", function() cf:Hide() end)
    scroll:SetScrollChild(editBox)

    cf.editBox = editBox
    self.copyFrame = cf
end

function UI:ShowCopyFrame()
    self:CreateCopyFrame()
    local text = self:BuildExportText()
    self.copyFrame.editBox:SetText(text)
    self.copyFrame:Show()
    self.copyFrame.editBox:HighlightText()
    self.copyFrame.editBox:SetFocus()
end
