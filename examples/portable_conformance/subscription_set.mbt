///|
#derive(FromJson)
struct SubscriberCase {
  id : String
  op : String
}

///|
fn run_subscription_set(rows : Array[Json]) -> Unit {
  let results : Map[String, Json] = Map([])
  for row in rows {
    let c : SubscriberCase = try! @json.from_json(row)
    guard !results.contains(c.id) else { abort("duplicate case id: \{c.id}") }
    let visited : Array[Int32] = []
    let removed : Array[Int32] = []
    if c.op == "immediate_and_pending" {
      let set = @core.SubscriberSet::new()
      let first = set.insert(1, 10)
      let (second, activate_second) = set.insert_pending(1, 20)
      set.retain(1, fn(callback) {
        visited.push(callback)
        ignore(set.insert(1, 30))
        true
      })
      activate_second()
      for value in set.remove(1) {
        removed.push(value)
      }
      set.unsubscribe(1, first)
      set.unsubscribe(1, second)
      let (pending, _activate) = set.insert_pending(1, 40)
      if set.remove(1).length() != 0 {
        abort("pending subscriber was removed")
      }
      set.unsubscribe(1, pending)
    } else if c.op == "single_immediate_and_pending" {
      let set = @core.SingleSubscriberSet::new()
      let first = set.insert(10)
      let (second, activate_second) = set.insert_pending(20)
      set.retain(fn(callback) {
        visited.push(callback)
        ignore(set.insert(30))
        true
      })
      activate_second()
      for value in set.remove() {
        removed.push(value)
      }
      set.unsubscribe(first)
      set.unsubscribe(second)
      let (pending, _activate) = set.insert_pending(40)
      if set.remove().length() != 0 {
        abort("pending subscriber was removed")
      }
      set.unsubscribe(pending)
    } else if c.op == "activation_after_drop" {
      let set = @core.SubscriberSet::new()
      let (first, activate_first) = set.insert_pending(1, 10)
      let (second, activate_second) = set.insert_pending(1, 20)
      let initial : Array[Int32] = []
      set.retain(1, fn(callback) {
        initial.push(callback)
        true
      })
      if initial.length() != 0 {
        abort("pending subscriber was invoked")
      }
      activate_first()
      let mut second_pending = Some((second, activate_second))
      set.retain(1, fn(callback) {
        visited.push(callback)
        match second_pending {
          Some((subscription, activate)) => {
            set.unsubscribe(1, subscription)
            activate()
            second_pending = None
          }
          None => ()
        }
        true
      })
      for value in set.remove(1) {
        removed.push(value)
      }
      set.unsubscribe(1, first)
    } else if c.op == "single_activation_after_drop" {
      let set = @core.SingleSubscriberSet::new()
      let (first, activate_first) = set.insert_pending(10)
      let (second, activate_second) = set.insert_pending(20)
      let initial : Array[Int32] = []
      set.retain(fn(callback) {
        initial.push(callback)
        true
      })
      if initial.length() != 0 {
        abort("pending subscriber was invoked")
      }
      activate_first()
      let mut second_pending = Some((second, activate_second))
      set.retain(fn(callback) {
        visited.push(callback)
        match second_pending {
          Some((subscription, activate)) => {
            set.unsubscribe(subscription)
            activate()
            second_pending = None
          }
          None => ()
        }
        true
      })
      for value in set.remove() {
        removed.push(value)
      }
      set.unsubscribe(first)
    } else {
      abort("unknown subscription scenario in \{c.id}")
    }
    results[c.id] = Json::object({
      "visited": Json::array(
        visited.map(fn(value) { Json::number(value.to_double()) }),
      ),
      "removed": Json::array(
        removed.map(fn(value) { Json::number(value.to_double()) }),
      ),
    })
  }
  println(Json::object(results).stringify())
}
