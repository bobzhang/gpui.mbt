///|
#derive(FromJson)
struct A11yTreeCase {
  id : String
  op : String
}

///|
fn a11y_ok(result : Result[Unit, String]) -> Bool {
  match result {
    Ok(_) => true
    Err(_) => false
  }
}

///|
fn run_a11y_tree(rows : Array[Json]) -> Unit {
  let results : Map[String, Json] = Map([])
  for row in rows {
    let c : A11yTreeCase = try! @json.from_json(row)
    guard !results.contains(c.id) else { abort("duplicate case id: \{c.id}") }
    if c.op == "enabled_flags" {
      let mut enabled_ok = true
      let mut active_ok = true
      for force_disabled in [false, true] {
        for active in [false, true] {
          let a11y = @accessibility.A11yState::new(active, force_disabled)
          if a11y.is_enabled() != !force_disabled {
            enabled_ok = false
          }
          if a11y.is_active() != (!force_disabled && active) {
            active_ok = false
          }
        }
      }
      results[c.id] = Json::object({
        "enabled": Json::boolean(enabled_ok),
        "active": Json::boolean(active_ok),
      })
    } else if c.op == "active_container" {
      let builder = @accessibility.A11yTreeBuilder::new()
      let push_container = Json::boolean(builder.push(1))
      let focus_ok = Json::boolean(a11y_ok(builder.set_focus(1)))
      let push_item = Json::boolean(builder.push(2))
      let gate = Json::boolean(builder.focus_is_ancestor_of_current())
      let active_ok = Json::boolean(a11y_ok(builder.set_active_descendant(2)))
      builder.pop()
      builder.pop()
      let update = builder.finalize()
      results[c.id] = Json::object({
        "push_container": push_container,
        "focus_ok": focus_ok,
        "push_item": push_item,
        "gate": gate,
        "active_ok": active_ok,
        "focus_final": Json::number(update.focus().to_double()),
      })
    } else if c.op == "active_deep" {
      let builder = @accessibility.A11yTreeBuilder::new()
      ignore(builder.push(1))
      ignore(builder.set_focus(1))
      ignore(builder.push(2))
      ignore(builder.push(3))
      let gate = builder.focus_is_ancestor_of_current()
      ignore(builder.set_active_descendant(3))
      builder.pop()
      builder.pop()
      builder.pop()
      results[c.id] = Json::object({
        "gate": Json::boolean(gate),
        "focus_final": Json::number(builder.finalize().focus().to_double()),
      })
    } else if c.op == "other_subtree" {
      let builder = @accessibility.A11yTreeBuilder::new()
      ignore(builder.push(1))
      ignore(builder.push(2))
      ignore(builder.set_focus(2))
      builder.pop()
      builder.pop()
      ignore(builder.push(3))
      ignore(builder.push(4))
      let gate = builder.focus_is_ancestor_of_current()
      builder.pop()
      builder.pop()
      results[c.id] = Json::object({
        "gate": Json::boolean(gate),
        "focus_final": Json::number(builder.finalize().focus().to_double()),
      })
    } else if c.op == "nothing_focused" {
      let builder = @accessibility.A11yTreeBuilder::new()
      ignore(builder.push(1))
      ignore(builder.push(2))
      let gate = builder.focus_is_ancestor_of_current()
      builder.pop()
      builder.pop()
      results[c.id] = Json::object({
        "gate": Json::boolean(gate),
        "focus_final": Json::number(builder.finalize().focus().to_double()),
      })
    } else if c.op == "regular_focus" {
      let builder = @accessibility.A11yTreeBuilder::new()
      ignore(builder.push(1))
      ignore(builder.set_focus(1))
      builder.pop()
      results[c.id] = Json::object({
        "focus_final": Json::number(builder.finalize().focus().to_double()),
      })
    } else if c.op == "gate_self" {
      let builder = @accessibility.A11yTreeBuilder::new()
      ignore(builder.push(1))
      ignore(builder.set_focus(1))
      let gate_self = builder.focus_is_ancestor_of_current()
      ignore(builder.push(2))
      let gate_child = builder.focus_is_ancestor_of_current()
      builder.pop()
      builder.pop()
      results[c.id] = Json::object({
        "gate_self": Json::boolean(gate_self),
        "gate_child": Json::boolean(gate_child),
      })
    } else if c.op == "double_active" {
      let builder = @accessibility.A11yTreeBuilder::new()
      let first_ok = a11y_ok(builder.set_active_descendant(1))
      let second_rejected = !a11y_ok(builder.set_active_descendant(2))
      results[c.id] = Json::object({
        "first_ok": Json::boolean(first_ok),
        "second_rejected": Json::boolean(second_rejected),
      })
    } else if c.op == "focus_twice" {
      let builder = @accessibility.A11yTreeBuilder::new()
      let first_ok = a11y_ok(builder.set_focus(1))
      let second_rejected = !a11y_ok(builder.set_focus(2))
      results[c.id] = Json::object({
        "first_ok": Json::boolean(first_ok),
        "second_rejected": Json::boolean(second_rejected),
      })
    } else if c.op == "focus_unregistered" {
      let a11y = @accessibility.A11yState::new(true, false)
      ignore(a11y.push_node(1))
      let rejected = !a11y_ok(a11y.set_focus(1))
      results[c.id] = Json::object({ "focus_rejected": Json::boolean(rejected) })
    } else if c.op == "active_on_focused" {
      let a11y = @accessibility.A11yState::new(true, false)
      ignore(a11y.push_node(1))
      a11y.set_focusable(1)
      let focus_ok = a11y_ok(a11y.set_focus(1))
      let rejected = !a11y_ok(a11y.set_active_descendant(1))
      results[c.id] = Json::object({
        "focus_ok": Json::boolean(focus_ok),
        "active_rejected": Json::boolean(rejected),
      })
    } else if c.op == "two_siblings" {
      let a11y = @accessibility.A11yState::new(true, false)
      ignore(a11y.push_node(1))
      a11y.set_focusable(1)
      ignore(a11y.set_focus(1))
      ignore(a11y.push_node(2))
      let first_ok = a11y_ok(a11y.set_active_descendant(2))
      a11y.pop_node()
      ignore(a11y.push_node(3))
      let second_rejected = !a11y_ok(a11y.set_active_descendant(3))
      a11y.pop_node()
      a11y.pop_node()
      results[c.id] = Json::object({
        "first_ok": Json::boolean(first_ok),
        "second_rejected": Json::boolean(second_rejected),
      })
    } else if c.op == "unfocused_subtree" {
      let a11y = @accessibility.A11yState::new(true, false)
      ignore(a11y.push_node(1))
      a11y.set_focusable(1)
      ignore(a11y.set_focus(1))
      a11y.pop_node()
      ignore(a11y.push_node(2))
      ignore(a11y.push_node(3))
      ignore(a11y.set_active_descendant(3))
      a11y.pop_node()
      a11y.pop_node()
      results[c.id] = Json::object({
        "focus_final": Json::number(a11y.end_frame().focus().to_double()),
      })
    } else {
      abort("unknown a11y scenario in \{c.id}")
    }
  }
  println(Json::object(results).stringify())
}
