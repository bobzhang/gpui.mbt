///|
#derive(FromJson)
struct A11yCase {
  id : String
  op : String
}

///|
fn a11y_node_output(node : @accessibility.SemanticNode) -> Json {
  let fields : Map[String, Json] = Map([])
  match node.author_id() {
    Some(value) => fields["author_id"] = Json::string(value)
    None => ()
  }
  match node.aria_label() {
    Some(value) => fields["label"] = Json::string(value)
    None => ()
  }
  match node.aria_value() {
    Some(value) => fields["value"] = Json::string(value)
    None => ()
  }
  match node.placeholder() {
    Some(value) => fields["placeholder"] = Json::string(value)
    None => ()
  }
  match node.numeric_value() {
    Some(value) => fields["numeric_value"] = Json::number(value)
    None => ()
  }
  match node.min_numeric_value() {
    Some(value) => fields["min_numeric_value"] = Json::number(value)
    None => ()
  }
  match node.max_numeric_value() {
    Some(value) => fields["max_numeric_value"] = Json::number(value)
    None => ()
  }
  match node.numeric_value_step() {
    Some(value) => fields["numeric_value_step"] = Json::number(value)
    None => ()
  }
  Json::object(fields)
}

///|
fn run_elements_a11y(rows : Array[Json]) -> Unit {
  let results : Map[String, Json] = Map([])
  for row in rows {
    let c : A11yCase = try! @json.from_json(row)
    guard !results.contains(c.id) else { abort("duplicate case id: \{c.id}") }
    let bounds = match @primitives.Rect::new(0.0, 0.0, 80.0, 28.0) {
      Ok(rect) => rect
      Err(_) => abort("invalid bounds")
    }
    let mut spec = @accessibility.NodeSpec::new(
      1UL,
      None,
      @accessibility.AccessibilityRole::Slider,
      "",
      bounds,
    )
    if c.op == "author_id" {
      spec = spec.with_author_id("settings.buffer-font-size")
    } else if c.op == "string_and_numeric" {
      spec = spec
        .with_author_id("settings.buffer-font-size")
        .with_aria_label("Buffer Font Size")
        .with_aria_value("15")
        .with_placeholder("Search")
        .with_numeric_value(15.0, 6.0, 72.0, 1.0)
    } else {
      abort("unknown accessibility scenario in \{c.id}")
    }
    let model = match @accessibility.AccessibilityModel::new() {
      Ok(model) => model
      Err(_) => abort("accessibility model creation failed")
    }
    let snapshot = match model.publish([spec]) {
      Ok(snapshot) => snapshot
      Err(_) => abort("accessibility publish failed")
    }
    let nodes = snapshot.nodes()
    guard nodes.length() == 1 else { abort("unexpected node count") }
    results[c.id] = a11y_node_output(nodes[0])
  }
  println(Json::object(results).stringify())
}
