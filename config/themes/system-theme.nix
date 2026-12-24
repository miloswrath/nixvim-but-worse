{
  config,
  lib,
  ...
}: let
  inherit (lib.nixvim) toLuaObject;

  # Merged over the catppuccin settings when the system palette is mostly grey.
  # Hues are too close to tell syntax apart there, so lean on bold/italic.
  mutedSettings = {
    styles = {
      keywords = ["bold"];
      conditionals = ["bold"];
      loops = ["bold"];
      types = ["italic"];
    };
    highlight_overrides.mocha.__raw = ''
      function(colors)
        local darken = require("catppuccin.utils.colors").darken
        return {
          -- The default (overlay2) is as bright as the code around it
          Comment = { fg = colors.overlay1 },
          -- The default 18% tint makes added and deleted lines look the same
          DiffAdd = { bg = darken(colors.green, 0.30, colors.base) },
          DiffDelete = { bg = darken(colors.red, 0.30, colors.base) },
        }
      end
    '';
  };
in {
  # Follow the system theme in ~/.local/state/theme, also while running.
  # setup() is called from here instead of by nixvim, so that startup and live
  # switches share the options generated from colorschemes.catppuccin.settings.
  colorschemes.catppuccin = {
    callSetup = false;
    luaConfig.content = ''
      do
        local settings = ${toLuaObject config.colorschemes.catppuccin.settings}
        local muted_settings = ${toLuaObject mutedSettings}

        local theme_dir = vim.fs.normalize("~/.local/state/theme")
        local accents = {
          "rosewater", "flamingo", "pink", "mauve", "red", "maroon", "peach",
          "yellow", "green", "teal", "sky", "sapphire", "blue", "lavender",
        }

        -- Returns nil (plain Catppuccin Mocha) unless every colour is valid.
        -- Other keys, such as "name" and "accent", are left out.
        local function read_palette()
          local file = io.open(theme_dir .. "/current/palette.json", "r")
          if not file then
            return nil
          end
          local content = file:read("*a")
          file:close()

          local ok, json = pcall(vim.json.decode, content)
          if not ok or type(json) ~= "table" then
            return nil
          end

          local palette = {}
          for name in pairs(require("catppuccin.palettes.mocha")) do
            local color = json[name]
            if type(color) ~= "string" or not color:match("^#%x%x%x%x%x%x$") then
              return nil
            end
            palette[name] = color
          end
          return palette
        end

        -- Judge by the average colourfulness (0-255) of the accents, not by theme name
        local function is_muted(palette)
          local total = 0
          for _, name in ipairs(accents) do
            local r, g, b = palette[name]:match("#(%x%x)(%x%x)(%x%x)")
            r, g, b = tonumber(r, 16), tonumber(g, 16), tonumber(b, 16)
            total = total + math.max(r, g, b) - math.min(r, g, b)
          end
          return total / #accents < 45
        end

        local function setup(palette, extra)
          local options = vim.tbl_deep_extend("force", vim.deepcopy(settings), extra or {})
          if palette then
            options = vim.tbl_deep_extend(
              "force",
              options,
              is_muted(palette) and vim.deepcopy(muted_settings) or {},
              { color_overrides = { mocha = palette } }
            )
          end
          require("catppuccin").setup(options)
        end

        local active_palette
        local compile_path

        local function refresh()
          local palette = read_palette()
          if vim.deep_equal(palette, active_palette) then
            return
          end
          active_palette = palette

          -- catppuccin's modules keep a reference to the options of the first setup()
          for name in pairs(package.loaded) do
            if name:match("^catppuccin%.") then
              package.loaded[name] = nil
            end
          end
          -- All open instances switch at the same moment, so compile to a private
          -- directory instead of racing on the shared cache
          compile_path = compile_path or vim.fn.tempname()
          setup(palette, { compile_path = compile_path })
          local previous = vim.api.nvim_get_hl(0, {})
          -- lualine, bufferline and web-devicons refresh themselves on ColorScheme
          vim.cmd.colorscheme(${toLuaObject config.colorscheme})

          -- Some plugins (e.g. nvim-cursorline) only define their groups once, so the
          -- colorscheme clears them. Bring back those that don't hold old colours.
          for name, hl in pairs(previous) do
            if not (hl.fg or hl.bg or hl.sp) and vim.tbl_isempty(vim.api.nvim_get_hl(0, { name = name })) then
              vim.api.nvim_set_hl(0, name, hl)
            end
          end
        end

        local watcher = vim.uv.new_fs_event()
        local debounce = vim.uv.new_timer()

        -- Watch the directory: "current" is a symlink that gets replaced.
        -- Fails silently if the directory doesn't exist.
        local function watch()
          if not watcher or not debounce or watcher:is_closing() or watcher:is_active() then
            return
          end
          watcher:start(theme_dir, {}, function(err, filename)
            -- Not every platform reports the filename
            if err or (filename and filename ~= "current") or debounce:is_closing() then
              return
            end
            debounce:start(100, 0, vim.schedule_wrap(refresh))
          end)
        end

        local group = vim.api.nvim_create_augroup("system_theme", { clear = true })
        vim.api.nvim_create_autocmd("FocusGained", {
          group = group,
          callback = function()
            watch()
            -- Scheduled, because ColorScheme doesn't fire from inside an autocommand
            vim.schedule(refresh)
          end,
        })
        vim.api.nvim_create_autocmd("VimLeavePre", {
          group = group,
          callback = function()
            for _, handle in pairs({ watcher, debounce }) do
              if not handle:is_closing() then
                handle:close()
              end
            end
          end,
        })

        watch()
        active_palette = read_palette()
        setup(active_palette)
      end
    '';
  };
}
