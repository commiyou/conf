local M = {}

local colorschemes = {
  light = "astrolight",
  dark = "sonokai",
}

local applying = false

local function parse_hex_channel(hex)
  local max_value = (16 ^ #hex) - 1
  if max_value <= 0 then return nil end
  return tonumber(hex, 16) / max_value
end

local function detect_mode_from_sequence(seq)
  if type(seq) ~= "string" or seq == "" then return nil end

  local dsr_mode = seq:match("\027%[%?997;([12])n")
  if dsr_mode == "1" then return "dark" end
  if dsr_mode == "2" then return "light" end

  local r_hex, g_hex, b_hex = seq:match("\027%]11;rgb:(%x+)/(%x+)/(%x+)")
  if r_hex and g_hex and b_hex then
    local r = parse_hex_channel(r_hex)
    local g = parse_hex_channel(g_hex)
    local b = parse_hex_channel(b_hex)
    if r and g and b then
      local luma = 0.299 * r + 0.587 * g + 0.114 * b
      return luma >= 0.5 and "light" or "dark"
    end
  end

  return nil
end

function M.apply(mode, opts)
  local colorscheme = colorschemes[mode]
  if not colorscheme then error("Theme expects light or dark") end

  local set_background = not (opts and opts.set_background == false)
  if (not set_background or vim.o.background == mode) and vim.g.colors_name == colorscheme then
    local astroui = package.loaded.astroui
    if astroui then astroui.config.colorscheme = colorscheme end
    return
  end

  local previous_background = vim.o.background
  local previous_colorscheme = vim.g.colors_name

  applying = true
  local ok, err = pcall(function()
    if set_background and vim.o.background ~= mode then vim.o.background = mode end
    if vim.g.colors_name ~= colorscheme then vim.cmd.colorscheme(colorscheme) end
  end)
  applying = false

  if not ok then
    applying = true
    pcall(function()
      if set_background then vim.o.background = previous_background end
      if previous_colorscheme then vim.cmd.colorscheme(previous_colorscheme) end
    end)
    applying = false
    error(err)
  end

  -- Keep AstroUI's reload entry point aligned with the selected colorscheme.
  local astroui = package.loaded.astroui
  if astroui then astroui.config.colorscheme = colorscheme end
end

function M.toggle()
  local mode = vim.o.background == "light" and "dark" or "light"
  M.apply(mode)
end

function M.setup()
  vim.api.nvim_create_user_command("Theme", function(args)
    M.apply(args.args)
  end, {
    nargs = 1,
    complete = function() return { "light", "dark" } end,
    desc = "Select the light or dark colorscheme",
    force = true,
  })
  vim.api.nvim_create_user_command("ThemeToggle", M.toggle, {
    desc = "Toggle the light and dark colorschemes",
    force = true,
  })
  vim.keymap.set("n", "<leader>ub", M.toggle, { desc = "Toggle light/dark theme" })

  if vim.g.vscode then return end

  local group = vim.api.nvim_create_augroup("user_theme_sync", { clear = true })
  vim.api.nvim_create_autocmd("OptionSet", {
    group = group,
    pattern = "background",
    desc = "Sync colorscheme when background changes",
    callback = function()
      if applying then return end
      local mode = vim.v.option_new
      if not colorschemes[mode] then return end
      vim.schedule(function()
        if not applying and vim.o.background == mode then
          pcall(M.apply, mode, { set_background = false })
        end
      end)
    end,
  })
  vim.api.nvim_create_autocmd("TermResponse", {
    group = group,
    desc = "Follow terminal light/dark OSC 11 and mode 2031 responses",
    callback = function(ev)
      if applying then return end
      local seq = type(ev.data) == "table" and ev.data.sequence or ev.data
      local mode = detect_mode_from_sequence(seq)
      if not mode then return end
      vim.schedule(function()
        if not applying then pcall(M.apply, mode) end
      end)
    end,
  })

  -- Sync colorscheme without explicitly setting `background`, preserving startup OSC 11 detection.
  M.apply(vim.o.background, { set_background = false })
end

return M
