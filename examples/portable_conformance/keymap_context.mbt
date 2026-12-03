///|
#derive(FromJson)
struct KeymapCase {
  id : String
  op : String
  expr : String?
  text : String?
  contexts : Array[String]?
  a : String?
  b : String?
}

///|
fn require_string(value : String?, field : String) -> String {
  match value {
    Some(text) => text
    None => abort("missing field: \{field}")
  }
}

///|
fn run_keymap_context(rows : Array[Json]) -> Unit {
  let results : Map[String, Json] = Map([])
  for row in rows {
    let c : KeymapCase = try! @json.from_json(row)
    guard !results.contains(c.id) else { abort("duplicate case id: \{c.id}") }
    let value = match c.op {
      "parse_predicate" =>
        match
          @keymap.KeyBindingContextPredicate::parse(
            require_string(c.expr, "expr"),
          ) {
          Ok(predicate) => Json::string(predicate.display())
          Err(error) => Json::string("error:" + error.message())
        }
      "parse_context" =>
        match @keymap.KeyContext::parse(require_string(c.text, "text")) {
          Ok(context) => Json::string(context.display())
          Err(error) => Json::string("error:" + error.message())
        }
      "eval" => {
        let parsed = @keymap.KeyBindingContextPredicate::parse(
          require_string(c.expr, "expr"),
        )
        let predicate = match parsed {
          Ok(predicate) => predicate
          Err(error) => abort("invalid predicate: " + error.message())
        }
        let contexts = []
        for text in c.contexts.unwrap_or([]) {
          match @keymap.KeyContext::parse(text) {
            Ok(context) => contexts.push(context)
            Err(error) => abort("invalid context: " + error.message())
          }
        }
        Json::boolean(predicate.eval(contexts))
      }
      "superset" => {
        let parsed_left = @keymap.KeyBindingContextPredicate::parse(
          require_string(c.a, "a"),
        )
        let left = match parsed_left {
          Ok(predicate) => predicate
          Err(error) => abort("invalid left predicate: " + error.message())
        }
        let parsed_right = @keymap.KeyBindingContextPredicate::parse(
          require_string(c.b, "b"),
        )
        let right = match parsed_right {
          Ok(predicate) => predicate
          Err(error) => abort("invalid right predicate: " + error.message())
        }
        Json::boolean(left.is_superset(right))
      }
      _ => abort("unknown keymap operation: \{c.op}")
    }
    results[c.id] = value
  }
  println(Json::object(results).stringify())
}
