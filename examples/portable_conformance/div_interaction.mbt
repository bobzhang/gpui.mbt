///|
#derive(FromJson)
struct DivInteractionCase {
  id : String
  op : String
}

///|
fn di_transitions(model : @testing_support.HoverListenerModel) -> Json {
  Json::array(model.transitions().map(fn(value) { Json::boolean(value) }))
}

///|
fn run_div_interaction(rows : Array[Json]) -> Unit {
  let results : Map[String, Json] = Map([])
  for row in rows {
    let c : DivInteractionCase = try! @json.from_json(row)
    guard !results.contains(c.id) else { abort("duplicate case id: \{c.id}") }
    if c.op == "hover_layout_change" {
      let model = @testing_support.HoverListenerModel::new(false)
      model.mouse_move(false)
      model.layout_change(true)
      model.layout_change(false)
      results[c.id] = Json::object({ "transitions": di_transitions(model) })
    } else if c.op == "hover_ends_after_key" {
      let model = @testing_support.HoverListenerModel::new(false)
      model.mouse_move(true)
      model.key_down()
      results[c.id] = Json::object({ "transitions": di_transitions(model) })
    } else if c.op == "hover_modality_independent" {
      let model = @testing_support.HoverListenerModel::new(true)
      model.mouse_move(false)
      model.key_down()
      model.layout_change(true)
      model.key_down()
      model.mouse_move(false)
      model.mouse_move(true)
      model.mouse_exit()
      results[c.id] = Json::object({ "transitions": di_transitions(model) })
    } else if c.op == "hover_stationary_press" {
      let model = @testing_support.HoverListenerModel::new(false)
      model.mouse_move(true)
      model.mouse_press()
      model.mouse_press()
      results[c.id] = Json::object({ "transitions": di_transitions(model) })
    } else if c.op == "group_hover_transitions" {
      let (renders, paints, width) = @testing_support.group_hover_transitions(
        [25.0, 30.0, 5.0, 10.0],
        [25.0, 30.0, 5.0, 10.0],
      )
      results[c.id] = Json::object({
        "renders": Json::number(renders.to_double()),
        "paints": Json::number(paints.to_double()),
        "width": Json::number(width),
      })
    } else if c.op == "grid_content_columns" {
      let origins = @testing_support.grid_column_origins([100.0, 200.0, 50.0])
      results[c.id] = Json::object({
        "origins": Json::array(origins.map(fn(value) { Json::number(value) })),
      })
    } else if c.op == "tab_group_focus_next" {
      results[c.id] = Json::object({
        "focused": Json::string(
          @testing_support.focus_next_from_group("group_b"),
        ),
      })
    } else if c.op == "fractional_padding" {
      results[c.id] = Json::object({
        "maximum": Json::number(
          @testing_support.fractional_padding_max_offset(50.0, 4.25, 42.0),
        ),
      })
    } else if c.op == "scroll_before_first_frame" {
      results[c.id] = Json::object({
        "offset": Json::number(
          @testing_support.scroll_to_item_offset(4, 40.0, 100.0),
        ),
      })
    } else {
      abort("unknown div interaction scenario in \{c.id}")
    }
  }
  println(Json::object(results).stringify())
}
