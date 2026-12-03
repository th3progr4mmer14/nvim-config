-- ╭──────────────────────────────────────────────────────────────╮
-- │  Java: arranque de jdtls con nvim-jdtls                      │
-- │                                                              │
-- │  Antes jdtls se activaba con vim.lsp.enable("jdtls") usando  │
-- │  la config genérica de nvim-lspconfig. Eso tenía 3 broncas:  │
-- │    · el workspace se nombraba sólo con el nombre de la       │
-- │      carpeta (dos proyectos "backend" = mismo workspace)     │
-- │    · dependía del script de Python de Mason (python3 3.15)   │
-- │    · no anunciaba las capacidades extendidas de jdtls        │
-- │      (auto-import al aceptar un completado, etc.)            │
-- │                                                              │
-- │  Aquí se lanza Java directo, con un workspace por proyecto,  │
-- │  Lombok, runtimes de Homebrew, bundles de depuración/tests y │
-- │  las extensiones de Spring Boot para jdtls.                  │
-- ╰──────────────────────────────────────────────────────────────╯
local M = {}

local uv = vim.uv

---@param path string?
---@return boolean
local function exists(path)
  return path ~= nil and path ~= "" and uv.fs_stat(path) ~= nil
end

---Carpeta de un paquete de Mason (o nil si no está instalado).
---@param name string
---@return string?
local function mason_pkg(name)
  local root = vim.env.MASON or vim.fs.joinpath(vim.fn.stdpath("data"), "mason")
  local dir = vim.fs.joinpath(root, "packages", name)
  return exists(dir) and dir or nil
end

-- Raíz del proyecto: primero marcadores multi-módulo (mvnw, gradlew, .git…),
-- luego los de un solo módulo (pom.xml, build.gradle…). Igual que lspconfig.
local root_markers = {
  { "mvnw", "gradlew", "settings.gradle", "settings.gradle.kts", ".git" },
  { "pom.xml", "build.gradle", "build.gradle.kts", "build.xml" },
}

---Ejecutable de Java para CORRER jdtls (necesita 21+).
---Orden: $JDTLS_JAVA → openjdk@21 de Homebrew → $JAVA_HOME → java del PATH.
---@return string
local function java_executable()
  -- OJO: no usar ipairs aquí. Si $JDTLS_JAVA no existe, el primer valor es nil
  -- y ipairs se detiene ahí (siempre caía al "java" del PATH).
  local candidates = {
    vim.env.JDTLS_JAVA or false,
    "/opt/homebrew/opt/openjdk@21/bin/java", -- macOS Apple Silicon
    "/usr/local/opt/openjdk@21/bin/java", -- macOS Intel
    vim.env.JAVA_HOME and vim.fs.joinpath(vim.env.JAVA_HOME, "bin", "java") or false,
  }
  for i = 1, #candidates do
    local java = candidates[i]
    if java and exists(java) then
      return java
    end
  end
  return "java"
end

---JDKs instalados que jdtls puede usar para COMPILAR tus proyectos
---(Java 17 para proyectos viejos, 21 para el ERP, etc.).
---@return table[]
local function java_runtimes()
  local runtimes = {}
  local bases = { "/opt/homebrew/opt", "/usr/local/opt", "/usr/lib/jvm" }
  for _, version in ipairs({ "17", "21", "25" }) do
    for _, base in ipairs(bases) do
      local home = vim.fs.joinpath(base, "openjdk@" .. version, "libexec", "openjdk.jdk", "Contents", "Home")
      if not exists(home) then
        home = vim.fs.joinpath(base, "java-" .. version .. "-openjdk") -- Fedora
      end
      if exists(home) then
        table.insert(runtimes, { name = "JavaSE-" .. version, path = home, default = version == "21" or nil })
        break
      end
    end
  end
  return runtimes
end

---Workspace por proyecto: nombre + hash de la ruta completa, en stdpath("data")
---para que no se borre al limpiar la caché.
---@param root string
---@return string
local function workspace_dir(root)
  local name = vim.fs.basename(root)
  local hash = vim.fn.sha256(root):sub(1, 8)
  return vim.fs.joinpath(vim.fn.stdpath("data"), "jdtls-workspace", name .. "-" .. hash)
end

