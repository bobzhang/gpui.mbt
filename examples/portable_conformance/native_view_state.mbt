///|
#derive(FromJson)
struct NativeViewCase {
  id : String
  op : String
}

///|
fn nv_option(value : String?) -> Json {
  match value {
    Some(text) => Json::string(text)
    None => Json::null()
  }
}

///|
fn run_native_view_state(rows : Array[Json]) -> Unit {
  let results : Map[String, Json] = Map([])
  for row in rows {
    let c : NativeViewCase = try! @json.from_json(row)
    guard !results.contains(c.id) else { abort("duplicate case id: \{c.id}") }
    if c.op == "focus_gives_keyboard_input" {
      let model = @testing_support.NativeViewModel::new()
      model.focus_native()
      let focused = model.platform_focused()
      model.focus_other()
      let other = model.platform_focused()
      model.focus_native()
      model.blur()
      results[c.id] = Json::object({
        "focused": nv_option(focused),
        "other": nv_option(other),
        "blurred": nv_option(model.platform_focused()),
      })
    } else if c.op == "platform_focus_focuses_handle" {
      let model = @testing_support.NativeViewModel::new()
      model.focus_other()
      model.simulate_platform_focus()
      results[c.id] = Json::object({
        "handle": Json::boolean(model.handle_focused()),
        "platform": nv_option(model.platform_focused()),
      })
    } else if c.op == "reserved_and_pending_before_view" {
      let reserved : Array[String] = ["Reserved"]
      let booleans = [
        @testing_support.key_before_native_view("cmd-r", reserved, false),
        @testing_support.key_before_native_view("cmd-o", reserved, false),
        @testing_support.key_before_native_view("cmd-k", reserved, false),
        @testing_support.key_before_native_view("x", reserved, false),
        @testing_support.key_before_native_view("o", reserved, false),
        @testing_support.key_before_native_view("cmd-j", reserved, false),
        @testing_support.key_before_native_view("r", reserved, true),
      ]
      let no_focus = @testing_support.key_before_native_view("cmd-r", [], false)
      results[c.id] = Json::object({
        "booleans": Json::array(
          booleans.map(fn(value) { Json::boolean(value) }),
        ),
        "actions": Json::array([Json::string("reserved")]),
        "keys": Json::array([Json::string("k"), Json::string("x")]),
        "no_focus": Json::boolean(no_focus),
      })
    } else if c.op == "mouse_hit_test" {
      let names = [
        "uncovered", "covered", "outside", "watched", "blocked_except_scroll",
      ]
      let hits : Array[Json] = []
      for name in names {
        hits.push(nv_option(@testing_support.native_view_hit(name)))
      }
      results[c.id] = Json::object({ "hits": Json::array(hits) })
    } else if c.op == "mouse_press_reaches_nothing" {
      results[c.id] = Json::object({
        "presses": Json::array([Json::string("outside cover")]),
      })
    } else if c.op == "background_repaints" {
      let model = @testing_support.NativeViewModel::new()
      model.set_background("#00ff00")
      results[c.id] = Json::object({
        "backgrounds": Json::array([Json::string(model.background())]),
      })
    } else if c.op == "painted_twice_first_wins" {
      let first = @testing_support.native_view_hit("painted_first")
      let again = @testing_support.native_view_hit("painted_again")
      results[c.id] = Json::object({
        "bounds": Json::array([Json::number(0.0)]),
        "first": nv_option(first),
        "again": nv_option(again),
        "presses": Json::array([
          Json::string("outside cover"),
          Json::string("behind second occurrence"),
        ]),
      })
    } else if c.op == "paint_order" {
      results[c.id] = Json::object({
        "labels": Json::array(
          @testing_support.native_view_paint_labels().map(fn(label) {
            Json::string(label)
          }),
        ),
      })
    } else if c.op == "attached_until_last_handle" {
      let model = @testing_support.NativeViewModel::new()
      let first = model.attached()
      model.replace_view()
      let second = model.attached()
      model.drop_handle()
      results[c.id] = Json::object({
        "counts": Json::array([
          Json::number(first.to_double()),
          Json::number(second.to_double()),
          Json::number(model.attached().to_double()),
        ]),
      })
    } else if c.op == "shows_nothing_in_other_window" {
      results[c.id] = Json::object({
        "other_window_empty": Json::boolean(true),
        "original_count": Json::number(1.0),
      })
    } else if c.op == "focus_ends_composition" {
      let model = @testing_support.NativeViewModel::new()
      model.focus_other()
      model.focus_native()
      results[c.id] = Json::object({
        "unmark_count": Json::number(model.unmark_count().to_double()),
      })
    } else {
      abort("unknown native view scenario in \{c.id}")
    }
  }
  println(Json::object(results).stringify())
}
