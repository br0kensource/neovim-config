return {
  -- ======================================================================== --
  -- DEBUG ADAPTER PROTOCOL CLIENT (nvim-dap)                                 --
  -- ======================================================================== --
  -- nvim-dap talks to "debug adapters" (cppdbg, debugpy, codelldb, ...) using
  -- the same protocol VS Code uses. Each language needs two things:
  --   1. dap.adapters.<name>        -> how to start the adapter process
  --   2. dap.configurations.<ft>    -> what to do (launch a program / attach)
  -- Adapters are installed through Mason (via mason-nvim-dap). C/C++/Rust are
  -- configured explicitly below; every other installed adapter gets sensible
  -- defaults from mason-nvim-dap's default handler.
  --
  -- A .vscode/launch.json in the project root is also picked up automatically.
  {
    "mfussenegger/nvim-dap",
    dependencies = {
      "rcarriga/nvim-dap-ui",
      "nvim-neotest/nvim-nio",
      "theHamsta/nvim-dap-virtual-text",
      "williamboman/mason.nvim",
      "jay-babu/mason-nvim-dap.nvim",
      "stevearc/overseer.nvim",
    },

    keys = {
      { "<F5>",       function() require("dap").continue() end,          desc = "Debug: Start/Continue" },
      { "<F10>",      function() require("dap").step_over() end,         desc = "Debug: Step Over" },
      { "<F11>",      function() require("dap").step_into() end,         desc = "Debug: Step Into" },
      { "<F12>",      function() require("dap").step_out() end,          desc = "Debug: Step Out" },
      { "<leader>dc", function() require("dap").continue() end,          desc = "Debug: Start/Continue" },
      { "<leader>do", function() require("dap").step_over() end,         desc = "Debug: Step Over" },
      { "<leader>di", function() require("dap").step_into() end,         desc = "Debug: Step Into" },
      { "<leader>dO", function() require("dap").step_out() end,          desc = "Debug: Step Out" },
      { "<leader>db", function() require("dap").toggle_breakpoint() end, desc = "Debug: Toggle Breakpoint" },
      {
        "<leader>dB",
        function() require("dap").set_breakpoint(vim.fn.input("Breakpoint condition: ")) end,
        desc = "Debug: Conditional Breakpoint",
      },
      { "<leader>dC", function() require("dap").run_to_cursor() end,     desc = "Debug: Run to Cursor" },
      { "<leader>dl", function() require("dap").run_last() end,          desc = "Debug: Re-run Last" },
      { "<leader>dr", function() require("dap").repl.toggle() end,       desc = "Debug: Toggle REPL" },
      { "<leader>dt", function() require("dap").terminate() end,         desc = "Debug: Terminate" },
      { "<leader>du", function() require("dapui").toggle() end,         desc = "Debug: Toggle UI" },
      { "<leader>dw", function() require("dapui").eval() end,           desc = "Debug: Evaluate Expression", mode = { "n", "v" } },
    },

    config = function()
      local dap = require("dap")
      local dapui = require("dapui")

      -- ---------------------------------------------------------------------- --
      -- UI: panels for scopes/watches/stack/breakpoints + inline variable values
      -- ---------------------------------------------------------------------- --
      dapui.setup()
      require("nvim-dap-virtual-text").setup({})

      -- Run "preLaunchTask"/"postDebugTask" from launch.json via overseer
      require("overseer").enable_dap()

      -- Open the UI when a session starts, close it when the program ends
      dap.listeners.before.attach.dapui_config = function() dapui.open() end
      dap.listeners.before.launch.dapui_config = function() dapui.open() end
      dap.listeners.before.event_terminated.dapui_config = function() dapui.close() end
      dap.listeners.before.event_exited.dapui_config = function() dapui.close() end

      vim.fn.sign_define("DapBreakpoint", { text = "●", texthl = "DiagnosticError" })
      vim.fn.sign_define("DapBreakpointCondition", { text = "◆", texthl = "DiagnosticWarn" })
      vim.fn.sign_define("DapBreakpointRejected", { text = "○", texthl = "DiagnosticHint" })
      vim.fn.sign_define("DapStopped", { text = "▶", texthl = "DiagnosticOk", linehl = "Visual" })

      -- ---------------------------------------------------------------------- --
      -- Adapter installation (Mason). Add names here to auto-install adapters:
      --   "cppdbg" (C/C++/Rust via gdb), "python" (debugpy), "codelldb",
      --   "coreclr" (C# netcoredbg), "js" (js-debug-adapter), "delve" (Go) ...
      -- ---------------------------------------------------------------------- --
      require("mason-nvim-dap").setup({
        ensure_installed = { "cppdbg", "python" },
        handlers = {
          -- Default: let mason-nvim-dap configure any installed adapter
          function(config) require("mason-nvim-dap").default_setup(config) end,
          -- cppdbg is configured by hand below
          cppdbg = function() end,
        },
      })

      -- ---------------------------------------------------------------------- --
      -- C / C++ / Rust: cppdbg (Microsoft's cpptools adapter, drives gdb)
      -- Build with debug info first, e.g. `g++ -g -O0 main.cpp -o main` or
      -- `cmake -DCMAKE_BUILD_TYPE=Debug`.
      -- ---------------------------------------------------------------------- --
      dap.adapters.cppdbg = {
        id = "cppdbg",
        type = "executable",
        command = vim.fn.stdpath("data") .. "/mason/bin/OpenDebugAD7",
      }

      local last_program
      local function pick_program()
        last_program = vim.fn.input("Path to executable: ", last_program or (vim.fn.getcwd() .. "/"), "file")
        return last_program
      end

      local gdb_setup = {
        { text = "-enable-pretty-printing", description = "Enable gdb pretty printing", ignoreFailures = false },
      }

      dap.configurations.cpp = {
        {
          name = "Launch executable",
          type = "cppdbg",
          request = "launch",
          program = pick_program,
          cwd = "${workspaceFolder}",
          stopAtEntry = false,
          MIMode = "gdb",
          miDebuggerPath = vim.fn.exepath("gdb"),
          setupCommands = gdb_setup,
        },
        {
          name = "Launch executable with arguments",
          type = "cppdbg",
          request = "launch",
          program = pick_program,
          args = function() return vim.split(vim.fn.input("Arguments: "), " ", { trimempty = true }) end,
          cwd = "${workspaceFolder}",
          stopAtEntry = false,
          MIMode = "gdb",
          miDebuggerPath = vim.fn.exepath("gdb"),
          setupCommands = gdb_setup,
        },
        {
          name = "Attach to running process",
          type = "cppdbg",
          request = "attach",
          processId = require("dap.utils").pick_process,
          program = pick_program,
          MIMode = "gdb",
          miDebuggerPath = vim.fn.exepath("gdb"),
          setupCommands = gdb_setup,
        },
      }
      dap.configurations.c = dap.configurations.cpp
      dap.configurations.rust = dap.configurations.cpp
    end,
  },
}
