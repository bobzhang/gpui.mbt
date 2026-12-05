///|
#derive(FromJson)
struct RandomizedTreeCase {
  id : String
  op : String
}

///|
fn rt_is_unique(ids : Array[UInt64]) -> Bool {
  let mut index = 0
  while index < ids.length() {
    let mut other = index + 1
    while other < ids.length() {
      if ids[index] == ids[other] {
        return false
      }
      other += 1
    }
    index += 1
  }
  true
}

///|
fn rt_contains_all(haystack : Array[UInt64], needles : Array[UInt64]) -> Bool {
  for needle in needles {
    if !haystack.contains(needle) {
      return false
    }
  }
  true
}

///|
fn rt_same_ids(left : Array[UInt64], right : Array[UInt64]) -> Bool {
  left.length() == right.length() && rt_contains_all(left, right)
}

///|
fn run_randomized_tree(rows : Array[Json]) -> Unit {
  let results : Map[String, Json] = Map([])
  for row in rows {
    let c : RandomizedTreeCase = try! @json.from_json(row)
    guard !results.contains(c.id) else { abort("duplicate case id: \{c.id}") }
    if c.op == "bounds" {
      let bounds = @testing_support.TreeBounds::new(32, 256)
        .with_topologies([@testing_support.Deep, @testing_support.Narrow])
        .with_entity_density(0.1, 0.5)
        .with_handler_density(0.25)
      let mut in_range = true
      let mut tall = true
      let mut entity_ok = true
      let mut handler_ok = true
      let mut reproducible = true
      let mut both_topologies = true
      let seen_deep = Ref(false)
      let seen_narrow = Ref(false)
      let first = bounds.sample(0)
      let second = bounds.sample(1)
      for seed in 0..<64 {
        let config = bounds.sample(seed.to_uint64())
        let count = config.element_count()
        if count < 32 || count > 256 {
          in_range = false
        }
        if !config.topology().is_tall() {
          tall = false
        }
        if config.entity_density() < 0.1 || config.entity_density() > 0.5 {
          entity_ok = false
        }
        if config.handler_density() != 0.25 {
          handler_ok = false
        }
        let again = bounds.sample(seed.to_uint64())
        if again.element_count() != config.element_count() ||
          again.topology() != config.topology() ||
          again.entity_density() != config.entity_density() {
          reproducible = false
        }
        if config.topology() == @testing_support.Deep {
          seen_deep.val = true
        }
        if config.topology() == @testing_support.Narrow {
          seen_narrow.val = true
        }
      }
      if !seen_deep.val || !seen_narrow.val {
        both_topologies = false
      }
      let seed_diff = first.element_count() != second.element_count() ||
        first.topology() != second.topology()
      results[c.id] = Json::object({
        "in_range": Json::boolean(in_range),
        "tall": Json::boolean(tall),
        "entity_ok": Json::boolean(entity_ok),
        "handler_ok": Json::boolean(handler_ok),
        "reproducible": Json::boolean(reproducible),
        "both_topologies": Json::boolean(both_topologies),
        "seed_diff": Json::boolean(seed_diff),
      })
    } else if c.op == "topologies" {
      let wide = @testing_support.RandomizedTree::new(0, 64)
      let deep = @testing_support.RandomizedTree::new(1, 64)
      let narrow = @testing_support.RandomizedTree::new(3, 64)
      let empty = @testing_support.RandomizedTree::new(2, 0)
      results[c.id] = Json::object({
        "wide_children": Json::number(wide.children_len().to_double()),
        "wide_depth": Json::number(wide.max_depth().to_double()),
        "deep_children": Json::number(deep.children_len().to_double()),
        "deep_depth": Json::number(deep.max_depth().to_double()),
        "narrow_descendants": Json::number(
          narrow.descendant_count().to_double(),
        ),
        "narrow_depth_gt_1": Json::boolean(narrow.max_depth() > 1),
        "empty_descendants": Json::number(empty.descendant_count().to_double()),
        "empty_depth": Json::number(empty.max_depth().to_double()),
      })
    } else if c.op == "ids" {
      let tree = @testing_support.RandomizedTree::new(0, 64)
      let initial = tree.element_ids()
      let initial_unique = rt_is_unique(initial) && initial.length() == 64
      let mutations = [
        @testing_support.Color,
        @testing_support.Opacity,
        @testing_support.Border,
        @testing_support.Bounds,
        @testing_support.Clipping,
        @testing_support.Visibility,
        @testing_support.Text,
      ]
      let mut mutation_stable = true
      for mutation in mutations {
        tree.mutate_random_child(mutation)
        if !rt_same_ids(tree.element_ids(), initial) {
          mutation_stable = false
        }
      }
      tree.reorder_child()
      let reorder_same_set = rt_same_ids(tree.element_ids(), initial)
      tree.insert_child()
      let inserted = tree.element_ids()
      let inserted_ok = inserted.length() == 65 &&
        rt_contains_all(inserted, initial)
      ignore(tree.remove_child())
      let remaining = tree.element_ids()
      let remaining_ok = rt_is_unique(remaining) &&
        rt_contains_all(inserted, remaining)
      results[c.id] = Json::object({
        "initial_unique": Json::boolean(initial_unique),
        "mutation_stable": Json::boolean(mutation_stable),
        "reorder_same_set": Json::boolean(reorder_same_set),
        "inserted_ok": Json::boolean(inserted_ok),
        "remaining_ok": Json::boolean(remaining_ok),
      })
    } else {
      abort("unknown randomized tree scenario in \{c.id}")
    }
  }
  println(Json::object(results).stringify())
}
