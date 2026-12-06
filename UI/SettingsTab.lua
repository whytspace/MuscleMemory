local ADDON_NAME, MM = ...
local L = MM.L

-- The Settings tab: the active profile's fallback, which decides what happens to
-- a managed slot whose action can't resolve or be placed for the current character. The design
-- shows an Ignore/Clear segmented control; natively that's a pair of radios.
-- "Ignore" maps to the stored fallback value "keep".
local SettingsTab = {}
MM.ui.SettingsTab = SettingsTab

local Widgets = MM.ui.Widgets
local colors = Widgets.colors

-- Labels/hints stay English at file scope; L[] wraps them at render time.
local FALLBACK_OPTIONS = {
  { value = "keep", label = "Ignore", hint = "Leave whatever action is already there." },
  { value = "clear", label = "Clear", hint = "Remove the existing action, if any." },
}

-- How binding an action covered by a Smart Action behaves.
local SUGGEST_OPTIONS = {
  { value = "never", label = "Never", hint = "Always bind exactly what you chose." },
  { value = "suggest", label = "Suggest", hint = "Ask via a popup." },
  { value = "auto", label = "Automatic", hint = "Bind the Smart Action; asks only when several match." },
}

-- How capturing a ranked spell (WoW Forever) stores its rank.
local RANK_CAPTURE_OPTIONS = {
  { value = "relative", label = "Relative to highest", hint = "Rank 2 of 3 follows the highest rank − 1." },
  { value = "exact", label = "Exact rank", hint = "Keep the captured rank." },
  { value = "highest", label = "Always highest", hint = "Follow the highest rank." },
}

-- How the add-on reacts when an event re-scan finds changes to apply.
local RESPONSE_OPTIONS = {
  { value = "ignore", label = "Do nothing", hint = "Detect changes silently." },
  { value = "print", label = "Print a message", hint = "List what would change in chat." },
  { value = "popup", label = "Show a popup", hint = "Ask to preview or apply." },
  { value = "apply", label = "Apply automatically", hint = "Apply and print a summary." },
}

local RADIO_ROW_HEIGHT = 20

-- Build a vertical radio group below `anchor`; returns the radios keyed by value
-- and the last row so the next section can anchor under it. Each option is a
-- full-width clickable row so the label and hint trigger the choice, not just
-- the radio dot; the radio itself is display-only.
local function buildRadioGroup(column, anchor, options, onSelect)
  local radios = {}
  for _, option in ipairs(options) do
    local row = CreateFrame("Button", nil, column)
    row:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -14)
    row:SetPoint("RIGHT", column, "RIGHT", 0, 0)
    row:SetHeight(RADIO_ROW_HEIGHT)

    local radio = CreateFrame("CheckButton", nil, row, "UIRadioButtonTemplate")
    radio:SetPoint("LEFT", row, "LEFT", 0, 0)
    radio:EnableMouse(false)
    radios[option.value] = radio

    local label = Widgets.Label(row, "GameFontHighlight", L[option.label], colors.parchment)
    label:SetPoint("LEFT", radio, "RIGHT", 6, 0)

    local hint = Widgets.Label(row, "GameFontDisableSmall", "\226\128\148 " .. L[option.hint])
    hint:SetPoint("LEFT", label, "RIGHT", 6, 0)

    row:SetScript("OnClick", function()
      onSelect(option.value)
    end)

    anchor = row
  end
  return radios, anchor
end

-- One titled radio group below `anchor`; returns its radios, its last row and the height it adds.
local function buildSection(column, anchor, gap, heading, blurbText, options, onSelect)
  local title = Widgets.Label(column, "GameFontNormal", heading, colors.parchment)
  if anchor then
    title:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -gap)
  else
    title:SetPoint("TOPLEFT", column, "TOPLEFT", 0, 0)
  end

  local blurb = Widgets.Label(column, "GameFontHighlightSmall", blurbText)
  blurb:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
  blurb:SetWidth(480)
  blurb:SetJustifyH("LEFT")
  blurb:SetTextColor(Widgets.unpackColor(colors.muted))

  local radios, last = buildRadioGroup(column, blurb, options, onSelect)
  local height = gap + title:GetStringHeight() + 6 + blurb:GetStringHeight() + #options * (14 + RADIO_ROW_HEIGHT)
  return radios, last, height
end

function SettingsTab:Build(parent)
  -- More sections than fit the panel on WoW Forever, so the column scrolls.
  local scrollBox, column = Widgets.ScrollList(parent, "settings")
  scrollBox:SetPoint("TOPLEFT", parent, "TOPLEFT", 40, -28)
  scrollBox:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -30, 12)

  local function select(setter)
    return function(value)
      MM.DB[setter](MM.DB, value)
      self:Refresh()
    end
  end

  local anchor, height, total
  self.fallbackRadios, anchor, total = buildSection(
    column,
    nil,
    0,
    L["When a slot can't resolve"],
    L["Decide what happens to an action-bar slot when a Layer is applied and the current character can't use its action (like an unlearned spell or a Smart Action with no usable ability)."],
    FALLBACK_OPTIONS,
    select("SetFallback")
  )

  self.responseRadios, anchor, height = buildSection(
    column,
    anchor,
    28,
    L["When changes are detected"],
    L["An event such as logging in, changing specialization or learning a spell re-scans the active profile. Choose how the add-on reacts when that scan finds changes to apply."],
    RESPONSE_OPTIONS,
    select("SetResponse")
  )
  total = total + height

  self.suggestRadios, anchor, height = buildSection(
    column,
    anchor,
    28,
    L["When binding an action"],
    L["Some abilities are covered by a Smart Action (an interrupt, a per-class racial, ...). Choose what happens when you bind one of those to a slot."],
    SUGGEST_OPTIONS,
    select("SetSuggestMode")
  )
  total = total + height

  if MM.Specs.IsForever() then
    local rankRadios, _, rankHeight = buildSection(
      column,
      anchor,
      28,
      L["When capturing a ranked spell"],
      L["Choose which rank a captured spell keeps as you learn new ranks. A slot's Rank menu changes it later."],
      RANK_CAPTURE_OPTIONS,
      select("SetRankCapture")
    )
    self.rankCaptureRadios = rankRadios
    total = total + rankHeight
  end

  column:SetHeight(total)
  self:Refresh()
end

-- Built once; Refresh just re-syncs each group to its stored value.
function SettingsTab:Refresh()
  local fallback = MM.DB:GetFallback()
  for value, radio in pairs(self.fallbackRadios or {}) do
    radio:SetChecked(value == fallback)
  end

  local response = MM.DB:GetResponse()
  for value, radio in pairs(self.responseRadios or {}) do
    radio:SetChecked(value == response)
  end

  local suggestMode = MM.DB:GetSuggestMode()
  for value, radio in pairs(self.suggestRadios or {}) do
    radio:SetChecked(value == suggestMode)
  end

  local rankCapture = MM.DB:GetRankCapture()
  for value, radio in pairs(self.rankCaptureRadios or {}) do
    radio:SetChecked(value == rankCapture)
  end
end