---Comando de jdtls: Java directo, sin el script de Python de Mason.
---@param root string
---@return string[]?
local function build_cmd(root)
  local jdtls_dir = mason_pkg("jdtls")
  if not jdtls_dir then
    return nil
  end

  local launcher = vim.fn.glob(vim.fs.joinpath(jdtls_dir, "plugins", "org.eclipse.equinox.launcher_*.jar"), true, true)[1]
  if not launcher then
    return nil
  end

  local platform = require("config.platform")
  local config_name = platform.is_mac and (platform.is_apple_silicon and "config_mac_arm" or "config_mac")
    or (vim.uv.os_uname().machine == "aarch64" and "config_linux_arm" or "config_linux")
  local shared_config = vim.fs.joinpath(jdtls_dir, config_name)
  if not exists(shared_config) then
    shared_config = vim.fs.joinpath(jdtls_dir, platform.is_mac and "config_mac" or "config_linux")
  end

  local cmd = {
    java_executable(),
    "-Declipse.application=org.eclipse.jdt.ls.core.id1",
    "-Dosgi.bundles.defaultStartLevel=4",
    "-Declipse.product=org.eclipse.jdt.ls.core.product",
    "-Dosgi.checkConfiguration=true",
    "-Dosgi.sharedConfiguration.area=" .. shared_config,
    "-Dosgi.sharedConfiguration.area.readOnly=true",
    "-Dosgi.configuration.cascaded=true",
    "-Xms1g",
    "-Xmx2g",
    "--add-modules=ALL-SYSTEM",
    "--add-opens",
    "java.base/java.util=ALL-UNNAMED",
    "--add-opens",
    "java.base/java.lang=ALL-UNNAMED",
  }

  -- Lombok (Spring Boot / @Getter, @Builder, @RequiredArgsConstructor…)
  local lombok = vim.fs.joinpath(jdtls_dir, "lombok.jar")
  if exists(lombok) then
    table.insert(cmd, "-javaagent:" .. lombok)
  end

  vim.list_extend(cmd, {
    "-jar",
    launcher,
    "-configuration",
    vim.fs.joinpath(vim.fn.stdpath("cache"), "jdtls", "config"),
    "-data",
    workspace_dir(root),
  })
  return cmd
end

---Bundles de jdtls: depuración, tests y extensiones de Spring Boot.
---@return string[]
local function bundles()
  local result = {}

  -- Mason enlaza los jars en $MASON/share (:MasonInstall java-debug-adapter java-test)
  local share = vim.fs.joinpath(vim.env.MASON or vim.fs.joinpath(vim.fn.stdpath("data"), "mason"), "share")
  local debug_jar = vim.fs.joinpath(share, "java-debug-adapter", "com.microsoft.java.debug.plugin.jar")
  if exists(debug_jar) then
    table.insert(result, debug_jar)
    for _, jar in ipairs(vim.fn.glob(vim.fs.joinpath(share, "java-test", "*.jar"), true, true)) do
      -- Estos jars no son bundles de OSGi y tumban a jdtls si se cargan.
      local name = vim.fs.basename(jar)
      if not name:match("com.microsoft.java.test.runner") and not name:match("jacocoagent") then
        table.insert(result, jar)
      end
    end
  end

  -- Extensiones de Spring Boot: sin ellas el servidor de Spring nunca recibe el
  -- classpath del proyecto (no hay completado de application.yml, beans, etc.).
  if vim.g.spring_jdtls_extensions and mason_pkg("vscode-spring-boot-tools") then
    local ok, spring_boot = pcall(require, "spring_boot")
    if ok then
      local ok_ext, ext = pcall(spring_boot.java_extensions)
      if ok_ext and type(ext) == "table" then
        vim.list_extend(result, ext)
      end
    end
  end

  return result
end

