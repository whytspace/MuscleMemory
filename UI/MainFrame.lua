local ADDON_NAME, MM = ...
local L = MM.L

-- The window: native frame chrome, the tab strip, the profile / Preview / Apply
-- header, and the content host that swaps in one tab module at a time. Public
-- surface (Open / Refresh / PromptApply) is what Core, SlashCommands and Events
-- already call, so it stays stable.
local UI = {}
MM.UI = UI
MM:RegisterModule("UI", UI)

MM.ui.state = MM.ui.state or { tab = "layers" }

-- The packaged logo texture (Assets/logo.tga; regenerate from logo.png with
-- scripts/build-textures.sh). Used for the title-bar portrait and the About page.
MM.ui.LOGO_TEXTURE = "Interface\\AddOns\\MuscleMemory\\Assets\\logo"

-- Blizzard's own help button art, at the size and offsets its windows use.
local HELP_ICON = "Interface\\common\\help-i"
local HELP_RING = "Interface\\Minimap\\MiniMap-TrackingBorder"
local HELP_BUTTON_SIZE = 64
local HELP_BUTTON_X = -14
local HELP_BUTTON_Y = -2

local TABS = {
  { id = "layers", label = "Layers", icon = MM.ui.Widgets.ICON.layers },
  { id = "actions", label = "Smart Actions", icon = MM.ui.Widgets.ICON.smartAction },
  { id = "settings", label = "Settings" },
  { id = "profiles", label = "Profiles" },
  { id = "export", label = "Export", icon = MM.ui.Widgets.ICON.export },
  { id = "import", label = "Import", icon = MM.ui.Widgets.ICON.import },
  { id = "about", label = "About" },
}
UI.TABS = TABS

local TAB_DESCRIPTIONS = {
  layers = "A Layer is a set of managed action bar slots. If you manage the same slot with multiple Layers, the higher one wins; faded slots are left alone.",
  actions = "A Smart Action binds a purpose, like Interrupt, instead of a spell. Each character uses the first spell it can actually use for that purpose.",
  settings = "Settings change how the active profile behaves. Each profile has its own.",
  profiles = "A Profile is a separate Muscle Memory configuration with its own Layers and Smart Actions. Pick one for all your characters, and a different one for any character that needs it.",
  export = "Turn the Layers, Smart Actions and settings of the active profile into a code you can pass on to a friend.",
  import = "Paste a code you were given, pick what you want to take, and add it to this profile or a new one. Everything you import is added alongside your own — nothing of yours is replaced.",
}

local function tabBuilder(id)
  return ({
    layers = MM.ui.LayersTab,
    actions = MM.ui.SmartActionsTab,
    profiles = MM.ui.ProfilesTab,
    settings = MM.ui.SettingsTab,
    export = MM.ui.ExportTab,
    import = MM.ui.ImportTab,
    about = MM.ui.AboutTab,
  })[id]
end

-- Chrome ----------------------------------------------------------------------

