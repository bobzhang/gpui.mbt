///|
#derive(FromJson)
struct BoundsTreeCase {
  id : String
  op : String
}

///|
priv struct ProbeRng {
  state : Ref[UInt64]
}

///|
fn probe_rng(seed : UInt64) -> ProbeRng {
  { state: Ref(seed), }
}

///|
fn probe_next_u64(rng : ProbeRng) -> UInt64 {
  rng.state.val = rng.state.val + 0x9E3779B97F4A7C15UL
  let mut z = rng.state.val
  z = (z ^ (z >> 30)) * 0xBF58476D1CE4E5B9UL
  z = (z ^ (z >> 27)) * 0x94D049BB133111EBUL
  z ^ (z >> 31)
}

///|
fn probe_unit(rng : ProbeRng) -> Double {
  let value = probe_next_u64(rng) >> 11
  value.to_double() * (1.0 / 9007199254740992.0)
}

///|
fn probe_float(rng : ProbeRng, min : Double, max : Double) -> Double {
  min + probe_unit(rng) * (max - min)
}

///|
fn probe_int(rng : ProbeRng, limit : Int32) -> Int32 {
  (probe_next_u64(rng) % limit.to_uint64()).to_int()
}

///|
fn probe_ratio(rng : ProbeRng, numerator : Int32, denominator : Int32) -> Bool {
  probe_int(rng, denominator) < numerator
}

///|
fn probe_log_uniform(rng : ProbeRng, min : Double, max : Double) -> Double {
  let ln_min = @math.log10(min) * 2.302585092994046
  let ln_max = @math.log10(max) * 2.302585092994046
  @math.exp(ln_min + probe_unit(rng) * (ln_max - ln_min))
}

///|
fn tree_bounds(
  x : Double,
  y : Double,
  width : Double,
  height : Double,
) -> @scene.TreeBounds {
  @scene.TreeBounds::new(x, y, width, height)
}

///|
fn kinds_all() -> Array[@scene.BoundsTreeKind] {
  [
    Shadow,
    Quad,
    Path,
    Underline,
    MonochromeSprite,
    SubpixelSprite,
    PolychromeSprite,
    Surface,
    NativeView,
  ]
}

///|
fn kinds_for_mode(
  rng : ProbeRng,
  mode : Int32,
) -> (@scene.BoundsTreeKind, @scene.BoundsTreeKind) {
  if mode == 0 {
    (Quad, Quad)
  } else if mode == 1 {
    (MonochromeSprite, Underline)
  } else if mode == 2 {
    (Quad, Shadow)
  } else {
    let options = kinds_all()
    (options[probe_int(rng, 9)], options[probe_int(rng, 9)])
  }
}

///|
fn kind_rank(kind : @scene.BoundsTreeKind) -> Int32 {
  match kind {
    Shadow => 0
    Quad => 1
    Path => 2
    Underline => 3
    MonochromeSprite => 4
    SubpixelSprite => 5
    PolychromeSprite => 6
    Surface => 7
    NativeView => 8
  }
}

///|
fn expected_ordering(
  inserted : Array[(@scene.TreeBounds, Int32, Int32)],
  bounds : @scene.TreeBounds,
  max_shared_rank : Int32,
) -> Int32 {
  let mut best : (Int32, Int32)? = None
  for item in inserted {
    if item.0.intersects(bounds) {
      let candidate = (item.1, item.2)
      best = Some(
        match best {
          Some(current) =>
            if candidate.0 > current.0 ||
              (candidate.0 == current.0 && candidate.1 > current.1) {
              candidate
            } else {
              current
            }
          None => candidate
        },
      )
    }
  }
  match best {
    None => 1
    Some((ordering, rank)) =>
      if rank <= max_shared_rank {
        ordering
      } else {
        ordering + 1
      }
  }
}

///|
/// Insert every item and verify each returned ordering against brute force.
fn check_scenario(
  items : Array[
    (@scene.TreeBounds, @scene.BoundsTreeKind, @scene.BoundsTreeKind),
  ],
) -> Bool {
  let store = @scene.TreeBoundsStore::new()
  let inserted : Array[(@scene.TreeBounds, Int32, Int32)] = []
  for item in items {
    let expected = expected_ordering(inserted, item.0, kind_rank(item.2))
    let actual = store.insert(item.0, item.1, item.2)
    if actual != expected {
      return false
    }
    inserted.push((item.0, actual, kind_rank(item.1)))
  }
  true
}

