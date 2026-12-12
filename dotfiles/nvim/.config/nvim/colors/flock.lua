-- GooseOS "Flock Command" colour scheme for neovim (see ~/gooseos/DESIGN.md).
-- Load it with :colorscheme flock (init.vim does this).
-- Same tokens as Quickshell's Theme.qml and kitty/foot: amber text on near-black,
-- teal for "ok" things (strings, types), pink for "warn" things (keywords, errors).

vim.cmd("highlight clear")
if vim.fn.exists("syntax_on") == 1 then vim.cmd("syntax reset") end
vim.o.background = "dark"
vim.g.colors_name = "flock"

local c = {
  bg      = "#05080a",
  panel   = "#070d0d",
  raise   = "#0e1512",   -- slightly lifted panel (cursor line, popups)
  accent  = "#ffb000",   -- amber: main text
  bright  = "#ffc94d",   -- brighter amber: functions
  dim     = "#af7a03",   -- secondary text, comments
  line    = "#503a07",   -- borders, line numbers, selection
  ok      = "#2ee6c5",   -- teal
  okhi    = "#6af0d8",
  warn    = "#ff4fa3",   -- pink
  orange  = "#ff8a1f",
}

local function hi(group, spec) vim.api.nvim_set_hl(0, group, spec) end

-- ---- editor UI ----
hi("Normal",        { fg = c.accent, bg = c.panel })
hi("NormalNC",      { fg = c.accent, bg = c.panel })
hi("NormalFloat",   { fg = c.accent, bg = c.panel })
hi("FloatBorder",   { fg = c.accent, bg = c.panel })
hi("FloatTitle",    { fg = c.accent, bg = c.panel, bold = true })
hi("Cursor",        { fg = c.panel, bg = c.accent })
hi("CursorLine",    { bg = c.raise })
hi("CursorColumn",  { bg = c.raise })
hi("ColorColumn",   { bg = "#120f06" })          -- the 80-column guide
hi("LineNr",        { fg = c.line })
hi("CursorLineNr",  { fg = c.accent, bold = true })
hi("SignColumn",    { bg = c.panel })
hi("FoldColumn",    { fg = c.line, bg = c.panel })
hi("Folded",        { fg = c.dim, bg = c.raise })
hi("NonText",       { fg = c.line })
hi("EndOfBuffer",   { fg = c.line })
hi("Whitespace",    { fg = c.line })
hi("WinSeparator",  { fg = c.line })
hi("VertSplit",     { fg = c.line })
hi("Visual",        { bg = c.line })
hi("Search",        { fg = c.bg, bg = c.accent })
hi("IncSearch",     { fg = c.bg, bg = c.ok })
hi("CurSearch",     { fg = c.bg, bg = c.ok })
hi("Substitute",    { fg = c.bg, bg = c.warn })
hi("MatchParen",    { fg = c.ok, bg = c.line, bold = true })
-- status line: active looks like the bar's active workspace chip
hi("StatusLine",    { fg = c.bg, bg = c.accent, bold = true })
hi("StatusLineNC",  { fg = c.dim, bg = c.raise })
hi("TabLine",       { fg = c.dim, bg = c.raise })
hi("TabLineSel",    { fg = c.bg, bg = c.accent, bold = true })
hi("TabLineFill",   { bg = c.panel })
hi("WinBar",        { fg = c.accent, bg = c.panel, bold = true })
hi("WinBarNC",      { fg = c.dim, bg = c.panel })
hi("Pmenu",         { fg = c.accent, bg = c.raise })
hi("PmenuSel",      { fg = c.bg, bg = c.accent, bold = true })
hi("PmenuSbar",     { bg = c.raise })
hi("PmenuThumb",    { bg = c.line })
hi("WildMenu",      { fg = c.bg, bg = c.accent })
hi("Title",         { fg = c.ok, bold = true })
hi("Directory",     { fg = c.ok })
hi("ModeMsg",       { fg = c.ok, bold = true })
hi("MoreMsg",       { fg = c.ok })
hi("Question",      { fg = c.ok })
hi("ErrorMsg",      { fg = c.warn, bold = true })
hi("WarningMsg",    { fg = c.orange })
hi("SpecialKey",    { fg = c.line })
hi("Conceal",       { fg = c.dim })
hi("SpellBad",      { sp = c.warn, undercurl = true })
hi("SpellCap",      { sp = c.orange, undercurl = true })
hi("SpellRare",     { sp = c.ok, undercurl = true })
hi("SpellLocal",    { sp = c.ok, undercurl = true })

