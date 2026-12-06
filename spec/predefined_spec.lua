local addon = require("spec.helpers.addon")
local Stubs = require("spec.helpers.wow_stubs")

describe("Predefined smart actions", function()
  it("are retail's on retail", function()
    local MM = addon.fresh()
    assert.is_table(MM.PredefinedSmartActions.lust)
    assert.equals(MM.SpellIds.SOLAR_BEAM, MM.PredefinedSmartActions.interrupt.candidates[1].id)
  end)

  describe("on WoW Forever", function()
    local MM, stubs
    before_each(function()
      stubs = Stubs.new()
      stubs.globals.WOW_PROJECT_ID, stubs.globals.WOW_PROJECT_CAMELOT = 18, 18
      MM = addon.fresh({ stubs = stubs })
    end)

    it("are Forever's own, without actions it has no spells for", function()
      assert.is_nil(MM.PredefinedSmartActions.lust)
      assert.is_nil(MM.PredefinedSmartActions.arcane_torrent)
      assert.equals(1766, MM.PredefinedSmartActions.interrupt.candidates[1].id)
    end)

    it("resolve a pet spell candidate to the rank the pet knows", function()
      stubs:setSpell(2649, { name = "Growl", rank = 1 })
      stubs:setSpell(14917, { name = "Growl", rank = 3, petKnown = true })
      stubs.world.petSpells = { 14917 }
      local resolved = MM.Resolver:ResolveAction({ type = "action", source = "predefined", id = "taunt" })
      assert.equals(14917, resolved.id)
    end)

    it("resolve a spell candidate to the highest known rank", function()
      stubs:setSpell(1766, { name = "Kick", rank = 1, known = true })
      stubs:setSpell(1767, { name = "Kick", rank = 2, known = true })
      local resolved = MM.Resolver:ResolveAction({ type = "action", source = "predefined", id = "interrupt" })
      assert.equals(1767, resolved.id)
    end)
  end)
end)