///|
fn with_kinds(
  items : Array[@scene.TreeBounds],
  mode : Int32,
  rng : ProbeRng,
) -> Array[(@scene.TreeBounds, @scene.BoundsTreeKind, @scene.BoundsTreeKind)] {
  let result : Array[
    (@scene.TreeBounds, @scene.BoundsTreeKind, @scene.BoundsTreeKind),
  ] = []
  for item in items {
    let (kind, shared) = kinds_for_mode(rng, mode)
    result.push((item, kind, shared))
  }
  result
}

///|
fn scenario_all_modes(items : Array[@scene.TreeBounds], seed : UInt64) -> Bool {
  for mode in 0..<4 {
    let rng = probe_rng(seed)
    if !check_scenario(with_kinds(items, mode, rng)) {
      return false
    }
  }
  true
}

///|
fn scenario_overlap(rng : ProbeRng) -> Array[@scene.TreeBounds] {
  let items : Array[@scene.TreeBounds] = []
  for _ in 0..<2500 {
    items.push(
      tree_bounds(
        probe_float(rng, 0.0, 200.0),
        probe_float(rng, 0.0, 200.0),
        probe_float(rng, 10.0, 100.0),
        probe_float(rng, 10.0, 100.0),
      ),
    )
  }
  items
}

///|
fn scenario_nested_shrinking() -> Array[@scene.TreeBounds] {
  let items : Array[@scene.TreeBounds] = []
  for index in 0..<2500 {
    let inset = index.to_double() * 0.2
    items.push(
      tree_bounds(inset, inset, 1200.0 - inset * 2.0, 1000.0 - inset * 2.0),
    )
  }
  items
}

///|
fn scenario_nested_growing() -> Array[@scene.TreeBounds] {
  let items = scenario_nested_shrinking()
  let reversed : Array[@scene.TreeBounds] = []
  let mut index = items.length() - 1
  while index >= 0 {
    reversed.push(items[index])
    index = index - 1
  }
  reversed
}

///|
fn scenario_clusters(rng : ProbeRng) -> Array[@scene.TreeBounds] {
  let centers : Array[(Double, Double)] = []
  for _ in 0..<24 {
    centers.push((probe_float(rng, 0.0, 4000.0), probe_float(rng, 0.0, 3000.0)))
  }
  let items : Array[@scene.TreeBounds] = []
  for _ in 0..<2500 {
    let center = centers[probe_int(rng, 24)]
    items.push(
      tree_bounds(
        center.0 + probe_float(rng, -60.0, 60.0),
        center.1 + probe_float(rng, -60.0, 60.0),
        probe_float(rng, 1.0, 40.0),
        probe_float(rng, 1.0, 40.0),
      ),
    )
  }
  items
}

///|
fn scenario_grid(rng : ProbeRng) -> Array[@scene.TreeBounds] {
  let items : Array[@scene.TreeBounds] = []
  for index in 0..<2500 {
    let column = (index % 50).to_double()
    let row = (index / 50).to_double()
    if probe_ratio(rng, 1, 10) {
      items.push(
        tree_bounds(
          column * 20.0 - 5.0,
          row * 20.0 - 5.0,
          probe_float(rng, 20.0, 90.0),
          probe_float(rng, 20.0, 90.0),
        ),
      )
    } else {
      items.push(tree_bounds(column * 20.0, row * 20.0, 20.0, 20.0))
    }
  }
  items
}

///|
fn scenario_stripes(rng : ProbeRng) -> Array[@scene.TreeBounds] {
  let items : Array[@scene.TreeBounds] = []
  for index in 0..<2500 {
    let offset = (index % 200).to_double() * 18.0
    if index % 2 == 0 {
      items.push(tree_bounds(0.0, offset, 3600.0, probe_float(rng, 4.0, 24.0)))
    } else {
      items.push(tree_bounds(offset, 0.0, probe_float(rng, 4.0, 24.0), 3600.0))
    }
  }
  items
}

///|
fn scenario_overlay(rng : ProbeRng) -> Array[@scene.TreeBounds] {
  let items : Array[@scene.TreeBounds] = []
  for index in 0..<2500 {
    if index % 250 == 249 {
      items.push(
        tree_bounds(
          probe_float(rng, -50.0, 50.0),
          probe_float(rng, -50.0, 50.0),
          probe_float(rng, 800.0, 1200.0),
          probe_float(rng, 600.0, 900.0),
        ),
      )
    } else {
      items.push(
        tree_bounds(
          probe_float(rng, 0.0, 1000.0),
          probe_float(rng, 0.0, 800.0),
          probe_float(rng, 2.0, 60.0),
          probe_float(rng, 2.0, 20.0),
        ),
      )
    }
  }
  items
}

