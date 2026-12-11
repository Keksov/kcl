#!/usr/bin/env bash
# 011_ReadonlyLocale.sh — thttpserver for a caller whose LC_ALL is readonly
# (kcl docs/dev/ro-lcall/PLAN.md, rows 5-13). The units pin `local
# LC_ALL=C` for their byte work and prefix `LC_ALL=C` on the Date; under a
# readonly LC_ALL bash refuses both with "readonly variable", and under
# `set -e` the shell ends. Each case in a child "$BASH" with `set -e` +
# inherit_errexit that makes LC_ALL readonly itself (readonly does not
# cross exec):
#   1. no socket, the unit loaded after the readonly: an ASCII request
#      parsed by ReadFrom (method, query field, body, ContentLength),
#      ContentLength of a non-ASCII Content, ths._bytes (empty, ASCII,
#      é, a 4-byte character, invalid bytes), ths._decodeParams (%XX to
#      bytes, a raw é and a raw \xff after %), SendContent of a non-ASCII
#      body (the head without Date, the bytes) — under readonly C, POSIX,
#      C.UTF-8 and ru_RU.UTF-8 (SKIP where setlocale refuses it) exactly
#      what an LC_ALL=C caller gets: lengths in bytes, an English Date; the
#      shell goes on, nothing on stderr;
#   2. the documented limit (README "A readonly LC_ALL"): under a readonly
#      C.UTF-8 ReadFrom counts characters, so a body with a non-ASCII byte
#      read from a regular file ends early ('gone'); under readonly C the
#      same body is read whole;
#   3. a server over sockets (GNU netcat or socat; SKIP without one) whose
#      shell makes LC_ALL readonly (C, C.UTF-8) and sets `set -e` +
#      inherit_errexit before Serve: the listener spawn, Accept, the drain
#      and the access log run without a message — a UTF-8 response with
#      Content-Length: 4, an ASCII POST echoed with X-Len 5, a %-encoded
#      route parameter decoded to its bytes, the access log's byte counts;
#      Serve rc 0, nothing on the server's stderr.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
KTESTS_LIB_DIR="$SCRIPT_DIR/../../../ktests"
source "$KTESTS_LIB_DIR/ktest.sh"

UNIT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
UNIT="$UNIT_DIR/thttpserver.sh"
source "$UNIT"

TEST_NAME="$(basename "$0" .sh)"
kt_test_init "$TEST_NAME" "$SCRIPT_DIR" "$@"

exec </dev/null

TMP="$(cd "$(kt_fixture_tmpdir)" && pwd)"
export THS_LIB="$SCRIPT_DIR/_ths_socket.sh"
source "$THS_LIB"
CRLF=$'\r\n'
cd "$TMP" || exit 1

kt_test_section "011: a readonly LC_ALL (set -e survives; bytes and an English Date)"

