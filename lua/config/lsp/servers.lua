-- ╭──────────────────────────────────────────────────────────────╮
-- │  Servidores LSP y herramientas externas                      │
-- │                                                              │
-- │  servers: nombre de nvim-lspconfig → opciones                 │
-- │    mason    = true  → lo instala Mason (vía mason-lspconfig)  │
-- │    mason    = false → lo instalas tú (rustup, SDK, etc.)      │
-- │    requires = ejecutable que Mason necesita para instalarlo   │
-- │    executable = binario del servidor; sólo hace falta cuando  │
-- │               lspconfig define `cmd` como función (Neovim no  │
-- │               puede comprobarlo solo y mostraría un error)    │
-- │    config   = tabla que se pasa a vim.lsp.config(nombre, ...) │
-- │    manual   = true → Mason lo instala pero NO se activa con   │
-- │               vim.lsp.enable (lo arranca otro plugin: jdtls)  │
-- │                                                              │
-- │  tools: paquetes de Mason que NO son LSP (formateadores...)   │
-- ╰──────────────────────────────────────────────────────────────╯
local M = {}

M.servers = {
  -- Lua (la config misma)
  lua_ls = {
    mason = true,
    config = {
      settings = {
        Lua = {
          runtime = { version = "LuaJIT" },
          workspace = {
            checkThirdParty = false,
            library = { vim.env.VIMRUNTIME, "${3rd}/luv/library" },
          },
          diagnostics = { globals = { "vim" } },
          completion = { callSnippet = "Replace" },
          hint = { enable = true },
          format = { enable = false }, -- StyLua (none-ls) formatea Lua
          telemetry = { enable = false },
        },
      },
    },
  },

  -- JavaScript / TypeScript
  ts_ls = { mason = true, requires = "npm" },
  eslint = { mason = true, requires = "npm", executable = "vscode-eslint-language-server" }, -- diagnósticos + code actions de ESLint (sólo en proyectos con config de ESLint)

  -- Web
  html = { mason = true, requires = "npm" },
  cssls = { mason = true, requires = "npm" },
  jsonls = { mason = true, requires = "npm" },
  yamlls = {
    mason = true,
    requires = "npm",
    config = { settings = { yaml = { keyOrdering = false } } },
  },

  -- Tailwind (sólo en proyectos con tailwind.config / dependencia tailwindcss)
  tailwindcss = { mason = true, requires = "npm" },
  -- Emmet: div.card>ul>li*3 → HTML (también en JSX/TSX)
  emmet_language_server = { mason = true, requires = "npm" },

  -- Shell, Docker y TOML
  bashls = { mason = true, requires = "npm" },
  dockerls = { mason = true, requires = "npm" },
  docker_compose_language_service = { mason = true, requires = "npm" },
  taplo = { mason = true },

  -- Python: pyright (se instala con npm). basedpyright se instalaba con pip y
  -- fallaba siempre porque tu python3 es 3.15 (Mason no logra crear el venv).
  pyright = {
    mason = true,
    requires = "npm",
    config = {
      settings = {
        python = {
          analysis = {
            typeCheckingMode = "standard",
            autoImportCompletions = true,
            diagnosticMode = "openFilesOnly",
          },
        },
      },
    },
  },

  -- PHP
  intelephense = { mason = true, requires = "npm" },

  -- C / C++ (un solo servidor para ambos)
  clangd = {
    mason = true,
    config = {
      cmd = {
        "clangd",
        "--background-index",
        "--clang-tidy",
        "--header-insertion=iwyu",
        "--completion-style=detailed",
        "--function-arg-placeholders",
        "--fallback-style=llvm",
      },
      -- none-ls usa UTF-16; fijarlo en clangd evita el aviso
      -- "multiple different client offset_encodings" al formatear.
      capabilities = { general = { positionEncodings = { "utf-16" } } },
    },
  },

  -- Go (Mason compila gopls con `go install`, por eso requiere Go)
  gopls = {
    mason = true,
    requires = "go",
    config = {
      settings = {
        gopls = {
          gofumpt = true,
          usePlaceholders = true,
          staticcheck = true,
          analyses = { unusedparams = true, unusedwrite = true },
          hints = {
            assignVariableTypes = true,
            compositeLiteralFields = true,
            constantValues = true,
            functionTypeParameters = true,
            parameterNames = true,
            rangeVariableTypes = true,
          },
        },
      },
    },
  },

  -- Rust: rust-analyzer se instala con rustup para que coincida con tu toolchain.
  rust_analyzer = {
    mason = false,
    config = {
      settings = {
        ["rust-analyzer"] = {
          check = { command = "clippy" },
          cargo = { allFeatures = true },
        },
      },
    },
  },

  -- Java: Mason instala jdtls; lo arranca nvim-jdtls (lua/config/lsp/java.lua)
  -- con workspace por proyecto, Lombok y extensiones de Spring Boot.
  jdtls = { mason = true, requires = "java", manual = true },

  -- Kotlin: servidor oficial de JetBrains (necesita Java 17+).
  kotlin_lsp = {
    mason = true,
    requires = "java",
    executable = { "kotlin-lsp", "intellij-server" },
    config = function()
      local exe = vim.fn.executable("kotlin-lsp") == 1 and "kotlin-lsp" or "intellij-server"
      return { cmd = { exe, "--stdio" } }
    end,
  },

  -- Gradle (build.gradle en Groovy) y XML (pom.xml, configs de Spring, Android)
  gradle_ls = { mason = true, requires = "java" },
  lemminx = { mason = true },

  -- Markdown
  marksman = { mason = true },

  -- SQL genérico (lee conexiones de config.yml del proyecto)
  sqls = { mason = true, requires = "go" },

  -- PostgreSQL: sólo se activa en proyectos con postgres-language-server.jsonc
  postgres_lsp = { mason = true },

  -- Dart / Flutter: dartls viene con el SDK de Dart. Si `flutter` existe,
  -- flutter-tools.nvim lo gestiona (lua/plugins/lsp/flutter.lua) y aquí se omite.
  dartls = { mason = false, skip_if = "flutter" },
}

