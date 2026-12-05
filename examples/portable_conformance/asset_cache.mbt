///|
#derive(FromJson)
struct AssetCacheCase {
  id : String
  op : String
}

///|
fn ac_result(value : @testing_support.AssetResult?) -> Json {
  match value {
    Some(@testing_support.AssetOk(number)) => Json::number(number.to_double())
    Some(@testing_support.AssetErr(message)) => Json::string(message)
    None => Json::null()
  }
}

///|
fn run_asset_cache(rows : Array[Json]) -> Unit {
  let results : Map[String, Json] = Map([])
  for row in rows {
    let c : AssetCacheCase = try! @json.from_json(row)
    guard !results.contains(c.id) else { abort("duplicate case id: \{c.id}") }
    if c.op == "cached_load_success_error" {
      let success = @testing_support.CachedLoadModel::new()
      let failure = @testing_support.CachedLoadModel::new()
      let before : Array[Json] = [
        ac_result(success.get()),
        ac_result(failure.get()),
      ]
      success.complete(@testing_support.AssetOk(42))
      failure.complete(@testing_support.AssetErr("load failed"))
      results[c.id] = Json::object({
        "before": Json::array(before),
        "success": Json::array([
          ac_result(success.get()),
          ac_result(success.get()),
        ]),
        "failure": Json::array([
          ac_result(failure.get()),
          ac_result(failure.get()),
        ]),
      })
    } else if c.op == "completed_without_subscribers" {
      let model = @testing_support.AssetCacheModel::new()
      let first = ac_result(model.fetch(1))
      let second = ac_result(model.fetch(1))
      let loads = model.load_count()
      let sent = model.worker_send(1, 1, @testing_support.AssetOk(42))
      model.run_until_parked()
      results[c.id] = Json::object({
        "first": first,
        "second": second,
        "loads": Json::number(loads.to_double()),
        "sent": Json::boolean(sent),
        "after": Json::array([ac_result(model.get(1)), ac_result(model.get(1))]),
        "loads_after": Json::number(model.load_count().to_double()),
      })
    } else if c.op == "completion_notifies_once" {
      let load = @testing_support.CachedLoadModel::new()
      let first = ac_result(load.use_by(1))
      let second = ac_result(load.use_by(1))
      let third = ac_result(load.use_by(2))
      load.complete(@testing_support.AssetOk(42))
      results[c.id] = Json::object({
        "before": Json::array([first, second, third]),
        "notifications": Json::array([
          Json::number(load.notifications(1).to_double()),
          Json::number(load.notifications(2).to_double()),
        ]),
        "after": Json::array([
          ac_result(load.use_by(1)),
          ac_result(load.use_by(2)),
        ]),
      })
    } else if c.op == "removing_pending_asset" {
      let model = @testing_support.AssetCacheModel::new()
      let first = ac_result(model.fetch(2))
      let loads = model.load_count()
      model.run_until_parked()
      model.remove(2)
      let has_after = model.has(2)
      model.run_until_parked()
      let stale_sent = model.worker_send(2, 1, @testing_support.AssetOk(1))
      let replacement = ac_result(model.fetch(2))
      let loads_after = model.load_count()
      let replacement_sent = model.worker_send(
        2,
        2,
        @testing_support.AssetErr("replacement failed"),
      )
      model.run_until_parked()
      results[c.id] = Json::object({
        "first": first,
        "loads": Json::number(loads.to_double()),
        "has_after": Json::boolean(has_after),
        "stale_sent": Json::boolean(stale_sent),
        "replacement": replacement,
        "loads_after": Json::number(loads_after.to_double()),
        "replacement_sent": Json::boolean(replacement_sent),
        "final": ac_result(model.get(2)),
      })
    } else if c.op == "eviction_does_not_publish" {
      let model = @testing_support.AssetCacheModel::new()
      let first = ac_result(model.fetch(3))
      let sent = model.worker_send(3, 1, @testing_support.AssetOk(1))
      let completions = model.completion_count()
      let before_park = ac_result(model.fetch(3))
      model.remove(3)
      let replacement = ac_result(model.fetch(3))
      model.run_until_parked()
      let after_park = ac_result(model.fetch(3))
      let replacement_sent = model.worker_send(
        3,
        2,
        @testing_support.AssetOk(2),
      )
      model.run_until_parked()
      results[c.id] = Json::object({
        "first": first,
        "sent": Json::boolean(sent),
        "completions": Json::number(completions.to_double()),
        "before_park": before_park,
        "replacement": replacement,
        "after_park": after_park,
        "replacement_sent": Json::boolean(replacement_sent),
        "final": ac_result(model.get(3)),
        "loads": Json::number(model.load_count().to_double()),
      })
    } else {
      abort("unknown asset cache scenario in \{c.id}")
    }
  }
  println(Json::object(results).stringify())
}
