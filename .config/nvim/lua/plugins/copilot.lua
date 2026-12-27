-- Files Copilot must never read (Lua patterns, matched on the lowercased full path)
local sensitive = {
    "/%.env[^/]*$", -- .env, .env.local, .envrc
    "%.env$", -- prod.env
    "%.pem$",
    "%.key$",
    "%.p12$",
    "%.pfx$",
    "%.tfvars$",
    "%.tfvars%.json$",
    "%.tfstate[^/]*$",
    "/%.netrc$",
    "/%.npmrc$",
    "/%.pgpass$",
    "/%.zshrc%.local$",
    "/%.ssh/",
    "/%.aws/",
    "secret",
    "credential",
}

local function is_sensitive(path)
    path = path:lower()
    for _, pattern in ipairs(sensitive) do
        if path:find(pattern) then
            return true
        end
    end
    return false
end

return {
    {
        "zbirenbaum/copilot.lua",
        cmd = "Copilot",
        event = "InsertEnter",
        config = function()
            local default_should_attach = require("copilot.config.should_attach").default

            require("copilot").setup({
                filetypes = {
                    ["*"] = true,
                },
                should_attach = function(bufnr, bufname)
                    -- Also check the real path, in case the file is opened through a symlink
                    local realpath = vim.uv.fs_realpath(bufname) or bufname
                    if is_sensitive(bufname) or is_sensitive(realpath) then
                        return false
                    end
                    return default_should_attach(bufnr, bufname)
                end,
            })
        end,
    },
}
