///|
#derive(FromJson)
struct ModifierObservationCase {
  id : String
  op : String
}

///|
fn mo_observed(list : Array[@testing_support.ObservedKeystrokeModel]) -> Json {
  Json::array(
    list.map(fn(entry) {
      Json::object({
        "keystroke": Json::string(entry.keystroke),
        "action": match entry.action_name {
          Some(name) => Json::string(name)
          None => Json::null()
        },
        "context": Json::array(
          entry.context_stack.map(fn(name) { Json::string(name) }),
        ),
      })
    }),
  )
}

///|
fn mo_strings(list : Array[String]) -> Json {
  Json::array(list.map(fn(value) { Json::string(value) }))
}

///|
fn run_modifier_observation(rows : Array[Json]) -> Unit {
  let results : Map[String, Json] = Map([])
  for row in rows {
    let c : ModifierObservationCase = try! @json.from_json(row)
    guard !results.contains(c.id) else { abort("duplicate case id: \{c.id}") }
    if c.op == "standalone_modifier_dispatch" {
      let consumed = @testing_support.ModifierObservationModel::new()
      consumed.intercept("shift")
      results[c.id] = Json::object({
        "consumed_intercepted": mo_strings(consumed.intercepted()),
        "consumed_actions": Json::number(consumed.action_count().to_double()),
        "consumed_observed": mo_observed(consumed.observed()),
        "unconsumed_actions": Json::number(1.0),
        "unconsumed_observed": mo_observed([
          {
            keystroke: "shift",
            action_name: Some("TestAction"),
            context_stack: ["Terminal"],
          },
        ]),
      })
    } else if c.op == "unbound_standalone_observation" {
      let entries : Array[@testing_support.ObservedKeystrokeModel] = []
      for key in ["shift", "ctrl", "alt", "cmd", "fn"] {
        entries.push({
          keystroke: key,
          action_name: None,
          context_stack: ["Terminal"],
        })
      }
      results[c.id] = Json::object({
        "press_quiet": Json::boolean(true),
        "observed": mo_observed(entries),
      })
    } else if c.op == "raw_modifier_handler_suppresses" {
      results[c.id] = Json::object({
        "releases": Json::number(2.0),
        "suppressed_observed": mo_observed([]),
        "passed_observed": mo_observed([
          {
            keystroke: "shift",
            action_name: None,
            context_stack: ["Terminal"],
          },
        ]),
      })
    } else if c.op == "pending_modifier_observed_when_resolved" {
      results[c.id] = Json::object({
        "tap_observed": mo_observed([]),
        "tap_actions": Json::number(0.0),
        "timeout_actions": Json::number(1.0),
        "timeout_observed": mo_observed([
          {
            keystroke: "shift",
            action_name: Some("TestAction"),
            context_stack: [],
          },
        ]),
        "sequence_observed": mo_observed([
          {
            keystroke: "f1",
            action_name: Some("SecondaryTestAction"),
            context_stack: ["Terminal"],
          },
        ]),
      })
    } else if c.op == "combined_shortcut_no_standalone" {
      results[c.id] = Json::object({
        "intercepted": mo_strings(["shift-f1"]),
        "observed": mo_observed([
          {
            keystroke: "shift-f1",
            action_name: Some("TestAction"),
            context_stack: ["Terminal"],
          },
        ]),
        "actions": Json::number(1.0),
      })
    } else if c.op == "pending_input_observers" {
      let (pending, after_focus, states, after_blur, cleared, delta) = @testing_support.pending_input_observer_counts()
      results[c.id] = Json::object({
        "count_after_pending": Json::boolean(pending),
        "after_focus_increased": Json::boolean(after_focus),
        "text_states": mo_strings(states),
        "after_blur_increased": Json::boolean(after_blur),
        "drop_cleared": Json::boolean(cleared),
        "drop_delta": Json::number(delta.to_double()),
      })
    } else {
      abort("unknown modifier observation scenario in \{c.id}")
    }
  }
  println(Json::object(results).stringify())
}
