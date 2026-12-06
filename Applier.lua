local ADDON_NAME, MM = ...
local L = MM.L

local Applier = {}
MM.Applier = Applier
MM:RegisterModule("Applier", Applier)

function Applier:BuildPlan(profileId)
  local profile = MM.DB:GetProfile(profileId)
  if not profile then
    return nil, "profile not found"
  end

  -- A layer whose conditions don't match the current character is skipped, a
  -- dynamic complement to the per-profile enable toggle.
  local plan = {
    profileId = profileId or MM.DB:GetActiveProfileId(),
    slots = {},
    conflicts = {},
    layers = {},
  }
  for _, activeLayer in ipairs(MM.DB:GetActiveLayers(profileId)) do
    if MM.Conditions.Match(activeLayer.layer.conditions) then
      plan.layers[#plan.layers + 1] = activeLayer
    end
  end

  for _, activeLayer in ipairs(plan.layers) do
    for slot in pairs(activeLayer.layer.slots or {}) do
      local numericSlot = tonumber(slot)
      if not MM.Actions.IsValidSlot(numericSlot) then
        plan.conflicts[#plan.conflicts + 1] = {
          slot = tostring(slot),
          firstLayer = activeLayer.id,
          secondLayer = "invalid slot",
        }
      end
    end
  end

  for slot = 1, MM.MAX_ACTION_SLOT do
    local finalEntry
    local terminalEntry

    for _, activeLayer in ipairs(plan.layers) do
      local layer = activeLayer.layer
      local assignment = layer.slots and layer.slots[slot]
      if assignment then
        local resolved, reason = MM.Resolver:ResolveAction(assignment)
        local entry = {
          slot = slot,
          layerId = activeLayer.id,
          layer = layer,
          assignment = assignment,
          resolved = resolved,
          unresolvedReason = reason,
          fallback = MM.DB:GetFallback(),
        }

        if not (resolved and resolved.kind == "ignore") then
          -- An action that resolves but can't be placed right now (a spell this
          -- character doesn't know, an unowned mount) doesn't own the slot: like
          -- an unresolvable assignment it yields to the layer below, and only
          -- claims the slot as a terminal entry when nothing below covers it.
          if resolved and resolved.pickupAvailable ~= false then
            finalEntry = entry
            break
          else
            -- The highest such layer reports the slot, so its reason is the one
            -- preview and apply show.
            terminalEntry = terminalEntry or entry
          end
        end
      end
    end

    plan.slots[slot] = finalEntry or terminalEntry
  end

  return plan
end

-- The one decision preview, apply, the API and the pending-changes check all
-- share: what would applying `entry` do to its slot right now? Returns "place"
-- (resolved action differs from the live one), "clear" (unresolved or
-- unplaceable slot the fallback empties), "unavailable" (resolved but not
-- placeable, under the keep fallback), "keep"
-- (unresolved and left unchanged — worth a debug note), or nil when there is
-- nothing to do.
function Applier:ClassifyEntry(entry)
  local slot = entry.slot
  if entry.resolved then
    if MM.Actions.IsResolvedInSlot(entry.resolved, slot) then
      return nil
    end
    if entry.resolved.pickupAvailable ~= false then
      return "place"
    end
    if entry.fallback ~= "clear" then
      return "unavailable"
    end
    -- Unplaceable under the clear fallback: treated like an unresolved slot.
  end

  if entry.fallback == "clear" then
    if HasAction(slot) then
      return "clear"
    end
    return nil
  end

  if not MM.Actions.IsAssignmentInSlot(entry.assignment, slot) then
    return "keep"
  end
  return nil
end

-- True if applying the profile would change at least one slot.
function Applier:HasUnappliedChanges(profileId)
  local plan = self:BuildPlan(profileId)
  if not plan then
    return false
  end

  for slot = 1, MM.MAX_ACTION_SLOT do
    local entry = plan.slots[slot]
    local action = entry and self:ClassifyEntry(entry)
    if action == "place" or action == "clear" then
      return true
    end
  end

  return false
end

-- What a resolved entry would place, named by `nameOf(resolved)`, annotating the macro lifecycle.
local function describeTo(entry, nameOf)
  local resolved = entry.resolved
  if not resolved or resolved.kind == "empty" or resolved.pickupAvailable == false then
    return L["empty"]
  end
  local label = nameOf(resolved)
  local body = MM.Macros.ResolvedAsMacro(resolved)
  if body then
    local record = MM.DB:GetMacroRecord(entry.layerId, entry.slot)
    local note = MM.Macros.WouldUpdate(record, body) and L["%s (updates the macro)"] or L["%s (creates a macro)"]
    label = string.format(note, label)
  elseif resolved.kind == "macro" and not resolved.macro then
    label = string.format(L["%s (recreates the macro)"], label)
  end
  return label
end

function Applier:DescribeTo(entry)
  return describeTo(entry, function(resolved)
    return resolved.label
  end)
end

-- Chat line for a pending change, with links: "bar 2 button 5: [Heal] → [Kick]".
function Applier:DescribeChange(entry)
  return string.format(
    "%s: %s → %s",
    MM.Actions.GetSlotLabel(entry.slot),
    MM.Actions.GetLiveActionChatLink(entry.slot),
    describeTo(entry, MM.Actions.GetResolvedChatLink)
  )
end

-- Warning line for a resolved action that can't be placed right now.
function Applier:DescribeUnavailable(entry)
  return string.format(
    L["%s: %s is not available"],
    MM.Actions.GetSlotLabel(entry.slot),
    MM.Actions.GetResolvedChatLink(entry.resolved) or L["action"]
  )
end

-- Debug line for an unresolved slot that is left unchanged.
function Applier:DescribeKept(entry)
  return string.format(
    L["%s: %s (left unchanged)"],
    MM.Actions.GetSlotLabel(entry.slot),
    L[tostring(entry.unresolvedReason)]
  )
end

-- A "N slot(s)" phrase without the awkward "1 slots".
local function slotCount(n)
  return L:Plural(n, "%d slot", "%d slots")
end

-- Append ", N slot(s) <suffix>" to a summary when the count is non-zero.
local function appendCount(summary, n, suffix)
  if n == 0 then
    return summary
  end
  return summary .. ", " .. slotCount(n) .. " " .. suffix
end

-- Captured macros the plan would recreate, deduped (the same macro on several
-- slots is one creation) and counted per scope against the free slots
-- GetNumMacros reports. Returns one warning line per scope that runs short;
-- empty when everything fits. A heads-up only — apply still proceeds and the
-- restores that don't fit fail per-slot.
function Applier:DescribeMacroShortfall(plan)
  local lines = {}
  local needed = { global = 0, character = 0 }
  local seen = {}
  for slot = 1, MM.MAX_ACTION_SLOT do
    local entry = plan.slots[slot]
    if entry and self:ClassifyEntry(entry) == "place" then
      local resolved = entry.resolved
      if resolved.kind == "macro" and not resolved.macro and resolved.restore then
        local scope = resolved.restore.scope == "global" and "global" or "character"
        local key = scope .. "\0" .. MM.Macros.HashBody(resolved.restore.body)
        if not seen[key] then
          seen[key] = true
          needed[scope] = needed[scope] + 1
        end
      end
    end
  end

  local globalCount, characterCount = GetNumMacros()
  local accountLimit, characterLimit = MM.Macros.Limits()
  local free = {
    global = math.max(0, accountLimit - (globalCount or 0)),
    character = math.max(0, characterLimit - (characterCount or 0)),
  }
  for _, scope in ipairs({ "global", "character" }) do
    if needed[scope] > free[scope] then
      local neededText = scope == "global" and L:Plural(needed[scope], "%d new global macro", "%d new global macros")
        or L:Plural(needed[scope], "%d new character macro", "%d new character macros")
      lines[#lines + 1] = string.format(L["Applying needs %s; %s free."], neededText, slotCount(free[scope]))
    end
  end
  return lines
end

function Applier:PreviewProfile(profileId)
  local plan, reason = self:BuildPlan(profileId)
  if not plan then
    MM:Warn(L[reason])
    return nil
  end

  local debug = MM.DB:GetRoot().debug

  for _, conflict in ipairs(plan.conflicts) do
    MM:Warn(
      string.format(
        L["layer %s contains invalid slot %s (%s)."],
        conflict.firstLayer,
        tostring(conflict.slot),
        L[conflict.secondLayer]
      )
    )
  end

  for _, line in ipairs(self:DescribeMacroShortfall(plan)) do
    MM:Warn(line)
  end

  -- Body: one "slot: from → to" line per change. Failures are always warned;
  -- expected left-unchanged slots are debug-only.
  local changed = 0
  local unavailable = 0
  local issues = {}
  for slot = 1, MM.MAX_ACTION_SLOT do
    local entry = plan.slots[slot]
    local action = entry and self:ClassifyEntry(entry)
    if action == "unavailable" then
      unavailable = unavailable + 1
      MM:Warn(self:DescribeUnavailable(entry))
    elseif action == "place" or action == "clear" then
      changed = changed + 1
      MM:Print(self:DescribeChange(entry))
    elseif action == "keep" then
      issues[#issues + 1] = self:DescribeKept(entry)
    end
  end

  local summary = changed == 0 and L["no changes"] or string.format(L["%s would change"], slotCount(changed))
  MM:Print(appendCount(summary, unavailable, L["not available"]))

  if debug then
    for _, line in ipairs(issues) do
      MM:Debug(line)
    end
  end

  return plan
end

function Applier:CanApply()
  if InCombatLockdown() then
    return false, "combat lockdown"
  end

  if GetCursorInfo() then
    return false, "cursor is not empty"
  end

  return true
end

function Applier:ApplyEntry(entry)
  local slot = tonumber(entry.slot)
  if not MM.Actions.IsValidSlot(slot) then
    return false, "invalid action slot"
  end

  local unplaceable = entry.resolved and entry.resolved.pickupAvailable == false
  if not entry.resolved or (unplaceable and entry.fallback == "clear") then
    if entry.fallback == "clear" then
      local ok, reason = MM.Actions.ClearSlot(slot)
      if ok then
        return true, "cleared unresolved slot"
      end
      return false, reason
    end

    return true, "left unresolved slot unchanged"
  end

  if entry.resolved.kind == "ignore" then
    return true, "ignored"
  end

  if entry.resolved.kind == "empty" then
    return MM.Actions.ClearSlot(slot)
  end

  if entry.resolved.pickupAvailable == false then
    return false, string.format(L["%s is not available"], entry.resolved.label or L["action"])
  end

  -- The client no-ops dropping the ability the Single Button Assistant currently
  -- recommends onto the assistant's own slot (it reads as already there); empty
  -- the slot first so the replacement actually lands.
  if MM.Spells.IsAssistedCombatSlot(slot) then
    MM.Actions.ClearSlot(slot)
  end

  -- Macro mode: a smartAction can render as a generated macro instead of the raw
  -- action. A body that won't render (action outside the family, or too long after
  -- substitution) falls back to placing the action directly rather than failing.
  local body = MM.Macros.ResolvedAsMacro(entry.resolved)
  if body then
    return self:ApplyMacroEntry(entry, slot, entry.resolved.smartAction, body)
  end

  -- A restorable macro doesn't exist on this character yet: recreate it in its
  -- captured scope first, then place it like any other macro. An earlier slot in
  -- this run may have just restored the same macro, so re-resolve before
  -- creating another copy.
  if entry.resolved.kind == "macro" and not entry.resolved.macro then
    entry.resolved.macro = MM.Macros.Resolve(entry.assignment)
    if not entry.resolved.macro then
      local restored, restoreReason = MM.Macros.RestoreUserMacro(entry.resolved.restore)
      if not restored then
        return false, restoreReason
      end
      entry.resolved.macro = restored
    end
  end

  local pickedUp
  if entry.resolved.kind == "spell" then
    pickedUp = MM.Spells.Pickup(entry.resolved.id)
  elseif entry.resolved.kind == "item" then
    pickedUp = MM.Items.Pickup(entry.resolved.id)
  elseif entry.resolved.kind == "macro" then
    pickedUp = MM.Macros.Pickup(entry.resolved.macro)
  elseif entry.resolved.kind == "mount" then
    pickedUp = MM.Mounts.Pickup(entry.resolved.id)
  elseif entry.resolved.kind == "battlepet" then
    pickedUp = MM.BattlePets.Pickup(entry.resolved.id)
  elseif entry.resolved.kind == "flyout" then
    pickedUp = MM.Flyouts.Pickup(entry.resolved.id)
  elseif entry.resolved.kind == "equipmentset" then
    pickedUp = MM.EquipmentSets.Pickup(entry.resolved.name)
  elseif entry.resolved.kind == "outfit" then
    pickedUp = MM.Outfits.Pickup(entry.resolved.id)
  else
    return false, "unsupported resolved action kind " .. tostring(entry.resolved.kind)
  end

  if not pickedUp or not GetCursorInfo() then
    ClearCursor()
    return false, "could not pick up action"
  end

  return MM.Actions.PlaceCursor(slot)
end

-- Reconcile the macro for `entry`'s slot to the already-rendered `body` (reuse /
-- edit / create) through the per-character registry, and place it.
function Applier:ApplyMacroEntry(entry, slot, smartAction, body)
  local record = MM.DB:GetMacroRecord(entry.layerId, slot)
  local name, nameReason = MM.Macros.MacroName(smartAction)
  if not name then
    return false, nameReason
  end
  local macro, result = MM.Macros.EnsureMacro(record, name, body)
  if not macro then
    return false, result
  end
  MM.DB:SetMacroRecord(entry.layerId, slot, result)

  -- Expose the macro on the resolved action so IsResolvedInSlot recognises it.
  entry.resolved.macro = macro

  if not MM.Macros.Pickup(macro) or not GetCursorInfo() then
    ClearCursor()
    return false, "could not pick up macro"
  end
  return MM.Actions.PlaceCursor(slot)
end

-- Delete generated macros no plan slot wants anymore (smartAction switched off macro
-- mode, slot reassigned, layer/smartAction deleted). Runs after applying, so a slot
-- that still wants its macro has refreshed the registry first.
function Applier:CleanupMacroOrphans(plan)
  local registry = MM.DB:GetMacroRegistry()

  local wanted = {}
  for slot = 1, MM.MAX_ACTION_SLOT do
    local entry = plan.slots[slot]
    if entry and entry.resolved and MM.Macros.ResolvedAsMacro(entry.resolved) then
      wanted[entry.layerId] = wanted[entry.layerId] or {}
      wanted[entry.layerId][slot] = true
    end
  end

  for layerId, slots in pairs(registry) do
    for slot, record in pairs(slots) do
      if not (wanted[layerId] and wanted[layerId][slot]) then
        MM.Macros.DeleteOwned(record)
        slots[slot] = nil
      end
    end
    if next(slots) == nil then
      registry[layerId] = nil
    end
  end

  -- Safety net: delete any macro carrying our owner marker that no surviving
  -- registry record accounts for, recovering from a lost or desynced registry.
  local referenced = {}
  for _, slots in pairs(registry) do
    for _, record in pairs(slots) do
      referenced[(record.name or "") .. "\0" .. (record.bodyHash or "")] = true
    end
  end

  local orphanIndices = {}
  for _, macro in ipairs(MM.Macros.Scan()) do
    if MM.Macros.IsOwned(macro) and not referenced[macro.name .. "\0" .. macro.bodyHash] then
      orphanIndices[#orphanIndices + 1] = macro.index
    end
  end
  -- Delete from the highest index down so DeleteMacro's renumbering can't shift a
  -- still-pending target.
  table.sort(orphanIndices, function(left, right)
    return left > right
  end)
  for _, index in ipairs(orphanIndices) do
    MM.Macros.Delete(index)
  end
end

function Applier:ApplyProfile(profileId, options)
  options = options or {}

  local canApply, reason = self:CanApply()
  if not canApply then
    MM:Warn(string.format(L["cannot apply: %s"], L[reason]))
    return false
  end

  local plan, planReason = self:BuildPlan(profileId)
  if not plan then
    MM:Warn(L[planReason])
    return false
  end

  if #plan.conflicts > 0 and not options.allowConflicts then
    MM:Warn(L["cannot apply because active layers contain invalid slots. Use /mm preview for details."])
    return false
  end

  for _, line in ipairs(self:DescribeMacroShortfall(plan)) do
    MM:Warn(line)
  end

  local updated = 0
  local unavailable = 0
  local failed = 0
  local issues = {} -- debug-only: left-unchanged slots; failures are always warned

  for slot = 1, MM.MAX_ACTION_SLOT do
    local entry = plan.slots[slot]
    local action = entry and self:ClassifyEntry(entry)
    if action == "unavailable" then
      unavailable = unavailable + 1
      MM:Warn(self:DescribeUnavailable(entry))
    elseif action == "place" or action == "clear" then
      -- Describe the change before ApplyEntry overwrites the slot.
      local line = self:DescribeChange(entry)
      local ok, applyReason = self:ApplyEntry(entry)
      if ok then
        updated = updated + 1
        MM:Print(line)
      else
        failed = failed + 1
        MM:Warn(string.format("%s: %s", MM.Actions.GetSlotLabel(slot), L[applyReason]))
      end
    elseif action == "keep" then
      issues[#issues + 1] = self:DescribeKept(entry)
    end
  end

  self:CleanupMacroOrphans(plan)

  local summary = updated == 0 and L["no changes"] or string.format(L["%s updated"], slotCount(updated))
  summary = appendCount(summary, unavailable, L["not available"])
  summary = appendCount(summary, failed, L["failed"])
  MM:Print(summary)

  if MM.DB:GetRoot().debug then
    for _, line in ipairs(issues) do
      MM:Debug(line)
    end
  end

  return failed == 0
end
