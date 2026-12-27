#!/usr/bin/env bash
# queries.sh — a small program with a list of SQL queries (kcl fv.bookmarks): the
# values of the bookmarks are texts of any kind, not folders. A query is shown,
# nothing is run.
#
#   F2       the menu of the queries: a letter, Enter or a click takes one; Ins
#            adds the query that is shown, F4 changes the list
#   Alt+X    quit
#
#   bash kcl/fv.bookmarks/examples/queries.sh            # a list for this run only
#   bash kcl/fv.bookmarks/examples/queries.sh FILE       # kept in FILE, which is made with three queries
#   ... --headless KEYS [FILE]     no terminal: the keys are the bytes in the file KEYS;
#                                  at the end the last query is printed

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/../../../kbool.sh" || exit 1
kk.uses fv.app fv.msgbox fv.bookmarks || exit 1

HEADLESS=''
if [[ ${1-} == --headless ]]; then
    HEADLESS=1
    exec {QR_OUT}>/dev/null {QR_KEYS}<"${2:?--headless needs a file with the keys}" || exit 2
    FV_APP_HEADLESS=1 FV_SCREEN_W=80 FV_SCREEN_H=24 FV_VIDEO_OUT_FD=$QR_OUT FV_KEY_FD=$QR_KEYS
    shift 2
fi

QUERY='SELECT count(*) FROM users;'

class TQueryApp : TApplication
    public
        override proc InitStatusLine
        override proc HandleEvent
end
TQueryApp.InitStatusLine() {
    TStatusLine.new qr_status 0 $(( SizeY - 1 )) "$SizeX" "$SizeY" '~F2~ Queries' kbF2 cmQueries '~Alt+X~ Exit' kbAltX cmQuit
    FV_STATUSLINE=qr_status
}
TQueryApp.HandleEvent() {
    inherited HandleEvent "$@"
    if [[ $FV_EV_WHAT == evCommand && $FV_EV_COMMAND == cmQueries ]]; then
        fv.views.clearEvent "$this"
        # the query that is shown is what `Add this query...` offers
        if queries.Execute "$FV_DESKTOP" 2 1 "$QUERY" 'New query'; then
            QUERY=$RESULT
            fv.msgbox.messageBox '%s' "$(( FV_MF_INFORMATION | FV_MF_OKBUTTON ))" -- "$QUERY"
        fi
    fi
}
build TQueryApp

TBookmarks.new queries "${1-}"
queries.noun = 'query'
# a first list, when there is none (`missing`), and for a list without a file
if ! queries.Load || [[ -z ${1-} ]]; then
    if [[ -z ${1-} || $(queries.reason) == missing ]]; then
        queries.Insert 0 item 'All users' u 'SELECT * FROM users;'
        queries.Insert 1 sub 'Orders' o
        queries.Insert 2 item 'Of today' t $'SELECT *\nFROM orders\nWHERE day = CURRENT_DATE;'
        queries.Insert 3 item 'Not paid' n "SELECT * FROM orders WHERE paid = 0 AND note LIKE '%late%';"
        if [[ -n ${1-} ]]; then queries.Save || echo "queries.sh: the list is not kept: $(queries.reason)" >&2; fi
    else
        echo "queries.sh: cannot use '$1': $(queries.reason)" >&2
        exit 1
    fi
fi

TQueryApp.new app || { echo 'queries.sh: no terminal' >&2; exit 1; }
app.Run
app.delete
queries.delete
if [[ -n $HEADLESS ]]; then printf '%s\n' "$QUERY"; fi
exit 0
