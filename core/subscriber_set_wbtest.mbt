///|
test "subscriber set immediate and pending insertions" {
  let subscribers = SubscriberSet::new()
  let first = subscribers.insert(1, 10)
  let (second, activate_second) = subscribers.insert_pending(1, 20)
  let visited : Array[Int32] = []
  subscribers.retain(1, fn(callback) {
    visited.push(callback)
    ignore(subscribers.insert(1, 30))
    true
  })
  assert_eq(visited, [10])
  activate_second()
  let removed = subscribers.remove(1)
  assert_eq(removed, [10, 20, 30])
  subscribers.unsubscribe(1, first)
  subscribers.unsubscribe(1, second)
  let (pending, _activate) = subscribers.insert_pending(1, 40)
  assert_eq(subscribers.remove(1).length(), 0)
  subscribers.unsubscribe(1, pending)
}

///|
test "subscriber set activation after drop during retain" {
  let subscribers = SubscriberSet::new()
  let (first, activate_first) = subscribers.insert_pending(1, 10)
  let (second, activate_second) = subscribers.insert_pending(1, 20)
  let initial : Array[Int32] = []
  subscribers.retain(1, fn(callback) {
    initial.push(callback)
    true
  })
  assert_eq(initial.length(), 0)
  activate_first()
  let second_pending = Some((second, activate_second))
  let visited : Array[Int32] = []
  subscribers.retain(1, fn(callback) {
    visited.push(callback)
    match second_pending {
      Some((subscription, activate)) => {
        subscribers.unsubscribe(1, subscription)
        activate()
      }
      None => ()
    }
    true
  })
  assert_eq(visited, [10])
  assert_eq(subscribers.remove(1), [10])
  subscribers.unsubscribe(1, first)
}
