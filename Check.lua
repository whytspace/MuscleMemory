local ADDON_NAME, MM = ...

-- Maintainer tool behind /mm check: a read-only smoke test of the client APIs, action slots, active profile and window in this client.
local Check = {}
MM.Check = Check

-- Client APIs the add-on calls unguarded; a missing one breaks it.
local REQUIRED = {
  "C_ActionBar.FindSpellActionButtons",
  "C_ActionBar.IsAssistedCombatAction",
  "C_AddOns.GetAddOnMetadata",
  "C_AddOns.LoadAddOn",
  "C_AssistedCombat.GetActionSpell",
  "C_AssistedCombat.IsAvailable",
  "C_CreatureInfo.GetRaceInfo",
  "C_EquipmentSet.GetEquipmentSetID",
  "C_EquipmentSet.GetEquipmentSetInfo",
  "C_EquipmentSet.PickupEquipmentSet",
  "C_Item.DoesItemExistByID",
  "C_Item.GetItemCount",
  "C_Item.GetItemInfo",
  "C_Item.IsEquippedItem",
  "C_Item.PickupItem",
  "C_Macro.GetSelectedMacroIcon",
  "C_MountJournal.GetMountFromSpell",
  "C_MountJournal.GetMountInfoByID",
  "C_MountJournal.Pickup",
  "C_PetJournal.GetPetInfoByPetID",
  "C_PetJournal.PickupPet",
  "C_SpecializationInfo.GetNumSpecializationsForClassID",
  "C_SpecializationInfo.GetSpecialization",
  "C_SpecializationInfo.GetSpecializationInfo",
  "C_Spell.DoesSpellExist",
  "C_Spell.GetSpellInfo",
  "C_Spell.GetSpellSubtext",
  "C_Spell.PickupSpell",
  "C_SpellBook.GetNumSpellBookSkillLines",
  "C_SpellBook.GetSpellBookItemInfo",
  "C_SpellBook.GetSpellBookItemType",
  "C_SpellBook.GetSpellBookSkillLineInfo",
  "C_SpellBook.IsSpellKnown",
  "C_SpellBook.PickupSpellBookItem",
  "C_Timer.After",
  "C_Timer.NewTimer",
  "C_TooltipInfo.GetItemByID",
  "C_ToyBox.GetToyInfo",
  "C_ToyBox.IsToyUsable",
  "C_ToyBox.PickupToyBoxItem",
  "C_TradeSkillUI.GetProfessionInfoBySkillLineID",
  "C_TransmogOutfitInfo.GetOutfitInfo",
  "C_TransmogOutfitInfo.PickupOutfit",
  "ClearCursor",
  "Constants.MacroConsts.MAX_ACCOUNT_MACROS",
  "Constants.MacroConsts.MAX_CHARACTER_MACROS",
  "CreateMacro",
  "CreateScrollBoxLinearView",
  "date",
  "DeleteMacro",
  "EditMacro",
  "Enum.SpellBookItemType.Flyout",
  "Enum.SpellBookSpellBank.Player",
  "FindBaseSpellByID",
  "GameTooltip.SetItemByID",
  "GameTooltip.SetSpellByID",
  "GetActionInfo",
  "GetActionText",
  "GetActionTexture",
  "GetBindingKey",
  "GetBindingText",
  "GetBuildInfo",
  "GetCursorInfo",
  "GetCVar",
  "GetFlyoutInfo",
  "GetFlyoutSlotInfo",
  "GetLocale",
  "GetMacroInfo",
  "GetNumClasses",
  "GetNumMacros",
  "GetNumShapeshiftForms",
  "GetProfessionInfo",
  "GetProfessions",
  "GetRealmName",
  "GetSpecializationInfoByID",
  "GetSpecializationInfoForClassID",
  "HasAction",
  "InCombatLockdown",
  "IsPlayerSpell",
  "IsSpellKnown",
  "LOCALIZED_CLASS_NAMES_MALE",
  "PickupAction",
  "PickupMacro",
  "PlaceAction",
  "PlayerHasToy",
  "ScrollUtil.InitScrollBoxWithScrollBar",
  "SetCVar",
  "StaticPopup_Show",
  "UnitClass",
  "UnitFactionGroup",
  "UnitLevel",
  "UnitRace",
}

