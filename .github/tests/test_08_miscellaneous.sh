#!/bin/bash

# bash_unit tests
# Miscellaneous checks

# Used for debugging unit tests
_log() {( while read -r; do echo "$(date +"%Y-%m-%d %H:%M:%S.%1N")|[$striptracks_pid]$REPLY"; done; )}

setup_suite() {
  source ../../root/usr/local/striptracks/striptracks.sh
  initialize_variables
  fake log :
}

test_org_code_in_audio() {
  fake check_compat :
  striptracks_type="radarr"
  striptracks_audiokeep=":eng:org"
  striptracks_originalLangCode=":jpn"
  process_org_code striptracks_audiokeep
  assert_equals ":eng:jpn" "$striptracks_audiokeep"
}

test_org_code_in_default_subtitles() {
  fake check_compat :
  striptracks_type="radarr"
  striptracks_default_subtitles=":org"
  striptracks_originalLangCode=":eng"
  process_org_code striptracks_default_subtitles
  assert_equals ":eng" "$striptracks_default_subtitles"
}

# Modifiers must be copied to every ISO code of the original language (see issue #136)
test_org_code_modifiers() {
  fake check_compat :
  local item
  striptracks_originalLangCode=":rum:ron"
  for item in \
    ":org|:rum:ron" \
    ":org-h|:rum-h:ron-h" \
    ":eng:org+1d:und|:eng:rum+1d:ron+1d:und" \
    ":org-h:org:any+f|:rum-h:ron-h:rum:ron:any+f" \
    ":org-f=Director's Cut & More:eng|:rum-f=Director's Cut & More:ron-f=Director's Cut & More:eng"; do
    striptracks_audiokeep="${item%%|*}"
    process_org_code striptracks_audiokeep
    assert_equals "${item#*|}" "$striptracks_audiokeep" "Failed item: ${item%%|*}"
  done
}

# Modifiers must not be moved to the preceding code when the original language is unknown
test_org_code_modifiers_without_original_language() {
  fake check_compat :
  striptracks_originalLangCode=""
  striptracks_audiokeep=":eng:org-h"
  process_org_code striptracks_audiokeep
  assert_equals ":eng" "$striptracks_audiokeep"
}

# Hearing impaired tracks must be removed when mkvmerge reports the first ISO code (see issue #136)
test_org_code_modifiers_select_tracks() {
  fake check_compat :
  striptracks_originalLangCode=":rum:ron"
  export striptracks_debug=0 striptracks_audiokeep=":org" striptracks_subskeep=":org-h"
  process_org_code striptracks_audiokeep
  process_org_code striptracks_subskeep
  export striptracks_json='{"tracks":[{"id":0,"type":"audio","codec":"x","properties":{"language":"rum"}},{"id":1,"type":"subtitles","codec":"x","properties":{"language":"rum","flag_hearing_impaired":true}},{"id":2,"type":"subtitles","codec":"x","properties":{"language":"rum"}}]}'
  process_mkvmerge_json
  assert_equals "0,2" "$(echo "$striptracks_json_processed" | jq -crM '[.tracks[] | select(.striptracks_keep) | .id] | join(",")')"
}

test_track_reorder() {
  export striptracks_json_processed='{"tracks":[{"id":0,"type":"video","language":"und","striptracks_keep":true},{"id":1,"type":"audio","language":"eng","name":"name","striptracks_keep":true},{"id":2,"type":"subtitles","language":"fra","name":"comment forced","forced":true,"striptracks_keep":true},{"id":3,"type":"subtitles","language":"eng","name":"comment","forced":false,"striptracks_keep":true}]}'  
  export striptracks_audiokeep=":eng"
  export striptracks_subskeep=":eng:fra"
  export striptracks_reorder="true"
  determine_track_order
  assert_equals "0:0,0:1,0:3,0:2" "$striptracks_neworder"
}

