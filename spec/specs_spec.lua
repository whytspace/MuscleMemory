local addon = require("spec.helpers.addon")

describe("Specs", function()
  describe("on retail", function()
    local MM, stubs
    before_each(function()
      MM, stubs = addon.fresh()
      stubs:setCharacter({
        class = "DRUID",
        specId = 104,
        role = "TANK",
        classSpecs = {
          [11] = { { id = 102, name = "Balance" }, { id = 103, name = "Feral" }, { id = 104, name = "Guardian" } },
        },
      })
    end)

    it("has no talent sets", function()
      assert.is_false(MM.Specs.HasGroups())
      assert.is_nil(MM.Specs.CurrentGroup())
    end)

    it("is the active spec, with its role", function()
      assert.equals(104, MM.Specs.Current())
      assert.equals("TANK", MM.Specs.CurrentRole())
      assert.is_true(MM.Specs.HasRoles())
    end)

    it("lists a class's specs and names a stored one", function()
      assert.same({
        { token = 102, name = "Balance" },
        { token = 103, name = "Feral" },
        { token = 104, name = "Guardian" },
      }, MM.Specs.ForPlayer())
      assert.equals("Feral", MM.Specs.Name(103))
    end)
  end)

  describe("on WoW Forever", function()
    local MM, stubs
    before_each(function()
      local env
      MM, stubs, env = addon.fresh()
      env.WOW_PROJECT_ID, env.WOW_PROJECT_CAMELOT = 18, 18
      -- Listed out of talent-window order, which orderIndex restores.
      stubs:setCharacter({
        class = "HUNTER",
        specId = 1485,
        role = "DAMAGER",
        forever = true,
        classTrees = {
          [3] = {
            { groupID = 11370, displayName = "Survival", orderIndex = 2 },
            { groupID = 11372, displayName = "Beast Mastery", orderIndex = 0 },
            { groupID = 11371, displayName = "Marksmanship", orderIndex = 1 },
          },
        },
      })
    end)

    it("is the talent tree with the most points", function()
      stubs:setCharacter({ treePoints = { [11371] = 5, [11370] = 10 } })
      assert.equals(11370, MM.Specs.Current())
      assert.is_true(MM.Conditions.Match({ specs = { 11370 } }))
      assert.is_false(MM.Conditions.Match({ specs = { 11371 } }))
    end)

    it("is the leftmost tree on a tie", function()
      stubs:setCharacter({ treePoints = { [11370] = 5, [11372] = 5 } })
      assert.equals(11372, MM.Specs.Current())
    end)

    it("is none before any points are spent", function()
      assert.is_nil(MM.Specs.Current())
      assert.is_false(MM.Conditions.Match({ specs = { 11372 } }))
    end)

    it("matches the active talent set", function()
      assert.equals(1, MM.Specs.CurrentGroup())
      assert.is_true(MM.Conditions.Match({ specGroups = { 1 } }))
      stubs:setCharacter({ specGroup = 2 })
      assert.is_false(MM.Conditions.Match({ specGroups = { 1 } }))
      assert.is_true(MM.Conditions.Match({ specGroups = { 1, 2 } }))
      assert.is_true(MM.Conditions.Any({ specGroups = { 2 } }))
    end)

    it("accepts talent sets in conditions", function()
      assert.same({ specGroups = { 2 } }, MM.Validate.Conditions({ specGroups = { 2 } }))
    end)

    it("has no role", function()
      assert.is_false(MM.Specs.HasRoles())
      assert.is_nil(MM.Specs.CurrentRole())
    end)

    it("lists a class's trees in talent-window order and names a stored one", function()
      assert.same({
        { token = 11372, name = "Beast Mastery" },
        { token = 11371, name = "Marksmanship" },
        { token = 11370, name = "Survival" },
      }, MM.Specs.ForPlayer())
      assert.same({}, MM.Specs.ForClass(6))
      assert.equals("Marksmanship", MM.Specs.Name(11371))
    end)
  end)
end)
