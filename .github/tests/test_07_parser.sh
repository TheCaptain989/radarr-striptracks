#!/bin/bash

# bash_unit tests
# Tests for parse_language_codes_to_json

setup_suite() {
  source ../../root/usr/local/striptracks/striptracks.sh
  initialize_variables
}

test_parser_empty() {
  local out
  out=$(parse_language_codes_to_json "")
  assert_equals '[{"lang":"mis","limit":-1,"mods":[],"match":null},{"lang":"zxx","limit":-1,"mods":[],"match":null}]' "$(echo "$out" | jq -crM '.')"
}

test_parser_basic_counts() {
  local out
  out=$(parse_language_codes_to_json ":eng:fra+2")
  assert_equals "-1" "$(echo "$out" | jq -crM '.[] | select(.lang == "eng") | .limit')"
  assert_equals "2" "$(echo "$out" | jq -crM '.[] | select(.lang == "fra") | .limit')"
}

test_parser_forced_and_default() {
  local out
  out=$(parse_language_codes_to_json ":eng+f:fra+d")
  assert_equals "-1" "$(echo "$out" | jq -crM '.[] | select(.lang == "eng" and .mods[].forced) | .limit')"
  assert_equals "-1" "$(echo "$out" | jq -crM '.[] | select(.lang == "fra" and .mods[].default) | .limit')"
}

test_parser_name_match() {
  local out
  out=$(parse_language_codes_to_json ":eng-f=comment")
  assert_equals "comment" "$(echo "$out" | jq -crM '.[] | select(.lang == "eng" and .mods[].forced == false).match')"
}

test_parser_combined_modifiers() {
  local out
  out=$(parse_language_codes_to_json ":eng+fd:fra-fd" "subtitles")
  assert_equals '[{"forced":true},{"default":true}]' "$(echo "$out" | jq -crM '.[0].mods')"
  assert_equals '[{"forced":false},{"default":false}]' "$(echo "$out" | jq -crM '.[1].mods')"
}

test_parser_all_modifiers() {
  local out
  out=$(parse_language_codes_to_json ":eng+fdhvtoc2:fra-hc" "subtitles")
  assert_equals '[{"forced":true},{"default":true},{"hearing_impaired":true},{"visual_impaired":true},{"text_descriptions":true},{"original":true},{"commentary":true}]' "$(echo "$out" | jq -crM '.[0].mods')"
  assert_equals "2" "$(echo "$out" | jq -crM '.[0].limit')"
  assert_equals '[{"hearing_impaired":false},{"commentary":false}]' "$(echo "$out" | jq -crM '.[1].mods')"
}

teardown_suite() {
  unset striptracks_exitstatus
}