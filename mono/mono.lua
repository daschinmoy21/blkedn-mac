-- base16 picks the colors; this adds what grey can't say with hue (bold, italic, underline), lets the
-- see-through terminal show behind the text, and swaps palettes when macOS changes appearance.
-- `palettes` (dark, light) comes from default.nix.
local function mono()
  local light = vim.o.background == "light"
  local c = light and palettes.light or palettes.dark
  require("base16-colorscheme").setup(c)

  local function hl(names, opts)
    for _, name in ipairs(names) do
      vim.api.nvim_set_hl(0, name, opts)
    end
  end

  -- See-through: no background of their own.
  for _, name in ipairs({
    "Normal", "NormalNC", "SignColumn", "FoldColumn", "LineNr", "CursorLineNr", "EndOfBuffer", "MsgArea",
    "WinSeparator", "TabLineFill", "NeoTreeNormal", "NeoTreeNormalNC", "NeoTreeEndOfBuffer",
  }) do
    local group = vim.api.nvim_get_hl(0, { name = name, link = false })
    group.bg, group.ctermbg = nil, nil
    vim.api.nvim_set_hl(0, name, group)
  end
  -- nvim-notify blends into this one and complains when it has no background.
  hl({ "NotifyBackground" }, { bg = c.base00 })

  -- Code
  hl({ "Comment", "@comment" }, { fg = c.base03, italic = true })
  hl({
    "Keyword", "Statement", "Conditional", "Repeat", "Exception", "@keyword", "@keyword.function",
    "@keyword.return", "@keyword.operator", "@keyword.conditional", "@keyword.repeat", "@keyword.exception",
  }, { fg = c.base0E, bold = true })

  -- Diagnostics: the worse it is, the more it stands out.
  hl({ "DiagnosticError", "ErrorMsg" }, { fg = c.base07, bold = true })
  hl({ "DiagnosticWarn", "WarningMsg" }, { fg = c.base05 })
  hl({ "DiagnosticInfo", "DiagnosticOk" }, { fg = c.base04 })
  hl({ "DiagnosticHint" }, { fg = c.base03 })
  hl({ "DiagnosticUnderlineError" }, { undercurl = true, sp = c.base07 })
  hl({ "DiagnosticUnderlineWarn" }, { undercurl = true, sp = c.base04 })
  hl({ "DiagnosticUnderlineInfo", "DiagnosticUnderlineHint", "DiagnosticUnderlineOk" }, { underdotted = true, sp = c.base03 })
  hl({ "SpellBad", "SpellCap", "SpellLocal", "SpellRare" }, { undercurl = true, sp = c.base03 })

  -- Diffs: added is lit up, removed is faded and struck through.
  hl({ "DiffAdd" }, { bg = light and "#e2e2e2" or "#262626" })
  hl({ "DiffChange" }, { bg = light and "#efefef" or "#181818" })
  hl({ "DiffText", "DiffTextAdd" }, { bg = light and "#c4c4c4" or "#484848", bold = true })
  hl({ "DiffDelete" }, { fg = c.base03, bg = c.base01, strikethrough = true })
  hl({ "Added", "DiffAdded", "@diff.plus", "GitSignsAdd" }, { fg = c.base07, bold = true })
  hl({ "Changed", "@diff.delta", "GitSignsChange" }, { fg = c.base04 })
  hl({ "Removed", "DiffRemoved", "@diff.minus", "GitSignsDelete" }, { fg = c.base03 })

  -- Nested brackets: shades instead of a rainbow.
  for name, shade in pairs({
    Red = c.base07, Yellow = c.base09, Blue = c.base03, Orange = c.base05, Green = c.base04, Violet = c.base08, Cyan = c.base0F,
  }) do
    hl({ "RainbowDelimiter" .. name }, { fg = shade })
  end
end

mono()
-- Neovim sets 'background' from the terminal, at startup and whenever Ghostty switches theme.
vim.api.nvim_create_autocmd("OptionSet", {
  pattern = "background",
  nested = true, -- so plugins hear the ColorScheme event below and refresh their own colors
  desc = "Switch between mono dark and light",
  callback = function()
    mono()
    -- bufferline never overwrites a color that's already set, so clear its old ones first.
    for name in pairs(vim.api.nvim_get_hl(0, {})) do
      if name:find("^BufferLine") then
        vim.api.nvim_set_hl(0, name, {})
      end
    end
    vim.api.nvim_exec_autocmds("ColorScheme", { pattern = "mono", modeline = false })
  end,
})
