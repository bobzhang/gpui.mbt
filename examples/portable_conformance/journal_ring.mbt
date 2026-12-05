///|
#derive(FromJson)
struct JournalRingCase {
  id : String
  op : String
}

///|
fn jr_numbers(values : Array[UInt64]) -> Json {
  Json::array(values.map(fn(value) { Json::number(value.to_double()) }))
}

///|
fn run_journal_ring(rows : Array[Json]) -> Unit {
  let results : Map[String, Json] = Map([])
  for row in rows {
    let c : JournalRingCase = try! @json.from_json(row)
    guard !results.contains(c.id) else { abort("duplicate case id: \{c.id}") }
    if c.op == "collect_unseen" {
      let ring = @diagnostics.JournalRing::new(32, 4)
      let _ = ring.pending_capacity()
      for _ in 0..<19 {
        ignore(ring.publish_one())
      }
      let cursor = Ref(0UL)
      let first = ring.collect(cursor)
      let second = ring.collect(cursor)
      results[c.id] = Json::object({
        "first": jr_numbers(first.entries()),
        "second_empty": Json::boolean(second.entries().length() == 0),
        "lost": Json::number(first.lost().to_double()),
      })
    } else if c.op == "concurrent_sequence" {
      let entry_count = 20000
      let ring = @diagnostics.JournalRing::new(8, 4)
      let cursor = Ref(0UL)
      let observed : Array[UInt64] = []
      for sequence in 0..<entry_count {
        ignore(ring.publish_one())
        if sequence % 3 == 0 {
          for entry in ring.collect(cursor).entries() {
            observed.push(entry)
          }
        }
      }
      for entry in ring.collect(cursor).entries() {
        observed.push(entry)
      }
      let mut complete = observed.length() == entry_count
      let mut index = 0
      while index < observed.length() {
        if observed[index] != index.to_uint64() {
          complete = false
        }
        index += 1
      }
      results[c.id] = Json::object({
        "count": Json::number(observed.length().to_double()),
        "complete": Json::boolean(complete),
        "lost": Json::number(ring.lost_total().to_double()),
      })
    } else if c.op == "reference_model" {
      let mut all_match = true
      let mut operations_total = 0
      for capacity in 1..<=8 {
        let ring = @diagnostics.JournalRing::new(capacity, 3)
        let reference = @diagnostics.JournalRingReference::new(capacity)
        let cursors : Array[Ref[UInt64]] = [Ref(0UL)]
        let reference_cursors : Array[Ref[UInt64]] = [Ref(0UL)]
        let state = Ref(7UL)
        for operation_index in 0..<128 {
          let next = state.val * 6364136223846793005UL + 1442695040888963407UL
          state.val = next
          let choice = (next >> 33).to_int() % 10
          operations_total += 1
          if choice < 5 {
            ignore(ring.publish_one())
            reference.publish_one()
          } else if choice < 8 {
            let index = (next >> 40).to_int() % cursors.length()
            let actual = ring.collect(cursors[index])
            let expected = reference.collect(reference_cursors[index])
            if actual.entries() != expected.entries() ||
              actual.lost() != expected.lost() {
              all_match = false
            }
          } else if choice < 9 && cursors.length() < 4 {
            cursors.push(Ref(0UL))
            reference_cursors.push(Ref(0UL))
          } else {
            // Pin and unpin operations are no-ops in this model, which has no
            // slot read guards.
            ignore(operation_index)
          }
        }
      }
      results[c.id] = Json::object({
        "all_match": Json::boolean(all_match),
        "operations": Json::number(operations_total.to_double()),
        "max_collectors": Json::number(4),
      })
    } else {
      abort("unknown journal ring scenario in \{c.id}")
    }
  }
  println(Json::object(results).stringify())
}
