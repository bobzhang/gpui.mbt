///|
extern "C" fn native_palette_flush_stdout() -> Unit = "gpui_windows_palette_flush_stdout"

///|
fn palette_log(line : String) -> Unit {
  println(line)
  native_palette_flush_stdout()
}

///|
fn[T] required(value : Result[T, @diagnostics.FrameworkError]) -> T {
  match value {
    Ok(value) => value
    Err(error) => abort("\{error.operation()}: \{error.code().label()}")
  }
}

///|
fn report(error : @diagnostics.FrameworkError) -> Unit {
  palette_log("\{error.operation()}: \{error.code().label()}")
}

///|
fn palette_opening_input(event : @primitives.InputEvent) -> Bool {
  match event {
    @primitives.KeyPressed(
      key=@primitives.Character("k")
      | @primitives.Character("K"),
      modifiers~,
      repeat=false,
    ) => modifiers.control() && !modifiers.alt()
    _ => false
  }
}

///|
fn palette_contains_dialog_point(position : @primitives.Point) -> Bool {
  @primitives.Rect::new(16.0, 16.0, 544.0, 384.0).unwrap().contains(position)
}

///|
fn palette_handle_input(
  fixture : PaletteFixture,
  event : @primitives.InputEvent,
) -> Result[WindowPaletteInput, @palette.PaletteError] {
  let delivered : Ref[Result[WindowPaletteInput, @palette.PaletteError]?] = Ref(
    None,
  )
  ignore(
    fixture.tree.val.dispatch_input_with(event, (context, routed_event) => {
      if context.phase() == @element.Bubble &&
        context.current_target() == fixture.palette.field().id() {
        delivered.val = Some(
          match
            fixture.palette.handle_input(
              routed_event,
              fixture.measure,
              fixture.admit,
              fixture.hit,
            ) {
            Ok(value) => Ok({ consumed: value.consumed, effect: value.effect, })
            Err(error) => Err(error)
          },
        )
      }
      Ok(())
    }),
  )
  match delivered.val {
    Some(value) => value
    None =>
      // The closed controller still owns a quarantined close/cancel key until
      // its native release arrives, even though ElementTree focus is restored.
      if !fixture.palette.is_open() {
        match
          fixture.palette.handle_input(
            event,
            fixture.measure,
            fixture.admit,
            fixture.hit,
          ) {
          Ok(value) => Ok({ consumed: value.consumed, effect: value.effect, })
          Err(error) => Err(error)
        }
      } else {
        Ok({ consumed: false, effect: @palette.None, })
      }
  }
}

///|
fn palette_finish_effect(
  host : @native.Host,
  window : @platform.WindowId,
  fixture : PaletteFixture,
  owner : Ref[PaletteNativeOwner?],
  effect : @palette.PaletteEffect,
) -> Bool {
  match effect {
    @palette.Closed(epoch~, ..) => {
      let fenced = match palette_end_native_owner(host, window, owner.val) {
        Ok(_) => true
        Err(error) => {
          report(error)
          false
        }
      }
      if owner.val is Some(_) {
        fixture.native_ends.val += 1
      }
      owner.val = None
      match
        palette_finish_close_after_fence(
          fixture.palette,
          epoch,
          fixture.tree,
          fenced,
        ) {
        Ok(_) => fenced
        Err(_) => {
          palette_log("GPUI_WINDOWS_COMMAND_PALETTE_REJECT finish_close")
          false
        }
      }
    }
    @palette.CompositionCancelled =>
      match owner.val {
        Some(active) =>
          match palette_cancel_native_owner(host, window, active) {
            Ok(next) => {
              fixture.native_cancels.val += 1
              owner.val = Some(next)
              true
            }
            Err(error) => {
              report(error)
              owner.val = None
              false
            }
          }
        None => true
      }
    @palette.FieldAction(action) => {
      match action {
        @text_field.Copy(text) => ignore(host.write_clipboard(text))
        // The palette fixture does not expose cut/paste/clipboard writes.
        _ => ()
      }
      true
    }
    @palette.None => true
  }
}

