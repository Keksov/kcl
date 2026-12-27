#!/usr/bin/env bash
# 016_Example.sh - examples/queries.sh, a program whose bookmarks are SQL queries, run
# headless as a user runs it: the class works without kfm, and a value that is no place comes
# back byte for byte. Each run is under timeout(1); without one: SKIP: ENV.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fvb_menulib.sh"
fvbm_init "$(basename "$0" .sh)" "$@"
EX=$FVB_MENU_DIR/../examples/queries.sh
e=$'\e' F2=$'\e[12~' INS=$'\e[2~'

# ex KEYS [FILE] — REPLY = rc, what it printed, what stood on stderr
ex() {
    printf '%s' "$1" > "$TMP/keys"
    REPLY=$("$KT_TIMEOUT" -k 5 120 "$BASH" "$EX" --headless "$TMP/keys" "${@:2}" 2> "$TMP/ex.err" < /dev/null; printf 'rc %s' "$?")
    REPLY+=$(< "$TMP/ex.err")
}

kt_test_section "016: the example"
if ! kt_need_timeout; then skip "$KT_TIMEOUT_WHY" 'the example'; else
ex "${F2}ot"$'\r'"${e}x"; ck "without a file: a letter opens the submenu, a letter takes the query of three lines" $'SELECT *\nFROM orders\nWHERE day = CURRENT_DATE;\nrc 0'
ex "${F2}on"$'\r'"${F2}${INS}"$'\r'"${e}x" "$TMP/q"; ck "with a new file: a query with % and quotes" $'SELECT * FROM orders WHERE paid = 0 AND note LIKE \'%late%\';\nrc 0'
inf "$TMP/q"; REPLY=$RF; ck "... the file has the first list and the query that was added" "item=All users|letter=u|value=SELECT * FROM users;|sub=Orders|letter=o|item=Of today|letter=t|value=SELECT *%0AFROM orders%0AWHERE day = CURRENT_DATE;|item=Not paid|letter=n|value=SELECT * FROM orders WHERE paid = 0 AND note LIKE '%25late%25';|end=|item=New query|letter=n|value=SELECT * FROM orders WHERE paid = 0 AND note LIKE '%25late%25';|"
ex "${F2}n"$'\r'"${e}x" "$TMP/q"; ck "... and the next run takes it" $'SELECT * FROM orders WHERE paid = 0 AND note LIKE \'%late%\';\nrc 0'
printf 'my own notes\n' > "$TMP/notes"
ex "${e}x" "$TMP/notes"; REPLY+=" $(< "$TMP/notes")"; ck "a file that is something else: said, left alone" "rc 1queries.sh: cannot use '$TMP/notes': foreign my own notes"
fi

kt_test_log "016_Example.sh completed"
