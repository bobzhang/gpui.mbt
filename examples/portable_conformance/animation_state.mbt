///|
#derive(FromJson)
struct AnimationStateCase {
  id : String
  op : String
}

///|
fn as_number_json(values : Array[Double]) -> Json {
  Json::array(values.map(fn(value) { Json::number(value) }))
}

///|
fn run_animation_state(rows : Array[Json]) -> Unit {
  let results : Map[String, Json] = Map([])
  for row in rows {
    let c : AnimationStateCase = try! @json.from_json(row)
    guard !results.contains(c.id) else { abort("duplicate case id: \{c.id}") }
    if c.op == "animation_parent" {
      let (chain, parent) = @testing_support.animation_parent_chain()
      results[c.id] = Json::object({
        "chain": Json::string(chain),
        "parent": Json::boolean(parent),
      })
    } else if c.op == "spring_animation_parent" {
      let (chain, parent) = @testing_support.spring_animation_parent_chain()
      results[c.id] = Json::object({
        "chain": Json::string(chain),
        "parent": Json::boolean(parent),
      })
    } else if c.op == "capped_animation_hands_off" {
      results[c.id] = Json::object({
        "deltas": as_number_json(
          @testing_support.capped_animation_handoff_deltas(),
        ),
      })
    } else if c.op == "sooner_cap_replaces" {
      results[c.id] = Json::object({
        "deltas": as_number_json(
          @testing_support.sooner_cap_replacement_deltas(),
        ),
      })
    } else if c.op == "synced_steps_render_once" {
      results[c.id] = Json::object({
        "deltas": as_number_json(@testing_support.synced_step_deltas()),
      })
    } else if c.op == "sooner_step_replaces" {
      results[c.id] = Json::object({
        "deltas": as_number_json(
          @testing_support.sooner_step_replacement_deltas(),
        ),
      })
    } else {
      abort("unknown animation state scenario in \{c.id}")
    }
  }
  println(Json::object(results).stringify())
}
