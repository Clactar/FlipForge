FlipForge = FlipForge or {}

---------------------------------------------------------------------------
-- Prospecting data: Adamantite Ore only
---------------------------------------------------------------------------
FlipForge.ProspectData = {
    [23425] = {
        name = "Adamantite Ore", skill = 325,
        common = { [23077] = 0.18, [23079] = 0.18, [21929] = 0.18, [23112] = 0.18, [23107] = 0.18, [23117] = 0.18 },
        rare   = { [23439] = 0.04, [23440] = 0.04, [23436] = 0.04, [23441] = 0.04, [23438] = 0.04, [23437] = 0.04 },
    },
}

FlipForge.OreOrder = { 23425 }

FlipForge.GemIDs = {}
for _, t in pairs(FlipForge.ProspectData) do
    for gemID in pairs(t.common) do FlipForge.GemIDs[gemID] = true end
    for gemID in pairs(t.rare)   do FlipForge.GemIDs[gemID] = true end
end

---------------------------------------------------------------------------
-- Flip categories: Planar Essences only (3:1)
---------------------------------------------------------------------------
FlipForge.FlipCategories = {
    {
        name       = "Essences",
        ratio      = 3,
        smallLabel = "Lesser",
        bigLabel   = "Greater",
        pairs = {
            { name = "Planar", small = { id = 22447, name = "Lesser Planar Essence" }, big = { id = 22446, name = "Greater Planar Essence" } },
        },
    },
}

---------------------------------------------------------------------------
-- Item list builders
---------------------------------------------------------------------------
function FlipForge:GetProspectItemsForOre(oreID)
    local t = self.ProspectData[oreID]
    if not t then return {} end
    local list = { oreID }
    for gemID in pairs(t.common) do table.insert(list, gemID) end
    for gemID in pairs(t.rare)   do table.insert(list, gemID) end
    table.sort(list)
    return list
end

function FlipForge:GetAllProspectItemIDs()
    local set = {}
    for oreID, t in pairs(self.ProspectData) do
        set[oreID] = true
        for gemID in pairs(t.common) do set[gemID] = true end
        for gemID in pairs(t.rare)   do set[gemID] = true end
    end
    local list = {}
    for id in pairs(set) do table.insert(list, id) end
    table.sort(list)
    return list
end

function FlipForge:GetAllFlipItemIDs()
    local ids = {}
    for _, cat in ipairs(self.FlipCategories) do
        for _, pair in ipairs(cat.pairs) do
            table.insert(ids, pair.small.id)
            table.insert(ids, pair.big.id)
        end
    end
    return ids
end

function FlipForge:GetAllItemIDs()
    local ids = self:GetAllProspectItemIDs()
    for _, id in ipairs(self:GetAllFlipItemIDs()) do
        table.insert(ids, id)
    end
    return ids
end
