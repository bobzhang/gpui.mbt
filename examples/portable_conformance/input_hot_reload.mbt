///|
#derive(FromJson)
struct InputHotReloadCase {
  id : String
  op : String
}

///|
fn ihr_strings(values : Array[String]) -> Json {
  Json::array(values.map(fn(value) { Json::string(value) }))
}

///|
fn ihr_ints(values : Array[Int32]) -> Json {
  Json::array(values.map(fn(value) { Json::number(value.to_double()) }))
}

///|
fn run_input_hot_reload(rows : Array[Json]) -> Unit {
  let results : Map[String, Json] = Map([])
  for row in rows {
    let c : InputHotReloadCase = try! @json.from_json(row)
    guard !results.contains(c.id) else { abort("duplicate case id: \{c.id}") }
    if c.op == "on_events" {
      let (down, action, either) = @testing_support.on_events_result()
      results[c.id] = Json::object({
        "saw_key_down": Json::boolean(down),
        "saw_action": Json::boolean(action),
        "either": Json::boolean(either),
      })
    } else if c.op == "multi_modifier" {
      let (gesture, plain) = @testing_support.multi_modifier_result()
      results[c.id] = Json::object({
        "gesture_action": Json::boolean(gesture),
        "plain_action": Json::boolean(plain),
      })
    } else if c.op == "config_counts" {
      let (initial, focused, redraw, changed, blurred, states, last_default) = @testing_support.text_input_configuration_counts()
      results[c.id] = Json::object({
        "configs": ihr_ints([initial, focused, redraw, changed, blurred]),
        "states": ihr_strings(states),
        "last_default": Json::boolean(last_default),
      })
    } else if c.op == "notifications" {
      let (states, initial_accepts, after_accepts, handler_focus) = @testing_support.text_notification_result()
      results[c.id] = Json::object({
        "states": ihr_strings(states),
        "accepts_initial": Json::boolean(initial_accepts),
        "accepts_after_second_focus": Json::boolean(after_accepts),
        "handler_focus_changes": Json::boolean(handler_focus),
      })
    } else if c.op == "hot_reload_patches" {
      let (received, closed, lib) = @testing_support.hot_reload_patches()
      results[c.id] = Json::object({
        "received": Json::number(received.to_double()),
        "closed": Json::boolean(closed),
        "lib": Json::string(lib),
      })
    } else if c.op == "hot_reload_refresh" {
      let (renders, component_renders, counts) = @testing_support.hot_reload_refresh()
      results[c.id] = Json::object({
        "renders_increased": Json::boolean(renders),
        "component_renders_increased": Json::boolean(component_renders),
        "counts": ihr_ints(counts),
      })
    } else {
      abort("unknown input hot reload scenario in \{c.id}")
    }
  }
  println(Json::object(results).stringify())
}
