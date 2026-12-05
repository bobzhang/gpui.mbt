///|
#derive(FromJson)
struct ListRemeasureCase {
  id : String
  op : String
}

///|
fn lr_anchor(model : @testing_support.ListRemeasureModel) -> Json {
  let (item, offset) = model.anchor()
  Json::array([Json::number(item.to_double()), Json::number(offset)])
}

///|
fn run_list_remeasure(rows : Array[Json]) -> Unit {
  let results : Map[String, Json] = Map([])
  for row in rows {
    let c : ListRemeasureCase = try! @json.from_json(row)
    guard !results.contains(c.id) else { abort("duplicate case id: \{c.id}") }
    if c.op == "remeasure_preserves_fraction" {
      let model = @testing_support.ListRemeasureModel::new(10, 100.0, 200.0)
      model.scroll_to(2, 40.0)
      model.clamp_layout()
      let before = lr_anchor(model)
      model.remeasure_all(50.0)
      model.clamp_layout()
      results[c.id] = Json::object({
        "before": before,
        "after": lr_anchor(model),
      })
    } else if c.op == "remeasure_item_preserves_offset" {
      let model = @testing_support.ListRemeasureModel::new(20, 100.0, 200.0)
      model.scroll_to(5, 40.0)
      model.remeasure_item(5, 200.0)
      model.clamp_layout()
      results[c.id] = Json::object({ "after": lr_anchor(model) })
    } else if c.op == "remeasure_then_scroll" {
      let model = @testing_support.ListRemeasureModel::new(20, 100.0, 200.0)
      model.scroll_to(5, 40.0)
      model.remeasure_item(5, 100.0)
      model.scroll_by(30.0)
      model.clamp_layout()
      results[c.id] = Json::object({ "after": lr_anchor(model) })
    } else if c.op == "scroll_after_shrunk_item" {
      let model = @testing_support.ListRemeasureModel::new(20, 100.0, 200.0)
      model.scroll_to(5, 40.0)
      model.remeasure_item(5, 50.0)
      model.clamp_layout()
      model.scroll_within_item(30.0)
      model.clamp_layout()
      let (_, offset) = model.anchor()
      results[c.id] = Json::object({
        "after": lr_anchor(model),
        "next_top": Json::number(50.0 - offset),
      })
    } else if c.op == "measure_all_after_width_change" {
      let model = @testing_support.ListRemeasureModel::new(10, 50.0, 200.0)
      let first = model.max_offset()
      model.remeasure_all(50.0)
      results[c.id] = Json::object({
        "first": Json::number(first),
        "after": Json::number(model.max_offset()),
      })
    } else if c.op == "scrollbar_drag_growing" {
      let model = @testing_support.ListRemeasureModel::new(10, 50.0, 200.0)
      let maximum_before = model.max_offset()
      model.drag_started()
      model.set_scrollbar(-150.0)
      let anchor_before = lr_anchor(model)
      let scrollbar_before = model.scrollbar_offset()
      model.remeasure_item(9, 550.0)
      let frozen_max = model.max_offset()
      let preserved = model.scrollbar_offset()
      model.set_scrollbar(-150.0)
      results[c.id] = Json::object({
        "maximum": Json::number(maximum_before),
        "anchor": anchor_before,
        "scrollbar": Json::number(scrollbar_before),
        "frozen_max": Json::number(frozen_max),
        "preserved": Json::number(preserved),
        "after": lr_anchor(model),
      })
    } else {
      abort("unknown list remeasure scenario in \{c.id}")
    }
  }
  println(Json::object(results).stringify())
}
