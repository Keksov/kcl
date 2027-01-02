#!/usr/bin/env bash
# 005_Get.sh - Count and Get over the stand-in for ssh: the sums, what comes and under which index a reason stands, a connection
# that goes in the middle, where the staging folder is, and that nothing is left.
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fms_testlib.sh"
fms_init "$(basename "$0" .sh)" "$@"
server
stubs
source "$FMS_KCL/tremote/tests/trm_get.sh"
mkdir -p "$TMP/d/t/u" "$TMP/d/none"; D=$(cd "$TMP/d" && pwd -P)
printf 12345 > "$D/a b"; printf 123 > "$D/t/one"; printf 1234 > "$D/t/u/two"; : > "$D/-z"
head -c 300000 /dev/urandom > "$D/big"
fs
opn "me@h:$D"; rd "$P"
TOS=0
# g NAME... - Get of these entries of P into TO, a new folder: R, WHYS = `INDEX:NAME: REASON|` of each that has one; GOTP 1: $TO is as it is there
g() {
    local i
    TOS=$(( TOS + 1 )) TO=$TMP/to/$TOS
    mkdir -p "$TO"
    NM=("$@") WHY_=(old old old old old old old old)
    c Get "$P" NM "$TO" WHY_
    WHYS=''
    for i in "${!WHY_[@]}"; do WHYS+="$i:${NM[i]-}: ${WHY_[i]}|"; done
}
beside() { ls -A "$TMP/to" | grep -vxE '[0-9]+' || :; }

kt_test_section "005: Count"
NM=(t 'a b'); c Count "$P" NM; is "a folder and a file" "$R" '0 3 2 0 12 0'
NM=(); c Count "$P" NM; is "no names: all that is in it" "$R" '0 5 3 0 300012 0'
NM=(-z); c Count "$P" NM; is "a name like an option" "$R" '0 1 0 0 0 0'
NM=(gone); c Count "$P" NM; x=$R; NM=(a/b); c Count "$P" NM; is "a name that is none: a reason, and no Esc" "$R" '1 the server cannot be asked that'
"__FV_FS_R_$O.Close"; NM=(t); c Count "$P" NM; is "the connection has gone: made again" "$R" '0 2 2 0 7 0'

kt_test_section "005: Get"
eval "t_s_$(declare -f tjob.stage)"; tjob.stage() { STAGE+="$*|"; t_s_tjob.stage "$@"; }
STAGE=''
g t 'a b' -z big; is "folders and files" "$R $WHYS" '0 '
sound "$D"; is "... they are as there" "$BAD" ''; is "... all of them" "$(cd "$TO" && find . | LC_ALL=C sort | tr '\n' ' ')" '. ./-z ./a b ./big ./t ./t/one ./t/u ./t/u/two '
is "... nothing is left beside the folder" "$(beside)" ''
is "... its staging folder was on the same disk, beside the folder" "$STAGE" "-p $TMP/to|"
g 'a b' gone t; is "a name that has gone: its own index, the others come" "${R} ${WHYS%%: *}" '0 1:gone'; is "... " "$(ls "$TO" | tr '\n' ' ')" 'a b t '
g; is "no names: all, in the order of the last Read" "$R $WHYS $(ls -A "$TO" | wc -l | tr -d ' ')" "0  ${#N_name[@]}"
rd "$P/none"; g; is "... of a folder that was not the last one read" "$R $WHYS $(ls -A "$TO" | wc -l | tr -d ' ')" '0  5'; rd "$P"
P=$P/none g; is "... of an empty one" "$R $WHYS $(ls -A "$TO")" '0  '
P=me@other:/x g a; is "a place of another server" "$R" '1 this is no place at the server'
# (nothing of it is the file's own content: it is not shown)
chmod 000 "$D/t/one"
if (( WIN )) || [[ $(id -u) == 0 ]]; then skip "a folder with a file that may not be read" "nobody is kept out of it here"
else g 'a b' t; is "a folder with a file that may not be read: there, with a ?" "${R} ${WHYS:0:5}" '0 1:t: ?'; is "... and it is there" "$(ls "$TO/t")" u; fi
chmod 644 "$D/t/one"
"__FV_FS_R_$O.Close"; g -z; is "the connection has gone: made again" "$R $WHYS $(ls "$TO")" '0  -z'
"__FV_FS_R_$O.Close"; fs FS_DO=end FS_AT=2
g big; has "it goes while it copies: a reason, and not whole is not there" "${R%% *}$WHYS" 1; is "... " "$(ls -A "$TO"; beside)" ''
fs; rd "$P"; is "... and the next Read connects again" "${R%% *}" 0
TO=$TMP/to/no; NM=(-z); c Get "$P" NM "$TO" WHY_; is "no such folder here: a reason, no Esc" "${R%% *}" 1
cls; ended; x=$R; kept; is "nothing is left" "$x$R" ''; over; is "... nor there" "$R" ''
t_done
kt_test_log "005_Get.sh completed"
