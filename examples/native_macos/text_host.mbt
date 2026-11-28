///|
/// Fail the process with a stable label; the E2E runner treats any abort as a
/// failed case rather than a skipped one.
fn text_host_fail(label : String, error : @diagnostics.FrameworkError) -> Unit {
  abort(label + ": " + error.operation() + ": " + error.code().label())
}

///|
fn text_host_expect(
  result : Result[Unit, @diagnostics.FrameworkError],
  label : String,
) -> Unit {
  match result {
    Ok(_) => ()
    Err(error) => text_host_fail(label, error)
  }
}

///|
fn text_host_expect_window(
  result : Result[@platform.WindowId, @diagnostics.FrameworkError],
  label : String,
) -> @platform.WindowId {
  match result {
    Ok(value) => value
    Err(error) => {
      text_host_fail(label, error)
      abort("unreachable")
    }
  }
}

///|
fn text_host_drain_interleaved(
  host : @macos.Host,
  helper : @macos_app.MacosTextFieldHost,
  window : @platform.WindowId,
  prefer_text_first : Bool,
) -> Unit {
  let mut idle_rounds = 0
  while idle_rounds < 3 {
    let mut progressed = false
    if prefer_text_first {
      match helper.pump(host, timeout_ms=0) {
        Ok(@text_adapter.Applied(_)) => progressed = true
        Ok(@text_adapter.Idle) => ()
        _ => abort("interleaved text pump failed")
      }
      match host.next_event(timeout_ms=0) {
        Ok(Some(event)) =>
          if event.window() == window {
            progressed = true
            match event.kind() {
              @platform.Input(input) =>
                match helper.handle_input(host, input) {
                  Ok(_) => ()
                  Err(_) => abort("interleaved handle_input failed")
                }
              _ => ()
            }
          }
        Ok(None) => ()
        Err(error) => text_host_fail("interleaved next_event", error)
      }
    } else {
      match host.next_event(timeout_ms=0) {
        Ok(Some(event)) =>
          if event.window() == window {
            progressed = true
            match event.kind() {
              @platform.Input(input) =>
                match helper.handle_input(host, input) {
                  Ok(_) => ()
                  Err(_) => abort("interleaved handle_input failed")
                }
              _ => ()
            }
          }
        Ok(None) => ()
        Err(error) => text_host_fail("interleaved next_event", error)
      }
      match helper.pump(host, timeout_ms=0) {
        Ok(@text_adapter.Applied(_)) => progressed = true
        Ok(@text_adapter.Idle) => ()
        _ => abort("interleaved text pump failed")
      }
    }
    if progressed {
      idle_rounds = 0
    } else {
      idle_rounds += 1
    }
  }
}