local function makeTabButton(parent, label, onClick, iconTexture)
  local button = CreateFrame("Button", nil, parent)
  button:SetHeight(24)

  if iconTexture then
    button.icon = button:CreateTexture(nil, "ARTWORK")
    button.icon:SetSize(15, 15)
    button.icon:SetPoint("LEFT", button, "LEFT", 8, 0)
    button.icon:SetTexture(iconTexture)
  end

  button.label = button:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  button.label:SetText(label)
  if button.icon then
    button.label:SetPoint("LEFT", button.icon, "RIGHT", 5, 0)
    button:SetWidth(button.label:GetStringWidth() + 36)
  else
    button.label:SetPoint("CENTER")
    button:SetWidth(button.label:GetStringWidth() + 26)
  end

  button.underline = button:CreateTexture(nil, "ARTWORK")
  button.underline:SetPoint("BOTTOMLEFT", 4, -2)
  button.underline:SetPoint("BOTTOMRIGHT", -4, -2)
  button.underline:SetHeight(2)
  button.underline:SetColorTexture(MM.ui.Widgets.unpackColor(MM.ui.Widgets.colors.gold))

  button:SetScript("OnClick", onClick)
  button:SetScript("OnEnter", function(self)
    if not self.active then
      self.label:SetTextColor(MM.ui.Widgets.unpackColor(MM.ui.Widgets.colors.parchment))
      if self.icon then
        self.icon:SetVertexColor(0.85, 0.85, 0.85)
      end
    end
  end)
  button:SetScript("OnLeave", function(self)
    self:SetActive(self.active)
  end)

  function button:SetActive(active)
    self.active = active
    if active then
      self.label:SetTextColor(MM.ui.Widgets.unpackColor(MM.ui.Widgets.colors.gold))
    else
      self.label:SetTextColor(0.54, 0.49, 0.32)
    end
    if self.icon then
      -- Dim the two-tone glyph for inactive tabs without flattening its gold ramp.
      self.icon:SetVertexColor(active and 1 or 0.6, active and 1 or 0.6, active and 1 or 0.6)
    end
    self.underline:SetShown(active)
  end

  return button
end

