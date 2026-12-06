///|
#derive(FromJson)
struct CoreSemanticsCase {
  id : String
  op : String
}

///|
fn run_core_semantics(rows : Array[Json]) -> Unit {
  let results : Map[String, Json] = Map([])
  for row in rows {
    let c : CoreSemanticsCase = try! @json.from_json(row)
    guard !results.contains(c.id) else { abort("duplicate case id: \{c.id}") }
    if c.op == "timeout_outcomes" {
      let (ready, timer, advanced) = @testing_support.timeout_outcomes()
      results[c.id] = Json::object({
        "ready_ok": Json::boolean(ready),
        "timer_err": Json::boolean(timer),
        "advanced_err": Json::boolean(advanced),
      })
    } else if c.op == "path_endpoints" {
      let (nonempty, balanced) = @testing_support.path_endpoints_balanced()
      results[c.id] = Json::object({
        "curves_nonempty": Json::boolean(nonempty),
        "balanced": Json::boolean(balanced),
      })
    } else if c.op == "text_measurement" {
      let (probe, width, probe_lines, wide_shorter, final_wide, reuse, changed) = @testing_support.text_measurement_checks()
      results[c.id] = Json::object({
        "probe_matches_fresh": Json::boolean(probe),
        "unconstrained_wider": Json::boolean(width),
        "probe_keeeps_paint_lines": Json::boolean(probe_lines),
        "wide_shorter": Json::boolean(wide_shorter),
        "final_takes_wide": Json::boolean(final_wide),
        "reuse_same": Json::boolean(reuse),
        "reuse_changed": Json::boolean(changed),
      })
    } else if c.op == "text_child_types" {
      let (static_str, owned, cow, shared) = @testing_support.text_child_types_compile()
      results[c.id] = Json::object({
        "static_str": Json::boolean(static_str),
        "owned_string": Json::boolean(owned),
        "cow": Json::boolean(cow),
        "shared": Json::boolean(shared),
      })
    } else if c.op == "text_macro_id" {
      let (stable, unstable) = @testing_support.text_macro_stability()
      results[c.id] = Json::object({
        "stable_equal": Json::boolean(stable),
        "unstable_unequal": Json::boolean(unstable),
      })
    } else if c.op == "actions_definition" {
      let (first, second, compiles) = @testing_support.actions_definition_groups()
      results[c.id] = Json::object({
        "first": Json::number(first.to_double()),
        "second": Json::number(second.to_double()),
        "compiles": Json::boolean(compiles),
      })
    } else {
      abort("unknown core semantics scenario in \{c.id}")
    }
  }
  println(Json::object(results).stringify())
}