///|
fn palette_end_native_for_focus_reconciliation(
  host : @native.Host,
  window : @platform.WindowId,
  fixture : PaletteFixture,
  owner : Ref[PaletteNativeOwner?],
  active : PaletteNativeOwner?,
) -> Bool {
  let had_owner = owner.val is Some(_)
  let fenced = match palette_end_native_owner(host, window, active) {
    Ok(_) => true
    Err(error) => {
      report(error)
      false
    }
  }
  if had_owner {
    fixture.native_ends.val += 1
  }
  fenced
}

///|
/// Apply a real focus transition before a frame can update a native session
/// that Win32 has already disarmed.
fn palette_apply_native_focus_state(
  host : @native.Host,
  window : @platform.WindowId,
  fixture : PaletteFixture,
  owner : Ref[PaletteNativeOwner?],
  native_focused : Ref[Bool],
  dirty : Ref[Bool],
  focused : Bool,
) -> Bool {
  let reconciled = palette_reconcile_native_focus_state(
    focused,
    fixture.palette,
    fixture.tree,
    owner,
    native_focused,
    dirty,
    active => {
      palette_end_native_for_focus_reconciliation(
        host, window, fixture, owner, active,
      )
    },
  )
  if !reconciled {
    ignore(host.request_exit())
  }
  reconciled
}

///|
fn palette_reconcile_native_focus_from_host(
  host : @native.Host,
  window : @platform.WindowId,
  fixture : PaletteFixture,
  owner : Ref[PaletteNativeOwner?],
  native_focused : Ref[Bool],
  dirty : Ref[Bool],
) -> Bool {
  match host.window_has_keyboard_focus(window) {
    Ok(focused) =>
      palette_apply_native_focus_state(
        host, window, fixture, owner, native_focused, dirty, focused,
      )
    Err(error) => {
      report(error)
      ignore(host.request_exit())
      false
    }
  }
}

///|
/// A native candidate can be syntactically valid TextField state while still
/// violating the palette's committed-query bound. Revoke that IMM transaction
/// before accepting another record; if restore/rearm cannot be proven, keep
/// the modal owner fail-closed and stop the host.
fn palette_recover_rejected_native_record(
  host : @native.Host,
  window : @platform.WindowId,
  fixture : PaletteFixture,
  owner : Ref[PaletteNativeOwner?],
  dirty : Ref[Bool],
  active : PaletteNativeOwner,
  reason : String,
) -> Bool {
  fixture.rejected_records.val += 1
  match
    palette_reject_native_edit(
      fixture.palette,
      active,
      current => {
        match palette_cancel_native_owner(host, window, current) {
          Err(error) => Err(error)
          Ok(cancelled) => {
            owner.val = Some(cancelled)
            fixture.native_cancels.val += 1
            Ok(cancelled)
          }
        }
      },
      (cancelled, restored_field) => {
        match
          palette_update_native_field(
            host,
            window,
            cancelled,
            restored_field,
            fixture.palette.open_epoch(),
            true,
          ) {
          Err(error) => Err(error)
          Ok(rebased) => {
            owner.val = Some(rebased)
            fixture.native_updates.val += 1
            Ok(rebased)
          }
        }
      },
    ) {
    Ok(next) => {
      owner.val = Some(next)
      dirty.val = true
      palette_log("GPUI_WINDOWS_COMMAND_PALETTE_REJECT \{reason} recovered")
      true
    }
    Err(error) => {
      report(error)
      // Keep the most recent owner identity. A cancel may have advanced the
      // epoch before snapshot rebase failed; the host exits before more input.
      dirty.val = false
      palette_log("GPUI_WINDOWS_COMMAND_PALETTE_REJECT \{reason} fail_closed")
      ignore(host.request_exit())
      false
    }
  }
}

