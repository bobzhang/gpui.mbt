///|
#derive(FromJson)
struct BindingSpec {
  keystrokes : String
  action : String
  context : String?
  meta : Int32?
}

///|
#derive(FromJson)
struct QuerySpec {
  op : String?
  action : String?
  input : String?
  contexts : Array[String]?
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
        Ok(binding) => {
          let binding = match spec.meta {
            Some(meta) => binding.with_meta(meta)
            None => binding
          }
          keymap.add_bindings([binding])
        }
        Err(_) => abort("invalid binding in \{c.id}")
      }
    }
    let query_results : Array[Json] = []
    for query in c.queries {
      if query.op == Some("possible_next") {
        let input_text = match query.input {
          Some(input) => input
          None => abort("possible-next query without an input")
        }
        let input = match @keymap.Keystroke::parse_sequence(input_text) {
          Ok(input) => input
          Err(_) => abort("invalid keystrokes in \{c.id}")
        }
        let contexts : Array[@keymap.KeyContext] = []
        for text in query.contexts.unwrap_or([]) {
          match @keymap.KeyContext::parse(text) {
            Ok(context) => contexts.push(context)
            Err(_) => abort("invalid context in \{c.id}")
          }
        }
        let bindings = keymap
          .possible_next_bindings_for_input(input, contexts)
          .map(fn(binding) {
            Json::array([
              Json::string(binding.keystrokes_text()),
              Json::string(binding.action),
            ])
          })
        query_results.push(Json::object({ "bindings": Json::array(bindings) }))
        continue
      }
      if query.op == Some("action") {
        let action = match query.action {
          Some(action) => action
          None => abort("action query without an action")
        }
        let texts = keymap
          .bindings_for_action(action)
          .map(fn(binding) { Json::string(binding.keystrokes_text()) })
        query_results.push(Json::object({ "keystrokes": Json::array(texts) }))
        continue
      }
      let input_text = match query.input {
        Some(input) => input
        None => abort("resolve query without an input")
      }
      let input = match @keymap.Keystroke::parse_sequence(input_text) {
        Ok(input) => input
        Err(_) => abort("invalid keystrokes in \{c.id}")
      }
      let contexts : Array[@keymap.KeyContext] = []
      for text in query.contexts.unwrap_or([]) {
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
