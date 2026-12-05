-- ╭──────────────────────────────────────────────────────────────╮
-- │  Paletas Molli — ÚNICA fuente de verdad de los colores        │
-- │                                                              │
-- │  Hay dos paletas: "neon" (verde/cyan) y "charizard" (fuego).  │
-- │  Se cambia con :colorscheme molli-neon / molli-charizard.     │
-- │  La que arranca por defecto se elige en init.lua.             │
-- │                                                              │
-- │  Para cambiar un color edita SOLO este archivo y vuelve a     │
-- │  ejecutar :colorscheme. Tema, lualine, Telescope, Neo-tree,   │
-- │  Blink, Alpha y diagnósticos leen de aquí.                    │
-- ╰──────────────────────────────────────────────────────────────╯

local M = {}

-- Las llaves de `brand` son RANURAS (el tema las usa por nombre), no colores
-- literales. En Charizard, "cyan" no es cyan: es el azul de las alas, etc.
--   cyan      → cursor, constantes/números, modo INSERT
--   emerald   → palabras clave, modo NORMAL, elementos activos
--   forest    → bordes, delimitadores, acentos secundarios
--   turquoise → funciones, métodos, interactivos
--   neon_mint → tipos, foco, coincidencias, número de línea activo
M.palettes = {
  neon = {
    brand = {
      cyan = "#00FFFF",
      emerald = "#009966",
      forest = "#008F39",
      turquoise = "#00CEC8",
      neon_mint = "#26F7C1",
    },
    base = {
      bg_deep = "#050B0B", -- barras laterales (Neo-tree), dashboard, statusline
      bg = "#081111", -- fondo principal: negro con tinte verde-azulado
      bg_float = "#0C1817", -- ventanas flotantes, menús, Telescope
      surface = "#10201F", -- cursorline, elementos elevados
      surface_alt = "#163029", -- selección de menús (sin acento)
      border = "#1C3532", -- separadores de ventana discretos
      line_nr = "#3A5A55", -- números de línea inactivos
      comment = "#62857F", -- comentarios
      fg_dim = "#93B6B0", -- texto secundario
      fg = "#D3ECE7", -- texto principal
      fg_bright = "#F0FFFB", -- texto enfatizado
      sand = "#DCC48E", -- cadenas de texto
      error = "#FF5C7A",
      warn = "#F5BE4F",
    },
  },

  -- 🔥 Charizard: cuerpo naranja, flama de la cola (rojo → amarillo),
  -- panza color crema y el azul verdoso de las alas como contraste.
  charizard = {
    brand = {
      cyan = "#4FB8C9", -- alas: cursor, constantes, modo INSERT
      emerald = "#F08030", -- cuerpo naranja: keywords, modo NORMAL
      forest = "#B4411F", -- brasa: bordes y delimitadores
      turquoise = "#FF5533", -- flama roja: funciones y métodos
      neon_mint = "#FFC93C", -- punta de la flama: tipos y foco
    },
    base = {
      bg_deep = "#0A0504", -- carbón
      bg = "#110907", -- fondo: negro con tinte de brasa
      bg_float = "#1A0E0B",
      surface = "#241310",
      surface_alt = "#331A14",
      border = "#3D211A",
      line_nr = "#6B4335",
      comment = "#8C6656", -- ceniza
      fg_dim = "#C9A994",
      fg = "#EFE1D5",
      fg_bright = "#FFF5EA",
      sand = "#F2C894", -- panza crema: cadenas de texto
      error = "#FF4D6D",
      warn = "#FFB000",
    },
    -- Roles que conviene ajustar para que no choque todo con rojo.
    roles = {
      added = "#7FB069", -- git: agregado en verde, no en rojo
      ok = "#7FB069",
      mode_visual = "#FFC93C",
      mode_command = "#4FB8C9",
    },
  },
}

M.name = vim.g.molli_palette or "charizard"
local palette = M.palettes[M.name] or M.palettes.charizard

M.brand = palette.brand
M.base = palette.base

-- 3. Mezcla de colores: permite derivar fondos tintados (selección,
--    diagnósticos, diff) sin inventar más HEX a mano.
local function hex_to_rgb(hex)
  hex = hex:gsub("#", "")
  return tonumber(hex:sub(1, 2), 16), tonumber(hex:sub(3, 4), 16), tonumber(hex:sub(5, 6), 16)
end

---Mezcla `fg` sobre `bg` con opacidad `alpha` (0..1).
---@param fg string
---@param bg string
---@param alpha number
---@return string
function M.blend(fg, bg, alpha)
  local fr, fgc, fb = hex_to_rgb(fg)
  local br, bgc, bb = hex_to_rgb(bg)
  local function channel(a, b)
    return math.floor(math.min(math.max(alpha * a + (1 - alpha) * b, 0), 255) + 0.5)
  end
  return string.format("#%02X%02X%02X", channel(fr, br), channel(fgc, bgc), channel(fb, bb))
end

local b, s = M.brand, M.base

-- 4. Roles semánticos. El tema usa SIEMPRE estos nombres, no los HEX.
--    Cambiar un rol aquí cambia todos los lugares donde se usa.
M.roles = {
  -- Editor
  bg = s.bg,
  bg_deep = s.bg_deep,
  bg_float = s.bg_float,
  fg = s.fg,
  fg_dim = s.fg_dim,
  fg_bright = s.fg_bright,
  comment = s.comment,
  line_nr = s.line_nr,
  line_nr_active = b.neon_mint,
  cursor = b.cyan,
  cursorline = s.surface,
  selection = M.blend(b.cyan, s.bg, 0.22),
  search = M.blend(b.emerald, s.bg, 0.45),
  search_current = b.neon_mint,
  border = b.forest,
  separator = s.border,
  menu_selection = M.blend(b.emerald, s.bg_float, 0.40),
  match = b.neon_mint,

  -- Sintaxis
  keyword = b.emerald,
  func = b.turquoise,
  type = b.neon_mint,
  constant = b.cyan,
  string = s.sand,
  escape = b.neon_mint,
  property = M.blend(b.turquoise, s.fg, 0.35),
  parameter = M.blend(b.turquoise, s.fg, 0.15),
  operator = s.fg_dim,
  punctuation = M.blend(b.forest, s.fg_dim, 0.55),
  tag = b.emerald,
  namespace = M.blend(b.neon_mint, s.fg_dim, 0.30),

  -- Estados y diagnósticos
  error = s.error,
  warn = s.warn,
  info = b.neon_mint,
  hint = b.turquoise,
  ok = b.emerald,
  added = b.forest,
  changed = s.warn,
  removed = s.error,

  -- Modos (lualine)
  mode_normal = b.emerald,
  mode_insert = b.cyan,
  mode_visual = b.neon_mint,
  mode_replace = s.error,
  mode_command = b.turquoise,
  mode_terminal = b.forest,
}

-- Ajustes propios de la paleta activa (si los tiene).
if palette.roles then
  M.roles = vim.tbl_extend("force", M.roles, palette.roles)
end

-- 5. Degradado del dashboard (Alpha): de arriba hacia abajo.
M.dashboard_gradient = M.name == "charizard" and { b.neon_mint, s.warn, b.emerald, b.turquoise, b.forest }
  or { b.cyan, b.neon_mint, b.turquoise, b.emerald, b.forest }

return M