test_map_default_with_skip_flag() {
  fake execute_mkv_command :
  export striptracks_json_processed='{"tracks":[{"id":0,"type":"video","language":"und","striptracks_keep":true},{"id":1,"type":"audio","language":"eng","name":"name","striptracks_keep":true},{"id":2,"type":"subtitles","language":"eng","name":"comment forced","forced":true,"striptracks_keep":true},{"id":3,"type":"subtitles","language":"eng","name":"comment","forced":false,"striptracks_keep":true}]}'
  export striptracks_default_subtitles=":eng-f"
  map_default_tracks
  assert_matches '--default-track-flag 3:1 --default-track-flag 2:0' "$striptracks_mkvmerge_default_args"
  assert_matches '--edit track:4 --set flag-default=1 --edit track:3 --set flag-default=0' "$striptracks_mkvpropedit_default_args"
}

test_map_default_with_name() {
  fake execute_mkv_command :
  export striptracks_json_processed='{"tracks":[{"id":0,"type":"video","language":"und","striptracks_keep":true},{"id":1,"type":"audio","language":"eng","name":"name","striptracks_keep":true},{"id":2,"type":"subtitles","language":"eng","name":"comment forced","forced":true,"striptracks_keep":true},{"id":3,"type":"subtitles","language":"eng","name":"comment","forced":false,"striptracks_keep":true}]}'
  export striptracks_default_subtitles=":eng=comment"
  map_default_tracks
  assert_matches '--default-track-flag 2:1 --default-track-flag 3:0' "$striptracks_mkvmerge_default_args"
  assert_matches '--edit track:3 --set flag-default=1 --edit track:4 --set flag-default=0' "$striptracks_mkvpropedit_default_args"
}

test_map_default_with_name_and_skip() {
  fake execute_mkv_command :
  export striptracks_json_processed='{"tracks":[{"id":0,"type":"video","language":"und","striptracks_keep":true},{"id":1,"type":"audio","language":"eng","name":"name","striptracks_keep":true},{"id":2,"type":"subtitles","language":"eng","name":"comment forced","forced":true,"striptracks_keep":true},{"id":3,"type":"subtitles","language":"eng","name":"comment","forced":false,"striptracks_keep":true}]}'
  export striptracks_default_subtitles=":eng-f=comment"
  map_default_tracks
  assert_matches '--default-track-flag 3:1 --default-track-flag 2:0' "$striptracks_mkvmerge_default_args"
  assert_matches '--edit track:4 --set flag-default=1 --edit track:3 --set flag-default=0' "$striptracks_mkvpropedit_default_args"
}

test_map_default_multiple_codes() {
  fake execute_mkv_command :
  export striptracks_json_processed='{"tracks":[{"id":0,"type":"video","language":"und","striptracks_keep":true},{"id":1,"type":"audio","language":"eng","name":"name","striptracks_keep":true},{"id":2,"type":"audio","language":"fra","name":"comment forced","forced":true,"striptracks_keep":true},{"id":3,"type":"subtitles","language":"eng","name":"comment","forced":false,"striptracks_keep":true}]}'
  export striptracks_default_audio=":dut:fra"
  map_default_tracks
  assert_matches '--default-track-flag 2:1 --default-track-flag 1:0' "$striptracks_mkvmerge_default_args"
  assert_matches '--edit track:3 --set flag-default=1 --edit track:2 --set flag-default=0' "$striptracks_mkvpropedit_default_args"
}

