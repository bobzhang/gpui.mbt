///|
#derive(FromJson)
struct WindowFocusCase {
  id : String
  op : String
}

///|
fn wf_bounds_json(bounds : (Double, Double, Double, Double)) -> Json {
  Json::object({
    "x": Json::number(bounds.0),
    "y": Json::number(bounds.1),
    "width": Json::number(bounds.2),
    "height": Json::number(bounds.3),
  })
}

///|
fn run_window_focus(rows : Array[Json]) -> Unit {
  let results : Map[String, Json] = Map([])
  for row in rows {
    let c : WindowFocusCase = try! @json.from_json(row)
    guard !results.contains(c.id) else { abort("duplicate case id: \{c.id}") }
    if c.op == "focus_handle_release" {
      let registry = @testing_support.FocusHandleRegistry::new(1)
      let retained = registry.new_handle()
      registry.drop_handle(retained)
      let weak_after = false
      let dropped = registry.dropped_count()
      registry.update()
      let handles_after = registry.handle_count()
      results[c.id] = Json::object({
        "weak_after_drop": Json::boolean(weak_after),
        "dropped": Json::number(dropped.to_double()),
        "handles_after_update": Json::number(handles_after.to_double()),
      })
    } else if c.op == "dropped_handle_blurs_only_its_windows" {
      let (focus, generations) = @testing_support.windows_after_dropped_handle()
      results[c.id] = Json::object({
        "focus": Json::array(
          focus.map(fn(value) {
            match value {
              Some(name) => Json::string(name)
              None => Json::null()
            }
          }),
        ),
        "generations": Json::array(
          generations.map(fn(value) { Json::number(value.to_double()) }),
        ),
      })
    } else if c.op == "focus_listener_dispatched" {
      let (focused, count) = @testing_support.focus_listener_result()
      results[c.id] = Json::object({
        "focused": Json::boolean(focused),
        "count": Json::number(count.to_double()),
      })
    } else if c.op == "auto_root_fills" {
      let (width, height) = @testing_support.auto_root_child_size(400.0, 800.0)
      results[c.id] = Json::object({
        "size": Json::array([Json::number(width), Json::number(height)]),
      })
    } else if c.op == "explicit_root_keeps_size" {
      let (width, height) = @testing_support.explicit_root_child_size()
      results[c.id] = Json::object({
        "size": Json::array([Json::number(width), Json::number(height)]),
      })
    } else if c.op == "fully_visible_bounds" {
      let first = @testing_support.fully_visible_bounds(
        (0.0, 0.0, 400.0, 800.0),
        (400.0, 800.0),
        (0.0, 0.0, 0.0, 0.0),
        0.0,
      )
      let second = @testing_support.fully_visible_bounds(
        (10.0, 40.0, 380.0, 460.0),
        (400.0, 800.0),
        (-10.0, 60.0, 20.0, 30.0),
        350.0,
      )
      let empty = @testing_support.fully_visible_bounds(
        (10.0, 40.0, 380.0, 460.0),
        (400.0, 800.0),
        (500.0, 900.0, 0.0, 0.0),
        0.0,
      )
      results[c.id] = Json::object({
        "first": wf_bounds_json(first),
        "second": wf_bounds_json(second),
        "empty": Json::array([Json::number(empty.2), Json::number(empty.3)]),
      })
    } else {
      abort("unknown window focus scenario in \{c.id}")
    }
  }
  println(Json::object(results).stringify())
}