///|
/// A hard presentation failure closes without a pending command. The native
/// end fence runs before focus can be restored; a failed fence leaves the
/// modal owner focused until the host shuts down.
fn palette_fail_closed_before_exit(
  fixture : PaletteFixture,
  owner : Ref[PaletteNativeOwner?],
  dirty : Ref[Bool],
  end_native : (PaletteNativeOwner?) -> Bool,
) -> Bool {
  dirty.val = false
  match fixture.palette.blur() {
    Err(_) => false
    Ok(@palette.Closed(epoch~, ..)) => {
      let fenced = end_native(owner.val)
      if owner.val is Some(_) {
        fixture.native_ends.val += 1
      }
      owner.val = None
      ignore(
        palette_finish_close_after_fence(
          fixture.palette,
          epoch,
          fixture.tree,
          fenced,
        ),
      )
      fenced
    }
    Ok(_) => false
  }
}

///|
/// Shared transition used by the native loop and regression tests. Busy keeps
/// the exact submitted scene and its coupled owner/picker/focus snapshot for
/// retry. A rejection invokes the fail-closed owner fence before returning.
fn palette_present_result(
  result : Result[Unit, @diagnostics.FrameworkError],
  prepared : PreparedPaletteFrame,
  fixture : PaletteFixture,
  owner : Ref[PaletteNativeOwner?],
  dirty : Ref[Bool],
  end_native : (PaletteNativeOwner?) -> Bool,
) -> (PaletteFrameDecision, PreparedPaletteFrame) {
  let decision = classify_palette_frame(result)
  if decision is RejectPending {
    ignore(palette_fail_closed_before_exit(fixture, owner, dirty, end_native))
  }
  (decision, prepared)
}

///|
/// Publish any input-counter change because those counters are visible in the
/// fixture and included in the accepted-state observer.
fn palette_count_background_input(
  fixture : PaletteFixture,
  event : @primitives.InputEvent,
  consumed : Bool,
  dirty : Ref[Bool],
) -> Unit {
  if consumed {
    match event {
      @primitives.KeyPressed(key=@primitives.Enter | @primitives.Escape, ..) => {
        fixture.guarded_presses.val += 1
        dirty.val = true
      }
      @primitives.KeyReleased(key=@primitives.Enter | @primitives.Escape, ..) => {
        fixture.guarded_releases.val += 1
        dirty.val = true
      }
      _ => ()
    }
  } else if fixture.tree.val.focused() == Some(9UL) {
    match event {
      @primitives.KeyPressed(key=@primitives.Enter | @primitives.Escape, ..) => {
        fixture.background_presses.val += 1
        dirty.val = true
      }
      @primitives.KeyReleased(key=@primitives.Enter | @primitives.Escape, ..) => {
        fixture.background_releases.val += 1
        dirty.val = true
      }
      _ => ()
    }
  }
}

///|
fn palette_log_startup(
  host : @native.Host,
  window : @platform.WindowId,
  width : Double,
  height : Double,
  scale : Double,
  experimental_ime : Bool,
) -> Unit {
  let focus = match host.window_has_keyboard_focus(window) {
    Ok(value) => value
    Err(_) => false
  }
  palette_log(
    "GPUI_WINDOWS_COMMAND_PALETTE_START {\"profile\":\"Win32-D3D11-one-window\",\"logical_width\":\{width},\"logical_height\":\{height},\"scale\":\{scale},\"font\":\"Segoe UI 18px\",\"native_focus\":\{focus},\"experimental_imm32\":\{experimental_ime},\"readback\":\{(@env.get_env_var("GPUI_WINDOWS_READBACK") == Some("1"))}}",
  )
}