test_process_mkvmerge_json_keeps_matching_tracks() {
  export striptracks_debug=0
  export striptracks_json='{"tracks":[{"id":0,"type":"video","codec":"avc1","properties":{"language":null,"track_name":""}},{"id":1,"type":"audio","codec":"aac","properties":{"language":"eng","track_name":"English","default_track":true,"forced_track":false}},{"id":2,"type":"audio","codec":"aac","properties":{"language":"fra","track_name":"French","default_track":false,"forced_track":false}},{"id":3,"type":"subtitles","codec":"subrip","properties":{"language":"eng","track_name":"English","default_track":true,"forced_track":false}},{"id":4,"type":"subtitles","codec":"subrip","properties":{"language":"fra","track_name":"French","default_track":false,"forced_track":false}}]}'
  export striptracks_audiokeep=":eng"
  export striptracks_subskeep=":eng"
  process_mkvmerge_json
  # Check that English audio is kept
  assert_equals "true" "$(echo "$striptracks_json_processed" | jq -crM '.tracks[] | select(.type == "audio" and .language == "eng") | .striptracks_keep')"
  # Check that French audio is not kept
  assert_equals "false" "$(echo "$striptracks_json_processed" | jq -crM '.tracks[] | select(.type == "audio" and .language == "fra") | .striptracks_keep')"
  # Check that English subtitles are kept
  assert_equals "true" "$(echo "$striptracks_json_processed" | jq -crM '.tracks[] | select(.type == "subtitles" and .language == "eng") | .striptracks_keep')"
}

test_process_mkvmerge_json_handles_forced_subtitles() {
  export striptracks_debug=0
  export striptracks_json='{"tracks":[{"id":0,"type":"video","codec":"avc1","properties":{"language":null,"track_name":""}},{"id":1,"type":"audio","codec":"aac","properties":{"language":"eng","track_name":"English","default_track":true,"forced_track":false}},{"id":2,"type":"subtitles","codec":"subrip","properties":{"language":"eng","track_name":"English (Forced)","default_track":false,"forced_track":true}},{"id":3,"type":"subtitles","codec":"subrip","properties":{"language":"eng","track_name":"English","default_track":true,"forced_track":false}}]}'
  export striptracks_audiokeep=":eng"
  export striptracks_subskeep=":eng-f"
  process_mkvmerge_json
  # Check that forced English subtitle (track 2) is excluded
  assert_equals "false" "$(echo "$striptracks_json_processed" | jq -crM '.tracks[] | select(.type == "subtitles" and .language == "eng" and .forced == true) | .striptracks_keep')"
}

test_process_mkvmerge_json_complex_modifiers() {
  export striptracks_debug=0
  export striptracks_json='{"tracks":[{"id":0,"type":"video","codec":"avc1","properties":{"language":null,"track_name":""}},{"id":1,"type":"audio","codec":"aac","properties":{"language":"eng","track_name":"English","default_track":true,"forced_track":false}},{"id":2,"type":"audio","codec":"aac","properties":{"language":"eng","track_name":"English (Forced)","default_track":false,"forced_track":true}},{"id":3,"type":"audio","codec":"aac","properties":{"language":"eng","track_name":"English (Forced)","default_track":false,"forced_track":true}},{"id":4,"type":"audio","codec":"aac","properties":{"language":"fra","track_name":"French","default_track":false,"forced_track":false}},{"id":5,"type":"audio","codec":"aac","properties":{"language":"fra","track_name":"French Alt","default_track":false,"forced_track":false}},{"id":6,"type":"audio","codec":"aac","properties":{"language":"fra","track_name":"French 3","default_track":false,"forced_track":false}}]}'
  export striptracks_audiokeep=":eng+f:fra+1"
  export striptracks_subskeep=""
  process_mkvmerge_json
  # Check that all forced English audio tracks are kept (forced modifier)
  assert_equals "2" "$(echo "$striptracks_json_processed" | jq -crM '[.tracks[] | select(.type == "audio" and .language == "eng" and .forced == true and .striptracks_keep)] | length')"
  # Check that exactly 1 French audio track is kept (limit modifier)
  assert_equals "1" "$(echo "$striptracks_json_processed" | jq -crM '[.tracks[] | select(.type == "audio" and .language == "fra" and .striptracks_keep)] | length')"
  # Check that non-forced English is not kept
  assert_equals "false" "$(echo "$striptracks_json_processed" | jq -crM '.tracks[] | select(.type == "audio" and .language == "eng" and .forced == false) | .striptracks_keep')"
}

