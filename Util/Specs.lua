local ADDON_NAME, MM = ...

-- The character's specialization as conditions see it: a spec id on retail. WoW Forever has one spec
-- per class and three talent trees instead, so there a spec is a talent tree, identified by its group id.
local Specs = {}
MM.Specs = Specs

function Specs.IsForever()
  return WOW_PROJECT_CAMELOT ~= nil and WOW_PROJECT_ID == WOW_PROJECT_CAMELOT
end

-- Forever: a trait tree's talent trees, in talent-window order.
local function treeGroups(treeId)
  local groups = C_Traits.GetGroupDisplayInfoByTreeID(treeId)
  table.sort(groups, function(left, right)
    return left.orderIndex < right.orderIndex
  end)
  return groups
end

-- Forever: the tree with the most points spent; the leftmost wins a tie, and no points means none.
local function currentTree()
  local configId = C_SpecializationInfo.GetCombatConfigIDForSpecGroup(C_SpecializationInfo.GetActiveSpecGroup())
  local config = configId and C_Traits.GetConfigInfo(configId)
  local treeId = config and config.treeIDs[1]
  if not treeId then
    return nil
  end

  local groups = treeGroups(treeId)
  local groupIds = {}
  for _, group in ipairs(groups) do
    groupIds[#groupIds + 1] = group.groupID
  end
  local spent = {}
  for _, info in ipairs(C_Traits.GetGroupCurrencyInfo(configId, groupIds)) do
    local currency = info.currencyInfos[1]
    spent[info.traitNodeGroupID] = currency and currency.spent or 0
  end

  local best, bestSpent = nil, 0
  for _, group in ipairs(groups) do
    local points = spent[group.groupID] or 0
    if points > bestSpent then
      best, bestSpent = group.groupID, points
    end
  end
  return best
end

function Specs.Current()
  if Specs.IsForever() then
    return currentTree()
  end
  local index = C_SpecializationInfo.GetSpecialization()
  return index and (C_SpecializationInfo.GetSpecializationInfo(index)) or nil
end

-- Forever: the active talent set (dual specialization), 1 primary or 2 secondary. Retail has none.
function Specs.HasGroups()
  return Specs.IsForever()
end

function Specs.CurrentGroup()
  return Specs.HasGroups() and C_SpecializationInfo.GetActiveSpecGroup() or nil
end

-- Forever reports every class as a damage dealer, so it has no role to match.
function Specs.HasRoles()
  return not Specs.IsForever()
end

function Specs.CurrentRole()
  if not Specs.HasRoles() then
    return nil
  end
  local index = C_SpecializationInfo.GetSpecialization()
  return index and select(5, C_SpecializationInfo.GetSpecializationInfo(index)) or nil
end

-- A class's specs (Forever: talent trees) as { token, name } options, in the game's order.
function Specs.ForClass(classId)
  local options = {}
  if Specs.IsForever() then
    local specId = GetSpecializationInfoForClassID(classId, 1)
    local treeId = specId and C_ClassTalents.GetTraitTreeForSpec(specId)
    for _, group in ipairs(treeId and treeGroups(treeId) or {}) do
      options[#options + 1] = { token = group.groupID, name = group.displayName }
    end
    return options
  end
  for index = 1, C_SpecializationInfo.GetNumSpecializationsForClassID(classId) do
    local id, name = GetSpecializationInfoForClassID(classId, index)
    options[#options + 1] = { token = id, name = name }
  end
  return options
end

function Specs.ForPlayer()
  return Specs.ForClass(select(3, UnitClass("player")))
end

-- The name of a stored spec token, which may belong to any class.
function Specs.Name(token)
  if not Specs.IsForever() then
    return (select(2, GetSpecializationInfoByID(token)))
  end
  for classId = 1, GetNumClasses() do
    for _, option in ipairs(Specs.ForClass(classId)) do
      if option.token == token then
        return option.name
      end
    end
  end
  return nil
end
