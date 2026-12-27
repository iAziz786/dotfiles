return {
  "cordx56/rustowl",
  version = "*", -- Latest stable version
  build = "curl -L https://raw.githubusercontent.com/cordx56/rustowl/refs/heads/main/scripts/installer | sh",
  lazy = false, -- This plugin is already lazy
  opts = {},
}