# Build mkvmerge style JSON for track matching tests
build_json() {
  striptracks_json=$(jq -n '
    def track($id; $type; $lang; $name; $forced; $default):
      {id: $id, type: $type, codec: "x", properties: {language: $lang, track_name: $name, forced_track: $forced, default_track: $default}};

    {chapters: [], tracks: [
      track(0; "video"; "und"; null; false; false),
      track(1; "audio"; "eng"; "Commentary"; false; false),
      track(2; "audio"; "eng"; "Stereo"; false; true),
      track(3; "subtitles"; "eng"; null; false; false),
      track(4; "subtitles"; "eng"; "English"; true; false),
      track(5; "subtitles"; "eng"; "English SDH"; false; true),
      track(6; "subtitles"; "eng"; "Signs SDH"; true; true),
      track(7; "subtitles"; "fra"; "French SDH"; false; false)
    ]}
  ')
  export striptracks_json
}

# Arguments: audio codes, subtitles codes, expected kept track IDs, expected track order
track_match() {
  export striptracks_debug=0 striptracks_reorder="true"
  export striptracks_audiokeep="$1"
  export striptracks_subskeep="$2"
  build_json
  process_mkvmerge_json
  determine_track_order
  assert_equals "$3" "$(echo "$striptracks_json_processed" | jq -crM '[.tracks[] | select(.striptracks_keep) | .id] | join(",")')" "Wrong tracks kept: $1 $2"
  assert_equals "$4" "${striptracks_neworder//0:/}" "Wrong track order: $1 $2"
}

test_match_name() {
  track_match ":eng" ":eng=sdh" "0,1,2,5,6" "0,1,2,5,6"
  track_match ":eng" ":any=SDH" "0,1,2,5,6,7" "0,1,2,5,6,7"
  track_match ":eng=stereo" ":eng=none" "0,2" "0,2"
}

test_match_name_order() {
  track_match ":eng=stereo:eng" ":fra:eng=sdh:eng" "0,1,2,3,4,5,6,7" "0,2,1,7,5,6,3,4"
}

test_match_combined_modifiers() {
  track_match ":eng" ":eng+fd" "0,1,2,6" "0,1,2,6"
  track_match ":eng" ":eng-fd" "0,1,2,3" "0,1,2,3"
  track_match ":eng" ":eng+f:eng+d" "0,1,2,4,5,6" "0,1,2,4,6,5"
}

test_match_limit() {
  track_match ":eng" ":eng+1" "0,1,2,3" "0,1,2,3"
  # Kept tracks that do not match a code must not count towards its limit
  track_match ":eng" ":eng+f:fra+1" "0,1,2,4,6,7" "0,1,2,4,6,7"
}

test_match_audio_fallback() {
  # The default audio track is kept when no audio track matches the name
  # The fallback track matches no code, so it is not part of the new track order
  track_match ":eng=none" ":fra" "0,2,7" "0,7"
}

test_chapters_logged() {
  export striptracks_debug=0 striptracks_audiokeep=":eng" striptracks_subskeep=":eng"
  build_json
  process_mkvmerge_json
  assert_equals "null" "$(echo "$striptracks_json_processed" | jq -crM '.striptracks_log')" "Chapters logged for video without chapters"
  # Only the first entry is logged, and the track data must not be duplicated
  striptracks_json=$(echo "$striptracks_json" | jq -c '.chapters = [{num_entries: 18}, {num_entries: 5}]')
  process_mkvmerge_json
  assert_equals "Info|Chapters: 18" "$(echo "$striptracks_json_processed" | jq -crM '.striptracks_log')"
}

teardown() {
  unset striptracks_json striptracks_json_processed striptracks_audiokeep striptracks_default_subtitles striptracks_neworder striptracks_mkvmerge_default_args striptracks_mkvpropedit_default_args
}
