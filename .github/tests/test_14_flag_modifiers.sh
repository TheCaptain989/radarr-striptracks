#!/bin/bash

# bash_unit tests
# Track flag modifiers: h, v, t, o, and c

# Used for debugging unit tests
_log() {( while read -r; do echo "$(date +"%Y-%m-%d %H:%M:%S.%1N")|[$striptracks_pid]$REPLY"; done; )}

setup_suite() {
  source ../../root/usr/local/striptracks/striptracks.sh
  fake log :
  initialize_variables
}

setup() {
  export striptracks_audiokeep=":any"
  export striptracks_subskeep=":any"
  export striptracks_reorder="true"
  export striptracks_flags_from_names=""
  export striptracks_default_audio=""
  export striptracks_default_subtitles=""
  export striptracks_mkvmerge_default_args=""
  export striptracks_mkvpropedit_default_args=""
}

# Build mkvmerge style JSON with one plain and one special track of each type
# Arguments: mkvmerge flag to set on tracks 1 and 3 (may be blank), name of tracks 1 and 3
build_json() {
  striptracks_json=$(jq -n --arg flag "$1" --arg name "$2" '
    def track($id; $type; $name; $flags):
      {id: $id, type: $type, codec: "x", properties: ({language: "eng", track_name: $name, forced_track: false, default_track: false} + $flags)};
    (if $flag == "" then {} else {($flag): true} end) as $flags |

    {chapters: [], tracks: [
      track(0; "video"; null; {}),
      track(1; "audio"; $name; $flags),
      track(2; "audio"; "English"; {}),
      track(3; "subtitles"; $name; $flags),
      track(4; "subtitles"; "English"; {})
    ]}
  ')
  export striptracks_json
}

# Arguments: language codes for both audio and subtitles, expected kept track IDs, message
assert_kept() {
  striptracks_audiokeep="$1"
  striptracks_subskeep="$1"
  process_mkvmerge_json
  assert_equals "$2" "$(echo "$striptracks_json_processed" | jq -r '[.tracks[] | select(.striptracks_keep) | .id] | join(",")')" "$1 $3"
}

test_modifiers_select_by_flag() {
  local item
  for item in h:flag_hearing_impaired v:flag_visual_impaired t:flag_text_descriptions o:flag_original c:flag_commentary; do
    build_json "${item#*:}" "Track"
    assert_kept ":eng+${item%%:*}" "0,1,3" "$item"
    assert_kept ":eng-${item%%:*}" "0,2,4" "$item"
  done
}

test_modifiers_reorder_and_default() {
  build_json "flag_hearing_impaired" "Track"
  striptracks_audiokeep=":eng-h:eng"
  striptracks_subskeep=":eng-h:eng"
  striptracks_default_subtitles=":eng-h"
  process_mkvmerge_json
  determine_track_order
  map_default_tracks
  assert_equals "0:0,0:2,0:1,0:4,0:3" "$striptracks_neworder"
  assert_equals "--default-track-flag 4:1 --default-track-flag 3:0" "$striptracks_mkvmerge_default_args"
}

test_names_recognized() {
  local item
  striptracks_flags_from_names="true"
  for item in "h:English (SDH)" "h:hearing impaired" "v:Visually Impaired" "v:English Audio Description" "v:Descriptive Audio" "c:Director's Commentary"; do
    build_json "" "${item#*:}"
    assert_kept ":eng+${item%%:*}" "0,1,3" "$item"
    assert_kept ":eng-${item%%:*}" "0,2,4" "$item"
  done
}

test_names_not_recognized() {
  local item
  striptracks_flags_from_names="true"
  for item in "h:Non-SDH" "h:English CC" "h:HI" "c:No Commentary" "c:Without Commentary" "o:Original" "t:Text Descriptions" "d:Default"; do
    build_json "" "${item#*:}"
    assert_kept ":eng-${item%%:*}" "0,1,2,3,4" "$item"
  done
}

test_names_ignored_without_option() {
  build_json "" "Commentary (SDH)"
  assert_kept ":eng-hc" "0,1,2,3,4"
}

# Place both forced and SDH tracks last (see issue #132)
test_forced_and_sdh_last() {
  striptracks_flags_from_names="true"
  striptracks_subskeep=":eng-fh:eng"
  striptracks_json=$(jq -n '{tracks: ([{id: 0, type: "audio", codec: "x", properties: {language: "eng"}}] +
    (["English (Forced)", "English", "English (SDH)", "English [Stripped]"] | to_entries |
    map({id: (.key + 1), type: "subtitles", codec: "x", properties: {language: "eng", track_name: .value}})))}')
  process_mkvmerge_json
  determine_track_order
  assert_equals "0:0,0:2,0:4,0:1,0:3" "$striptracks_neworder"
}

# All set flags are listed together in the debug log
test_flags_logged() {
  striptracks_flags_from_names="true"
  striptracks_json=$(jq -n '{tracks: [
    {id: 0, type: "audio", codec: "x", properties: {language: "eng", default_track: false, forced_track: false, enabled_track: true}},
    {id: 1, type: "subtitles", codec: "x", properties: {language: "eng", track_name: "SDH", default_track: true, flag_commentary: true, flag_original: false, forced_track: true}}
  ]}')
  process_mkvmerge_json
  assert_equals "Debug|Parsing track ID:0 Type:audio Name:null Lang:eng Codec:x" "$(echo "$striptracks_json_processed" | jq -r '.tracks[0].striptracks_debug_log')"
  assert_equals "Debug|Parsing track ID:1 Type:subtitles Name:SDH Lang:eng Codec:x Flags:default,commentary,forced Flags from name:hearing_impaired" "$(echo "$striptracks_json_processed" | jq -r '.tracks[1].striptracks_debug_log')"
}

teardown_suite() {
  unset striptracks_exitstatus
}