-- ---- syntax ----
hi("Comment",       { fg = c.dim, italic = true })
hi("Constant",      { fg = c.orange })
hi("String",        { fg = c.ok })
hi("Character",     { fg = c.ok })
hi("Number",        { fg = c.orange })
hi("Boolean",       { fg = c.orange, bold = true })
hi("Float",         { fg = c.orange })
hi("Identifier",    { fg = c.accent })
hi("Function",      { fg = c.bright, bold = true })
hi("Statement",     { fg = c.warn })
hi("Keyword",       { fg = c.warn })
hi("Conditional",   { fg = c.warn })
hi("Repeat",        { fg = c.warn })
hi("Label",         { fg = c.warn })
hi("Exception",     { fg = c.warn, bold = true })
hi("Operator",      { fg = c.accent })
hi("PreProc",       { fg = c.orange })
hi("Include",       { fg = c.warn })
hi("Define",        { fg = c.warn })
hi("Macro",         { fg = c.orange })
hi("Type",          { fg = c.okhi })
hi("StorageClass",  { fg = c.warn })
hi("Structure",     { fg = c.okhi })
hi("Typedef",       { fg = c.okhi })
hi("Special",       { fg = c.orange })
hi("SpecialChar",   { fg = c.orange })
hi("Delimiter",     { fg = c.dim })
hi("Tag",           { fg = c.ok })
hi("Underlined",    { fg = c.ok, underline = true })
hi("Todo",          { fg = c.bg, bg = c.accent, bold = true })
hi("Error",         { fg = c.warn, bold = true })

-- treesitter groups that don't map neatly onto the classic ones
hi("@variable",            { fg = c.accent })
hi("@variable.builtin",    { fg = c.orange })
hi("@variable.parameter",  { fg = c.bright })
hi("@property",            { fg = c.accent })
hi("@constructor",         { fg = c.okhi })
hi("@module",              { fg = c.okhi })
hi("@punctuation",         { fg = c.dim })
hi("@markup.heading",      { fg = c.ok, bold = true })
hi("@markup.link",         { fg = c.ok, underline = true })
hi("@markup.raw",          { fg = c.orange })
hi("@markup.strong",       { bold = true })
hi("@markup.italic",       { italic = true })

-- ---- diagnostics / diffs / git ----
hi("DiagnosticError",          { fg = c.warn })
hi("DiagnosticWarn",           { fg = c.orange })
hi("DiagnosticInfo",           { fg = c.ok })
hi("DiagnosticHint",           { fg = c.dim })
hi("DiagnosticOk",             { fg = c.ok })
hi("DiagnosticUnderlineError", { sp = c.warn, undercurl = true })
hi("DiagnosticUnderlineWarn",  { sp = c.orange, undercurl = true })
hi("DiagnosticUnderlineInfo",  { sp = c.ok, undercurl = true })
hi("DiagnosticUnderlineHint",  { sp = c.dim, undercurl = true })
hi("DiffAdd",       { fg = c.ok, bg = "#08201b" })
hi("DiffChange",    { fg = c.accent, bg = "#1a1405" })
hi("DiffDelete",    { fg = c.warn, bg = "#22091a" })
hi("DiffText",      { fg = c.bg, bg = c.accent })
hi("Added",         { fg = c.ok })
hi("Changed",       { fg = c.accent })
hi("Removed",       { fg = c.warn })

-- ---- :terminal colours (same ANSI mapping as kitty/foot) ----
local term = {
  c.bg, c.warn, c.ok, c.accent, c.orange, c.warn, c.ok, c.dim,
  c.line, "#ff79b8", c.okhi, c.bright, "#ffa95c", "#ff79b8", c.okhi, c.accent,
}
for i, col in ipairs(term) do vim.g["terminal_color_" .. (i - 1)] = col end
