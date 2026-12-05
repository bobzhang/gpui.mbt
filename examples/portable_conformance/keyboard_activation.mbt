///|
#derive(FromJson)
struct KeyboardActivationCase {
  id : String
  op : String
}

///|
fn ka_clicks(model : @testing_support.KeyboardActivationModel) -> Json {
  Json::array(model.clicks().map(fn(click) { Json::string(click) }))
}

///|
fn run_keyboard_activation(rows : Array[Json]) -> Unit {
  let results : Map[String, Json] = Map([])
  for row in rows {
    let c : KeyboardActivationCase = try! @json.from_json(row)
    guard !results.contains(c.id) else { abort("duplicate case id: \{c.id}") }
    if c.op == "fires_click" {
      let model = @testing_support.KeyboardActivationModel::new()
      model.focus("a")
      model.key_down("enter", false)
      model.key_up("enter", false)
      results[c.id] = Json::object({ "clicks": ka_clicks(model) })
    } else if c.op == "no_leak_across_focus" {
      let model = @testing_support.KeyboardActivationModel::new()
      model.focus("a")
      model.key_down("enter", false)
      model.focus("b")
      model.key_up("enter", false)
      results[c.id] = Json::object({ "clicks": ka_clicks(model) })
    } else if c.op == "no_leak_when_focus_returns" {
      let model = @testing_support.KeyboardActivationModel::new()
      model.focus("a")
      model.key_down("enter", false)
      model.focus("b")
      model.focus("a")
      model.key_up("enter", false)
      results[c.id] = Json::object({ "clicks": ka_clicks(model) })
    } else if c.op == "cleared_by_key_release" {
      let model = @testing_support.KeyboardActivationModel::new()
      model.focus("a")
      model.key_down("escape", false)
      model.key_down("space", false)
      model.key_up("escape", false)
      model.key_up("space", false)
      results[c.id] = Json::object({ "clicks": ka_clicks(model) })
    } else if c.op == "space_and_enter_mix" {
      let model = @testing_support.KeyboardActivationModel::new()
      model.focus("a")
      model.key_down("space", false)
      model.key_up("enter", false)
      results[c.id] = Json::object({ "clicks": ka_clicks(model) })
    } else if c.op == "cleared_by_keydown" {
      let model = @testing_support.KeyboardActivationModel::new()
      model.focus("a")
      model.key_down("enter", false)
      model.key_down("a", false)
      model.key_up("enter", false)
      results[c.id] = Json::object({ "clicks": ka_clicks(model) })
    } else if c.op == "ignores_modified" {
      let model = @testing_support.KeyboardActivationModel::new()
      model.focus("a")
      model.key_down("enter", true)
      model.key_up("enter", true)
      results[c.id] = Json::object({ "clicks": ka_clicks(model) })
    } else {
      abort("unknown keyboard activation scenario in \{c.id}")
    }
  }
  println(Json::object(results).stringify())
}
