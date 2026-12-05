///|
#derive(FromJson)
struct ListScrollCase {
  id : String
  op : String
}

///|
fn ls_offset(model : @testing_support.FollowListModel) -> Json {
  Json::array([
    Json::number(model.logical_item().to_double()),
    Json::number(model.offset_in_item()),
  ])
}

///|
fn run_list_scroll(rows : Array[Json]) -> Unit {
  let results : Map[String, Json] = Map([])
  for row in rows {
    let c : ListScrollCase = try! @json.from_json(row)
    guard !results.contains(c.id) else { abort("duplicate case id: \{c.id}") }
    if c.op == "follow_tail_grows" {
      let model = @testing_support.FollowListModel::new(10, 50.0, 200.0)
      model.set_follow_tail()
      model.layout()
      let before = ls_offset(model)
      model.grow_all(80.0)
      model.layout()
      results[c.id] = Json::object({
        "before": before,
        "after": ls_offset(model),
        "following": Json::boolean(model.is_following()),
      })
    } else if c.op == "pause_reengages_at_bottom" {
      let model = @testing_support.FollowListModel::new(10, 50.0, 200.0)
      model.set_follow_tail()
      model.layout()
      model.pause_following_tail()
      let paused = model.is_following()
      model.layout()
      results[c.id] = Json::object({
        "paused": Json::boolean(paused),
        "after": Json::boolean(model.is_following()),
      })
    } else if c.op == "pause_freezes_off_bottom" {
      let model = @testing_support.FollowListModel::new(10, 50.0, 200.0)
      model.set_follow_tail()
      model.layout()
      model.pause_following_tail()
      model.grow_all(80.0)
      model.layout()
      let offset = ls_offset(model)
      let following = model.is_following()
      model.grow_all(50.0)
      model.layout()
      results[c.id] = Json::object({
        "offset": offset,
        "following": Json::boolean(following),
        "restored": Json::boolean(model.is_following()),
      })
    } else if c.op == "disengage_on_user_scroll" {
      let model = @testing_support.FollowListModel::new(10, 50.0, 200.0)
      model.set_follow_tail()
      model.layout()
      model.user_scroll_up(100.0)
      results[c.id] = Json::object({
        "following": Json::boolean(model.is_following()),
      })
    } else if c.op == "disengage_on_scrollbar" {
      let model = @testing_support.FollowListModel::new(10, 50.0, 200.0)
      model.set_follow_tail()
      model.layout()
      model.set_offset_from_scrollbar(-150.0)
      let offset = ls_offset(model)
      let following = model.is_following()
      model.layout()
      results[c.id] = Json::object({
        "offset": offset,
        "following": Json::boolean(following),
        "preserved": ls_offset(model),
      })
    } else if c.op == "set_follow_snaps" {
      let model = @testing_support.FollowListModel::new(10, 50.0, 200.0)
      model.set_offset_from_scrollbar(-150.0)
      model.layout()
      let before = ls_offset(model)
      model.set_follow_tail()
      model.layout()
      results[c.id] = Json::object({
        "before": before,
        "after": ls_offset(model),
        "following": Json::boolean(model.is_following()),
      })
    } else if c.op == "reengages_scrolled_back" {
      let model = @testing_support.FollowListModel::new(10, 50.0, 200.0)
      model.set_follow_tail()
      model.layout()
      model.user_scroll_up(50.0)
      let suspended = model.is_following()
      model.user_scroll_down(10000.0)
      model.layout()
      results[c.id] = Json::object({
        "suspended": Json::boolean(suspended),
        "reengaged": Json::boolean(model.is_following()),
      })
    } else if c.op == "reengagement_not_fooled" {
      let model = @testing_support.FollowListModel::new(20, 50.0, 200.0)
      model.set_follow_tail()
      model.layout()
      model.user_scroll_up(200.0)
      model.remeasure(19, 50.0)
      model.layout()
      results[c.id] = Json::object({
        "following": Json::boolean(model.is_following()),
      })
    } else if c.op == "scrollbar_back_to_bottom" {
      let model = @testing_support.FollowListModel::new(10, 50.0, 200.0)
      model.set_follow_tail()
      model.layout()
      model.set_offset_from_scrollbar(-150.0)
      let middle = model.is_following()
      model.set_offset_from_scrollbar(-300.0)
      model.layout()
      results[c.id] = Json::object({
        "middle": Json::boolean(middle),
        "reengaged": Json::boolean(model.is_following()),
      })
    } else if c.op == "scrollbar_drag_growing" {
      let model = @testing_support.FollowListModel::new(10, 50.0, 200.0)
      model.set_follow_tail()
      model.layout()
      model.scrollbar_drag_started()
      model.splice_add(10, 50.0)
      model.layout()
      model.set_offset_from_scrollbar(-300.0)
      model.scrollbar_drag_ended()
      model.layout_after_drag()
      results[c.id] = Json::object({
        "following": Json::boolean(model.is_following()),
      })
    } else if c.op == "bottom_aligned" {
      let (item, maximum, scrollbar) = @testing_support.bottom_aligned_scroll_offset(
        10, 50.0, 100.0,
      )
      results[c.id] = Json::object({
        "item_ix": Json::number(item.to_double()),
        "equals": Json::boolean(maximum == scrollbar),
      })
    } else if c.op == "scroll_by_distance" {
      let model = @testing_support.FollowListModel::new(5, 20.0, 100.0)
      model.layout()
      model.scroll_by(30.0)
      let positive = ls_offset(model)
      model.scroll_by(-30.0)
      let negative = ls_offset(model)
      model.scroll_by(0.0)
      results[c.id] = Json::object({
        "positive": positive,
        "negative": negative,
        "zero": ls_offset(model),
      })
    } else {
      abort("unknown list scroll scenario in \{c.id}")
    }
  }
  println(Json::object(results).stringify())
}