function UI:CreateFrame()
  if self.frame then
    return
  end

  local frame = CreateFrame("Frame", "MuscleMemoryFrame", UIParent, "PortraitFrameTemplate")
  -- Tall enough for a 15-bar grid plus the legend on the Layers tab.
  frame:SetSize(1000, 754)
  frame:SetPoint("CENTER")
  frame:SetFrameStrata("MEDIUM")
  frame:SetToplevel(true)
  frame:Hide()
  frame:SetMovable(true)
  frame:EnableMouse(true)

  -- NOT in UISpecialFrames: the panel manager sweeps that list and would close
  -- us whenever a managed panel (spellbook, talents) opens. Handle Escape
  -- ourselves so the window stays put alongside Blizzard panels.
  frame:EnableKeyboard(true)
  frame:SetPropagateKeyboardInput(true)
  frame:SetScript("OnKeyDown", function(f, key)
    if key == "ESCAPE" then
      f:SetPropagateKeyboardInput(false)
      -- Escape backs out of the tutorial first; the window itself stays put.
      if MM.ui.Tutorial:IsActive() then
        MM.ui.Tutorial:Stop()
      else
        f:Hide()
      end
    else
      f:SetPropagateKeyboardInput(true)
    end
  end)

  frame:SetScript("OnHide", function()
    MM.ui.Tutorial:Stop()
  end)

  if frame.SetTitle then
    frame:SetTitle("Muscle Memory")
  end
  if frame.SetPortraitToAsset then
    frame:SetPortraitToAsset(MM.ui.LOGO_TEXTURE)
    -- Zoom the portrait texture out so the full logo sits inside the circular
    -- ring instead of being clipped by it, on a black disc.
    local portrait = frame.PortraitContainer and frame.PortraitContainer.portrait
    if portrait then
      portrait:SetTexCoord(-0.15, 1.15, -0.15, 1.15)

      local backdrop = frame.PortraitContainer:CreateTexture(nil, "BACKGROUND")
      backdrop:SetAllPoints(portrait)
      backdrop:SetColorTexture(0, 0, 0, 1)

      local mask = frame.PortraitContainer:CreateMaskTexture()
      mask:SetAllPoints(backdrop)
      mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDED", "CLAMPTOBLACKADDED")
      backdrop:AddMaskTexture(mask)
    end
  end

  -- Parented into the title bar, which is a child frame of its own and draws
  -- over anything placed on the window itself. Composed like Blizzard's
  -- MainHelpPlateButton: the ring art is off-centre in its texture, hence the
  -- offset on it.
  local titleBar = frame.TitleContainer or frame
  local helpScale = HELP_BUTTON_SIZE / 64
  local helpGlyph = 46 * helpScale

  local help = CreateFrame("Button", nil, titleBar)
  help:SetSize(HELP_BUTTON_SIZE, HELP_BUTTON_SIZE)
  help:SetFrameLevel(titleBar:GetFrameLevel() + 5)
  help:SetPoint("LEFT", titleBar, "LEFT", HELP_BUTTON_X, HELP_BUTTON_Y)
  -- The art is far wider than the disc, and the full square would swallow
  -- clicks meant for the tab row underneath it.
  local helpInset = 20 * helpScale
  help:SetHitRectInsets(helpInset, helpInset, helpInset, helpInset)

  local helpIcon = help:CreateTexture(nil, "ARTWORK")
  helpIcon:SetSize(helpGlyph, helpGlyph)
  helpIcon:SetPoint("CENTER")
  helpIcon:SetTexture(HELP_ICON)

  local helpRing = help:CreateTexture(nil, "OVERLAY")
  helpRing:SetSize(HELP_BUTTON_SIZE, HELP_BUTTON_SIZE)
  helpRing:SetPoint("CENTER", 12 * helpScale, -13 * helpScale)
  helpRing:SetTexture(HELP_RING)

  help:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight", "ADD")
  local helpHighlight = help:GetHighlightTexture()
  helpHighlight:ClearAllPoints()
  helpHighlight:SetSize(helpGlyph, helpGlyph)
  helpHighlight:SetPoint("CENTER", -1, 1)
  help:SetScript("OnEnter", function(button)
    -- The offset takes up the slack between the button and the art inside it.
    GameTooltip:SetOwner(button, "ANCHOR_TOP", 0, -(HELP_BUTTON_SIZE - 46 * (HELP_BUTTON_SIZE / 64)) / 2)
    GameTooltip:SetText(L["Tutorial"])
    GameTooltip:Show()
  end)
  help:SetScript("OnLeave", function()
    GameTooltip:Hide()
  end)
  help:SetScript("OnClick", function()
    if MM.ui.Tutorial:IsActive() then
      MM.ui.Tutorial:Stop()
    else
      MM.ui.Tutorial:Start(false)
    end
  end)
  self.helpButton = help

  -- Drag from the title bar.
  local titleRegion = frame.TitleContainer or frame
  titleRegion:EnableMouse(true)
  titleRegion:RegisterForDrag("LeftButton")
  titleRegion:SetScript("OnDragStart", function()
    frame:StartMoving()
  end)
  titleRegion:SetScript("OnDragStop", function()
    frame:StopMovingOrSizing()
  end)
  -- Right-click the title bar to snap the window back to centre.
  titleRegion:SetScript("OnMouseUp", function(_, button)
    if button == "RightButton" then
      self:ResetPosition()
    end
  end)

  -- Header row: tabs (left) + profile / Preview / Apply (right).
  self.tabButtons = {}
  local previousTab
  for _, tab in ipairs(TABS) do
    local button = makeTabButton(frame, L[tab.label], function()
      self:SelectTab(tab.id)
    end, tab.icon)
    if previousTab then
      button:SetPoint("LEFT", previousTab, "RIGHT", 6, 0)
    else
      -- Start the row clear of the top-left portrait rather than tucked under it,
      -- and high enough to reclaim the empty band below the title bar.
      button:SetPoint("TOPLEFT", frame, "TOPLEFT", 64, -34)
    end
    previousTab = button
    self.tabButtons[tab.id] = button
  end

  local apply = MM.ui.Widgets.Button(frame, L["Apply Now"], 96, function()
    MM.Applier:ApplyProfile()
    self:Refresh()
  end)
  apply:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -16, -34)

  local preview = MM.ui.Widgets.Button(frame, L["Preview\226\128\166"], 86, function()
    MM.Applier:PreviewProfile()
  end)
  preview:SetPoint("RIGHT", apply, "LEFT", -8, 0)

  -- Invisible spans, so the tutorial can highlight a header group as one region.
  local applyRow = CreateFrame("Frame", nil, frame)
  applyRow:SetPoint("TOPLEFT", preview, "TOPLEFT", -4, 4)
  applyRow:SetPoint("BOTTOMRIGHT", apply, "BOTTOMRIGHT", 4, -4)
  MM.ui.Tutorial:SetAnchor("frame.apply", applyRow)

  -- Undo/Redo revert configuration changes (never the bars themselves). They
  -- keep their place and fade when there is nothing to do; tooltips stay alive
  -- on the disabled state so the buttons remain discoverable.
  self.redoButton = MM.ui.Widgets.IconButton(frame, MM.ui.Widgets.ICON.redo, function()
    local label = MM.Undo:NextRedoLabel()
    return L["Redo"], label or L["Nothing to redo"]
  end, function()
    MM.Undo:Redo()
  end)
  self.redoButton:SetPoint("RIGHT", preview, "LEFT", -16, 0)
  self.redoButton:SetMotionScriptsWhileDisabled(true)

  self.undoButton = MM.ui.Widgets.IconButton(frame, MM.ui.Widgets.ICON.undo, function()
    local label = MM.Undo:NextUndoLabel()
    return L["Undo"], label or L["Nothing to undo"]
  end, function()
    MM.Undo:Undo()
  end)
  self.undoButton:SetPoint("RIGHT", self.redoButton, "LEFT", -6, 0)
  self.undoButton:SetMotionScriptsWhileDisabled(true)

  local undoRow = CreateFrame("Frame", nil, frame)
  undoRow:SetPoint("TOPLEFT", self.undoButton, "TOPLEFT", -4, 4)
  undoRow:SetPoint("BOTTOMRIGHT", self.redoButton, "BOTTOMRIGHT", 4, -4)
  MM.ui.Tutorial:SetAnchor("frame.undo", undoRow)

  local shareRow = CreateFrame("Frame", nil, frame)
  shareRow:SetPoint("TOPLEFT", self.tabButtons.export, "TOPLEFT", -3, 3)
  shareRow:SetPoint("BOTTOMRIGHT", self.tabButtons.import, "BOTTOMRIGHT", 3, -3)
  MM.ui.Tutorial:SetAnchor("frame.share", shareRow)

  -- One shared inset sits behind all tab content so the three panels read as a
  -- single recessed surface; tabs separate their panels with groove dividers. It
  -- starts right under the tab row.
  self.contentInset = MM.ui.Widgets.Inset(frame)
  self.contentInset:SetPoint("TOPLEFT", frame, "TOPLEFT", 5, -60)
  self.contentInset:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -5, 6)

  -- The tab description sits at the top of the inset, above the tab body, with a
  -- hairline separating the two. Both hide for tabs that have no description.
  self.description = MM.ui.Widgets.Hint(self.contentInset, "")
  self.description:SetPoint("TOPLEFT", self.contentInset, "TOPLEFT", 14, -12)
  self.description:SetPoint("TOPRIGHT", self.contentInset, "TOPRIGHT", -14, -12)
  self.description:SetJustifyH("LEFT")

  self.divider = MM.ui.Widgets.Hairline(self.contentInset, true)
  self.divider:SetPoint("TOPLEFT", self.description, "BOTTOMLEFT", 0, -10)
  self.divider:SetPoint("TOPRIGHT", self.description, "BOTTOMRIGHT", 0, -10)

  self.frame = frame