-- Client APIs only WoW Forever needs, for its talent trees.
local FOREVER_REQUIRED = {
  "C_ClassTalents.GetTraitTreeForSpec",
  "C_SpecializationInfo.GetActiveSpecGroup",
  "C_SpecializationInfo.GetCombatConfigIDForSpecGroup",
  "C_Traits.GetConfigInfo",
  "C_Traits.GetGroupCurrencyInfo",
  "C_Traits.GetGroupDisplayInfoByTreeID",
}

local function print(message)
  MM:Print("check: " .. message)
end

local function resolve(path)
  local value = _G
  for part in path:gmatch("[^.]+") do
    if type(value) ~= "table" then
      return nil
    end
    value = value[part]
  end
  return value
end

-- Runs `fn` protected; it returns ok, detail, where ok nil is an informational line. Counts the outcome.
function Check:Run(label, fn)
  local ran, ok, detail = pcall(fn)
  if not ran then
    ok, detail = false, ok
  end
  local suffix = detail and (": " .. tostring(detail)) or ""
  if ok == nil then
    print("|cff999999–|r " .. label .. suffix)
    return
  end
  if ok then
    self.passed = self.passed + 1
  else
    self.failed = self.failed + 1
  end
  print((ok and "|cff33dd33OK|r " or "|cffdd3333FAIL|r ") .. label .. suffix)
end

function Check:Client()
  local version, build, _, interface = GetBuildInfo()
  print(
    ("client %s.%s, interface %s, project %s"):format(version, build, tostring(interface), tostring(_G.WOW_PROJECT_ID))
  )
end

