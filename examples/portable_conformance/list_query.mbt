///|
#derive(FromJson)
struct ListQueryCase {
  id : String
  op : String
}

///|
fn lq_bool(value : Bool?) -> Json {
  match value {
    Some(inner) => Json::boolean(inner)
    None => Json::null()
  }
}

///|
fn run_list_query(rows : Array[Json]) -> Unit {
  let results : Map[String, Json] = Map([])
  for row in rows {
    let c : ListQueryCase = try! @json.from_json(row)
    guard !results.contains(c.id) else { abort("duplicate case id: \{c.id}") }
    if c.op == "before_layout" {
      let model = @testing_support.ListQueryModel::new(5, 20.0)
      results[c.id] = Json::object({
        "above": lq_bool(model.item_is_above(0)),
        "below": lq_bool(model.item_is_below(0)),
      })
    } else if c.op == "before_logical_scroll_top" {
      let model = @testing_support.ListQueryModel::new(5, 20.0)
      model.scroll_to(2, 0.0)
      model.draw(20.0)
      results[c.id] = Json::object({
        "above": lq_bool(model.item_is_above(1)),
        "below": lq_bool(model.item_is_below(1)),
      })
    } else if c.op == "inside_viewport" {
      let model = @testing_support.ListQueryModel::new(5, 20.0)
      model.scroll_to(2, 0.0)
      model.draw(20.0)
      results[c.id] = Json::object({
        "above": lq_bool(model.item_is_above(2)),
        "below": lq_bool(model.item_is_below(2)),
      })
    } else if c.op == "above_viewport" {
      let model = @testing_support.ListQueryModel::new(5, 20.0)
      model.scroll_to(2, 20.0)
      model.draw(20.0)
      results[c.id] = Json::object({
        "above": lq_bool(model.item_is_above(2)),
        "below": lq_bool(model.item_is_below(2)),
      })
    } else if c.op == "below_viewport" {
      let model = @testing_support.ListQueryModel::new(5, 20.0)
      model.scroll_to(2, 0.0)
      model.draw(20.0)
      results[c.id] = Json::object({
        "above": lq_bool(model.item_is_above(3)),
        "below": lq_bool(model.item_is_below(3)),
      })
    } else if c.op == "zero_height" {
      let model = @testing_support.ListQueryModel::new(5, 20.0)
      model.scroll_to(2, 0.0)
      model.draw(20.0)
      let first : Array[Json] = [
        lq_bool(model.item_is_above(3)),
        lq_bool(model.item_is_below(3)),
      ]
      model.draw(0.0)
      let second : Array[Json] = [
        lq_bool(model.item_is_above(1)),
        lq_bool(model.item_is_below(1)),
        lq_bool(model.item_is_above(3)),
        lq_bool(model.item_is_below(3)),
      ]
      results[c.id] = Json::object({
        "before": Json::array(first),
        "after": Json::array(second),
      })
    } else if c.op == "scroll_to_end" {
      let model = @testing_support.ListQueryModel::new(5, 20.0)
      model.draw(20.0)
      model.scroll_to_end()
      results[c.id] = Json::object({
        "top_item": Json::number(model.logical_item().to_double()),
        "item_count": Json::number(model.item_count().to_double()),
        "above": lq_bool(model.item_is_above(0)),
        "below": lq_bool(model.item_is_below(0)),
      })
    } else {
      abort("unknown list query scenario in \{c.id}")
    }
  }
  println(Json::object(results).stringify())
}