end

local function anchorContent(frame, inset, divider)
  if divider then
    -- Below the description's hairline; left edge still flush with the inset.
    frame:SetPoint("TOPLEFT", divider, "BOTTOMLEFT", -9, -6)
  else
    frame:SetPoint("TOPLEFT", inset, "TOPLEFT", 5, -5)
  end
  frame:SetPoint("BOTTOMRIGHT", inset, "BOTTOMRIGHT", -5, 5)
end

-- Show the active tab. Each tab owns one retained root frame; tabs with dynamic
-- state expose :Refresh to update that root in place when commands or controls
-- mutate the model.
function UI:ShowContent()
  local tab = MM.ui.state.tab

  for id, button in pairs(self.tabButtons) do
    button:SetActive(id == tab)
  end

  local description = TAB_DESCRIPTIONS[tab]
  self.description:SetText(description and L[description] or "")
  self.description:SetShown(description ~= nil)
  self.divider:SetShown(description ~= nil)

  self.tabFrames = self.tabFrames or {}
  for id, frame in pairs(self.tabFrames) do
    if id ~= tab then
      frame:Hide()
    end
  end

  local builder = tabBuilder(tab)
  local frame = self.tabFrames[tab]
  local firstBuild = frame == nil
  if not frame then
    frame = CreateFrame("Frame", nil, self.frame)
    anchorContent(frame, self.contentInset, description ~= nil and self.divider or nil)
    self.tabFrames[tab] = frame
    if builder then
      builder:Build(frame)
    end
  end

  self:UpdateUndoButtons()

  frame:Show()
  if builder and builder.Refresh and not firstBuild then
    builder:Refresh()
  end
