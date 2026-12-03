///|
#derive(FromJson)
struct BindingSpec {
  keystrokes : String
  action : String
  context : String?
}

///|
#derive(FromJson)
struct QuerySpec {
  input : String
  contexts : Array[String]
}

///|
#derive(FromJson)
struct KeymapBindingsCase {
  id : String
  bindings : Array[BindingSpec]
  queries : Array[QuerySpec]
}

///|
fn run_keymap_bindings(rows : Array[Json]) -> Unit {
  let results : Map[String, Json] = Map([])
  for row in rows {
    let c : KeymapBindingsCase = try! @json.from_json(row)
    guard !results.contains(c.id) else { abort("duplicate case id: \{c.id}") }
    let keymap = @keymap.Keymap::new()
    for spec in c.bindings {
      match
        @keymap.KeyBinding::new(spec.keystrokes, spec.action, spec.context) {
        Ok(binding) => keymap.add_bindings([binding])
        Err(_) => abort("invalid binding in \{c.id}")
      }
    }
    let query_results : Array[Json] = []
    for query in c.queries {
      let input = match @keymap.Keystroke::parse_sequence(query.input) {
        Ok(input) => input
        Err(_) => abort("invalid keystrokes in \{c.id}")
      }
      let contexts : Array[@keymap.KeyContext] = []
      for text in query.contexts {
        match @keymap.KeyContext::parse(text) {
          Ok(context) => contexts.push(context)
          Err(_) => abort("invalid context in \{c.id}")
        }
      }
      let (matches, pending) = keymap.bindings_for_input(input, contexts)
      query_results.push(
        Json::object({
          "actions": Json::array(matches.map(fn(m) { Json::string(m.action) })),
          "pending": Json::boolean(pending),
        }),
      )
    }
    results[c.id] = Json::array(query_results)
  }
  println(Json::object(results).stringify())
}
