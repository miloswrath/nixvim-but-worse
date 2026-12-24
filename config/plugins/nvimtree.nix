{
  keymaps = [
    {
      mode = "n";
      action = "<cmd>NvimTreeFindFileToggle<CR>";
      key = "<C-n>";
      options = {
        silent = true;
      };
    }
  ];
  # nvim-tree only does this itself once the tree has been opened, otherwise the
  # git icons lose their colours when the colorscheme is reapplied
  autoCmd = [
    {
      event = "ColorScheme";
      callback.__raw = ''
        function()
          require("nvim-tree.appearance").highlight()
        end
      '';
    }
  ];
  plugins = {
    nvim-tree = {
      enable = true;
      # autoClose = false;
      # openOnSetup = true;

      settings = {
        sync_root_with_cwd = false;
        respect_buf_cwd = false;
        update_focused_file = {
          enable = true;
          update_root = true;
        };
        git = {
          enable = true;
        };
        filters = {
          git_ignored = false;
        };
        actions = {
          open_file.quit_on_open = true;
        };
        view = {
          side = "left";
          signcolumn = "no";
          preserve_window_proportions = true;
          float = {
            open_win_config = {
              col = 1;
              row = 1;
              relative = "editor";
              border = "rounded";
              #style = "minimal";
            };
          };
        };
      };
    };
  };
}
