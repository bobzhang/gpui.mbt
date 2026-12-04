///|
#derive(FromJson)
struct KeyDispatchCase {
  id : String
  op : String
}

///|
fn key_binding(
  text : String,
  action : String,
  context : String?,
) -> @keymap.KeyBinding {
  match @keymap.KeyBinding::new(text, action, context) {
    Ok(binding) => binding
    Err(_) => abort("invalid key binding")
  }
}

///|
fn dispatch_tree(bindings : Array[@keymap.KeyBinding]) -> @keymap.DispatchTree {
  @keymap.DispatchTree::new({ bindings, })
}

///|
fn key_stroke(text : String) -> @keymap.Keystroke {
  match @keymap.Keystroke::parse(text) {
    Ok(keystroke) => keystroke
    Err(_) => abort("invalid keystroke")
  }
}

///|
fn key_context(text : String) -> @keymap.KeyContext {
  match @keymap.KeyContext::parse(text) {
    Ok(context) => context
    Err(_) => abort("invalid key context")
  }
}

///|
fn run_key_dispatch(rows : Array[Json]) -> Unit {
  let results : Map[String, Json] = Map([])
  let primary = "dispatch_test::TestAction"
  let secondary = "dispatch_test::SecondaryTestAction"
  for row in rows {
    let c : KeyDispatchCase = try! @json.from_json(row)
    guard !results.contains(c.id) else { abort("duplicate case id: \{c.id}") }
    if c.op == "action_bounds" {
      let tree = dispatch_tree([
        key_binding("cmd-n", primary, Some("ProjectPanel")),
      ])
      let contexts = [key_context("Workspace"), key_context("ProjectPanel")]
      let bindings = tree.bindings_for_action(primary, contexts)
      results[c.id] = Json::object({
        "found": Json::boolean(bindings.length() > 0),
        "action_ok": Json::boolean(
          bindings.length() > 0 && bindings[0].action == primary,
        ),
      })
    } else if c.op == "unbind_hides" {
      let tree = dispatch_tree([
        key_binding("tab", primary, Some("Editor")),
        key_binding(
          "tab",
          "Unbind(\{primary})",
          Some("Editor && edit_prediction"),
        ),
        key_binding("tab", secondary, Some("Editor && showing_completions")),
      ])
      let contexts = [
        key_context("Workspace"),
        key_context("Editor showing_completions edit_prediction"),
      ]
      let bindings = tree.bindings_for_action(primary, contexts)
      let highest = tree.highest_precedence_binding_for_action(
        primary, contexts,
      )
      let fallback = tree.bindings_for_action(secondary, contexts)
      results[c.id] = Json::object({
        "test_empty": Json::boolean(bindings.length() == 0),
        "highest_none": Json::boolean(highest is None),
        "secondary_len": Json::number(fallback.length().to_double()),
        "secondary_action_ok": Json::boolean(
          fallback.length() == 1 && fallback[0].action == secondary,
        ),
      })
    } else if c.op == "unbind_outside" {
      let tree = dispatch_tree([
        key_binding("tab", primary, Some("Editor")),
        key_binding(
          "tab",
          "Unbind(\{primary})",
          Some("Editor && edit_prediction"),
        ),
        key_binding("tab", secondary, Some("Editor && showing_completions")),
      ])
      let contexts = [key_context("Workspace"), key_context("Editor")]
      let bindings = tree.bindings_for_action(primary, contexts)
      let highest = tree.highest_precedence_binding_for_action(
        primary, contexts,
      )
      results[c.id] = Json::object({
        "len": Json::number(bindings.length().to_double()),
        "action_ok": Json::boolean(
          bindings.length() > 0 && bindings[0].action == primary,
        ),
        "highest_present": Json::boolean(
          match highest {
            Some(binding) => binding.action == primary
            None => false
          },
        ),
      })
    } else if c.op == "overlay_order" {
      let contexts = [key_context("Picker"), key_context("Editor")]
      let shadowed = dispatch_tree([
        key_binding("ctrl-alt-down", primary, Some("Picker > Editor")),
        key_binding("ctrl-alt-down", secondary, Some("Editor")),
      ])
      let fixed = dispatch_tree([
        key_binding("ctrl-alt-down", primary, Some("Picker > Editor")),
        key_binding("ctrl-alt-down", secondary, Some("Editor")),
        key_binding("ctrl-alt-down", primary, Some("Picker > Editor")),
      ])
      let before_base = dispatch_tree([
        key_binding("ctrl-alt-down", primary, Some("Picker > Editor")),
        key_binding("ctrl-alt-down", primary, Some("Picker > Editor")),
        key_binding("ctrl-alt-down", secondary, Some("Editor")),
      ])
      results[c.id] = Json::object({
        "shadowed_none": Json::boolean(
          shadowed.highest_precedence_binding_for_action(primary, contexts)
          is None,
        ),
        "fixed_present": Json::boolean(
          match fixed.highest_precedence_binding_for_action(primary, contexts) {
            Some(binding) => binding.action == primary
            None => false
          },
        ),
        "before_base_none": Json::boolean(
          before_base.highest_precedence_binding_for_action(primary, contexts)
          is None,
        ),
      })
    } else if c.op == "pending_state" {
      let tree = dispatch_tree([
        key_binding("ctrl-b h", primary, None),
        key_binding("space", primary, Some("ContextA")),
        key_binding("space f g", primary, Some("ContextB")),
      ])
      let empty_path : Array[Int32] = []
      let first = tree.dispatch_key([], key_stroke("ctrl-b"), empty_path)
      let second = tree.dispatch_key(
        first.pending(),
        key_stroke("h"),
        empty_path,
      )
      let node = tree.push_node()
      tree.set_key_context(key_context("ContextB"))
      tree.pop_node()
      let third = tree.dispatch_key(
        [],
        key_stroke("space"),
        tree.dispatch_path(node),
      )
      results[c.id] = Json::object({
        "first_pending": Json::number(first.pending().length().to_double()),
        "first_has": Json::boolean(first.pending_has_binding()),
        "second_pending": Json::number(second.pending().length().to_double()),
        "second_bindings": Json::number(second.bindings().length().to_double()),
        "second_has": Json::boolean(second.pending_has_binding()),
        "third_pending": Json::number(third.pending().length().to_double()),
        "third_has": Json::boolean(third.pending_has_binding()),
      })
    } else {
      abort("unknown key dispatch scenario in \{c.id}")
    }
  }
  println(Json::object(results).stringify())
}