local function absentFrom(paths)
  local absent = {}
  for _, path in ipairs(paths) do
    if resolve(path) == nil then
      absent[#absent + 1] = path
    end
  end
  return absent
end

function Check:APIs()
  local required = {}
  for _, path in ipairs(REQUIRED) do
    required[#required + 1] = path
  end
  if MM.Specs.IsForever() then
    for _, path in ipairs(FOREVER_REQUIRED) do
      required[#required + 1] = path
    end
  end
  local missing = absentFrom(required)
  self:Run("required APIs", function()
    return #missing == 0, #missing > 0 and ("missing " .. table.concat(missing, ", ")) or (#required .. " present")
  end)
end

function Check:Slots()
  self:Run("action slots", function()
    local filled = 0
    for slot = 1, MM.MAX_ACTION_SLOT do
      GetActionInfo(slot)
      if HasAction(slot) then
        filled = filled + 1
      end
    end
    return true, ("%d of %d filled"):format(filled, MM.MAX_ACTION_SLOT)
  end)
  self:Run("macros", function()
    local account, character = GetNumMacros()
    local accountLimit, characterLimit = MM.Macros.Limits()
    local ok = type(account) == "number" and type(character) == "number"
    return ok,
      ("account %s/%d, character %s/%d"):format(tostring(account), accountLimit, tostring(character), characterLimit)
  end)
  self:Run("spellbook", function()
    local lines = C_SpellBook.GetNumSpellBookSkillLines()
    return (lines or 0) > 0, tostring(lines) .. " skill lines"
  end)
  self:Run("spell ranks", function()
    MM.Spells.ResetRanks()
    local families, example = 0, nil
    for line = 1, C_SpellBook.GetNumSpellBookSkillLines() do
      local lineInfo = C_SpellBook.GetSpellBookSkillLineInfo(line)
      for index = lineInfo.itemIndexOffset + 1, lineInfo.itemIndexOffset + lineInfo.numSpellBookItems do
        local spellId = C_SpellBook.GetSpellBookItemInfo(index, Enum.SpellBookSpellBank.Player).spellID
        local ranks = spellId and MM.Spells.KnownRanks(spellId)
        if ranks and ranks[#ranks] == spellId then
          families = families + 1
          example = example or ("%s: %d ranks"):format(MM.Spells.GetInfo(spellId).name, #ranks)
        end
      end
    end
    -- Retail has no ranks; Forever characters know at least one ranked spell.
    return (families > 0) == MM.Specs.IsForever(),
      ("%d ranked spells%s"):format(families, example and (", " .. example) or "")
  end)
end

function Check:Spec()
  self:Run("current spec", function()
    local token = MM.Specs.Current()
    local role = MM.Specs.CurrentRole()
    local name = token and (MM.Specs.Name(token) or tostring(token)) or "none"
    return nil, role and (name .. ", " .. role) or name
  end)
  self:Run("class specs", function()
    local options = MM.Specs.ForPlayer()
    local names = {}
    for _, option in ipairs(options) do
      names[#names + 1] = option.name
    end
    return #options > 0, table.concat(names, ", ")
  end)
end

-- Predefined candidates whose spell or item this client doesn't have, e.g. after a patch renumbers one.
function Check:SmartActions()
  self:Run("predefined candidates", function()
    local missing, total = {}, 0
    for id, smartAction in pairs(MM.PredefinedSmartActions) do
      for _, candidate in ipairs(smartAction.candidates) do
        total = total + 1
        local exists = candidate.type == "spell" and C_Spell.DoesSpellExist(candidate.id)
          or candidate.type == "item" and C_Item.DoesItemExistByID(candidate.id)
        if not exists then
          missing[#missing + 1] = ("%s %s %d"):format(id, candidate.type, candidate.id)
        end
      end
    end
    table.sort(missing)
    return #missing == 0, #missing > 0 and ("missing " .. table.concat(missing, ", ")) or (total .. " present")
  end)
end

function Check:Profile()
  self:Run("active profile plan", function()
    local plan, reason = MM.Applier:BuildPlan()
    if not plan then
      return false, reason
    end
    local counts = { place = 0, clear = 0, unavailable = 0, keep = 0 }
    for _, entry in pairs(plan.slots) do
      local kind = MM.Applier:ClassifyEntry(entry)
      if kind then
        counts[kind] = counts[kind] + 1
      end
    end
    return #plan.conflicts == 0,
      ("%d layers match, %d place, %d clear, %d unavailable, %d keep, %d conflicts"):format(
        #plan.layers,
        counts.place,
        counts.clear,
        counts.unavailable,
        counts.keep,
        #plan.conflicts
      )
  end)
  self:Run("debug report", function()
    local report, reason = MM.Diagnostics:BuildReport()
    if not report then
      return false, reason
    end
    local text, encodeReason = MM.Diagnostics:Encode(report)
    if not text then
      return false, encodeReason
    end
    return true, #text .. " characters"
  end)
end

-- Renders every tab of the main window once, then restores the tab and visibility it had.
function Check:Window()
  local ui = MM.UI
  local savedTab = MM.ui.state.tab
  ui:CreateFrame()
  local wasShown = ui.frame:IsShown()
  ui.frame:Show()
  for _, tab in ipairs(ui.TABS) do
    self:Run("tab " .. tab.id, function()
      ui:SelectTab(tab.id)
      return true
    end)
  end
  MM.ui.state.tab = savedTab
  if wasShown then
    pcall(ui.ShowContent, ui)
  else
    ui.frame:Hide()
  end
end

function Check:Start()
  if InCombatLockdown() then
    print("not in combat")
    return
  end
  self.passed, self.failed = 0, 0
  self:Client()
  self:APIs()
  self:Slots()
  self:Spec()
  self:SmartActions()
  self:Profile()
  self:Window()
  local color = self.failed > 0 and "|cffdd3333" or "|cff33dd33"
  print(("%s%d passed, %d failed|r"):format(color, self.passed, self.failed))
end