-- Ajustes de jdtls enfocados en el autocompletado.
local function settings()
  return {
    java = {
      eclipse = { downloadSources = true },
      maven = { downloadSources = true },
      configuration = {
        updateBuildConfiguration = "interactive", -- pregunta al cambiar pom.xml / build.gradle
        runtimes = java_runtimes(),
      },
      import = {
        maven = { enabled = true },
        gradle = { enabled = true, wrapper = { enabled = true } },
      },
      autobuild = { enabled = true },
      references = { includeDecompiledSources = true },
      referencesCodeLens = { enabled = false },
      implementationsCodeLens = { enabled = false },
      inlayHints = { parameterNames = { enabled = "literals" } },
      signatureHelp = { enabled = true, description = { enabled = true } },
      contentProvider = { preferred = "fernflower" }, -- ver código de .class sin fuentes
      format = { enabled = true },
      completion = {
        enabled = true,
        postfix = { enabled = true }, -- lista.for → for (…) {}, x.var, x.nn, etc.
        chain = { enabled = true },
        guessMethodArguments = "insertBestGuessedArguments",
        overwrite = false,
        maxResults = 0, -- sin límite
        matchCase = "off",
        -- Métodos estáticos que se sugieren sin escribir la clase (auto import static).
        favoriteStaticMembers = {
          "org.junit.jupiter.api.Assertions.*",
          "org.junit.jupiter.api.Assumptions.*",
          "org.junit.jupiter.api.DynamicTest.*",
          "org.assertj.core.api.Assertions.*",
          "org.hamcrest.Matchers.*",
          "org.hamcrest.MatcherAssert.assertThat",
          "org.mockito.Mockito.*",
          "org.mockito.ArgumentMatchers.*",
          "org.mockito.BDDMockito.*",
          "org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*",
          "org.springframework.test.web.servlet.result.MockMvcResultMatchers.*",
          "org.springframework.test.web.servlet.result.MockMvcResultHandlers.*",
          "org.springframework.restdocs.mockmvc.MockMvcRestDocumentation.*",
          "java.util.Objects.requireNonNull",
          "java.util.Objects.requireNonNullElse",
          "java.util.stream.Collectors.*",
        },
        -- Clases que ensucian las sugerencias y casi nunca quieres importar.
        filteredTypes = {
          "com.sun.*",
          "io.micrometer.shaded.*",
          "java.awt.*",
          "jdk.*",
          "sun.*",
          "org.graalvm.*",
        },
        importOrder = { "java", "javax", "jakarta", "org", "com", "" },
      },
      sources = {
        organizeImports = { starThreshold = 9999, staticStarThreshold = 9999 },
      },
      codeGeneration = {
        toString = { template = "${object.className}{${member.name()}=${member.value}, ${otherMembers}}" },
        hashCodeEquals = { useJava7Objects = true },
        useBlocks = true,
      },
    },
  }
end

---Arranca jdtls (o se adjunta al que ya corre) para el buffer.
---@param bufnr integer
function M.start(bufnr)
  bufnr = bufnr or vim.api.nvim_get_current_buf()
  local fname = vim.api.nvim_buf_get_name(bufnr)
  -- Archivos jdt:// (clases de dependencias) los maneja nvim-jdtls por su cuenta.
  if fname == "" or fname:match("^jdt://") then
    return
  end

  local ok_jdtls, jdtls = pcall(require, "jdtls")
  if not ok_jdtls then
    return
  end

  local root = vim.fs.root(bufnr, root_markers) or vim.fs.dirname(fname)
  local cmd = build_cmd(root)
  if not cmd then
    vim.notify_once("jdtls no está instalado: abre :Mason e instala jdtls", vim.log.levels.WARN, { title = "Java" })
    return
  end

  local extended = vim.deepcopy(jdtls.extendedClientCapabilities)
  extended.resolveAdditionalTextEditsSupport = true -- auto-import al aceptar el completado
  extended.onCompletionItemSelectedCommand = "editor.action.triggerParameterHints"

  jdtls.start_or_attach({
    name = "jdtls",
    cmd = cmd,
    root_dir = root,
    capabilities = require("config.lsp.capabilities").get(),
    settings = settings(),
    init_options = {
      bundles = bundles(),
      extendedClientCapabilities = extended,
    },
    on_attach = function(_, buf)
      -- Depuración: registra el adaptador `java` si están los bundles de Mason.
      if mason_pkg("java-debug-adapter") and pcall(require, "dap") then
        pcall(jdtls.setup_dap, { hotcodereplace = "auto" })
        pcall(function()
          require("jdtls.dap").setup_dap_main_class_configs()
        end)
      end
      vim.keymap.set("n", "<leader>jw", "<cmd>JdtWipeDataAndRestart<CR>", {
        buffer = buf,
        desc = "Java: limpiar workspace de jdtls y reiniciar",
      })
      vim.keymap.set("n", "<leader>ju", "<cmd>JdtUpdateConfig<CR>", {
        buffer = buf,
        desc = "Java: recargar pom.xml / build.gradle",
      })
    end,
  }, nil, { bufnr = bufnr })
end

---Registra el arranque automático en buffers Java.
function M.setup()
  local group = vim.api.nvim_create_augroup("molli_jdtls", { clear = true })
  vim.api.nvim_create_autocmd("FileType", {
    group = group,
    pattern = "java",
    callback = function(args)
      M.start(args.buf)
    end,
  })
  -- El plugin se carga al abrir el primer .java: arrancar también en ese buffer.
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_is_loaded(buf) and vim.bo[buf].filetype == "java" then
      M.start(buf)
    end
  end
end

return M