///|
fn scenario_random(rng : ProbeRng) -> Array[@scene.TreeBounds] {
  let items : Array[@scene.TreeBounds] = []
  for _ in 0..<2500 {
    items.push(
      tree_bounds(
        probe_float(rng, -500.0, 3000.0),
        probe_float(rng, -500.0, 2000.0),
        probe_log_uniform(rng, 0.5, 2000.0),
        probe_log_uniform(rng, 0.5, 2000.0),
      ),
    )
  }
  items
}

///|
fn run_bounds_tree(rows : Array[@json.Json]) -> Unit {
  let results : Map[String, Json] = Map([])
  for row in rows {
    let c : BoundsTreeCase = try! @json.from_json(row)
    guard !results.contains(c.id) else { abort("duplicate case id: \{c.id}") }
    if c.op == "insert_orderings" {
      let store = @scene.TreeBoundsStore::new()
      let orderings = [
        store.insert(tree_bounds(0.0, 0.0, 10.0, 10.0), Quad, Shadow),
        store.insert(tree_bounds(5.0, 5.0, 10.0, 10.0), Quad, Shadow),
        store.insert(tree_bounds(10.0, 10.0, 10.0, 10.0), Quad, Shadow),
        store.insert(tree_bounds(20.0, 20.0, 10.0, 10.0), Quad, Shadow),
        store.insert(tree_bounds(40.0, 40.0, 10.0, 10.0), Quad, Shadow),
        store.insert(tree_bounds(25.0, 25.0, 10.0, 10.0), Quad, Shadow),
      ]
      results[c.id] = Json::object({
        "orderings": Json::array(
          orderings.map(fn(value) { Json::number(value.to_double()) }),
        ),
      })
    } else if c.op == "random_iterations" {
      let mut all = true
      for seed in 1..<=1000 {
        let rng = probe_rng(seed.to_uint64())
        let store = @scene.TreeBoundsStore::new()
        let inserted : Array[(@scene.TreeBounds, Int32, Int32)] = []
        let count = 1 + probe_int(rng, 100)
        for _ in 0..<count {
          let bounds = tree_bounds(
            probe_float(rng, -100.0, 100.0),
            probe_float(rng, -100.0, 100.0),
            probe_float(rng, 0.0, 50.0),
            probe_float(rng, 0.0, 50.0),
          )
          let kinds = kinds_all()
          let kind = kinds[probe_int(rng, 9)]
          let shared = kinds[probe_int(rng, 9)]
          let expected = expected_ordering(inserted, bounds, kind_rank(shared))
          let actual = store.insert(bounds, kind, shared)
          if actual != expected {
            all = false
          }
          inserted.push((bounds, actual, kind_rank(kind)))
        }
      }
      results[c.id] = Json::object({ "all": Json::boolean(all) })
    } else if c.op == "oracle_overlap" {
      results[c.id] = Json::object({
        "all": Json::boolean(
          scenario_all_modes(scenario_overlap(probe_rng(1)), 1),
        ),
      })
    } else if c.op == "oracle_nested_shrinking" {
      results[c.id] = Json::object({
        "all": Json::boolean(scenario_all_modes(scenario_nested_shrinking(), 2)),
      })
    } else if c.op == "oracle_nested_growing" {
      results[c.id] = Json::object({
        "all": Json::boolean(scenario_all_modes(scenario_nested_growing(), 3)),
      })
    } else if c.op == "oracle_clusters" {
      results[c.id] = Json::object({
        "all": Json::boolean(
          scenario_all_modes(scenario_clusters(probe_rng(4)), 4),
        ),
      })
    } else if c.op == "oracle_grid" {
      results[c.id] = Json::object({
        "all": Json::boolean(scenario_all_modes(scenario_grid(probe_rng(5)), 5)),
      })
    } else if c.op == "oracle_stripes" {
      results[c.id] = Json::object({
        "all": Json::boolean(
          scenario_all_modes(scenario_stripes(probe_rng(6)), 6),
        ),
      })
    } else if c.op == "oracle_overlay" {
      results[c.id] = Json::object({
        "all": Json::boolean(
          scenario_all_modes(scenario_overlay(probe_rng(7)), 7),
        ),
      })
    } else if c.op == "oracle_random" {
      let mut all = true
      for seed in [8, 9, 10] {
        if !scenario_all_modes(
            scenario_random(probe_rng(seed.to_uint64())),
            seed.to_uint64(),
          ) {
          all = false
        }
      }
      results[c.id] = Json::object({ "all": Json::boolean(all) })
    } else if c.op == "union_corners" {
      let store = @scene.TreeBoundsStore::new()
      let orderings = [
        store.insert(tree_bounds(0.0, 0.0, 0.1, 10.0), Quad, Shadow),
        store.insert(tree_bounds(-1000.0, 0.0, 1.0, 10.0), Path, Shadow),
        store.insert(tree_bounds(0.09999, 0.0, 1.0, 10.0), Quad, Shadow),
      ]
      results[c.id] = Json::object({
        "orderings": Json::array(
          orderings.map(fn(value) { Json::number(value.to_double()) }),
        ),
      })
    } else if c.op == "nested_subsumed" {
      let shrinking = @scene.TreeBoundsStore::new()
      let mut shrinking_ok = true
      for item in scenario_nested_shrinking() {
        if shrinking.insert(item, Quad, Quad) != 1 {
          shrinking_ok = false
        }
      }
      let growing = @scene.TreeBoundsStore::new()
      let mut growing_ok = true
      for item in scenario_nested_growing() {
        if growing.insert(item, Quad, Quad) != 1 {
          growing_ok = false
        }
      }
      let incrementing = @scene.TreeBoundsStore::new()
      let mut incrementing_ok = true
      let mut index = 0
      for item in scenario_nested_growing() {
        index = index + 1
        if incrementing.insert(item, Quad, Shadow) != index {
          incrementing_ok = false
        }
      }
      let disjoint = @scene.TreeBoundsStore::new()
      for index in 0..<2500 {
        ignore(
          disjoint.insert(
            tree_bounds(index.to_double() * 10.0, 0.0, 5.0, 5.0),
            Quad,
            Shadow,
          ),
        )
      }
      results[c.id] = Json::object({
        "shrinking_orderings": Json::boolean(shrinking_ok),
        "shrinking_stored": Json::number(shrinking.stored_count().to_double()),
        "growing_orderings": Json::boolean(growing_ok),
        "growing_stored": Json::number(growing.stored_count().to_double()),
        "incrementing_orderings": Json::boolean(incrementing_ok),
        "incrementing_stored": Json::number(
          incrementing.stored_count().to_double(),
        ),
        "disjoint_stored": Json::number(disjoint.stored_count().to_double()),
      })
    } else if c.op == "touching_edges" {
      let store = @scene.TreeBoundsStore::new()
      let orderings = [
        store.insert(tree_bounds(0.0, 0.0, 10.0, 10.0), Quad, Shadow),
        store.insert(tree_bounds(10.0, 0.0, 10.0, 10.0), Quad, Shadow),
        store.insert(tree_bounds(0.0, 10.0, 10.0, 10.0), Quad, Shadow),
        store.insert(tree_bounds(10.0, 10.0, 10.0, 10.0), Quad, Shadow),
        store.insert(tree_bounds(-10.0, -10.0, 10.0, 10.0), Quad, Shadow),
        store.insert(tree_bounds(9.0, 9.0, 2.0, 2.0), Quad, Shadow),
      ]
      let prefix_ok = orderings == [1, 1, 1, 1, 1, 2]
      let rng = probe_rng(11)
      let items : Array[
        (@scene.TreeBounds, @scene.BoundsTreeKind, @scene.BoundsTreeKind),
      ] = []
      for _ in 0..<2500 {
        let (kind, shared) = kinds_for_mode(rng, 3)
        items.push(
          (
            tree_bounds(
              probe_int(rng, 40).to_double() * 5.0,
              probe_int(rng, 40).to_double() * 5.0,
              probe_int(rng, 6).to_double() * 5.0,
              probe_int(rng, 6).to_double() * 5.0,
            ),
            kind,
            shared,
          ),
        )
      }
      results[c.id] = Json::object({
        "prefix_ok": Json::boolean(prefix_ok),
        "all": Json::boolean(check_scenario(items)),
      })
    } else if c.op == "zero_negative_sizes" {
      let store = @scene.TreeBoundsStore::new()
      let orderings = [
        store.insert(tree_bounds(0.0, 0.0, 100.0, 100.0), Quad, Shadow),
        store.insert(tree_bounds(10.0, 10.0, 0.0, 0.0), Quad, Shadow),
        store.insert(tree_bounds(10.0, 10.0, 0.0, 10.0), Quad, Shadow),
        store.insert(tree_bounds(50.0, 50.0, -10.0, -10.0), Quad, Shadow),
        store.insert(tree_bounds(50.0, 50.0, 10.0, 10.0), Quad, Shadow),
        store.insert(tree_bounds(200.0, 200.0, 0.0, 0.0), Quad, Shadow),
        store.insert(tree_bounds(200.0, 200.0, 0.0, 0.0), Quad, Shadow),
        store.insert(tree_bounds(300.0, 300.0, -10.0, -10.0), Quad, Shadow),
        store.insert(tree_bounds(300.0, 300.0, -10.0, -10.0), Quad, Shadow),
      ]
      let prefix_ok = orderings == [1, 2, 2, 2, 2, 1, 1, 1, 1]
      let mut all = true
      let rng = probe_rng(12)
      for mode in 0..<4 {
        let items : Array[
          (@scene.TreeBounds, @scene.BoundsTreeKind, @scene.BoundsTreeKind),
        ] = []
        for _ in 0..<2500 {
          let (kind, shared) = kinds_for_mode(rng, mode)
          items.push(
            (
              tree_bounds(
                probe_float(rng, -300.0, 300.0),
                probe_float(rng, -300.0, 300.0),
                probe_float(rng, -80.0, 80.0),
                probe_float(rng, -80.0, 80.0),
              ),
              kind,
              shared,
            ),
          )
        }
        if !check_scenario(items) {
          all = false
        }
      }
      results[c.id] = Json::object({
        "prefix_ok": Json::boolean(prefix_ok),
        "all": Json::boolean(all),
      })
    } else if c.op == "negative_coordinates" {
      let rng = probe_rng(13)
      let items : Array[
        (@scene.TreeBounds, @scene.BoundsTreeKind, @scene.BoundsTreeKind),
      ] = []
      for _ in 0..<2500 {
        let (kind, shared) = kinds_for_mode(rng, 3)
        items.push(
          (
            tree_bounds(
              probe_float(rng, -5000.0, -1000.0),
              probe_float(rng, -5000.0, -1000.0),
              probe_log_uniform(rng, 1.0, 1500.0),
              probe_log_uniform(rng, 1.0, 1500.0),
            ),
            kind,
            shared,
          ),
        )
      }
      results[c.id] = Json::object({
        "all": Json::boolean(check_scenario(items)),
      })
    } else if c.op == "clear_reuse" {
      let store = @scene.TreeBoundsStore::new()
      let mut all = true
      for seed in [15, 16, 17] {
        let rng = probe_rng(seed.to_uint64())
        let scenario = scenario_random(rng)
        store.clear()
        if store.stored_count() != 0 {
          all = false
        }
        if !check_scenario(with_kinds(scenario, 3, rng)) {
          all = false
        }
      }
      results[c.id] = Json::object({ "all": Json::boolean(all) })
    } else if c.op == "scaled_edge_values" {
      let edges = [
        -0.0,
        0.0,
        @double.infinity,
        -@double.infinity,
        @double.max_value,
        -@double.max_value,
        @double.not_a_number,
      ]
      let mut all = true
      let rng = probe_rng(20)
      for mode in 0..<4 {
        let items : Array[
          (@scene.TreeBounds, @scene.BoundsTreeKind, @scene.BoundsTreeKind),
        ] = []
        for _ in 0..<2500 {
          let (kind, shared) = kinds_for_mode(rng, mode)
          let pick = fn(min : Double, max : Double) {
            if probe_ratio(rng, 1, 6) {
              edges[probe_int(rng, 7)]
            } else {
              probe_float(rng, min, max)
            }
          }
          let x = pick(-200.0, 200.0)
          let y = pick(-200.0, 200.0)
          let width = pick(-20.0, 100.0)
          let height = pick(-20.0, 100.0)
          items.push((tree_bounds(x, y, width, height), kind, shared))
        }
        if !check_scenario(items) {
          all = false
        }
      }
      results[c.id] = Json::object({ "all": Json::boolean(all) })
    } else {
      abort("unknown bounds tree scenario in \{c.id}")
    }
  }
  println(Json::object(results).stringify())
}