end

-- Undo/Redo stay in place; whichever has nothing to do is disabled and faded
-- rather than hidden, so the row never shifts.
function UI:UpdateUndoButtons()
  if not self.undoButton then
    return
  end
  MM.ui.Widgets.SetIconButtonEnabled(self.undoButton, MM.Undo:CanUndo())
  MM.ui.Widgets.SetIconButtonEnabled(self.redoButton, MM.Undo:CanRedo())
end

function UI:SelectTab(tab)
  MM.ui.state.tab = tab
  if self.frame and self.frame:IsShown() then
    self:ShowContent()
  end
end

function UI:Refresh()
  if self.frame and self.frame:IsShown() then
    self:ShowContent()
  end
  -- Every config mutation lands here, so it is the one place the tutorial
  -- needs to watch for fresh anchors and completed steps.
  MM.ui.Tutorial:OnRefresh()
end

-- Snap the window back to the centre of the screen — handy after dragging it
-- around, e.g. to line up repeatable screenshots.
function UI:ResetPosition()
  self:CreateFrame()
  self.frame:ClearAllPoints()
  self.frame:SetPoint("CENTER")
end

function UI:Open()
  self:CreateFrame()
  self.frame:Show()
  self:ShowContent()

  -- Marked seen on open rather than on finish, so dismissing it sticks.
  if not MM.DB:HasSeenTutorial() then
    MM.DB:MarkTutorialSeen()
    MM.ui.Tutorial:Start(true)
  end
end

function UI:OnInitialize()
  self:CreateFrame()
end

-- Apply prompt ----------------------------------------------------------------

local APPLY_DIALOG = "MUSCLEMEMORY_APPLY"

function UI:PromptApply()
  if not (StaticPopupDialogs and StaticPopup_Show) then
    return
  end

  -- Standard Blizzard layout: button1 (OnAccept) is the OK action -- Apply --
  -- button2 (OnCancel) just dismisses, and button3 (OnAlt) silences the prompt
  -- for this session. Apply lives on OnAccept, which the framework only fires on
  -- a real button1 click, so the recycle/displace path (which routes through
  -- OnCancel) can never apply.
  StaticPopupDialogs[APPLY_DIALOG] = StaticPopupDialogs[APPLY_DIALOG]
    or {
      text = L["Muscle Memory: action bar changes are available (details in chat). Apply them now?\nUse /mm to open the window."],
      button1 = L["Apply"],
      button2 = L["Cancel"],
      button3 = L["Not this session"],
      OnAccept = function()
        MM.Applier:ApplyProfile()
      end,
      OnAlt = function()
        MM.Events:SilenceSession()
      end,
      -- Cancel just closes; no apply on any dismissal path.
      timeout = 0,
      whileDead = true,
      hideOnEscape = true,
      preferredIndex = 3,
    }

  StaticPopup_Show(APPLY_DIALOG)
end

function UI:DismissApplyPrompt()
  if StaticPopup_Hide then
    StaticPopup_Hide(APPLY_DIALOG)
  end
end
