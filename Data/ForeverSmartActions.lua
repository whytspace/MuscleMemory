local ADDON_NAME, MM = ...

-- WoW Forever's predefined smart actions. Spells are listed by their first rank and
-- resolve to the highest rank the character knows; pet spells to the rank the pet knows.
if not MM.Specs.IsForever() then
  return
end

local function Spell(spellId)
  return { type = "spell", id = spellId, rankOffset = 0 }
end

local function Item(itemId)
  return { type = "item", id = itemId }
end

-- Names stay English in every locale: they are raid shorthand players use as-is.
MM.PredefinedSmartActions = {
  interrupt = {
    name = "Interrupt",
    -- Shipped as a macro so the interrupt fires at your focus target (falling back
    -- to your current target via the empty conditional).
    mode = "macro",
    macroTemplate = "#showtooltip\n/use [@focus,harm][] %name%",
    candidates = {
      Spell(1766), -- Kick
      -- Pummel (Berserker Stance) before Shield Bash (needs a shield): most warriors deal damage.
      Spell(6552), -- Pummel
      Spell(72), -- Shield Bash
      Spell(2139), -- Counterspell
      Spell(8042), -- Earth Shock
      Spell(15487), -- Silence
      Spell(410176), -- Skull Bash
      Spell(425609), -- Rebuke
      Spell(19244), -- Spell Lock (Felhunter)
    },
  },
  stun = {
    name = "Stun",
    candidates = {
      Spell(853), -- Hammer of Justice
      Spell(408), -- Kidney Shot
      Spell(1833), -- Cheap Shot
      Spell(5211), -- Bash
      Spell(9005), -- Pounce
      Spell(12809), -- Concussion Blow
      Spell(19577), -- Intimidation
      Spell(440488), -- Shockwave
      Spell(20549), -- War Stomp
    },
  },
  hard_cc = {
    name = "Hard CC",
    candidates = {
      Spell(118), -- Polymorph
      Spell(1499), -- Freezing Trap
      Spell(20066), -- Repentance
      Spell(5782), -- Fear
      Spell(710), -- Banish
      Spell(2637), -- Hibernate
      Spell(9484), -- Shackle Undead
      Spell(6770), -- Sap
      Spell(6358), -- Seduction (Succubus)
    },
  },
  soft_cc = {
    name = "Soft CC",
    candidates = {
      Spell(2094), -- Blind
      Spell(1776), -- Gouge
      Spell(8122), -- Psychic Scream
      Spell(5246), -- Intimidating Shout
      Spell(19503), -- Scatter Shot
      Spell(5484), -- Howl of Terror
      Spell(6789), -- Death Coil
    },
  },
  battle_rez = {
    name = "Battle Rez",
    candidates = {
      Spell(20484), -- Rebirth
      -- A Soulstone goes on a living ally before they die. Strongest first.
      Item(16896), -- Major Soulstone
      Item(16895), -- Greater Soulstone
      Item(16893), -- Soulstone
      Item(16892), -- Lesser Soulstone
      Item(5232), -- Minor Soulstone
    },
  },
  taunt = {
    name = "Taunt",
    candidates = {
      Spell(355), -- Taunt
      Spell(6795), -- Growl
      Spell(2649), -- Growl (hunter pet)
      Spell(3716), -- Torment (Voidwalker)
    },
  },
  movement = {
    name = "Movement",
    candidates = {
      Spell(2983), -- Sprint
      Spell(1850), -- Dash
      Spell(1953), -- Blink
      Spell(5118), -- Aspect of the Cheetah
      Spell(2645), -- Ghost Wolf
      Spell(100), -- Charge
    },
  },
}
