local test = require("tests.testlib")
local session_module = require("bilingua.app.session")
local markdown = require("bilingua.adapters.document.markdown")
local hybrid = require("bilingua.adapters.tracker.hybrid")
local generated_id = require("bilingua.adapters.aligner.generated_id")
local fake_editor = require("tests.fakes.editor")
local fake_translation = require("tests.fakes.translation_service")

local function heading_session(text, policy, response)
  local editor = fake_editor.new(text, "markdown")
  local translator = fake_translation.new(function(task)
    local reverse = task.edited_side == "target"
    local unit = task.edited_after.units[1]
    local result = {
      schema_version = 1,
      task_id = task.task_id,
      destination_side = reverse and "source" or "target",
      replacement_units = {
        {
          local_id = "heading:1",
          corresponds_to_edited_unit_ids = { unit.unit_id },
          kind = "heading",
          content_text = reverse and (response or "Head") or "見出し",
          language = reverse and "en" or "ja",
        },
      },
      warnings = {},
      metadata = {},
    }
    if reverse and response == "split" then
      result.replacement_units[2] = vim.deepcopy(result.replacement_units[1])
      result.replacement_units[2].local_id = "heading:2"
    end
    return result
  end)
  local session = session_module.new({
    id = "session:heading",
    editor = editor,
    document_adapter = markdown.new(),
    unit_tracker = hybrid.new(),
    aligner = generated_id.new(),
    translator = translator,
    config = {
      source_language = "en",
      target_language = "ja",
      limits = { max_document_bytes = 4096, max_units = 50, max_task_output_chars = 4096 },
      sync = { max_concurrency = 1, structural_changes = policy or "auto_safe" },
    },
  })
  session:start(function(ok, err)
    assert(ok, err and err.message)
  end)
  return session, editor, translator
end

local function edit(session, editor, side, text)
  local doc = editor.documents[side]
  doc.text = text
  doc.version = doc.version + 1
  return session:sync_all()
end

test.it("propagates heading levels both ways and keeps the destination's ATX formatting", function()
  local session, editor, translator = heading_session("> #  Head #")
  assert(edit(session, editor, "target", "> ## 見出し"))
  test.eq("> ##  Head #", editor.documents.source.text)
  test.eq("propagate_structure", translator.submitted[2].kind)
  assert(edit(session, editor, "source", "> ###  Head #"))
  test.eq("> ### 見出し", editor.documents.target.text)
  test.eq("clean", session.mapping_graph.groups[session.mapping_graph.order[1]].state)
end)

test.it("propagates Setext levels and converts to ATX for deeper headings", function()
  local session, editor = heading_session("Head\n====")
  assert(edit(session, editor, "target", "見出し\n---"))
  test.eq("Head\n----", editor.documents.source.text)
  assert(edit(session, editor, "source", "### Head"))
  test.eq("### 見出し", editor.documents.target.text)
end)

test.it("keeps heading level changes under the structural editing policy", function()
  for policy, state in pairs({ manual = "conflict", disabled = "invalid" }) do
    local session, editor, translator = heading_session("# Head", policy)
    edit(session, editor, "target", "## 見出し")
    test.eq(state, session.mapping_graph.groups[session.mapping_graph.order[1]].state)
    test.eq(1, #translator.submitted)
    test.eq("# Head", editor.documents.source.text)
  end
end)

test.it("leaves a conflict if a heading replacement would add another block", function()
  for _, response in ipairs({ "Head\n\nExtra", "split" }) do
    local session, editor = heading_session("# Head", "auto_safe", response)
    local synced, err = edit(session, editor, "target", "## 新しい見出し")
    test.eq(nil, synced)
    test.eq("E_CONFLICT", err.code)
    test.eq("# Head", editor.documents.source.text)
    test.eq("conflict", session.mapping_graph.groups[session.mapping_graph.order[1]].state)
  end
end)
