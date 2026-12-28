#!/bin/bash

# bash_unit tests
# Required binaries
# mkvtoolnix installed from BuildImage.yml

setup_suite() {
  source ../../root/usr/local/striptracks/striptracks.sh
  initialize_variables
  fake log :
}

test_binaries_present() {
  assert check_required_binaries
}
test_missing_mkvmerge() {
  mv /usr/bin/mkvmerge /usr/bin/mkvmerge.bak
  assert_status_code 4 "check_required_binaries 2>/dev/null" && \
  assert_matches "^Error\|/usr/bin/mkvmerge is required" "$(check_required_binaries 2>&1)"
  mv /usr/bin/mkvmerge.bak /usr/bin/mkvmerge
}

test_missing_mkvpropedit() {
  mv /usr/bin/mkvpropedit /usr/bin/mkvpropedit.bak
  assert_status_code 4 "check_required_binaries 2>/dev/null" && \
  assert_matches "^Error\|/usr/bin/mkvpropedit is required" "$(check_required_binaries 2>&1)"
  mv /usr/bin/mkvpropedit.bak /usr/bin/mkvpropedit
}

test_missing_sqlite() {
  mv /usr/bin/sqlite3 /usr/bin/sqlite3.bak
  assert_status_code 4 "check_required_binaries 2>/dev/null" && \
  assert_matches "^Error\|/usr/bin/sqlite3 is required" "$(check_required_binaries 2>&1)"
  mv /usr/bin/sqlite3.bak /usr/bin/sqlite3
}
