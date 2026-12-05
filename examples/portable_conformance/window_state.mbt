///|
#derive(FromJson)
struct WindowStateCase {
  id : String
  op : String
}

///|
fn ws_visibility(state : @testing_support.WindowVisibility) -> String {
  match state {
    @testing_support.WindowVisible => "Visible"
    @testing_support.WindowHidden => "Hidden"
  }
}

///|
fn ws_tuple_json(values : (Double, Double)) -> Json {
  Json::array([Json::number(values.0), Json::number(values.1)])
}

///|
fn run_window_state(rows : Array[Json]) -> Unit {
  let results : Map[String, Json] = Map([])
  for row in rows {
    let c : WindowStateCase = try! @json.from_json(row)
    guard !results.contains(c.id) else { abort("duplicate case id: \{c.id}") }
    if c.op == "debug_state" {
      let state = @testing_support.DebugWindowState::new()
      let before = (state.cached(), state.platform())
      state.simulate_visibility_change(@testing_support.WindowHidden)
      results[c.id] = Json::object({
        "before": Json::array([
          Json::string(ws_visibility(before.0)),
          Json::string(ws_visibility(before.1)),
        ]),
        "after": Json::array([
          Json::string(ws_visibility(state.cached())),
          Json::string(ws_visibility(state.platform())),
        ]),
      })
    } else if c.op == "visibility" {
      let model = @testing_support.VisibilityObserverModel::new()
      model.simulate_visibility_change(@testing_support.WindowHidden)
      let after_hidden = model.observed()
      model.simulate_visibility_change(@testing_support.WindowHidden)
      let after_duplicate = model.observed()
      model.simulate_visibility_change(@testing_support.WindowVisible)
      results[c.id] = Json::object({
        "hidden_count": Json::number(after_hidden.length().to_double()),
        "duplicate_count": Json::number(after_duplicate.length().to_double()),
        "sequence": Json::array(
          model.observed().map(fn(value) { Json::string(ws_visibility(value)) }),
        ),
        "visible": Json::boolean(model.is_visible()),
        "wakes": Json::number(model.frame_wakes().to_double()),
      })
    } else if c.op == "fullscreen" {
      let model = @testing_support.FullscreenModel::new((800.0, 600.0))
      let initial = model.size()
      model.toggle()
      let after_toggle = (
        model.is_fullscreen(),
        model.size(),
        model.notifications(),
      )
      model.toggle()
      model.resize(800.0, 600.0)
      results[c.id] = Json::object({
        "initial": ws_tuple_json(initial),
        "after_toggle": Json::array([
          Json::boolean(after_toggle.0),
          ws_tuple_json(after_toggle.1),
          Json::number(after_toggle.2.to_double()),
        ]),
        "after_exit": Json::array([
          Json::boolean(model.is_fullscreen()),
          ws_tuple_json(model.size()),
        ]),
      })
    } else if c.op == "scale_factor" {
      let model = @testing_support.ScaleFactorModel::new(2.0, (1024.0, 768.0))
      let rows : Array[Json] = []
      for
        (scale, width, height) in [
          (1.0, 800.0, 600.0),
          (1.25, 640.0, 480.0),
          (2.0, 1024.0, 768.0),
        ] {
        model.set_scale(scale)
        rows.push(
          Json::array([
            Json::number(model.scale()),
            ws_tuple_json(model.bounds()),
            ws_tuple_json(model.viewport()),
          ]),
        )
        model.resize(width, height)
      }
      results[c.id] = Json::object({ "rows": Json::array(rows) })
    } else if c.op == "appearance" {
      let model = @testing_support.AppearanceModel::new()
      model.simulate_change(@testing_support.AppearanceDark)
      let before = model.observed()
      model.run_until_parked()
      results[c.id] = Json::object({
        "before": match before {
          Some(value) =>
            Json::string(
              match value {
                @testing_support.AppearanceLight => "Light"
                @testing_support.AppearanceDark => "Dark"
              },
            )
          None => Json::null()
        },
        "after": match model.observed() {
          Some(value) =>
            Json::string(
              match value {
                @testing_support.AppearanceLight => "Light"
                @testing_support.AppearanceDark => "Dark"
              },
            )
          None => Json::null()
        },
      })
    } else if c.op == "raw_handles" {
      let (window_supported, display_supported) = @testing_support.raw_handles_supported()
      results[c.id] = Json::object({
        "window_not_supported": Json::boolean(!window_supported),
        "display_not_supported": Json::boolean(!display_supported),
      })
    } else {
      abort("unknown window state scenario in \{c.id}")
    }
  }
  println(Json::object(results).stringify())
}
