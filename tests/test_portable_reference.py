import hashlib
import json
from pathlib import Path
import shutil
import tempfile
import unittest

from scripts import replay_bounds_intersects as replay


class ReplayTest(unittest.TestCase):
    def test_prior_rows_cannot_be_rebaselined(self):
        previous = replay.fixture(replay.DATA, 'bounds-intersects')
        _, cases, expected = previous
        replay.preserve(previous, cases, expected)
        for altered, values in ((cases[1:], expected), (cases, dict(expected, overlap=False))):
            with self.assertRaisesRegex(ValueError, 'prior passing case'):
                replay.preserve(previous, altered, values)

    def test_actual_must_match_values_types_and_keys(self):
        _, _, expected = replay.fixture(replay.DATA, 'bounds-intersects')
        passed = lambda actual: all(row['match'] for row in replay.compare('bounds-intersects', expected, actual))
        self.assertTrue(passed(expected))
        for mutated in ({}, dict(expected, extra=False), dict(expected, overlap=False), dict(expected, overlap=1)):
            self.assertFalse(passed(mutated))
        with self.assertRaisesRegex(ValueError, 'duplicate key'):
            replay.decode('{"abc":true,"abc":false}')

    def test_hash_drift_and_empty_corpus_even_when_rebound(self):
        with tempfile.TemporaryDirectory() as tmp:
            data = Path(tmp) / 'recording'
            shutil.copytree(replay.DATA, data)
            cases = data / 'bounds_intersects_cases.json'
            cases.write_bytes(b'[]')
            with self.assertRaisesRegex(ValueError, 'SHA-256'):
                replay.fixture(data, 'bounds-intersects')
            path = data / 'bounds-intersects.json'
            manifest = json.loads(path.read_bytes())
            manifest['cases_sha256'] = hashlib.sha256(cases.read_bytes()).hexdigest()
            provenance_path = data / 'provenance' / 'bounds-intersects.json'
            provenance = json.loads(provenance_path.read_bytes())
            provenance['cases_sha256'] = manifest['cases_sha256']
            provenance_path.write_text(json.dumps(provenance))
            manifest['oracle']['provenance_sha256'] = hashlib.sha256(
                provenance_path.read_bytes()).hexdigest()
            path.write_text(json.dumps(manifest))
            with self.assertRaisesRegex(ValueError, 'empty'):
                replay.fixture(data, 'bounds-intersects')

    def test_recording_requires_full_build_oracle(self):
        with tempfile.TemporaryDirectory() as tmp:
            data = Path(tmp) / 'recording'
            shutil.copytree(replay.DATA, data)
            path = data / 'bounds-intersects.json'
            manifest = json.loads(path.read_bytes())
            self.assertEqual(manifest['oracle']['kind'], 'gpui-crate')
            self.assertTrue(manifest['oracle']['toolchain']['rustc'].startswith('rustc '))
            del manifest['oracle']
            path.write_text(json.dumps(manifest))
            with self.assertRaisesRegex(ValueError, 'manifest'):
                replay.fixture(data, 'bounds-intersects')

    def test_util_rounding_observations_are_typed(self):
        _, cases, expected = replay.fixture(replay.DATA, 'util-rounding')
        self.assertEqual(len(cases), 34)
        self.assertEqual(expected['f32-1.5'], 1.0)
        self.assertEqual(expected['stroke-0.4-1.0'], 1.0)
        passed = lambda actual: all(
            row['match'] for row in replay.compare('util-rounding', expected, actual))
        self.assertTrue(passed(expected))
        for mutated in (dict(expected, **{'f32-1.5': 2.0}),
                        dict(expected, **{'stroke-0.4-1.0': 0.0}),
                        dict(expected, **{'ceil-2.1-1.0': True})):
            self.assertFalse(passed(mutated))

    def test_color_hex_observations_are_typed(self):
        _, cases, expected = replay.fixture(replay.DATA, 'color-hex')
        self.assertEqual(len(cases), 6)
        self.assertEqual(expected['mixed-case']['rgba'], [222, 173, 190, 239])
        passed = lambda actual: all(
            row['match'] for row in replay.compare('color-hex', expected, actual))
        self.assertTrue(passed(expected))
        for mutated in (dict(expected, **{'mixed-case': {'rgba': [222, 173, 190, 238]}}),
                        dict(expected, **{'padded': {'rgba': [245, 245, 245]}}),
                        dict(expected, **{'three-value': {'rgba': [255, 0, 153, True]}})):
            self.assertFalse(passed(mutated))

    def test_tab_stop_assertions_are_typed_and_bound(self):
        _, cases, expected = replay.fixture(replay.DATA, 'tab-stop')
        self.assertEqual(len(cases), 10)
        self.assertEqual(expected['test_tab_handles']['next'],
                         ['n0', 'n5', 'n1', 'n2', 'n6'])
        passed = lambda actual: all(
            row['match'] for row in replay.compare('tab-stop', expected, actual))
        self.assertTrue(passed(expected))
        for mutated in (dict(expected, **{'test_tab_handles': {'next': [], 'prev': [],
                                                               'overflow_next': 'n0',
                                                               'overflow_prev': 'n6',
                                                               'anchors': {}}}),
                        dict(expected, **{'test_tab_non_stop_filtering': {
                            'next': ['n2', 'n1'], 'prev': ['n1', 'n2'],
                            'overflow_next': 'n2', 'overflow_prev': 'n1',
                            'anchors': {'n0:next': 'n2'}}})):
            self.assertFalse(passed(mutated))

    def test_entity_observations_keep_their_types(self):
        _, cases, expected = replay.fixture(replay.DATA, 'app-entity')
        self.assertEqual([c['op'] for c in cases], ['create', 'read', 'update', 'read'])
        passed = lambda actual: all(
            row['match'] for row in replay.compare('app-entity', expected, actual))
        self.assertTrue(passed(expected))
        for mutated in (dict(expected, create={'live': 1}),
                        dict(expected, **{'read-initial': {'count': True}}),
                        dict(expected, create={'live': True, 'extra': 0})):
            self.assertFalse(passed(mutated))

    def test_tampered_vendored_provenance_is_rejected(self):
        with tempfile.TemporaryDirectory() as tmp:
            data = Path(tmp) / 'recording'
            shutil.copytree(replay.DATA, data)
            path = data / 'provenance' / 'bounds-intersects.json'
            provenance = json.loads(path.read_bytes())
            provenance['toolchain']['rustc'] = 'rustc 0.0.0 (tampered)'
            path.write_text(json.dumps(provenance))
            with self.assertRaisesRegex(ValueError, 'provenance digest'):
                replay.fixture(data, 'bounds-intersects')

    def test_input_hot_reload_observations_are_typed(self):
        _, cases, expected = replay.fixture(replay.DATA, 'input-hot-reload')
        self.assertEqual(len(cases), 4)
        self.assertEqual(
            expected['text_input_configuration_and_focus_state_are_forwarded_on_change']
            ['configs'], [1, 2, 2, 3, 4])
        passed = lambda actual: all(
            row['match'] for row in replay.compare('input-hot-reload', expected, actual))
        self.assertTrue(passed(expected))
        mutated = dict(expected, **{'test_multi_modifier_gesture_does_not_dispatch_standalone_modifier_binding':
                                    {'gesture_action': True, 'plain_action': True}})
        self.assertFalse(passed(mutated))

    def test_core_async_image_observations_are_typed(self):
        _, cases, expected = replay.fixture(replay.DATA, 'core-async-image')
        self.assertEqual(len(cases), 7)
        self.assertEqual(
            expected['test_image_to_image_data_applies_exif_orientation']['size'], [16, 32])
        passed = lambda actual: all(
            row['match'] for row in replay.compare('core-async-image', expected, actual))
        self.assertTrue(passed(expected))
        mutated = dict(expected, **{'test_animated_webp_image_to_image_data_decodes_frames':
                                    {'frames': 1, 'size': [1, 1],
                                     'delay0': 100, 'delay1': 100}})
        self.assertFalse(passed(mutated))

    def test_core_semantics_observations_are_typed(self):
        _, cases, expected = replay.fixture(replay.DATA, 'core-semantics')
        self.assertEqual(len(cases), 6)
        self.assertEqual(
            expected['text_macro_id'], {'stable_equal': True, 'unstable_unequal': True})
        passed = lambda actual: all(
            row['match'] for row in replay.compare('core-semantics', expected, actual))
        self.assertTrue(passed(expected))
        mutated = dict(expected, **{'endpoints_balance':
                                    {'curves_nonempty': True, 'balanced': False}})
        self.assertFalse(passed(mutated))

    def test_svg_animation_observations_are_typed(self):
        _, cases, expected = replay.fixture(replay.DATA, 'svg-animation')
        self.assertEqual(len(cases), 4)
        self.assertEqual(
            expected['test_timed_transformation_eases_each_value_separately']['half_scale'],
            1.484375)
        passed = lambda actual: all(
            row['match'] for row in replay.compare('svg-animation', expected, actual))
        self.assertTrue(passed(expected))
        mutated = dict(expected, **{'test_scene_presents_as_often_as_its_least_capped_animation':
                                    {'interval_ms': 100}})
        self.assertFalse(passed(mutated))

    def test_svg_renderer_state_observations_are_typed(self):
        _, cases, expected = replay.fixture(replay.DATA, 'svg-renderer-state')
        self.assertEqual(len(cases), 8)
        self.assertEqual(
            expected['displacement_map_with_layer_wider_than_filter_region_does_not_panic']
            ['alpha'], 255)
        passed = lambda actual: all(
            row['match'] for row in replay.compare('svg-renderer-state', expected, actual))
        self.assertTrue(passed(expected))
        mutated = dict(expected, **{'renders_parsed_svg_at_requested_size':
                                    {'size': [24, 24]}})
        self.assertFalse(passed(mutated))

    def test_window_frame_observations_are_typed(self):
        _, cases, expected = replay.fixture(replay.DATA, 'window-frame')
        self.assertEqual(len(cases), 3)
        self.assertEqual(
            expected['inspector_only_tracks_its_open_window']['open_states'], [True, False])
        passed = lambda actual: all(
            row['match'] for row in replay.compare('window-frame', expected, actual))
        self.assertTrue(passed(expected))
        mutated = dict(expected, **{'test_window_opened_during_draw_defers_arena_clear':
                                    {'opened': True, 'windows': 1, 'redraw_ok': True}})
        self.assertFalse(passed(mutated))

    def test_anchored_position_observations_are_typed(self):
        _, cases, expected = replay.fixture(replay.DATA, 'anchored-position')
        self.assertEqual(len(cases), 4)
        self.assertEqual(
            expected['test_anchored_attach_moves_to_the_side_with_room']['origins'][1],
            [352, 104])
        passed = lambda actual: all(
            row['match'] for row in replay.compare('anchored-position', expected, actual))
        self.assertTrue(passed(expected))
        mutated = dict(expected, **{'test_anchored_snaps_to_window':
                                    {'origin': [100, 500], 'size': [200, 300]}})
        self.assertFalse(passed(mutated))

    def test_div_gestures_observations_are_typed(self):
        _, cases, expected = replay.fixture(replay.DATA, 'div-gestures')
        self.assertEqual(len(cases), 6)
        self.assertEqual(
            expected['scroll_handle_aligns_wide_children_to_left_edge']['offset_x'], -25)
        passed = lambda actual: all(
            row['match'] for row in replay.compare('div-gestures', expected, actual))
        self.assertTrue(passed(expected))
        mutated = dict(expected, **{'long_press_shows_tooltip_until_touch_ends':
                                    {'states': ['visible', 'none', 'none']}})
        self.assertFalse(passed(mutated))

    def test_animation_state_observations_are_typed(self):
        _, cases, expected = replay.fixture(replay.DATA, 'animation-state')
        self.assertEqual(len(cases), 6)
        self.assertEqual(
            expected['test_capped_animation_hands_off_without_its_cap']['deltas'],
            [0.0, 1.0, 0.0, 0.5])
        passed = lambda actual: all(
            row['match'] for row in replay.compare('animation-state', expected, actual))
        self.assertTrue(passed(expected))
        mutated = dict(expected, **{'test_sooner_step_replaces_the_pending_one':
                                    {'deltas': [0.0, 0.1, 0.2, 0.3]}})
        self.assertFalse(passed(mutated))

    def test_threaded_dispatcher_observations_are_typed(self):
        _, cases, expected = replay.fixture(replay.DATA, 'threaded-dispatcher')
        self.assertEqual(len(cases), 8)
        self.assertEqual(
            expected['run_until_returns_at_readiness_despite_requeuing_main_work']
            ['completed'], True)
        passed = lambda actual: all(
            row['match'] for row in replay.compare('threaded-dispatcher', expected, actual))
        self.assertTrue(passed(expected))
        mutated = dict(expected, **{'run_ready_main_tasks_advances_requeuing_work_one_batch_per_call':
                                    {'first': True, 'first_count': 2,
                                     'second': True, 'second_count': 2}})
        self.assertFalse(passed(mutated))

    def test_modifier_observation_observations_are_typed(self):
        _, cases, expected = replay.fixture(replay.DATA, 'modifier-observation')
        self.assertEqual(len(cases), 6)
        self.assertEqual(
            expected['test_standalone_modifier_dispatch']['unconsumed_observed'],
            [{'keystroke': 'shift', 'action': 'TestAction', 'context': ['Terminal']}])
        passed = lambda actual: all(
            row['match'] for row in replay.compare('modifier-observation', expected, actual))
        self.assertTrue(passed(expected))
        mutated = dict(expected, **{'test_unbound_standalone_modifier_observation':
                                    {'press_quiet': False, 'observed': []}})
        self.assertFalse(passed(mutated))

    def test_input_preference_observations_are_typed(self):
        _, cases, expected = replay.fixture(replay.DATA, 'input-preference')
        self.assertEqual(len(cases), 3)
        self.assertEqual(
            expected['test_keystroke_input_preference']['rows'][0]['preference'],
            'CharacterInput')
        passed = lambda actual: all(
            row['match'] for row in replay.compare('input-preference', expected, actual))
        self.assertTrue(passed(expected))
        mutated = dict(expected, **{'test_keystroke_interceptors_can_consume_preferred_character_input':
                                    {'intercepted': True, 'propagate': True, 'actions': 0}})
        self.assertFalse(passed(mutated))

    def test_pending_input_observations_are_typed(self):
        _, cases, expected = replay.fixture(replay.DATA, 'pending-input')
        self.assertEqual(len(cases), 11)
        self.assertEqual(
            expected['test_pending_input_timeout_pauses_and_resumes']['remaining_after'], 300)
        passed = lambda actual: all(
            row['match'] for row in replay.compare('pending-input', expected, actual))
        self.assertTrue(passed(expected))
        mutated = dict(expected, **{'test_printable_pending_input_replays_on_timeout':
                                    {'before': {'length': 1, 'timeout': False},
                                     'actions_before': [0, 0], 'text_before': '',
                                     'after_pending': False, 'after_text': '',
                                     'after_actions': [0, 0]}})
        self.assertFalse(passed(mutated))

    def test_window_paint_observations_are_typed(self):
        _, cases, expected = replay.fixture(replay.DATA, 'window-paint')
        self.assertEqual(len(cases), 5)
        self.assertEqual(
            expected['test_nonempty_content_masks_keep_covering_fractional_edges']['scale2'],
            {'left': 60, 'top': 80, 'right': 61, 'bottom': 81})
        passed = lambda actual: all(
            row['match'] for row in replay.compare('window-paint', expected, actual))
        self.assertTrue(passed(expected))
        mutated = dict(expected, **{'test_underline_exclusions_preserve_helvetica_warning_edge':
                                    {'bounds': [6, 48], 'point': [6, 27],
                                     'first_column': 28, 'last_column': 47, 'count': 20}})
        self.assertFalse(passed(mutated))

    def test_window_focus_observations_are_typed(self):
        _, cases, expected = replay.fixture(replay.DATA, 'window-focus')
        self.assertEqual(len(cases), 6)
        self.assertEqual(expected['test_fully_visible_bounds_preserve_layout_viewport']
                         ['second'], {'x': 10, 'y': 60, 'width': 370, 'height': 390})
        passed = lambda actual: all(
            row['match'] for row in replay.compare('window-focus', expected, actual))
        self.assertTrue(passed(expected))
        mutated = dict(expected, **{'auto_sized_window_root_fills_the_window':
                                    {'size': [300, 200]}})
        self.assertFalse(passed(mutated))

    def test_native_view_state_observations_are_typed(self):
        _, cases, expected = replay.fixture(replay.DATA, 'native-view-state')
        self.assertEqual(len(cases), 11)
        self.assertEqual(
            expected['mouse_reaches_a_native_view_only_where_nothing_blocks_it']['hits'],
            ['native-1', None, None, 'native-1', None])
        passed = lambda actual: all(
            row['match'] for row in replay.compare('native-view-state', expected, actual))
        self.assertTrue(passed(expected))
        mutated = dict(expected, **{'native_view_is_drawn_in_paint_order':
                                    {'labels': ['quads (1)', 'quads (1)']}})
        self.assertFalse(passed(mutated))

    def test_taffy_cache_observations_are_typed(self):
        _, cases, expected = replay.fixture(replay.DATA, 'taffy-cache')
        self.assertEqual(len(cases), 10)
        self.assertEqual(expected['measured_leaf_is_measured_again_only_when_its_key_changes']
                         ['measured'], [False, False, True, False, True])
        passed = lambda actual: all(
            row['match'] for row in replay.compare('taffy-cache', expected, actual))
        self.assertTrue(passed(expected))
        mutated = dict(expected, **{'evicted_nodes_do_not_accumulate_when_ids_change_every_frame':
                                    {'equal': False, 'count': 64}})
        self.assertFalse(passed(mutated))

    def test_div_interaction_observations_are_typed(self):
        _, cases, expected = replay.fixture(replay.DATA, 'div-interaction')
        self.assertEqual(len(cases), 9)
        self.assertEqual(expected['grid_cols_max_content_sizes_columns_to_their_content']
                         ['origins'], [0, 100, 300])
        passed = lambda actual: all(
            row['match'] for row in replay.compare('div-interaction', expected, actual))
        self.assertTrue(passed(expected))
        mutated = dict(expected, **{'test_scrolls_to_an_item_requested_before_the_first_frame':
                                    {'offset': 0}})
        self.assertFalse(passed(mutated))

    def test_keyboard_activation_observations_are_typed(self):
        _, cases, expected = replay.fixture(replay.DATA, 'keyboard-activation')
        self.assertEqual(len(cases), 7)
        self.assertEqual(expected['keyboard_activation_fires_click_on_same_element']
                         ['clicks'], ['a'])
        passed = lambda actual: all(
            row['match'] for row in replay.compare('keyboard-activation', expected, actual))
        self.assertTrue(passed(expected))
        mutated = dict(expected, **{'keyboard_activation_does_not_leak_across_focus_change':
                                    {'clicks': ['b']}})
        self.assertFalse(passed(mutated))

    def test_tooltip_state_observations_are_typed(self):
        _, cases, expected = replay.fixture(replay.DATA, 'tooltip-state')
        self.assertEqual(len(cases), 7)
        self.assertEqual(expected['tooltip_respects_custom_show_delay']['after'], 'visible')
        passed = lambda actual: all(
            row['match'] for row in replay.compare('tooltip-state', expected, actual))
        self.assertTrue(passed(expected))
        mutated = dict(expected, **{'tooltip_waiting_for_show_is_cancelled_by_scroll':
                                    {'state': 'visible'}})
        self.assertFalse(passed(mutated))

    def test_list_insets_observations_are_typed(self):
        _, cases, expected = replay.fixture(replay.DATA, 'list-insets')
        self.assertEqual(len(cases), 7)
        self.assertEqual(expected['test_horizontal_padding_insets_items']
                         ['insets'], {'x': 10, 'width': 60, 'height': 30})
        passed = lambda actual: all(
            row['match'] for row in replay.compare('list-insets', expected, actual))
        self.assertTrue(passed(expected))
        mutated = dict(expected, **{'test_border_and_padding_inset_items':
                                    {'insets': {'x': 4, 'width': 60, 'height': 30},
                                     'maximum': 200}})
        self.assertFalse(passed(mutated))

    def test_list_remeasure_observations_are_typed(self):
        _, cases, expected = replay.fixture(replay.DATA, 'list-remeasure')
        self.assertEqual(len(cases), 6)
        self.assertEqual(expected['test_remeasure']['after'], [2, 20])
        passed = lambda actual: all(
            row['match'] for row in replay.compare('list-remeasure', expected, actual))
        self.assertTrue(passed(expected))
        mutated = dict(expected, **{'test_remeasure_item_preserves_scroll_offset':
                                    {'after': [5, 0]}})
        self.assertFalse(passed(mutated))

    def test_list_scroll_observations_are_typed(self):
        _, cases, expected = replay.fixture(replay.DATA, 'list-scroll')
        self.assertEqual(len(cases), 12)
        self.assertEqual(expected['test_follow_tail_stays_at_bottom_as_items_grow']
                         ['after'], [7, 40])
        passed = lambda actual: all(
            row['match'] for row in replay.compare('list-scroll', expected, actual))
        self.assertTrue(passed(expected))
        mutated = dict(expected, **{'test_scroll_by_positive_and_negative_distance':
                                    {'positive': [0, 0], 'negative': [0, 0],
                                     'zero': [0, 0]}})
        self.assertFalse(passed(mutated))

    def test_pixels_requires_integral_numbers(self):
        _, cases, expected = replay.fixture(replay.DATA, 'pixels-to-i32')
        self.assertEqual(len(cases), 7)
        self.assertEqual(expected['NAN'], 0)
        passed = lambda actual: all(
            row['match'] for row in replay.compare('pixels-to-i32', expected, actual))
        self.assertTrue(passed(expected))
        for mutated in (dict(expected, NAN=False), dict(expected, **{'12.9': 12.5})):
            self.assertFalse(passed(mutated))
