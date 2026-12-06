local ADDON_NAME, MM = ...

local EquipmentSets = {}
MM.EquipmentSets = EquipmentSets

function EquipmentSets.GetId(name)
  if not name then
    return nil
  end

  return C_EquipmentSet.GetEquipmentSetID(name)
end

function EquipmentSets.Exists(name)
  return EquipmentSets.GetId(name) ~= nil
end

function EquipmentSets.Pickup(name)
  local id = EquipmentSets.GetId(name)
  if not id then
    return false
  end

  C_EquipmentSet.PickupEquipmentSet(id)
  return true
end
