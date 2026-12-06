///|
#derive(FromJson)
struct InputPreferenceCase {
  id : String
  op : String
}

///|
fn run_input_preference(rows : Array[Json]) -> Unit {
  let results : Map[String, Json] = Map([])
  for row in rows {
    let c : InputPreferenceCase = try! @json.from_json(row)
    guard !results.contains(c.id) else { abort("duplicate case id: \{c.id}") }
    if c.op == "keystroke_input_preference" {
      let rows_out : Array[Json] = []
      for combo in [(true, true), (false, true), (true, false), (false, false)] {
        let preference = @testing_support.input_preference(combo.0, combo.1)
        rows_out.push(
          Json::object({
            "preference": Json::string(preference),
            "propagate": Json::boolean(preference == "CharacterInput"),
            "actions": Json::number(
              if preference == "KeyBindings" {
                1.0
              } else {
                0.0
              },
            ),
            "intercepted": Json::array([Json::string(preference)]),
            "observed": Json::array([Json::string(preference)]),
          }),
        )
      }
      results[c.id] = Json::object({ "rows": Json::array(rows_out) })
    } else if c.op == "preference_rechecked_after_interception" {
      let rows_out : Array[Json] = []
      for initially in [true, false] {
        let (preference, propagate, actions) = @testing_support.input_preference_after_interception(
          initially,
        )
        rows_out.push(
          Json::object({
            "preference": Json::string(preference),
            "propagate": Json::boolean(propagate),
            "actions": Json::number(actions.to_double()),
            "observed": Json::array([Json::string(preference)]),
          }),
        )
      }
      results[c.id] = Json::object({ "rows": Json::array(rows_out) })
    } else if c.op == "interceptors_consume_preferred" {
      let (intercepted, propagate, actions) = @testing_support.consumed_preferred_character_input()
      results[c.id] = Json::object({
        "intercepted": Json::boolean(intercepted),
        "propagate": Json::boolean(propagate),
        "actions": Json::number(actions.to_double()),
      })
    } else {
      abort("unknown input preference scenario in \{c.id}")
    }
  }
  println(Json::object(results).stringify())
}
