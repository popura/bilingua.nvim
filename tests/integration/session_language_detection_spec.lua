local test = require("tests.testlib")
local session_module = require("bilingua.app.session")
local plaintext = require("bilingua.adapters.document.plaintext")
local hybrid = require("bilingua.adapters.tracker.hybrid")
local generated_id = require("bilingua.adapters.aligner.generated_id")
local fake_editor = require("tests.fakes.editor")
local fake_translation = require("tests.fakes.translation_service")

local function start(text)
  local editor = fake_editor.new(text, "text")
  local translator = fake_translation.new(function(task)
    local unit = task.edited_after.units[1]
    local detected = (unit.content_text == "aaaa" or unit.content_text == "Hello") and "en" or "fr"
    local reverse = task.edited_side == "target"
    return {
      schema_version = 1,
      task_id = task.task_id,
      destination_side = reverse and "source" or "target",
      replacement_units = {
        {
          local_id = task.task_id .. ":1",
          corresponds_to_edited_unit_ids = { unit.unit_id },
          kind = "paragraph",
          content_text = reverse and "Salut" or "訳" .. unit.content_text,
          language = reverse and "fr" or "ja",
        },
      },
      warnings = {},
      metadata = { source_languages = { [unit.unit_id] = detected } },
    }
  end)
  local active = session_module.new({
    id = "session:language",
    editor = editor,
    document_adapter = plaintext.new(),
    unit_tracker = hybrid.new(),
    aligner = generated_id.new(),
    translator = translator,
    config = {
      source_language = "auto",
      target_language = "ja",
      limits = {
        max_document_bytes = 4096,
        max_units = 20,
        max_task_output_chars = 4096,
        initial_batch_chars = 100,
        initial_batch_units = 1,
      },
      sync = { max_concurrency = 1, context_groups = 1, structural_changes = "auto_safe" },
    },
  })

  local started, start_error
  active:start(function(ok, err)
    started, start_error = ok, err
  end)

  test.eq(true, started)
  test.eq(nil, start_error)
  test.eq(2, #translator.submitted)
  return active, editor, translator
end

-- Four English characters and one French character put English at the 80% threshold.
test.it("aggregates source language detection across initial batches", function()
  local active = start("aaaa\n\nb")
  test.eq("en", active.source_snapshot.language)
  test.eq("en", active.source_snapshot.units[active.source_snapshot.order[1]].language)
  test.eq("fr", active.source_snapshot.units[active.source_snapshot.order[2]].language)
  test.eq("en", active.mapping_graph.groups[active.mapping_graph.order[1]].baseline.source.language)
end)

test.it("keeps detected languages through edits and translations in both directions", function()
  local active, editor, translator = start("Hello\n\nBonjour")
  test.eq("mul", active.source_snapshot.language)
  editor.documents.source.text = "Welcome\n\nBonjour"
  editor.documents.source.version = editor.documents.source.version + 1
  assert(active:sync_all())
  test.eq(3, #translator.submitted)
  local en = translator.submitted[3]
  test.eq("en", en.source_language)
  test.eq("en", en.edited_after.units[1].language)
  test.eq("訳Welcome\n\n訳Bonjour", editor.documents.target.text)

  editor.documents.target.text = "訳Welcome\n\nこんにちは"
  editor.documents.target.version = editor.documents.target.version + 1
  assert(active:sync_all())
  test.eq(4, #translator.submitted)
  local fr = translator.submitted[4]
  test.eq("fr", fr.source_language)
  test.eq("fr", fr.destination_before.units[1].language)
  test.eq("Welcome\n\nSalut", editor.documents.source.text)
  local snapshot = active.source_snapshot
  test.eq("en", snapshot.units[snapshot.order[1]].language)
  test.eq("fr", snapshot.units[snapshot.order[2]].language)
  test.eq("mul", snapshot.language)
  assert(active:sync_all())
  test.eq(4, #translator.submitted)
end)

test.it(
  "uses the minority language for a group even when the document has a dominant language",
  function()
    local active, editor, translator = start("aaaa\n\nb")
    editor.documents.source.text = "aaaa\n\nbonjour"
    editor.documents.source.version = editor.documents.source.version + 1
    assert(active:sync_all())
    test.eq("fr", translator.submitted[3].source_language)
    test.eq("fr", translator.submitted[3].edited_after.units[1].language)
  end
)
