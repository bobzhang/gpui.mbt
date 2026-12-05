///|
#derive(FromJson)
struct ListInsetsCase {
  id : String
  op : String
}

///|
fn li_insets_json(insets : @testing_support.ListInsets) -> Json {
  Json::object({
    "x": Json::number(insets.origin_x),
    "width": Json::number(insets.width),
    "height": Json::number(insets.height),
  })
}

///|
fn run_list_insets(rows : Array[Json]) -> Unit {
  let results : Map[String, Json] = Map([])
  for row in rows {
    let c : ListInsetsCase = try! @json.from_json(row)
    guard !results.contains(c.id) else { abort("duplicate case id: \{c.id}") }
    if c.op == "horizontal_padding" {
      let insets = @testing_support.list_insets(
        100.0, 0.0, 10.0, 30.0, 0.0, 2.0,
      )
      let (total, maximum) = @testing_support.list_scroll_extent(
        10,
        insets.height,
        100.0,
      )
      results[c.id] = Json::object({
        "insets": li_insets_json(insets),
        "total": Json::number(total),
        "maximum": Json::number(maximum),
      })
    } else if c.op == "inferred_width" {
      let insets = @testing_support.list_insets(90.0, 0.0, 10.0, 30.0, 0.0, 1.0)
      results[c.id] = Json::object({
        "x": Json::number(insets.origin_x),
        "width": Json::number(insets.width),
        "list_width": Json::number(90.0),
      })
    } else if c.op == "autoscroll_padding" {
      let (item, offset) = @testing_support.autoscroll_target(2, 30.0, 30.0)
      results[c.id] = Json::object({
        "item": Json::number(item.to_double()),
        "offset": Json::number(offset),
      })
    } else if c.op == "padding_change" {
      let first = @testing_support.list_insets(100.0, 0.0, 10.0, 30.0, 0.0, 2.0)
      let (_, first_max) = @testing_support.list_scroll_extent(
        10,
        first.height,
        100.0,
      )
      let second = @testing_support.list_insets(
        100.0, 0.0, 10.0, 10.0, 0.0, 2.0,
      )
      let (_, second_max) = @testing_support.list_scroll_extent(
        10,
        second.height,
        100.0,
      )
      results[c.id] = Json::object({
        "first": Json::number(first_max),
        "second": Json::number(second_max),
        "height_first": Json::number(first.height),
        "height_second": Json::number(second.height),
      })
    } else if c.op == "border_padding" {
      let insets = @testing_support.list_insets(100.0, 4.0, 6.0, 22.0, 8.0, 2.0)
      let (_, maximum) = @testing_support.list_scroll_extent(
        10,
        insets.height,
        100.0,
      )
      results[c.id] = Json::object({
        "insets": li_insets_json(insets),
        "maximum": Json::number(maximum),
      })
    } else if c.op == "reset_before_scroll" {
      let model = @testing_support.ListEventModel::new()
      model.draw()
      model.scroll_to(0.0)
      model.reset()
      let applied = model.scroll_event(-500.0, false)
      results[c.id] = Json::object({
        "applied": Json::boolean(applied),
        "offset": Json::number(model.offset()),
      })
    } else if c.op == "child_stops_scroll" {
      let model = @testing_support.ListEventModel::new()
      model.draw()
      let applied = model.scroll_event(-30.0, true)
      results[c.id] = Json::object({
        "applied": Json::boolean(applied),
        "offset": Json::number(model.offset()),
      })
    } else {
      abort("unknown list insets scenario in \{c.id}")
    }
  }
  println(Json::object(results).stringify())
}
