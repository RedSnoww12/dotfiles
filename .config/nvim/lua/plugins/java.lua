return {
  "mfussenegger/nvim-jdtls",
  ft = "java",
  config = function()
    local jdtls = require("jdtls")
    local capabilities = require("cmp_nvim_lsp").default_capabilities()

    local jdtls_path = vim.fn.stdpath("data") .. "/mason/packages/jdtls"
    local uname = vim.uv.os_uname()
    local config_path = jdtls_path
      .. (uname.sysname == "Darwin" and "/config_mac" or "/config_linux")
      .. ((uname.machine == "arm64" or uname.machine == "aarch64") and "_arm" or "")
    local jar_path = vim.fn.glob(jdtls_path .. "/plugins/org.eclipse.equinox.launcher_*.jar")
    local lombok_path = jdtls_path .. "/lombok.jar"

    -- jdtls itself needs Java 25+; projects keep using the SDKMAN default JDK
    local sdkman_java = vim.env.HOME .. "/.sdkman/candidates/java"
    local jdk25 = vim.fn.glob(sdkman_java .. "/25*", false, true)
    local java_bin = #jdk25 > 0 and (jdk25[#jdk25] .. "/bin/java") or "java"
    local runtimes = {}
    for _, v in ipairs({ "21", "25" }) do
      local found = vim.fn.glob(sdkman_java .. "/" .. v .. ".*", false, true)
      if #found > 0 then
        table.insert(runtimes, { name = "JavaSE-" .. v, path = found[#found], default = v == "21" })
      end
    end

    local project_name = vim.fn.fnamemodify(vim.fn.getcwd(), ":p:h:t")
    local workspace_dir = vim.fn.stdpath("data") .. "/jdtls-workspace/" .. project_name

    local config = {
      cmd = {
        java_bin,
        "-Declipse.application=org.eclipse.jdt.ls.core.id1",
        "-Dosgi.bundles.defaultStartLevel=4",
        "-Declipse.product=org.eclipse.jdt.ls.core.product",
        "-Dlog.protocol=true",
        "-Dlog.level=ALL",
        "-Xmx1g",
        "--add-modules=ALL-SYSTEM",
        "--add-opens", "java.base/java.util=ALL-UNNAMED",
        "--add-opens", "java.base/java.lang=ALL-UNNAMED",
        "-javaagent:" .. lombok_path,
        "-jar", jar_path,
        "-configuration", config_path,
        "-data", workspace_dir,
      },
      root_dir = require("jdtls.setup").find_root({ ".git", "mvnw", "gradlew", "pom.xml", "build.gradle" }),
      capabilities = capabilities,
      settings = { java = { configuration = { runtimes = runtimes } } },
      init_options = {
        bundles = {},
      },
    }

    -- `config` runs once: the autocmd attaches every Java buffer opened later
    vim.api.nvim_create_autocmd("FileType", {
      group = vim.api.nvim_create_augroup("jdtls_attach", { clear = true }),
      pattern = "java",
      callback = function()
        jdtls.start_or_attach(config)
      end,
    })
    if vim.bo.filetype == "java" then
      jdtls.start_or_attach(config)
    end
  end,
}