-- Herramientas de Mason que no son servidores LSP.
-- Las que no están aquí se instalan fuera de Mason (ver README):
--   rustfmt / clippy  → rustup component add rustfmt clippy rust-analyzer
--   dart format       → SDK de Dart/Flutter
--   formateo de Java  → integrado en jdtls
--   Dart / Flutter    → SDK de Flutter en el PATH (brew install --cask flutter)
M.tools = {
  { name = "stylua" }, -- Lua
  { name = "prettier", requires = "npm" }, -- JS/TS/JSON/YAML/CSS/HTML/Markdown
  { name = "black", requires = "python3" }, -- Python
  { name = "isort", requires = "python3" }, -- Python (imports)
  { name = "clang-format", requires = "python3" }, -- C/C++ (Mason lo instala desde PyPI)
  { name = "php-cs-fixer", requires = "php" }, -- PHP
  { name = "gofumpt", requires = "go" }, -- Go
  { name = "goimports", requires = "go" }, -- Go (imports)
  { name = "sql-formatter", requires = "npm" }, -- SQL / PostgreSQL
  { name = "tree-sitter-cli" }, -- requerido por nvim-treesitter (rama main) para compilar parsers
  { name = "vscode-spring-boot-tools", requires = "java" }, -- Spring Boot LS + extensiones de jdtls
  { name = "java-debug-adapter", requires = "java" }, -- depurar Java (nvim-jdtls)
  { name = "java-test", requires = "java" }, -- correr/depurar tests JUnit
}

---¿Están disponibles los ejecutables que necesita Mason para instalar este paquete?
---@param requires string|string[]|nil
---@return boolean ok, string[] missing
function M.requirements_met(requires)
  if not requires then
    return true, {}
  end
  local missing = {}
  for _, exe in ipairs(type(requires) == "table" and requires or { requires }) do
    if vim.fn.executable(exe) == 0 then
      table.insert(missing, exe)
    end
  end
  return #missing == 0, missing
end

---Nombres (de lspconfig) de los servidores que Mason debe asegurar.
---Omite los que no tienen sus requisitos y devuelve también esa lista.
---@return string[] installable, table<string, string[]> skipped
function M.mason_servers()
  local installable, skipped = {}, {}
  for name, spec in pairs(M.servers) do
    if spec.mason then
      local ok, missing = M.requirements_met(spec.requires)
      if ok then
        table.insert(installable, name)
      else
        skipped[name] = missing
      end
    end
  end
  table.sort(installable)
  return installable, skipped
end

return M