# ---- 1. the message units ---------------------------------------------------------
printf 'POST /p?q=v%%C3%%A9 HTTP/1.1\r\nHost: x\r\nContent-Length: 5\r\n\r\nhello' > "$TMP/a.req"
printf 'POST /p HTTP/1.1\r\nHost: x\r\nContent-Length: 6\r\n\r\nh\303\251llo' > "$TMP/u.req"
BODY='T=$1
DL=$(( ${EPOCHREALTIME//[!0-9]/} + 5000000 ))
THttpRequest.new R
exec {fd}<"$T/a.req"
rc=0; R.ReadFrom "$fd" "$DL" 1000 || rc=$?; st=$RESULT
exec {fd}<&-
R.Method; m=$RESULT; R.QueryField q; qv=$RESULT; R.Content; c=$RESULT; R.ContentLength; n=$RESULT
printf "read=%s/%s %s q=%s c=%s n=%s " "$rc" "$st" "$m" "$qv" "$c" "$n"
R._content = $'"'"'h\303\251\342\202\254'"'"' 2>/dev/null
R.ContentLength; printf "n2=%s " "$RESULT"
for s in "" abc $'"'"'h\303\251'"'"' $'"'"'\360\237\230\200'"'"' $'"'"'\377\376x'"'"'; do ths._bytes "$s"; printf "%s," "$__ths_b"; done
__ths_pv=("%C3%A9x" "a%2Fb" $'"'"'%\303\2511'"'"' $'"'"'\377%41'"'"' "%zz")
ths._decodeParams; printf " dec=%s " "$?"
printf "%s|" "${__ths_pv[@]}" | od -An -tx1 | tr -s " \n" " "
THttpResponse.new S
exec {fd}>"$T/resp"
S.Attach "$fd"
S.Content = $'"'"'h\303\251llo \342\202\254'"'"'
S.SendContent; printf "send=%s " "$?"
exec {fd}>&-
r=$(<"$T/resp"); h=${r%%$'"'"'\r\n\r\n'"'"'*} b=${r#*$'"'"'\r\n\r\n'"'"'}
d=""
while [[ $h == *$'"'"'\r\n'"'"'* || -n $h ]]; do
    l=${h%%$'"'"'\r\n'"'"'*}
    if [[ $l == Date:* ]]; then dl=$l; else d+="$l|"; fi
    [[ $h == *$'"'"'\r\n'"'"'* ]] && h=${h#*$'"'"'\r\n'"'"'} || h=""
done
re="^Date: (Mon|Tue|Wed|Thu|Fri|Sat|Sun), [0-3][0-9] (Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Oct|Nov|Dec) [0-9]{4} [0-2][0-9]:[0-5][0-9]:[0-6][0-9] GMT$"
[[ $dl =~ $re ]] && printf "date=ok " || printf "date=[%s] " "$dl"
printf "head=%s body=" "$d"
printf "%s" "$b" | od -An -tx1 | tr -s " \n" " "
echo END'
# child SETUP — the body after SETUP, set -e + inherit_errexit, the unit
# loaded after SETUP; stderr into $TMP/err
child() {
    "$BASH" -c "unset LC_ALL LC_CTYPE LC_TIME LANG
export KBOOL_IMAGE=off
$1
set -e; shopt -s inherit_errexit
source '$UNIT'
$BODY" _ "$TMP" 2>"$TMP/err"
}
ref=$(child "export LC_ALL=C")
kt_test_start "1. the reference (LC_ALL=C, not readonly): the parse, byte lengths, the decoded bytes, an English Date, Content-Length 10"
want='read=0/0 POST q=v'$'\303\251'' c=hello n=5 n2=6 0,3,3,4,3, dec=0  c3 a9 78 7c 61 2f 62 7c 25 c3 a9 31 7c ff 41 7c 25 7a 7a 7c date=ok head=HTTP/1.1 200 OK|Server: kcl-thttpserver|Content-Type: text/plain; charset=utf-8|Content-Length: 10|Connection: close| body= 68 c3 a9 6c 6c 6f 20 e2 82 ac END'
if [[ $ref == *"send=0 "* && ${ref/send=0 /} == "$want" ]]; then kt_test_pass ok
else kt_test_fail "got [$ref] want [$want]"; fi

usable() { [[ -z $("$BASH" -c "LC_ALL=$1; :" 2>&1) ]]; }
for L in C POSIX C.UTF-8 ru_RU.UTF-8; do
    kt_test_start "1. readonly LC_ALL=$L + set -e: the reference's answers (bytes, the English Date); the shell goes on; stderr empty"
    if [[ $L == *.UTF-8 ]] && ! usable "$L"; then kt_test_pass "SKIP: setlocale refuses $L here"; continue; fi
    r=$(child "readonly LC_ALL=$L")
    err=$(<"$TMP/err")
    if [[ $r == "$ref" && -z $err ]]; then kt_test_pass ok
    else kt_test_fail "got [$r] want [$ref] stderr [${err:0:300}]"; fi
done

# ---- 2. the documented limit of ReadFrom ---------------------------------------
BODY='DL=$(( ${EPOCHREALTIME//[!0-9]/} + 5000000 ))
THttpRequest.new R
exec {fd}<"$1/u.req"
rc=0; R.ReadFrom "$fd" "$DL" 1000 || rc=$?; st=$RESULT
exec {fd}<&-
R.ContentLength; echo "rc=$rc st=$st n=$RESULT END"'
for L in C C.UTF-8; do
    want='rc=0 st=0 n=6 END'
    [[ $L == C.UTF-8 ]] && want='rc=0 st=gone n=0 END'
    kt_test_start "2. readonly LC_ALL=$L: ReadFrom of a 6-byte body with é from a regular file -> [$want] (README: a readonly UTF-8 LC_ALL counts characters); stderr empty"
    r=$(child "readonly LC_ALL=$L")
    err=$(<"$TMP/err")
    if [[ $r == "$want" && -z $err ]]; then kt_test_pass ok
    else kt_test_fail "got [$r] want [$want] stderr [${err:0:300}]"; fi
done

# ---- 3. a server over sockets ------------------------------------------------------
SNIP='readonly LC_ALL=$RO_LC
set -e; shopt -s inherit_errexit
r_utf()  { $2.Write "aжb"; }
r_echo() { local c n; $1.Content; c="$RESULT"; $1.ContentLength; n="$RESULT"; $2.SetCustomHeader X-Len "$n"; $2.Write "$c"; }
r_key()  { $1.RouteParam key; $2.Write "[$RESULT]"; }
THttpRouter.new RT
RT.RegisterRoute /utf   GET  r_utf
RT.RegisterRoute /echo  POST r_echo
RT.RegisterRoute /k/:key GET r_key
S.Router = RT
'
T3=("3. %s: the listener spawn, Accept and the drain under the readonly LC_ALL: GET /utf -> Content-Length: 4 and the bytes of aжb"
    "3. %s: POST /echo hello -> X-Len: 5 (ContentLength) and the body"
    "3. %s: GET /k/%%C3%%A9%%2Fx -> the route parameter decoded to the bytes of é/x"
    "3. %s: the access log counts the answered bytes (4, 5, 6); Serve rc 0, LastError empty; nothing on the server's stderr")
for L in C C.UTF-8; do
    titles=()
    for t in "${T3[@]}"; do printf -v t "$t" "readonly LC_ALL=$L + set -e"; titles+=("$t"); done
    if ! ths_have_nc; then ths_skip "${titles[@]}"; continue; fi
    if ! ths_start "s$L" "$SNIP" RO_LC="$L" MAXREQ=3 IDLE_BUDGET=60; then
        for t in "${titles[@]}"; do kt_test_start "$t"; kt_test_fail "the server never listened: $(tr '\n' ' ' < "$THS_DIR/err" 2>/dev/null) $(tr '\n' ' ' < "$THS_DIR/result" 2>/dev/null)"; done
        continue
    fi
    kt_test_start "${titles[0]}"
    ths_raw "$TMP/r1" "GET /utf HTTP/1.0${CRLF}${CRLF}"; ths_split "$TMP/r1"
    if [[ $RAW_RC == 0 && $THS_HEAD == 'HTTP/1.1 200 OK'*$'\nContent-Length: 4\n'* && $THS_BODY == 'aжb' ]]; then kt_test_pass ok
    else kt_test_fail "rc=$RAW_RC head=[${THS_HEAD:0:200}] body=[$THS_BODY]"; fi
    kt_test_start "${titles[1]}"
    ths_raw "$TMP/r2" "POST /echo HTTP/1.0${CRLF}Content-Length: 5${CRLF}${CRLF}hello"; ths_split "$TMP/r2"
    if [[ $RAW_RC == 0 && $THS_HEAD == *$'\nX-Len: 5\n'* && $THS_BODY == hello ]]; then kt_test_pass ok
    else kt_test_fail "rc=$RAW_RC head=[${THS_HEAD:0:200}] body=[$THS_BODY]"; fi
    kt_test_start "${titles[2]}"
    ths_raw "$TMP/r3" "GET /k/%C3%A9%2Fx HTTP/1.0${CRLF}${CRLF}"; ths_split "$TMP/r3"
    if [[ $RAW_RC == 0 && $THS_BODY == '[é/x]' ]]; then kt_test_pass ok
    else kt_test_fail "rc=$RAW_RC head=[${THS_HEAD:0:200}] body=[$THS_BODY]"; fi
    kt_test_start "${titles[3]}"
    ths_reap 60
    ths_result rc; src=$THS_V; ths_result le; le=$THS_V
    lg=$(cut -d' ' -f5 "$THS_DIR/access.log" 2>/dev/null | tr '\n' ' ')
    serr=$(<"$THS_DIR/err")
    if [[ $src == 0 && -z $le && $lg == '4 5 6 ' && -z $serr ]]; then kt_test_pass ok
    else kt_test_fail "rc=$src le=[$le] log bytes=[$lg] stderr=[${serr:0:300}]"; fi
done

kt_test_log "011_ReadonlyLocale.sh completed"
