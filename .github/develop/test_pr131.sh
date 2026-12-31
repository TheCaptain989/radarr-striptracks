#!/bin/bash
# shellcheck disable=SC2034,SC2154

striptracks_debug=1
source /workspaces/radarr-striptracks/root/usr/local/striptracks/striptracks.sh

striptracks_pid=$$
setup_ansi_colors
log() {( while read -r; do echo -n "$(date +"%Y-%m-%d %H:%M:%S.%1N")|[$striptracks_pid]"; echo_ansi "$REPLY"; done; )}

# Build mkvmerge style JSON for track matching tests
build_striptracks_json() {
  striptracks_json=$(jq -n '
    def track($id; $type; $codec; $lang; $name; $forced; $default):
      {id: $id, type: $type, codec: $codec, properties: {language: $lang, track_name: $name, forced_track: $forced, default_track: $default}};

    {chapters: [{num_entries: 18}], tracks: [
      track(0; "video"; "AVP"; "und"; null; false; false),
      track(1; "audio"; "AC3"; "eng"; "Commentary"; false; false),
      track(2; "audio"; "FLAC"; "eng"; "Stereo"; false; true),
      track(3; "subtitles"; "SubRip/SRT"; "eng"; "English (Forced)"; false; false),
      track(4; "subtitles"; "SubRip/SRT"; "eng"; "English"; false; false),
      track(5; "subtitles"; "SubRip/SRT"; "eng"; "English"; true; false)
    ]}
  ')
  export striptracks_json
}

build_striptracks_json
striptracks_type="radarr"
striptracks_arr_version="4.0.19.2979"
STRIPTRACKS_ARGS='--audio :org --debug --subs :eng-f:eng --reorder --flags-from-names --set-default-subs :eng-f'
process_command_line "$@"
striptracks_originalLangCode=":eng"
process_org_code "striptracks_audiokeep"
process_org_code "striptracks_subskeep"
process_org_code "striptracks_default_audio"
process_org_code "striptracks_default_subtitles"

echo -e "Keeping: ${ansi_cyan}Audio${ansi_nc} $striptracks_audiokeep\t${ansi_cyan}Subtitles${ansi_nc} $striptracks_subskeep"
echo -e "Default: ${ansi_cyan}Audio${ansi_nc} $striptracks_default_audio\t\t${ansi_cyan}Subtitles${ansi_nc} $striptracks_default_subtitles"

process_mkvmerge_json
# echo "$striptracks_json_processed" | jq -c .

# Set default tracks
echo -e "${ansi_cyan}Testing map_default_tracks function...${ansi_nc}"
map_default_tracks
expectedresult="--edit track:5 --set flag-default=1 --edit track:4 --set flag-default=0 --edit track:6 --set flag-default=0"
echo -e "Expected output:\t$expectedresult"
echo -e "Processed output:\t$striptracks_mkvpropedit_default_args"
if [ "$striptracks_mkvpropedit_default_args" = "$expectedresult" ]; then
  echo -e "Default flags test ${ansi_green}passed${ansi_nc}"
else
  echo -e "Default flags test ${ansi_red}failed${ansi_nc}"
  exit 1
fi

# Reorder tracks
echo -e "${ansi_cyan}Testing determine_track_order function...${ansi_nc}"
determine_track_order
expectedresult="0:0,0:1,0:2,0:4,0:3,0:5"
echo -e "Expected output:\t$expectedresult"
echo -e "Processed output:\t$striptracks_neworder"
if [[ "$striptracks_neworder" == "$expectedresult" ]]; then
  echo -e "Track order test ${ansi_green}passed${ansi_nc}"
else
  echo -e "Track order test ${ansi_red}failed${ansi_nc}"
  exit 1
fi
