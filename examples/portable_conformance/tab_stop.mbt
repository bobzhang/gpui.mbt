///|
#derive(FromJson)
struct TabStopCase {
  id : String
  ops : Array[String]
  anchors : Array[String]
}

///|
fn digit(op : String) -> Int32 {
  match op.code_unit_at(1).to_int() {
    48 => 0
    49 => 1
    50 => 2
    51 => 3
    52 => 4
    53 => 5
    54 => 6
    55 => 7
    56 => 8
    57 => 9
    _ => abort("unsupported index digit in \{op}")
  }
}

///|
struct TabStopTree {
  tree : @element.ElementTree
  labels : Map[UInt64, String]
  label_ids : Map[String, UInt64]
  stops : Int
}

///|
fn TabStopTree::build(ops : Array[String]) -> TabStopTree {
  let bounds = @primitives.Rect::new(0, 0, 1, 1).unwrap()
  let nodes : Array[@element.ElementNode] = []
  let stack : Array[UInt64] = []
  let labels : Map[UInt64, String] = Map([])
  let label_ids : Map[String, UInt64] = Map([])
  let mut next_id : UInt64 = 0
  let mut next_label = 0
  let mut stops = 0
  for op in ops {
    if op == "e" {
      let _ = stack.pop()
    } else if op.has_prefix("b") {
      nodes.push(
        @element.ElementNode::new(
          next_id,
          if stack.length() > 0 {
            Some(stack[stack.length() - 1])
          } else {
            None
          },
          bounds,
        ).with_tab_group_index(Some(digit(op))),
      )
      stack.push(next_id)
      next_id = next_id + 1
    } else {
      let stop = op.has_prefix("s")
      let parent = if stack.length() > 0 {
        Some(stack[stack.length() - 1])
      } else {
        None
      }
      nodes.push(
        @element.ElementNode::new(next_id, parent, bounds)
        .with_focusable(true)
        .with_tab_stop(stop)
        .with_tab_index(digit(op)),
      )
      let label = "n\{next_label}"
      labels[next_id] = label
      label_ids[label] = next_id
      next_label = next_label + 1
      if stop {
        stops = stops + 1
      }
      next_id = next_id + 1
    }
  }
  { tree: @element.ElementTree::new(nodes).unwrap(), labels, label_ids, stops }
}

///|
fn TabStopTree::step(
  self : TabStopTree,
  tree : @element.ElementTree,
) -> String {
  match self.labels.get(tree.focused().unwrap()) {
    Some(label) => label
    None => abort("focused node has no label")
  }
}

///|
fn TabStopTree::sequence(self : TabStopTree, backward : Bool) -> Array[String] {
  let mut current = self.tree
  let order : Array[String] = []
  for _ in 0..<self.stops {
    current = if backward {
      current.focus_prev().unwrap()
    } else {
      current.focus_next().unwrap()
    }
    order.push(self.step(current))
  }
  order
}

///|
fn TabStopTree::overflow(self : TabStopTree, backward : Bool) -> String {
  let mut current = self.tree
  for _ in 0..<self.stops {
    current = if backward {
      current.focus_prev().unwrap()
    } else {
      current.focus_next().unwrap()
    }
  }
  let next = if backward {
    current.focus_prev().unwrap()
  } else {
    current.focus_next().unwrap()
  }
  self.step(next)
}

///|
fn TabStopTree::anchor(self : TabStopTree, key : String) -> String {
  let parts = key.split(":").to_array()
  guard parts.length() == 2 else { abort("invalid anchor key: \{key}") }
  let label = parts[0].to_owned()
  let direction = parts[1].to_owned()
  let id = match self.label_ids.get(label) {
    Some(id) => id
    None => abort("unknown anchor label: \{label}")
  }
  let focused = self.tree.with_focus(id).unwrap()
  let moved = if direction == "next" {
    focused.focus_next().unwrap()
  } else {
    focused.focus_prev().unwrap()
  }
  self.step(moved)
}

///|
fn strings(values : Array[String]) -> Json {
  Json::array(values.map(Json::string))
}

///|
fn run_tab_stop(rows : Array[Json]) -> Unit {
  let results : Map[String, Json] = Map([])
  for row in rows {
    let c : TabStopCase = try! @json.from_json(row)
    guard !results.contains(c.id) else { abort("duplicate case id: \{c.id}") }
    let built = TabStopTree::build(c.ops)
    let anchors : Map[String, Json] = Map([])
    for key in c.anchors {
      anchors[key] = Json::string(built.anchor(key))
    }
    results[c.id] = Json::object({
      "next": strings(built.sequence(false)),
      "prev": strings(built.sequence(true)),
      "overflow_next": Json::string(built.overflow(false)),
      "overflow_prev": Json::string(built.overflow(true)),
      "anchors": Json::object(anchors),
    })
  }
  println(Json::object(results).stringify())
}