///|
/// Real AppKit text-host proof. Synthetic `NSTextInputClient` frames exercise the
/// same callbacks an input method uses; this is transport evidence, not real
/// Japanese IME qualification, which stays `NOT_RUN`.
fn native_text_host_e2e(host : @macos.Host) -> Unit {
  match host.require_capability(@platform.TextInput) {
    Ok(_) => ()
    Err(error) => text_host_fail("text input capability", error)
  }
  match host.require_capability(@platform.TextInputGeometry) {
    Ok(_) =>
      abort("text input geometry was advertised without a portable report")
    Err(_) => ()
  }
  let window = text_host_expect_window(
    host.create_window("gpui.mbt — native text host", 640.0, 360.0),
    "create window",
  )

  let document = match @text.TextDocument::new("") {
    Ok(value) => value
    Err(_) => abort("empty document rejected")
  }
  let helper = match
    @macos_app.MacosTextFieldHost::start(
      2UL,
      window,
      1UL,
      @primitives.Rect::new(8.0, 8.0, 320.0, 44.0).unwrap(),
      18.0,
      document,
      host,
    ) {
    Ok(value) => value
    Err(_) => abort("the reusable text host helper rejected the window")
  }
  let binding = helper.binding()
  let caret = match helper.field().caret_rect() {
    Ok(value) => value
    Err(_) => abort("TextField refused caret geometry")
  }
  if binding.window() != window || binding.epoch() == 0UL {
    abort("start published an invalid binding")
  }
  // The armed session owns AppKit enablement; the legacy composition switch is
  // rejected with Busy while a text session is live.
  match host.set_text_composition(window, true) {
    Err(error) =>
      match error.code() {
        @diagnostics.Busy | @diagnostics.UnsupportedCapability => ()
        _ => text_host_fail("composition ownership", error)
      }
    Ok(_) => abort("the armed session did not own composition enablement")
  }
  // The armed session enables the AppKit composition client itself, so the
  // synthetic frames below must be accepted without a separate enable call.
  text_host_expect(
    host.post_test_composition(window, @primitives.Start),
    "post start",
  )
  text_host_expect(
    host.post_test_composition(
      window,
      @primitives.Update(text="にほんご", cursor_utf16=4),
    ),
    "post preedit",
  )
  match helper.pump(host) {
    Ok(@text_adapter.Applied(_)) => {
      if !helper.field().is_composing() {
        abort("preedit did not enter composition")
      }
      if helper.field().committed_document().text() != "" {
        abort("preedit changed the committed document")
      }
    }
    Ok(@text_adapter.Idle) => abort("preedit was not applied: idle")
    Ok(@text_adapter.FocusLost) => abort("preedit was not applied: focus lost")
    Err(@macos_app.Adapter(@text_adapter.Host(error))) =>
      text_host_fail("preedit host", error)
    Err(_) => abort("preedit was not applied")
  }
  text_host_expect(
    host.post_test_composition(window, @primitives.Commit(text="日本語")),
    "post commit",
  )
  match helper.pump(host) {
    Ok(@text_adapter.Applied(_)) =>
      if helper.field().committed_document().text() != "日本語" {
        abort("commit did not reach the committed document")
      }
    _ => abort("commit was not applied")
  }
  // A synthetic double click must decode its AppKit click count and select the
  // committed word through the shared TextField.
  text_host_expect(
    host.post_test_click_count(
      window,
      @primitives.Point::new(12.0, 20.0).unwrap(),
      2,
    ),
    "post double click",
  )
  let mut multi_click : @primitives.InputEvent? = None
  for _ in 0..<32 {
    if multi_click is Some(_) {
      break
    }
    match host.next_event(timeout_ms=16) {
      Ok(Some(event)) =>
        match event.kind() {
          @platform.Input(input) =>
            if input is @primitives.PointerButtonMultiClick(..) {
              multi_click = Some(input)
            }
          _ => ()
        }
      _ => ()
    }
  }
  let click = match multi_click {
    Some(value) => value
    None => abort("native double click did not reach the portable event")
  }
  match click {
    @primitives.PointerButtonMultiClick(click_count~, ..) =>
      if click_count != 2 {
        abort("native double click reported the wrong count")
      }
    _ => abort("unreachable")
  }
  match
    helper
    .field()
    .handle_input(
      click,
      fn(candidate) { helper.adapter().measure(candidate) },
      fn(candidate, measurement) {
        helper.adapter().admit(candidate, measurement)
      },
      fn(candidate, point) { helper.adapter().hit(candidate, point) },
    ) {
    Ok((selected, _)) =>
      if selected.selection().anchor() != 0 || selected.selection().head() != 3 {
        abort("double click did not select the committed word")
      }
    Err(_) => abort("field rejected the double-click event")
  }
  // A stale epoch is rejected by the host before any native call.
  match
    host.update_text_input(
      binding.epoch() + 1UL,
      @text_host.TextInputState::new(document, caret),
    ) {
    Err(error) =>
      match error.code() {
        @diagnostics.StaleHandle => ()
        _ => text_host_fail("stale epoch", error)
      }
    Ok(_) => abort("stale epoch was accepted")
  }
  // The host replaces the epoch on cancel, so the helper's binding is revoked
  // and the new epoch is the only one the transport accepts afterwards.
  text_host_expect(
    host.post_test_composition(window, @primitives.Start),
    "post cancel start",
  )
  text_host_expect(
    host.post_test_composition(
      window,
      @primitives.Update(text="あ", cursor_utf16=1),
    ),
    "post cancel preedit",
  )
  ignore(helper.pump(host))
  if !helper.field().is_composing() {
    abort("preedit did not enter composition before cancel")
  }
  let mut replacement_epoch = 0UL
  match host.cancel_text_input(binding.epoch()) {
    Err(error) => text_host_fail("cancel", error)
    Ok(replacement) =>
      if replacement == binding.epoch() {
        abort("cancel did not replace the epoch")
      } else {
        replacement_epoch = replacement
      }
  }
  // The helper still holds the old binding. The host filters replaced-epoch
  // records itself, so the helper observes nothing and stays idle rather than
  // applying a record from the revoked epoch.
  match helper.pump(host) {
    Ok(@text_adapter.Idle) => ()
    Err(@macos_app.Adapter(@text_adapter.StaleEpoch)) => ()
    Err(@macos_app.Adapter(@text_adapter.Host(error))) =>
      match error.code() {
        @diagnostics.StaleHandle => ()
        _ => text_host_fail("cancel", error)
      }
    Err(_) => abort("a replaced epoch was rejected unexpectedly")
    Ok(_) => abort("a replaced epoch produced an observation")
  }
  // Real window-activation loss is not reproducible in this automation context,
  // so focus loss stays NOT_RUN rather than being forced through a hook.
  // The host replaced the epoch on cancel, so ending the helper's original
  // binding is expected to be stale; the transport is already revoked.
  match helper.end(host) {
    Ok(_) => ()
    Err(@macos_app.Adapter(@text_adapter.Host(error))) =>
      match error.code() {
        @diagnostics.StaleHandle => ()
        _ => text_host_fail("end transport", error)
      }
    Err(@macos_app.Adapter(@text_adapter.StaleEpoch)) => ()
    Err(_) => abort("end rejected a live transport")
  }
  text_host_expect(
    host.end_text_input(replacement_epoch),
    "end replacement epoch",
  )
  // Prove causal ordering across buffered interleaved key and text events,
  // plus modified cursor/selection/word editing with IME armed.
  let helper2 = match
    @macos_app.MacosTextFieldHost::start(
      3UL,
      window,
      1UL,
      @primitives.Rect::new(8.0, 8.0, 320.0, 44.0).unwrap(),
      18.0,
      document,
      host,
    ) {
    Ok(value) => value
    Err(_) => abort("second text host helper rejected the window")
  }
  text_host_drain_interleaved(host, helper2, window, false)
  let none_mod = @primitives.Modifiers::none()
  let shift_mod = @primitives.Modifiers::new(
    shift=true,
    control=false,
    alt=false,
    meta=false,
  )
  let alt_mod = @primitives.Modifiers::new(
    shift=false,
    control=false,
    alt=true,
    meta=false,
  )
  let alt_shift_mod = @primitives.Modifiers::new(
    shift=true,
    control=false,
    alt=true,
    meta=false,
  )
  // Pre-queue [a, ArrowLeft, b] before pumping; text pump runs first on each tick.
  text_host_expect(
    host.post_test_key(window, @primitives.Character("a"), none_mod),
    "order key a",
  )
  text_host_expect(
    host.post_test_key(window, @primitives.ArrowLeft, none_mod),
    "order key left",
  )
  text_host_expect(
    host.post_test_key(window, @primitives.Character("b"), none_mod),
    "order key b",
  )
  text_host_drain_interleaved(host, helper2, window, true)
  if helper2.field().committed_document().text() != "ba" ||
    helper2.field().selection().head() != 1 {
    abort(
      "text-first interleaved ordering broke: got " +
      helper2.field().committed_document().text(),
    )
  }
  // Pre-queue [End, c, ArrowLeft, d] while empty after Home; event pump runs first.
  text_host_expect(
    host.post_test_key(window, @primitives.Home, none_mod),
    "order key home",
  )
  text_host_expect(
    host.post_test_key(window, @primitives.Character("c"), none_mod),
    "order key c",
  )
  text_host_expect(
    host.post_test_key(window, @primitives.ArrowLeft, none_mod),
    "order key left 2",
  )
  text_host_expect(
    host.post_test_key(window, @primitives.Character("d"), none_mod),
    "order key d",
  )
  text_host_drain_interleaved(host, helper2, window, false)
  if helper2.field().committed_document().text() != "dcba" ||
    helper2.field().selection().head() != 1 {
    abort(
      "event-first interleaved ordering broke: got " +
      helper2.field().committed_document().text(),
    )
  }
  // Modified cursor/selection/word editing while IME is armed.
  text_host_expect(
    host.post_test_key(window, @primitives.End, none_mod),
    "end key",
  )
  text_host_expect(
    host.post_test_composition(window, @primitives.Commit(text=" world")),
    "commit world",
  )
  text_host_drain_interleaved(host, helper2, window, false)
  if helper2.field().committed_document().text() != "dcba world" ||
    helper2.field().selection().head() != 10 {
    abort("modified test baseline mismatch")
  }
  text_host_expect(
    host.post_test_key(window, @primitives.ArrowLeft, alt_mod),
    "option left",
  )
  text_host_drain_interleaved(host, helper2, window, false)
  if helper2.field().selection().anchor() != 5 ||
    helper2.field().selection().head() != 5 {
    abort("Option+ArrowLeft did not jump to word boundary")
  }
  text_host_expect(
    host.post_test_key(window, @primitives.ArrowRight, shift_mod),
    "shift right",
  )
  text_host_drain_interleaved(host, helper2, window, false)
  if helper2.field().selection().anchor() != 5 ||
    helper2.field().selection().head() != 6 {
    abort("Shift+ArrowRight did not extend selection")
  }
  text_host_expect(
    host.post_test_key(window, @primitives.ArrowRight, alt_shift_mod),
    "option shift right",
  )
  text_host_drain_interleaved(host, helper2, window, false)
  if helper2.field().selection().anchor() != 5 ||
    helper2.field().selection().head() != 10 {
    abort("Option+Shift+ArrowRight did not extend to word end")
  }
  text_host_expect(
    host.post_test_key(window, @primitives.ArrowRight, none_mod),
    "collapse right",
  )
  text_host_expect(
    host.post_test_key(window, @primitives.Backspace, alt_mod),
    "option backspace",
  )
  text_host_drain_interleaved(host, helper2, window, false)
  if helper2.field().committed_document().text() != "dcba " {
    abort(
      "Option+Backspace did not delete word backward: got " +
      helper2.field().committed_document().text(),
    )
  }
  match helper2.end(host) {
    Ok(_) => ()
    Err(_) => abort("second text host helper failed to end")
  }
  println(
    "GPUI_MACOS_TEXT_HOST {\"epoch\":\{binding.epoch()},\"preedit\":true,\"commit\":true,\"cancel\":true,\"cancel_replaces_epoch\":true,\"double_click\":true,\"multi_click_source\":\"appkit\",\"stale_epoch\":true,\"interleaved_ordering\":true,\"modified_navigation\":true,\"enablement\":\"session\",\"focus_lost\":\"NOT_RUN\",\"real_window_focus\":\"NOT_RUN\",\"capability\":\"text_input_only\",\"synthetic_input\":true,\"real_ime\":\"NOT_RUN\"}",
  )
}

///|
fn run_text_host_mode() -> Unit {
  let host = match @macos.Host::start() {
    Ok(value) => value
    Err(error) => {
      text_host_fail("startup", error)
      abort("unreachable")
    }
  }
  native_text_host_e2e(host)
  match host.stop() {
    Ok(_) => ()
    Err(error) => text_host_fail("stop", error)
  }
}
