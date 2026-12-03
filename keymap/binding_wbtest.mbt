///|
fn binding_(keys : String, action : String, context : String?) -> KeyBinding {
  match KeyBinding::new(keys, action, context) {
    Ok(binding) => binding
    Err(_) => abort("invalid binding: \{keys}")
  }
}

///|
fn strokes(text : String) -> Array[Keystroke] {
  match Keystroke::parse_sequence(text) {
    Ok(strokes) => strokes
    Err(_) => abort("invalid keystrokes: \{text}")
  }
}

///|
fn context_(text : String) -> KeyContext {
  match KeyContext::parse(text) {
    Ok(context) => context
    Err(_) => abort("invalid context: \{text}")
  }
}

///|
fn actions(
  keymap : Keymap,
  input : String,
  contexts : Array[String],
) -> Array[String] {
  let stack = contexts.map(context_)
  let (matches, _) = keymap.bindings_for_input(strokes(input), stack)
  matches.map(fn(match_) { match_.action })
}

///|
test "keymap resolves enabled bindings by context" {
  let keymap = Keymap::new()
  keymap.add_bindings([
    binding_("ctrl-a", "alpha", None),
    binding_("ctrl-a", "beta", Some("pane")),
    binding_("ctrl-a", "gamma", Some("editor && mode==full")),
  ])
  assert_eq(actions(keymap, "ctrl-a", []), ["alpha"])
  assert_eq(actions(keymap, "ctrl-a", ["terminal"]), ["alpha"])
  assert_eq(actions(keymap, "ctrl-a", ["barf x=y"]), ["alpha"])
  assert_eq(actions(keymap, "ctrl-a", ["pane x=y"]), ["beta", "alpha"])
  assert_eq(actions(keymap, "ctrl-a", ["editor"]), ["alpha"])
  assert_eq(actions(keymap, "ctrl-a", ["editor mode=full"]), ["gamma", "alpha"])
}

///|
test "keymap orders bindings by context depth" {
  let keymap = Keymap::new()
  keymap.add_bindings([
    binding_("ctrl-a", "beta", Some("pane")),
    binding_("ctrl-a", "gamma", Some("editor")),
  ])
  let (matches, pending) = keymap.bindings_for_input(strokes("ctrl-a"), [
    context_("pane"),
    context_("editor"),
  ])
  assert_false(pending)
  assert_eq(matches.map(fn(m) { m.action }), ["gamma", "beta"])
}

///|
test "keymap disabled bindings suppress equal or weaker contexts" {
  let keymap = Keymap::new()
  keymap.add_bindings([
    binding_("ctrl-a", "alpha", Some("editor")),
    binding_("ctrl-b", "alpha", Some("editor")),
    binding_("ctrl-a", "NoAction", Some("editor && mode==full")),
    binding_("ctrl-b", "NoAction", None),
  ])
  assert_eq(actions(keymap, "ctrl-a", ["barf"]), [])
  assert_true(actions(keymap, "ctrl-a", ["editor"]).length() > 0)
  assert_eq(actions(keymap, "ctrl-a", ["editor mode=full"]), [])
  assert_eq(actions(keymap, "ctrl-b", ["barf"]), [])
}

///|
test "keymap multi-keystroke bindings report pending input" {
  let keymap = Keymap::new()
  keymap.add_bindings([
    binding_("space w w", "alpha", Some("workspace")),
    binding_("space w w", "NoAction", Some("editor")),
  ])
  let editor_workspace = [context_("workspace"), context_("editor")]
  let workspace = [context_("workspace")]
  let (space_actions, space_pending) = keymap.bindings_for_input(
    strokes("space"),
    workspace,
  )
  assert_eq(space_actions.length(), 0)
  assert_true(space_pending)
  let (_, space_editor_pending) = keymap.bindings_for_input(
    strokes("space"),
    editor_workspace,
  )
  assert_false(space_editor_pending)
  let (space_w_actions, space_w_pending) = keymap.bindings_for_input(
    strokes("space w"),
    workspace,
  )
  assert_eq(space_w_actions.length(), 0)
  assert_true(space_w_pending)
  let (full_actions, full_pending) = keymap.bindings_for_input(
    strokes("space w w"),
    workspace,
  )
  assert_eq(full_actions.map(fn(m) { m.action }), ["alpha"])
  assert_false(full_pending)
  let (editor_actions, editor_pending) = keymap.bindings_for_input(
    strokes("space w w"),
    editor_workspace,
  )
  assert_eq(editor_actions.length(), 0)
  assert_false(editor_pending)

  let extended = Keymap::new()
  extended.add_bindings([
    binding_("space w w", "alpha", Some("workspace")),
    binding_("space w w", "NoAction", Some("editor")),
    binding_("space w x", "alpha", Some("editor")),
  ])
  let (_, pending_after) = extended.bindings_for_input(
    strokes("space"),
    editor_workspace,
  )
  assert_true(pending_after)
}