///|
fn run_palette_window() -> Unit {
  let host = required(@native.Host::start())
  let window = required(
    host.create_window(
      640, 480, "gpui.mbt — Windows command palette and Japanese IME",
    ),
  )
  required(host.require_capability(@platform.GrayscaleTextFrames))
  let fixture = palette_fixture()
  let palette = fixture.palette
  let width = Ref(640.0)
  let height = Ref(480.0)
  let scale = Ref(1.0)
  let owner : Ref[PaletteNativeOwner?] = Ref(None)
  let native_key_guard : Ref[PaletteNativeKeyGuard?] = Ref(None)
  let native_focused = Ref(false)
  let dirty = Ref(true)
  let native_external_edit = Ref(false)
  let experimental_ime = @env.get_env_var("GPUI_WINDOWS_COMMAND_PALETTE_IME") ==
    Some("1")
  let smoke = @env.get_env_var("GPUI_WINDOWS_COMMAND_PALETTE_SMOKE") ==
    Some("1")
  let mut presentation = 0
  let mut frame_completions = 0
  let mut pending : PendingFrame? = None
  let retry_prepared : Ref[PreparedPaletteFrame?] = Ref(None)
  if smoke {
    palette.open(fixture.tree).unwrap()
  }
  palette_log_startup(
    host,
    window,
    width.val,
    height.val,
    scale.val,
    experimental_ime,
  )
  palette_log(
    if experimental_ime {
      "Experimental Windows IMM32 owner is enabled; this does not by itself qualify a Japanese IME."
    } else {
      "Windows IMM32 text sessions are off by default; committed text input remains enabled."
    },
  )

  while host.state() == @native.Running {
    match host.next_editor_event(timeout_ms=16) {
      Err(error) => {
        report(error)
        ignore(host.request_exit())
      }
      Ok(None) => ()
      Ok(Some(@native.Platform(event))) => {
        match event.kind() {
          @platform.FrameCompleted => ()
          _ => retry_prepared.val = None
        }
        if event.window() == window {
          scale.val = event.scale()
          match event.kind() {
            @platform.Resized(width=w, height=h) => {
              width.val = w
              height.val = h
              // The accepted frame keeps its submitted viewport and cached
              // staging samples until its query completes; the replacement
              // viewport waits behind the one-frame submission gate.
              dirty.val = true
            }
            @platform.ScaleChanged => dirty.val = true
            @platform.FocusChanged(focused) =>
              ignore(
                palette_apply_native_focus_state(
                  host, window, fixture, owner, native_focused, dirty, focused,
                ),
              )
            @platform.CloseRequested | @platform.Destroyed =>
              ignore(host.request_exit())
            @platform.Input(event_input) => {
              let (native_key_consumed, next_key_guard) = palette_native_guard_event(
                native_key_guard.val,
                event_input,
              )
              native_key_guard.val = next_key_guard
              if native_key_consumed {
                dirty.val = true
                palette_count_background_input(
                  fixture, event_input, true, dirty,
                )
              } else if !palette.is_open() {
                let prior_guard = palette_handle_input(fixture, event_input).unwrap()
                if prior_guard.consumed {
                  dirty.val = true
                  palette_count_background_input(
                    fixture, event_input, true, dirty,
                  )
                } else {
                  let click_opener = match event_input {
                    @primitives.PointerButtonPressed(
                      position~,
                      button=@primitives.Primary,
                      ..
                    ) =>
                      @primitives.Rect::new(24.0, 414.0, 360.0, 40.0)
                      .unwrap()
                      .contains(position)
                    _ => false
                  }
                  if palette_opening_input(event_input) || click_opener {
                    match palette.open(fixture.tree) {
                      Ok(_) => dirty.val = true
                      Err(_) =>
                        palette_log("GPUI_WINDOWS_COMMAND_PALETTE_REJECT open")
                    }
                  } else {
                    palette_count_background_input(
                      fixture, event_input, false, dirty,
                    )
                  }
                }
              } else {
                let composition_active = match owner.val {
                  Some(active) => active.composition is Some(_)
                  None => false
                }
                let input = event_input
                let native_key_disposition = palette_native_key_disposition(
                  owner.val,
                  palette.field(),
                  input,
                )
                let outside_dialog = match input {
                  @primitives.PointerButtonPressed(
                    position~,
                    button=@primitives.Primary,
                    ..
                  ) => !palette_contains_dialog_point(position)
                  _ => false
                }
                if outside_dialog {
                  match palette.blur() {
                    Ok(effect) => {
                      dirty.val = true
                      if !palette_finish_effect(
                          host, window, fixture, owner, effect,
                        ) {
                        ignore(host.request_exit())
                      }
                    }
                    Err(_) => ignore(host.request_exit())
                  }
                } else if native_key_disposition is CancelNativeComposition {
                  match owner.val {
                    Some(active) => {
                      let (original, cleared) = palette_native_cancel_composition(
                        active,
                      )
                      match original {
                        Some(candidate) =>
                          match
                            palette.install_field_at(
                              active.open_epoch,
                              candidate,
                            ) {
                            Ok(_) =>
                              match
                                palette_cancel_native_owner(
                                  host, window, cleared,
                                ) {
                                Ok(next) => {
                                  owner.val = Some(next)
                                  fixture.native_cancels.val += 1
                                  native_key_guard.val = Some(GuardEscape)
                                  fixture.guarded_presses.val += 1
                                  dirty.val = true
                                }
                                Err(error) => {
                                  report(error)
                                  owner.val = None
                                  ignore(host.request_exit())
                                }
                              }
                            Err(_) => {
                              fixture.rejected_records.val += 1
                              palette_log(
                                "GPUI_WINDOWS_COMMAND_PALETTE_REJECT escape_cancel_epoch",
                              )
                              ignore(host.request_exit())
                            }
                          }
                        None => {
                          fixture.rejected_records.val += 1
                          palette_log(
                            "GPUI_WINDOWS_COMMAND_PALETTE_REJECT escape_cancel_owner",
                          )
                          ignore(host.request_exit())
                        }
                      }
                    }
                    None => {
                      fixture.rejected_records.val += 1
                      ignore(host.request_exit())
                    }
                  }
                } else if native_key_disposition is NativeImeKey {
                  match palette_native_guard_for_press(input) {
                    Some(key) => {
                      native_key_guard.val = Some(key)
                      fixture.guarded_presses.val += 1
                      dirty.val = true
                    }
                    None => ()
                  }
                } else if composition_active &&
                  input
                  is @primitives.KeyPressed(
                    key=@primitives.Enter
                    | @primitives.Escape,
                    ..
                  ) {
                  match palette_handle_input(fixture, input) {
                    Ok(outcome) => {
                      dirty.val = true
                      if !palette_finish_effect(
                          host,
                          window,
                          fixture,
                          owner,
                          outcome.effect,
                        ) {
                        ignore(host.request_exit())
                      }
                    }
                    Err(_) =>
                      palette_log("GPUI_WINDOWS_COMMAND_PALETTE_REJECT input")
                  }
                } else if composition_active &&
                  input is @primitives.KeyPressed(..) {
                  // Native IMM32 owns conversion/navigation keys during an
                  // active composition. The palette's own field controller
                  // still reserves Enter and handles Escape above.
                } else if composition_active &&
                  input is @primitives.KeyReleased(..) {
                  // Keep the shared closing/cancelling-key quarantine live
                  // until this platform release reaches it.
                  let outcome = palette_handle_input(fixture, input).unwrap()
                  palette_count_background_input(
                    fixture,
                    input,
                    outcome.consumed,
                    dirty,
                  )
                } else if input
                  is @primitives.PointerButtonPressed(
                    position~,
                    button=@primitives.Primary,
                    ..
                  ) &&
                  !palette.field().bounds().contains(position) {
                  // The bounded fixture navigates rows with the keyboard.
                  dirty.val = true
                } else {
                  let before = palette.field().committed_document()
                  match palette_handle_input(fixture, input) {
                    Ok(outcome) => {
                      if outcome.effect is @palette.FieldAction(_) {
                        ignore(
                          palette_finish_effect(
                            host,
                            window,
                            fixture,
                            owner,
                            outcome.effect,
                          ),
                        )
                      } else if !palette_finish_effect(
                          host,
                          window,
                          fixture,
                          owner,
                          outcome.effect,
                        ) {
                        ignore(host.request_exit())
                      }
                      if outcome.consumed {
                        dirty.val = true
                      }
                      if palette.is_open() &&
                        before != palette.field().committed_document() {
                        native_external_edit.val = true
                        if experimental_ime {
                          match
                            palette_sync_external_edit_owner(owner.val, active => {
                              palette_update_native_owner(
                                host, window, palette, active, true,
                              )
                            }) {
                            Ok(Some(next)) => {
                              owner.val = Some(next)
                              fixture.native_updates.val += 1
                              native_external_edit.val = false
                            }
                            Ok(None) => ()
                            Err(error) => {
                              report(error)
                              ignore(
                                palette_fail_closed_before_exit(
                                  fixture,
                                  owner,
                                  dirty,
                                  active => {
                                    match
                                      palette_end_native_owner(
                                        host, window, active,
                                      ) {
                                      Ok(_) => true
                                      Err(end_error) => {
                                        report(end_error)
                                        false
                                      }
                                    }
                                  },
                                ),
                              )
                              ignore(host.request_exit())
                            }
                          }
                        }
                      }
                    }
                    Err(_) =>
                      palette_log("GPUI_WINDOWS_COMMAND_PALETTE_REJECT input")
                  }
                }
              }
            }
            @platform.FrameCompleted => {
              frame_completions += 1
              let (completed_frame, next_pending) = palette_take_completed_frame(
                pending,
              )
              pending = next_pending
              match completed_frame {
                None =>
                  palette_log(
                    "GPUI_WINDOWS_COMMAND_PALETTE_COMPLETE {\"presentation\":null,\"event_sequence\":\{event.sequence()}}",
                  )
                Some(frame) => {
                  let active_id = match frame.active_id {
                    Some(id) => Json(id).stringify()
                    None => "null"
                  }
                  palette_log(
                    "GPUI_WINDOWS_COMMAND_PALETTE_COMPLETE {\"presentation\":\{frame.presentation},\"event_sequence\":\{event.sequence()},\"open_epoch\":\{frame.open_epoch},\"query\":\{Json(frame.query).stringify()},\"visible_count\":\{frame.visible_count},\"active_id\":\{active_id}}",
                  )
                  match host.readback_samples(window) {
                    Ok(samples) =>
                      palette_log(
                        palette_readback_line(samples, frame, event.sequence()),
                      )
                    Err(error) =>
                      palette_log(
                        "GPUI_WINDOWS_COMMAND_PALETTE_READBACK_UNAVAILABLE {\"presentation\":\{frame.presentation},\"code\":\"\{error.code().label()}\"}",
                      )
                  }
                  if smoke {
                    ignore(host.request_exit())
                  }
                }
              }
            }
            _ => ()
          }
        }
      }
      Ok(Some(@native.TextSession(target, event))) => {
        retry_prepared.val = None
        match owner.val {
          Some(active) if palette_native_target_current(
              palette, active, window, target,
            ) => {
            fixture.native_records.val += 1
            let accepted = palette_native_accept_event(active, target)
            owner.val = Some(accepted)
            match event {
              @native.CompositionStarted(replacement_range~) =>
                match
                  palette_native_start_composition(
                    accepted,
                    palette.field(),
                    replacement_range,
                  ) {
                  Some(next) => owner.val = Some(next)
                  None => {
                    fixture.rejected_records.val += 1
                    match palette_cancel_native_owner(host, window, accepted) {
                      Ok(next) => {
                        fixture.native_cancels.val += 1
                        owner.val = Some(next)
                      }
                      Err(error) => {
                        report(error)
                        owner.val = None
                        ignore(host.request_exit())
                      }
                    }
                  }
                }
              @native.Marked(
                text~,
                cursor_utf16~,
                attributes~,
                replacement_range~,
              ) =>
                match
                  palette_native_update_mark(
                    accepted,
                    text,
                    cursor_utf16,
                    attributes,
                    replacement_range,
                    fixture.measure,
                    fixture.admit,
                  ) {
                  Ok((candidate, next)) =>
                    match
                      palette.install_field_at(active.open_epoch, candidate) {
                      Ok(_) => {
                        owner.val = Some(next)
                        dirty.val = true
                      }
                      Err(_) =>
                        ignore(
                          palette_recover_rejected_native_record(
                            host, window, fixture, owner, dirty, accepted, "marked_admission",
                          ),
                        )
                    }
                  Err(_) =>
                    ignore(
                      palette_recover_rejected_native_record(
                        host, window, fixture, owner, dirty, accepted, "marked_invalid",
                      ),
                    )
                }
              @native.Inserted(text~, replacement_range~) =>
                match
                  palette_native_append_result(
                    accepted,
                    palette.field(),
                    text,
                    replacement_range,
                    fixture.measure,
                    fixture.admit,
                  ) {
                  Ok((candidate, next)) =>
                    match
                      palette.install_field_at(active.open_epoch, candidate) {
                      Ok(_) => {
                        owner.val = Some(next)
                        native_external_edit.val = false
                        dirty.val = true
                      }
                      Err(_) =>
                        ignore(
                          palette_recover_rejected_native_record(
                            host, window, fixture, owner, dirty, accepted, "inserted_admission",
                          ),
                        )
                    }
                  Err(_) =>
                    ignore(
                      palette_recover_rejected_native_record(
                        host, window, fixture, owner, dirty, accepted, "inserted_invalid",
                      ),
                    )
                }
              @native.CompositionEnded => {
                let (restored, next) = palette_native_end_composition(accepted)
                match restored {
                  Some(candidate) =>
                    match
                      palette.install_field_at(active.open_epoch, candidate) {
                      Ok(_) => {
                        owner.val = Some(next)
                        dirty.val = true
                      }
                      Err(_) =>
                        ignore(
                          palette_recover_rejected_native_record(
                            host, window, fixture, owner, dirty, accepted, "ended_admission",
                          ),
                        )
                    }
                  None => owner.val = Some(next)
                }
              }
              @native.Cancelled => {
                let (restored, next) = palette_native_cancel_composition(
                  accepted,
                )
                match restored {
                  Some(candidate) =>
                    match
                      palette.install_field_at(active.open_epoch, candidate) {
                      Ok(_) => {
                        owner.val = Some(next)
                        dirty.val = true
                      }
                      Err(_) =>
                        ignore(
                          palette_recover_rejected_native_record(
                            host, window, fixture, owner, dirty, accepted, "cancelled_admission",
                          ),
                        )
                    }
                  None => owner.val = Some(next)
                }
              }
            }
            match event {
              @native.Cancelled =>
                if host.state() == @native.Running {
                  ignore(
                    palette_reconcile_native_focus_from_host(
                      host, window, fixture, owner, native_focused, dirty,
                    ),
                  )
                }
              _ => ()
            }
          }
          _ => fixture.stale_records.val += 1
        }
      }
    }

    if palette_frame_submission_ready(dirty.val, pending) &&
      host.state() == @native.Running {
      let retained_retry = match retry_prepared.val {
        Some(value) if palette_prepared_frame_matches_current(
            value,
            fixture,
            owner.val,
            dirty.val,
            pending,
            width.val,
            height.val,
            scale.val,
          ) => Some(value)
        _ => {
          retry_prepared.val = None
          None
        }
      }
      let prepared = match retained_retry {
        Some(value) => Some(value)
        None =>
          match palette_scene(fixture, width.val, height.val, scale.val) {
            Err(_) => {
              palette_log("GPUI_WINDOWS_COMMAND_PALETTE_REJECT scene")
              ignore(
                palette_fail_closed_before_exit(fixture, owner, dirty, active => {
                  match palette_end_native_owner(host, window, active) {
                    Ok(_) => true
                    Err(error) => {
                      report(error)
                      false
                    }
                  }
                }),
              )
              ignore(host.request_exit())
              None
            }
            Ok(scene) =>
              Some(
                prepare_palette_frame(
                  fixture,
                  scene,
                  presentation + 1,
                  owner.val,
                  dirty.val,
                  pending,
                  width.val,
                  height.val,
                  scale.val,
                ),
              )
          }
      }
      match prepared {
        None => ()
        Some(prepared) => {
          let (decision, prepared) = palette_present_result(
            host.present(window, prepared.scene),
            prepared,
            fixture,
            owner,
            dirty,
            active => {
              match palette_end_native_owner(host, window, active) {
                Ok(_) => true
                Err(error) => {
                  report(error)
                  false
                }
              }
            },
          )
          match decision {
            Accepted => {
              let (recorded, next_pending) = palette_record_accepted_frame(
                pending,
                prepared.frame,
              )
              if recorded {
                presentation = prepared.frame.presentation
                pending = next_pending
                retry_prepared.val = None
                palette_log(
                  "GPUI_WINDOWS_COMMAND_PALETTE_ACCEPTED {\"presentation\":\{presentation},\"open_epoch\":\{prepared.frame.open_epoch},\"open\":\{palette.is_open()},\"query\":\{Json(prepared.frame.query).stringify()},\"matches\":\{palette.picker().match_count()},\"visible_count\":\{prepared.frame.visible_count}}",
                )
                palette_log(
                  palette_state_line(
                    fixture,
                    presentation,
                    prepared.width,
                    prepared.height,
                    prepared.scale,
                    prepared.owner,
                    experimental_ime,
                  ),
                )
                let (focus_reconciled, close_followup_dirty) = match
                  palette_reconcile_accepted_present_focus(
                    decision,
                    experimental_ime,
                    palette,
                    fixture.tree,
                    owner,
                    native_focused,
                    dirty,
                    () => host.window_has_keyboard_focus(window),
                    active => {
                      host.text_session_is_current(
                        window,
                        active.epoch,
                        active.owner_generation,
                      )
                    },
                    active => {
                      palette_end_native_for_focus_reconciliation(
                        host, window, fixture, owner, active,
                      )
                    },
                  ) {
                  Ok(value) => value
                  Err(error) => {
                    report(error)
                    ignore(host.request_exit())
                    (false, false)
                  }
                }
                if !focus_reconciled {
                  ignore(host.request_exit())
                }
                if focus_reconciled &&
                  palette_native_session_sync_eligible(
                    experimental_ime,
                    palette.is_open(),
                    native_focused.val,
                  ) {
                  match owner.val {
                    None =>
                      match palette_begin_native_owner(host, window, palette) {
                        Ok(active) => {
                          owner.val = Some(active)
                          fixture.native_begins.val += 1
                        }
                        Err(error) => {
                          report(error)
                          ignore(host.request_exit())
                        }
                      }
                    Some(active) =>
                      match
                        palette_update_native_owner(
                          host,
                          window,
                          palette,
                          active,
                          native_external_edit.val,
                        ) {
                        Ok(next) => {
                          owner.val = Some(next)
                          fixture.native_updates.val += 1
                        }
                        Err(error) => {
                          report(error)
                          owner.val = None
                          ignore(host.request_exit())
                        }
                      }
                  }
                }
                native_external_edit.val = false
                dirty.val = close_followup_dirty
              } else {
                palette_log(
                  "GPUI_WINDOWS_COMMAND_PALETTE_REJECT accepted_with_pending_frame",
                )
                dirty.val = false
                ignore(host.request_exit())
              }
            }
            BusyPending => retry_prepared.val = Some(prepared)
            RecoverPending => {
              // The one-frame gate leaves no accepted application completion
              // outstanding here, so recovery cannot invalidate its identity.
              retry_prepared.val = Some(prepared)
              if host.recover_renderer(window) is Err(error) {
                report(error)
                dirty.val = false
                ignore(host.request_exit())
              }
            }
            RejectPending => {
              retry_prepared.val = None
              palette_log("GPUI_WINDOWS_COMMAND_PALETTE_REJECT presentation")
              ignore(host.request_exit())
            }
          }
        }
      }
    }
  }
  if palette_end_native_owner(host, window, owner.val) is Err(error) {
    report(error)
  }
  ignore(host.destroy_window(window))
  required(host.stop())
  if smoke && frame_completions == 0 {
    abort("Windows command-palette smoke exited without FrameCompleted")
  }
}

///|
fn main {
  run_palette_window()
}
