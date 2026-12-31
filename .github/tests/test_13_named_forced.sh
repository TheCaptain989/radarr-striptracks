#!/bin/bash

# bash_unit tests
# Forced subtitles identified by track name

# Used for debugging unit tests
_log() {( while read -r; do echo "$(date +"%Y-%m-%d %H:%M:%S.%1N")|[$striptracks_pid]$REPLY"; done; )}

setup_suite() {
  source ../../root/usr/local/striptracks/striptracks.sh
  fake log :
  initialize_variables
}

setup() {
  export striptracks_audiokeep=":eng"
  export striptracks_subskeep=":eng-f:eng:ger"
  export striptracks_reorder="true"
  export striptracks_flags_from_names="true"
  export striptracks_default_audio=""
  export striptracks_default_subtitles=""
  export striptracks_mkvmerge_default_args=""
  export striptracks_mkvpropedit_default_args=""
}

# Build mkvmerge style JSON. Arguments: name of track 2, forced flag of track 2, name of track 1
build_json() {
  striptracks_json=$(jq -n --arg name "$1" --argjson forced "$2" --arg audio "${3:-English}" '
    def track($id; $type; $lang; $name; $forced):
      {id: $id, type: $type, codec: "x", properties: {language: $lang, track_name: $name, forced_track: $forced, default_track: false}};

    {chapters: [], tracks: [
      track(0; "video"; "und"; null; false),
      track(1; "audio"; "eng"; $audio; false),
      track(2; "subtitles"; "eng"; $name; $forced),
      track(3; "subtitles"; "eng"; "English"; false),
      track(4; "subtitles"; "ger"; null; false)
    ]}
  ')
  export striptracks_json
}

test_reorder_forced_flag() {
  build_json "English" true
  process_mkvmerge_json
  determine_track_order
  assert_equals "0:0,0:1,0:3,0:2,0:4" "$striptracks_neworder"
}

test_reorder_forced_name() {
  build_json "English (Forced)" false
  process_mkvmerge_json
  determine_track_order
  assert_equals "0:0,0:1,0:3,0:2,0:4" "$striptracks_neworder"
}

test_reorder_not_forced_names() {
  local name
  for name in "English" "English (Non-Forced)" "Not forced" "Unforced" "Reinforced"; do
    build_json "$name" false
    process_mkvmerge_json
    determine_track_order
    assert_equals "0:0,0:1,0:2,0:3,0:4" "$striptracks_neworder" "$name"
  done
}

test_default_subs_skips_forced_name() {
  striptracks_default_subtitles=":eng-f"
  build_json "English (Forced)" false
  process_mkvmerge_json
  map_default_tracks
  assert_matches "--default-track-flag 3:1.*" "$striptracks_mkvmerge_default_args"
}

test_forced_name_selection() {
  build_json "English (Forced)" false
  striptracks_subskeep=":eng-f"
  process_mkvmerge_json
  assert_equals "0,1,3" "$(echo "$striptracks_json_processed" | jq -r '[.tracks[] | select(.striptracks_keep) | .id] | join(",")')"
  striptracks_subskeep=":eng+f"
  process_mkvmerge_json
  assert_equals "0,1,2" "$(echo "$striptracks_json_processed" | jq -r '[.tracks[] | select(.striptracks_keep) | .id] | join(",")')"
}

test_forced_name_ignored_without_option() {
  striptracks_flags_from_names=""
  build_json "English (Forced)" false
  striptracks_default_subtitles=":eng-f"
  process_mkvmerge_json
  determine_track_order
  map_default_tracks
  assert_equals "0:0,0:1,0:2,0:3,0:4" "$striptracks_neworder"
  assert_matches "--default-track-flag 2:1.*" "$striptracks_mkvmerge_default_args"
  striptracks_subskeep=":eng+f"
  process_mkvmerge_json
  assert_equals "0,1" "$(echo "$striptracks_json_processed" | jq -r '[.tracks[] | select(.striptracks_keep) | .id] | join(",")')"
}

test_audio_name_is_ignored() {
  build_json "English" false "English (Forced)"
  process_mkvmerge_json
  assert_equals "false" "$(echo "$striptracks_json_processed" | jq -r '.tracks[1].forced')"
}

teardown_suite() {
  unset striptracks_exitstatus
}