///|
test "source precedence lets stronger sources survive weaker disables" {
  let keymap = Keymap::new()
  keymap.add_bindings([
    binding_("ctrl-x", "ActionAlpha", Some("editor")).with_meta(3),
    binding_("ctrl-x", "NoAction", Some("editor")).with_meta(2),
    binding_("ctrl-x", "ActionGamma", Some("editor")).with_meta(1),
  ])
  assert_eq(actions(keymap, "ctrl-x", ["editor"]), ["ActionGamma"])
  let user_disabled = Keymap::new()
  user_disabled.add_bindings([
    binding_("ctrl-x", "ActionAlpha", Some("editor")).with_meta(3),
    binding_("ctrl-x", "ActionGamma", Some("editor")).with_meta(1),
    binding_("ctrl-x", "NoAction", Some("editor")).with_meta(0),
  ])
  assert_eq(actions(user_disabled, "ctrl-x", ["editor"]), [])
  let shallow_user = Keymap::new()
  shallow_user.add_bindings([
    binding_("ctrl-x", "NoAction", Some("editor")).with_meta(2),
    binding_("ctrl-x", "ActionBeta", Some("workspace")).with_meta(0),
  ])
  assert_eq(actions(shallow_user, "ctrl-x", ["workspace", "editor"]), [
    "ActionBeta",
  ])
}

///|
test "bindings_for_action hides bindings disabled by later actions" {
  let keymap = Keymap::new()
  keymap.add_bindings([
    binding_("ctrl-a", "ActionAlpha", Some("pane")),
    binding_("ctrl-b", "ActionBeta", Some("editor && mode == full")),
    binding_("ctrl-c", "ActionGamma", Some("workspace")),
    binding_("ctrl-a", "NoAction", Some("pane && active")),
    binding_("ctrl-b", "NoAction", Some("editor")),
  ])
  let texts = fn(action) {
    keymap
    .bindings_for_action(action)
    .map(fn(binding) { binding.keystrokes_text() })
  }
  assert_eq(texts("ActionAlpha"), ["ctrl-a"])
  assert_eq(texts("ActionBeta"), [])
  assert_eq(texts("ActionGamma"), ["ctrl-c"])
}

///|
test "targeted unbind applies at the resolved context" {
  let keymap = Keymap::new()
  keymap.add_bindings([
    binding_("tab", "ActionAlpha", Some("Editor")),
    binding_("tab", "ActionBeta", Some("Editor && showing_completions")),
    binding_("tab", "Unbind(ActionAlpha)", Some("Editor && edit_prediction")),
  ])
  let editor = [context_("Editor showing_completions edit_prediction")]
  let (matches, _) = keymap.bindings_for_input(strokes("tab"), editor)
  assert_eq(matches.map(fn(m) { m.action }), ["ActionBeta"])
}

///|
test "bindings_for_action keeps narrower and removes broader unbind targets" {
  let narrower = Keymap::new()
  narrower.add_bindings([
    binding_("tab", "ActionAlpha", Some("Editor")),
    binding_("tab", "Unbind(ActionAlpha)", Some("Editor && edit_prediction")),
    binding_("tab", "ActionBeta", Some("Editor && showing_completions")),
  ])
  assert_eq(narrower.bindings_for_action("ActionAlpha").length(), 1)
  assert_eq(narrower.bindings_for_action("ActionBeta").length(), 1)
  let broader = Keymap::new()
  broader.add_bindings([
    binding_("tab", "ActionAlpha", Some("Editor && edit_prediction")),
    binding_("tab", "Unbind(ActionAlpha)", Some("Editor")),
  ])
  assert_eq(broader.bindings_for_action("ActionAlpha").length(), 0)
}
