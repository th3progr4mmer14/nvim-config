-- Colorscheme Molli Charizard 🔥. `:colorscheme molli-charizard` busca este archivo en el runtimepath.
-- Se limpian los módulos del caché para que, si editas lua/config/colors.lua,
-- volver a ejecutar `:colorscheme molli-charizard` aplique los cambios sin reiniciar.
vim.g.molli_palette = "charizard"

for _, mod in ipairs({
  "config.colors",
  "config.theme",
  "config.theme.editor",
  "config.theme.syntax",
  "config.theme.plugins",
  "config.theme.lualine",
}) do
  package.loaded[mod] = nil
end

require("config.theme").load()
