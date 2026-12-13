local test = require("tests.testlib")
local bilingua = require("bilingua")
local registry = require("bilingua.registry")
local deferred = require("tests.fakes.deferred_translation_service")

local function initial_result(task)
  return {
    schema_version = 1,
    task_id = task.task_id,
    destination_side = "target",
    replacement_units = {
      {
        local_id = "initial:1",
        corresponds_to_edited_unit_ids = { task.edited_after.units[1].unit_id },
        kind = "paragraph",
        content_text = "訳文",
        language = "ja",
      },
    },
    metadata = {},
    warnings = {},
  }
end

local function during_start(check, delay_open)
  local source = vim.api.nvim_create_buf(true, false)
  vim.api.nvim_buf_set_name(source, vim.fn.tempname() .. ".txt")
  vim.api.nvim_buf_set_lines(source, 0, -1, true, { "A", "", "B" })
  vim.api.nvim_win_set_buf(0, source)
  local service = deferred.new(initial_result, function()
    return true
  end)
  if delay_open then
    function service:open(callback)
      self.finish_open = callback
    end
  end
  assert(registry.register_translation_service("pending_test", function()
    return service
  end, { replace = true }))
  assert(bilingua.setup({
    limits = { initial_batch_units = 1 },
    translation = { service = "pending_test", backend = "pending_test" },
  }))

  local completed, failure = xpcall(function()
    local starts, failure_code = 0, nil
    assert(bilingua.start({ source_language = "en" }, function(_, err)
      starts = starts + 1
      failure_code = err and err.code
    end))
    local target = vim.api.nvim_get_current_buf()
    test.eq(0, starts)
    check(source, target, service)
    test.eq(1, starts)
    test.eq("E_BACKEND_CANCELLED", failure_code)
    test.eq("closed", service.state)
    test.eq(false, vim.api.nvim_buf_is_valid(target))
    test.eq(nil, bilingua.status())
  end, debug.traceback)
  bilingua._dispose_all()
  if vim.api.nvim_buf_is_valid(source) then
    vim.api.nvim_buf_delete(source, { force = true })
  end
  assert(bilingua.setup({}))
  assert(completed, failure)
end

test.it("force-stops a pending initial translation from either buffer", function()
  for _, from_source in ipairs({ false, true }) do
    during_start(function(source, _, service)
      if from_source then
        vim.api.nvim_set_current_win(vim.fn.win_findbuf(source)[1])
      end
      vim.cmd("BilinguaStop!")
      test.eq(true, service.pending[1].handle.cancelled)
      service:complete_next()
      test.eq(1, #service.submitted)
      test.eq(true, vim.api.nvim_buf_is_valid(source))
    end)
  end
end)

test.it("stops submitting initial batches if either buffer is wiped", function()
  for _, from_source in ipairs({ false, true }) do
    during_start(function(source, target, service)
      local pending = service.pending[1]
      vim.api.nvim_buf_delete(from_source and source or target, { force = true })
      test.eq(
        true,
        vim.wait(500, function()
          return service.state == "closed"
        end, 5)
      )
      test.eq(true, pending.handle.cancelled)
      service:complete_next()
      test.eq(1, #service.submitted)
    end)
  end
end)

test.it("does not submit an initial request after a late backend open", function()
  during_start(function(_, _, service)
    vim.cmd("BilinguaStop!")
    service.finish_open(true)
    test.eq(0, #service.submitted)
  end, true)
end)

test.it(
  "checks the target before submitting more work even before the detach notification",
  function()
    during_start(function(_, target, service)
      vim.api.nvim_buf_delete(target, { force = true })
      service:complete_next()
      test.eq(1, #service.submitted)
      test.eq(
        true,
        vim.wait(500, function()
          return service.state == "closed"
        end, 5)
      )
    end)
  end
)
