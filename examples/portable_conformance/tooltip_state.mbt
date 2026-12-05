///|
#derive(FromJson)
struct TooltipStateCase {
  id : String
  op : String
}

///|
fn run_tooltip_state(rows : Array[Json]) -> Unit {
  let results : Map[String, Json] = Map([])
  for row in rows {
    let c : TooltipStateCase = try! @json.from_json(row)
    guard !results.contains(c.id) else { abort("duplicate case id: \{c.id}") }
    if c.op == "waiting_released_on_owner_removal" {
      let model = @testing_support.TooltipModel::new()
      model.hover()
      let waiting = model.state()
      model.remove_window()
      model.run_until_parked()
      results[c.id] = Json::object({
        "waiting": Json::string(waiting),
        "after": Json::string(model.state()),
      })
    } else if c.op == "custom_show_delay" {
      let model = @testing_support.TooltipModel::with_delay(1500.0)
      model.hover()
      model.advance(500.0)
      model.run_until_parked()
      let at_default = model.state()
      model.advance(1500.0)
      model.run_until_parked()
      results[c.id] = Json::object({
        "at_default": Json::string(at_default),
        "after": Json::string(model.state()),
      })
    } else if c.op == "visible_released_on_owner_removal" {
      let model = @testing_support.TooltipModel::new()
      model.hover()
      model.advance(500.0)
      model.run_until_parked()
      let visible = model.state()
      model.remove_window()
      model.run_until_parked()
      results[c.id] = Json::object({
        "visible": Json::string(visible),
        "after": Json::string(model.state()),
      })
    } else if c.op == "cancelled_by_scroll" {
      let model = @testing_support.TooltipModel::new()
      model.hover()
      model.scroll()
      model.advance(500.0)
      model.run_until_parked()
      results[c.id] = Json::object({ "state": Json::string(model.state()) })
    } else if c.op == "hidden_when_clipped" {
      let model = @testing_support.TooltipModel::new()
      model.hover()
      model.advance(500.0)
      model.run_until_parked()
      model.clip_pointer()
      results[c.id] = Json::object({ "state": Json::string(model.state()) })
    } else if c.op == "target_moves_after_hover" {
      let model = @testing_support.TooltipModel::new()
      model.hover()
      model.move_target()
      model.advance(500.0)
      model.run_until_parked()
      results[c.id] = Json::object({ "state": Json::string(model.state()) })
    } else if c.op == "hidden_after_mouse_leaves" {
      let model = @testing_support.TooltipModel::new()
      model.hover()
      model.advance(500.0)
      model.run_until_parked()
      model.mouse_leave()
      results[c.id] = Json::object({ "state": Json::string(model.state()) })
    } else {
      abort("unknown tooltip scenario in \{c.id}")
    }
  }
  println(Json::object(results).stringify())
}
