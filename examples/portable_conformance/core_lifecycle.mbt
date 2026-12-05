///|
#derive(FromJson)
struct CoreLifecycleCase {
  id : String
  op : String
}

///|
fn run_core_lifecycle(rows : Array[Json]) -> Unit {
  let results : Map[String, Json] = Map([])
  for row in rows {
    let c : CoreLifecycleCase = try! @json.from_json(row)
    guard !results.contains(c.id) else { abort("duplicate case id: \{c.id}") }
    if c.op == "shape_line_shares_text" {
      let cache = @testing_support.LayoutCacheModel::new()
      let text = @testing_support.shared_text_model(
        7, "let value = compute_something(argument_one, argument_two);",
      )
      let handle = cache.shape(text)
      results[c.id] = Json::object({
        "shared": Json::boolean(cache.current_text_id() == 7),
        "len": Json::number(handle.text_id().to_double()),
      })
      handle.drop_handle()
    } else if c.op == "layouts_outlive_frames" {
      let cache = @testing_support.LayoutCacheModel::new()
      let held_text = @testing_support.shared_text_model(1, "held")
      let dropped_text = @testing_support.shared_text_model(2, "dropped")
      let held = cache.shape(held_text)
      let dropped = cache.shape(dropped_text)
      let dropped_weak = dropped.downgrade()
      dropped.drop_handle()
      for _ in 0..<3 {
        cache.finish_frame()
      }
      results[c.id] = Json::object({
        "held_alive": Json::boolean(held.is_alive()),
        "dropped_upgraded": Json::boolean(dropped_weak.upgrade()),
      })
    } else if c.op == "equal_paths" {
      let a = @testing_support.ElementIdentity::from_len(8, 1UL)
      let b = @testing_support.ElementIdentity::from_len(8, 1UL)
      let different = @testing_support.ElementIdentity::from_len(8, 2UL)
      let shallower = @testing_support.ElementIdentity::from_len(7, 1UL)
      let path : Array[UInt64] = []
      for _ in 0..<8 {
        path.push(1UL)
      }
      results[c.id] = Json::object({
        "equal": Json::boolean(a.equals(b)),
        "hash_equal": Json::boolean(a.hash_value() == b.hash_value()),
        "accesskit_equal": Json::boolean(
          a.accesskit_node_id() == b.accesskit_node_id(),
        ),
        "different": Json::boolean(!a.equals(different)),
        "different_hash": Json::boolean(
          a.hash_value() != different.hash_value(),
        ),
        "shallower": Json::boolean(!a.equals(shallower)),
        "path_matches": Json::boolean(a.path_matches(path)),
        "display_equal": Json::boolean(a.to_display() == b.to_display()),
        "default_empty": Json::boolean(
          @testing_support.ElementIdentity::default_identity().equals(
            @testing_support.ElementIdentity::new([]),
          ),
        ),
      })
    } else {
      abort("unknown core lifecycle scenario in \{c.id}")
    }
  }
  println(Json::object(results).stringify())
}
