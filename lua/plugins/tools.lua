return {
  -- ======================================================================== --
  -- TASK RUNNER / BUILD SYSTEM (Overseer)                                    --
  -- ======================================================================== --
  -- Detects tasks from Makefile, .vscode/tasks.json, cargo, npm, just, ...
  -- and runs them asynchronously. A CMake provider is registered below since
  -- overseer has no built-in one.
  --
  -- nvim-dap integration: a "preLaunchTask" in .vscode/launch.json runs the
  -- named task before debugging starts (enabled from debug.lua).
  {
    "stevearc/overseer.nvim",
    cmd = { "OverseerRun", "OverseerToggle", "OverseerOpen", "OverseerShell", "OverseerTaskAction", "OverseerRestartLast" },
    keys = {
      { "<leader>mr", "<cmd>OverseerRun<cr>",         desc = "Build: Run Task" },
      { "<leader>mm", "<cmd>OverseerRestartLast<cr>", desc = "Build: Re-run Last Task" },
      { "<leader>mt", "<cmd>OverseerToggle<cr>",      desc = "Build: Toggle Task List" },
      { "<leader>ma", "<cmd>OverseerTaskAction<cr>",  desc = "Build: Task Action" },
      { "<leader>ms", ":OverseerShell ",              desc = "Build: Run Shell Command" },
    },
    opts = {
      -- DAP is patched from debug.lua so loading overseer doesn't force-load nvim-dap
      dap = false,
    },
    config = function(_, opts)
      local overseer = require("overseer")
      overseer.setup(opts)

      -- Re-run the most recently finished task (from overseer's recipes)
      vim.api.nvim_create_user_command("OverseerRestartLast", function()
        local tasks = overseer.list_tasks({
          status = { overseer.STATUS.SUCCESS, overseer.STATUS.FAILURE, overseer.STATUS.CANCELED },
          sort = require("overseer.task_list").sort_finished_recently,
        })
        if vim.tbl_isempty(tasks) then
          vim.notify("No tasks found", vim.log.levels.WARN)
        else
          overseer.run_action(tasks[1], "restart")
        end
      end, { desc = "Restart the most recent overseer task" })

      -- ------------------------------------------------------------------ --
      -- CMake tasks (shown only when a CMakeLists.txt is found)            --
      -- Build output goes to ./build; compiler errors land in quickfix.    --
      -- ------------------------------------------------------------------ --
      overseer.register_template({
        name = "cmake",
        generator = function(search, cb)
          if vim.fn.executable("cmake") == 0 then return 'Command "cmake" not found' end
          -- Use the top-most CMakeLists.txt (the project root, not a subdirectory)
          local lists = vim.fs.find("CMakeLists.txt", { upward = true, type = "file", path = search.dir, limit = math.huge })
          if #lists == 0 then return "No CMakeLists.txt found" end
          local root = vim.fs.dirname(lists[#lists])

          local quickfix = { "on_output_quickfix", open_on_exit = "failure" }
          local function configure(build_type)
            local name = "cmake configure (" .. build_type .. ")"
            return {
              name = name,
              builder = function()
                return {
                  name = name,
                  cmd = {
                    "cmake", "-S", ".", "-B", "build",
                    "-DCMAKE_BUILD_TYPE=" .. build_type,
                    "-DCMAKE_EXPORT_COMPILE_COMMANDS=ON", -- lets clangd understand the project
                  },
                  cwd = root,
                }
              end,
            }
          end

          cb({
            configure("Debug"),
            configure("Release"),
            {
              name = "cmake build",
              tags = { overseer.TAG.BUILD },
              builder = function()
                return {
                  name = "cmake build",
                  cmd = { "cmake", "--build", "build", "-j" },
                  cwd = root,
                  components = { quickfix, "default" },
                }
              end,
            },
            {
              name = "cmake clean",
              tags = { overseer.TAG.CLEAN },
              builder = function()
                return { name = "cmake clean", cmd = { "cmake", "--build", "build", "--target", "clean" }, cwd = root }
              end,
            },
          })
        end,
      })
    end,
  },

  -- ======================================================================== --
  -- TERMINAL (ToggleTerm)                                                    --
  -- ======================================================================== --
  -- <C-\> toggles a terminal (works in normal, insert and terminal mode).
  -- Prefix a count for separate terminals: 2<C-\>, 3<C-\>, ...
  -- Leave terminal mode with <C-\><C-n>.
  {
    "akinsho/toggleterm.nvim",
    version = "*",
    cmd = { "ToggleTerm", "TermExec", "ToggleTermToggleAll", "TermSelect" },
    keys = {
      { [[<C-\>]], desc = "Terminal: Toggle" },
      { "<leader>Tf", "<cmd>ToggleTerm direction=float<cr>",                desc = "Terminal: Float" },
      { "<leader>Th", "<cmd>ToggleTerm direction=horizontal<cr>",           desc = "Terminal: Horizontal" },
      { "<leader>Tv", "<cmd>ToggleTerm direction=vertical<cr>",             desc = "Terminal: Vertical" },
      { "<leader>Ts", "<cmd>ToggleTermSendCurrentLine<cr>",                 desc = "Terminal: Send Line" },
      { "<leader>Ts", "<cmd>ToggleTermSendVisualSelection<cr>", mode = "v", desc = "Terminal: Send Selection" },
    },
    opts = {
      open_mapping = [[<C-\>]],
      direction = "horizontal",
      size = function(term)
        if term.direction == "horizontal" then
          return 15
        elseif term.direction == "vertical" then
          return math.floor(vim.o.columns * 0.4)
        end
      end,
      float_opts = { border = "curved" },
    },
    config = function(_, opts)
      require("toggleterm").setup(opts)

      -- Same <C-h/j/k/l> window navigation as normal mode, from inside a terminal
      vim.api.nvim_create_autocmd("TermOpen", {
        pattern = "term://*toggleterm#*",
        callback = function(ev)
          local o = { buffer = ev.buf }
          vim.keymap.set("t", "<C-h>", [[<cmd>wincmd h<cr>]], o)
          vim.keymap.set("t", "<C-j>", [[<cmd>wincmd j<cr>]], o)
          vim.keymap.set("t", "<C-k>", [[<cmd>wincmd k<cr>]], o)
          vim.keymap.set("t", "<C-l>", [[<cmd>wincmd l<cr>]], o)
        end,
      })
    end,
  },
}
