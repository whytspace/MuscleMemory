local addon = require("spec.helpers.addon")
local Stubs = require("spec.helpers.wow_stubs")

describe("Spell ranks", function()
  local MM, stubs
  before_each(function()
    stubs = Stubs.new()
    stubs.globals.WOW_PROJECT_ID, stubs.globals.WOW_PROJECT_CAMELOT = 18, 18
    MM = addon.fresh({ stubs = stubs })
    -- Arcane Shot Ranks 1-3 known, listed out of order; Rank 4 not learned yet.
    stubs:setSpell(14282, { name = "Arcane Shot", rank = 3, known = true })
    stubs:setSpell(3044, { name = "Arcane Shot", rank = 1, known = true })
    stubs:setSpell(14281, { name = "Arcane Shot", rank = 2, known = true })
    stubs:setSpell(14283, { name = "Arcane Shot", rank = 4 })
    stubs:setSpell(1766, { name = "Kick", known = true })
  end)

  describe("KnownRanks", function()
    it("lists a spell's known ranks, lowest first, from any of them", function()
      assert.same({ 3044, 14281, 14282 }, MM.Spells.KnownRanks(14281))
    end)

    it("is nil for a spell without ranks", function()
      assert.is_nil(MM.Spells.KnownRanks(1766))
    end)

    it("is nil on retail, where a numbered subtext is no rank", function()
      local retail, retailStubs = addon.fresh()
      retailStubs:setSpell(1, { name = "Battle for Azeroth Pathfinder", rank = 1, known = true })
      assert.is_nil(retail.Spells.KnownRanks(1))
      assert.equals("Battle for Azeroth Pathfinder", retail.Spells.DisplayName(1))
    end)

    it("picks up a newly learned rank after a reset", function()
      MM.Spells.KnownRanks(3044)
      stubs:setSpell(14283, { name = "Arcane Shot", rank = 4, known = true })
      MM.Spells.ResetRanks()
      assert.same({ 3044, 14281, 14282, 14283 }, MM.Spells.KnownRanks(3044))
    end)
  end)

  describe("pet spells", function()
    before_each(function()
      -- The pet spellbook lists only the rank the pet knows; lower ranks count as unknown.
      stubs:setSpell(2649, { name = "Growl", rank = 1 })
      stubs:setSpell(14917, { name = "Growl", rank = 3, petKnown = true })
      stubs:setSpell(6795, { name = "Growl" })
    end)

    it("follow the rank the pet knows", function()
      stubs.world.petSpells = { 14917 }
      assert.equals(14917, MM.Spells.ResolveRank(2649, 0))
      assert.is_nil(MM.Spells.ResolveRank(2649, 1))
      assert.equals(14917, MM.Resolver:ResolveAction({ type = "spell", id = 2649, rankOffset = 0 }).id)
    end)

    it("pick up from the pet spellbook", function()
      stubs.world.petSpells = { 14917 }
      MM.Spells.Pickup(14917)
      assert.equals("petaction", stubs.world.cursor.type)
    end)

    it("match a bar holding the pet spell", function()
      stubs.world.petSpells = { 14917 }
      stubs:setSlot(1, { actionType = "spell", id = 14917, subType = "pet" })
      local resolved = MM.Resolver:ResolveAction({ type = "spell", id = 2649, rankOffset = 0 })
      assert.is_true(MM.Actions.IsResolvedInSlot(resolved, 1))
    end)

    it("are unavailable while no pet is out", function()
      local resolved, reason = MM.Resolver:ResolveAction(
        { type = "spell", id = 2649, rankOffset = 0 },
        { requireAvailable = true }
      )
      assert.is_nil(resolved)
      assert.equals("spell not known", reason)
    end)

    it("leave a same-named spell without ranks alone", function()
      stubs.world.petSpells = { 14917 }
      assert.equals(6795, MM.Spells.ResolveRank(6795, 0))
    end)
  end)

  describe("ResolveRank", function()
    it("counts the offset down from the highest known rank", function()
      assert.equals(14282, MM.Spells.ResolveRank(3044, 0))
      assert.equals(14281, MM.Spells.ResolveRank(3044, 1))
      assert.equals(3044, MM.Spells.ResolveRank(3044, 2))
    end)

    it("is nil when the offset reaches past the known ranks", function()
      assert.is_nil(MM.Spells.ResolveRank(3044, 3))
    end)

    it("keeps the id without an offset or ranks", function()
      assert.equals(14281, MM.Spells.ResolveRank(14281, nil))
      assert.equals(1766, MM.Spells.ResolveRank(1766, 0))
    end)
  end)

  describe("capture", function()
    it("captures the highest rank as following the highest, named by the first rank", function()
      stubs:setSlot(1, { actionType = "spell", id = 14282 })
      assert.same({ type = "spell", id = 3044, rankOffset = 0 }, MM.Capture:FromSlot(1))
    end)

    it("captures a lower rank relative to the highest by default", function()
      stubs:setSlot(1, { actionType = "spell", id = 14281 })
      assert.same({ type = "spell", id = 3044, rankOffset = 1 }, MM.Capture:FromSlot(1))
    end)

    it("captures the exact rank when set to", function()
      MM.DB:SetRankCapture("exact")
      stubs:setSlot(1, { actionType = "spell", id = 14282 })
      assert.same({ type = "spell", id = 14282 }, MM.Capture:FromSlot(1))
    end)

    it("captures any rank as the highest when set to", function()
      MM.DB:SetRankCapture("highest")
      stubs:setSlot(1, { actionType = "spell", id = 3044 })
      assert.same({ type = "spell", id = 3044, rankOffset = 0 }, MM.Capture:FromSlot(1))
    end)

    it("rejects an unknown rank capture mode", function()
      assert.is_false((MM.DB:SetRankCapture("lowest")))
      assert.equals("relative", MM.DB:GetRankCapture())
    end)
  end)

  describe("resolve", function()
    it("places the rank the offset picks", function()
      local resolved = MM.Resolver:ResolveAction({ type = "spell", id = 3044, rankOffset = 1 })
      assert.equals(14281, resolved.id)
    end)

    it("leaves the slot unresolved when the offset reaches past the known ranks", function()
      local resolved, reason = MM.Resolver:ResolveAction({ type = "spell", id = 3044, rankOffset = 5 })
      assert.is_nil(resolved)
      assert.equals("rank not known", reason)
    end)

    it("matches only a bar holding exactly the resolved rank", function()
      stubs:setSlot(1, { actionType = "spell", id = 14281 })
      local resolved = MM.Resolver:ResolveAction({ type = "spell", id = 3044, rankOffset = 0 })
      assert.is_false(MM.Actions.IsResolvedInSlot(resolved, 1))
      stubs:setSlot(1, { actionType = "spell", id = 14282 })
      assert.is_true(MM.Actions.IsResolvedInSlot(resolved, 1))
    end)
  end)

  describe("macros", function()
    it("casts the highest rank by name and a lower rank by name and rank", function()
      local highest = MM.Resolver:ResolveAction({ type = "spell", id = 3044, rankOffset = 0 })
      assert.equals("/cast Arcane Shot", MM.Macros.RenderTemplate("/cast %name%", highest))
      local lower = MM.Resolver:ResolveAction({ type = "spell", id = 3044, rankOffset = 1 })
      assert.equals("/cast Arcane Shot(Rank 2)", MM.Macros.RenderTemplate("/cast %name%", lower))
    end)
  end)

  describe("preview lines", function()
    it("link the live and the planned spell", function()
      stubs:setSlot(1, { actionType = "spell", id = 14281 })
      MM.DB:SetSlot("Core", 1, { type = "spell", id = 3044, rankOffset = 0 })
      local plan = MM.Applier:BuildPlan()
      assert.equals(
        "Bar 1 button 1: |Hspell:14281|h[Arcane Shot]|h → |Hspell:14282|h[Arcane Shot]|h",
        MM.Applier:DescribeChange(plan.slots[1])
      )
    end)

    it("keep the plain label where the API reports a change", function()
      stubs:setSlot(1, { actionType = "spell", id = 14281 })
      MM.DB:SetSlot("Core", 1, { type = "spell", id = 3044, rankOffset = 0 })
      local plan = MM.Applier:BuildPlan()
      assert.equals("Arcane Shot (Rank 3)", MM.Applier:DescribeTo(plan.slots[1]))
    end)
  end)

  describe("DisplayName", function()
    it("adds the rank to a ranked spell's name", function()
      assert.equals("Arcane Shot (Rank 2)", MM.Spells.DisplayName(14281))
      assert.equals("Kick", MM.Spells.DisplayName(1766))
    end)
  end)

  describe("validation", function()
    it("accepts a whole rank offset on a spell", function()
      assert.same(
        { type = "spell", id = 3044, rankOffset = 2 },
        MM.Validate.Assignment({ type = "spell", id = 3044, rankOffset = 2 })
      )
    end)

    it("rejects a rank offset elsewhere or out of range", function()
      assert.is_nil(MM.Validate.Assignment({ type = "item", id = 1, rankOffset = 0 }))
      assert.is_nil(MM.Validate.Assignment({ type = "spell", id = 3044, rankOffset = -1 }))
      assert.is_nil(MM.Validate.Assignment({ type = "spell", id = 3044, rankOffset = 1.5 }))
    end)
  end)
end)
