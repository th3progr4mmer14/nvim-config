-- Autocompletado con blink.cmp + friendly-snippets.
-- blink.cmp incluye su propio motor de snippets (usa vim.snippet), así que no
-- hacen falta nvim-cmp ni LuaSnip.
return {
  {
    "saghen/blink.cmp",
    -- Etiqueta de versión = descarga el binario precompilado del matcher en Rust
    -- (no requiere cargo). Linux x86_64 y macOS arm64 tienen binario oficial.
    version = "1.*",
    event = { "InsertEnter", "CmdlineEnter" },
    dependencies = { "rafamadriz/friendly-snippets" },

    ---@module 'blink.cmp'
    ---@type blink.cmp.Config
    opts = {
      -- 'super-tab' (de tu config original): Tab acepta / salta en snippets.
      -- Atajos del preset:
      --   <C-space> abrir menú / alternar documentación   <C-e> cerrar
      --   <Tab>/<S-Tab> aceptar o saltar en snippet        <C-n>/<C-p> o ↑/↓ navegar
      --   <C-b>/<C-f> desplazar documentación              <C-k> alternar firma
      keymap = { preset = "super-tab" },

      appearance = {
        nerd_font_variant = "mono",
      },

      completion = {
        -- Mostrar el menú también al escribir "." "@" "(" etc. (p. ej. service. → métodos)
        trigger = {
          show_on_trigger_character = true,
          show_on_insert_on_trigger_character = true,
        },
        -- El primero viene seleccionado pero no se inserta hasta que aceptas (Tab).
        list = { selection = { preselect = true, auto_insert = false } },
        -- Paréntesis automáticos al aceptar métodos (jdtls, ts_ls, dartls…).
        accept = { auto_brackets = { enabled = true } },
        menu = {
          border = "rounded",
          draw = {
            treesitter = { "lsp" },
            columns = {
              { "kind_icon" },
              { "label", "label_description", gap = 1 },
              { "source_name" },
            },
          },
        },
        documentation = {
          auto_show = true, -- igual que en tu config original
          auto_show_delay_ms = 250,
          window = { border = "rounded" },
        },
        ghost_text = { enabled = false },
      },

      signature = {
        enabled = true,
        window = { border = "rounded" },
      },

      sources = {
        default = { "lsp", "path", "snippets", "buffer" },
        providers = {
          -- El LSP siempre arriba; las palabras del buffer sólo si no hay nada mejor.
          lsp = { score_offset = 3, fallbacks = { "buffer" } },
          snippets = {
            score_offset = 1,
            opts = {
              friendly_snippets = true, -- incluye los de Java, Kotlin, Dart, JS/TS, Spring…
              -- Tus snippets propios (java.json, yaml.json, jproperties.json…)
              search_paths = { vim.fn.stdpath("config") .. "/snippets" },
            },
          },
          buffer = { min_keyword_length = 3, max_items = 5 },
        },
      },

      fuzzy = { implementation = "prefer_rust_with_warning" },
    },
    opts_extend = { "sources.default" },
  },
}
