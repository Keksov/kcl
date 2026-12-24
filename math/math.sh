#!/usr/bin/env bash
[[ ${__KK_UNITS[@]@a} == A* ]] || source "${BASH_SOURCE%math.sh}../../kbool.sh" || return
kk.unit math || return $__kk_unit_rc

# ===========================================================================
# math — a bash port of Free Pascal's Math unit (kcl static class).
#
# Source of truth: FPC 3.2.2 `rtl/objpas/math.pp`
#   (https://gitlab.com/freepascal.org/fpc/source/-/raw/release_3_2_2/rtl/objpas/math.pp)
# Plan / ledger: kcl/math/PLAN.md, kcl/math/math_ledger.json
#
# ---- The hybrid model ------------------------------------------------------
# FPC's Math is ~80% floating point (trig, log, exp, hyperbolic, statistics,
# financial). Bash has no float type, so this port splits the unit by
# feasibility:
#
#   Tier A  integer/decimal core  — everything bash computes EXACTLY and
#           fork-free (Min/Max/Sign/InRange/EnsureRange/DivMod/Ceil/Floor/
#           CompareValue/IfThen/SumInt/RandomRange/...). Exact FPC parity.
#   Tier B  transcendental        — delegated to a persistent `awk` float
#           engine. One fork per process (lazy), then sub-ms pipe round-trips.
#           awk == C double == FPC Double on the x86-64 targets, so results
#           match to ~1-2 ulps.
#   Tier C  FPU/precision control — no bash analogue; wontfix (see PLAN.md).
#
# ---- The float engine ------------------------------------------------------
# math._fe_start spawns ONE `awk` co-process (bash `coproc`) LAZILY, on the
# first Tier-B call, and keeps it alive for the process. math._fe writes one
# request line "op args..." and reads one "%.17g" answer line.
#
# R11 (2026-09-08) — THE ENGINE NEVER DIES, and no call is ever answered by
# silence:
#   * every division in the awk prelude goes through `_dv()`, which returns
#     +inf / -inf / nan instead of letting gawk abort on a zero denominator
#     (M1: `fmod 5 0`, `cotan 0`, `logN 1 5`, `mean` with no data, ... each
#     used to kill the co-process and answer an empty line with rc 0);
#   * `_frexp` is bounded, so `frexp inf|nan|1e308` answers instead of
#     spinning forever (M2);
#   * every argument is validated by `math._is_num` BEFORE it is written, so a
#     newline can never split one request into two and desynchronise the pipe
#     for the rest of the process (M3);
#   * the answer is read with `read -t` (`$__MATH_FE_TIMEOUT`, default 10 s):
#     a genuinely wedged engine is dropped and reported, never waited on;
#   * `inf`/`nan` tokens are normalised on the way in (gawk parses a bare
#     `inf` as 0 — it needs the sign) and on the way out (gawk emits `+inf`
#     and `-nan`), so the tokens this unit publishes are the tokens it
#     accepts (M5);
#   * awk runs under `LC_ALL=C`, so `%.17g` prints `2.5`, never `2,5` (M15);
#   * the program reaches awk through PROCESS SUBSTITUTION (`<(...)` opened
#     by the co-process's shell, then `awk -f /dev/fd/N`; launch L3.5, H44),
#     which leaves nothing on disk (M6; a FIFO substitution — FreeBSD's pkg
#     bash — is unlinked right after its open, L3.5-7). Both bashes on this
#     machine were probed and keep the substitution alive for the
#     co-process's lifetime; if it ever fails the code falls back to a temp
#     file plus an EXIT trap that CHAINS the caller's own EXIT handler
#     instead of replacing it;
#   * a restart reaps the old co-process first, so bash never prints
#     `execute_coproc: coproc [pid:MATH_FE] still exists` (M9);
#   * with no awk at all a Tier-B member is rc 1 + RESULT='' + silence (M10);
#     the whole Tier-A core is unaffected.
#
# Persistence & command substitution: a `$( math.sin ... )` subshell inherits
# a parent-started co-process and reuses it (verified: exactly one awk
# process). If the FIRST engine call is itself inside `$( )` with no prior
# start, the co-process lives only for that substitution — call `math.feStart`
# once (e.g. at script top) to guarantee a single shared engine.
#
# ---- Return contract (D3) --------------------------------------------------
# Every member is a `static proc` that answers through RESULT and prints
# NOTHING on a direct call; inside `$( )` it prints its value exactly once.
# That is `math._ret`, the unit-local form of `kk._return` — a `static func`
# would echo on EVERY call, because kklass's thin static dispatcher re-prints
# the returned value unconditionally (kcl/README.md §1.1, same pattern as
# tpath/tfile/tdirectory/dateutils). Booleans answer with their EXIT STATUS
# and carry the word true/false in RESULT (R8). Errors are rc 1 + RESULT=''
# with nothing on stdout or stderr; rc 2 is a malformed CALL (§1.2).
#
# ---- Class shape / performance ---------------------------------------------
# Pascal DSL static utility class (same pattern as dateutils/tpath/tfile):
# STRUCTURE first, method BODIES as real bash functions, then `build math`.
# The class declares NO `static var`, so every method gets the thin,
# capture-free dispatcher (fast on bash 5.2 and 5.3). Constants are therefore
# top-level __MATH_* globals (bash has no file scope), `readonly` where
# constant, assigned once per process. The engine's pid/fds are the mutable
# __MATH_FE_* globals. Internal helpers (math._dec_cmp, math._fe, ...) are
# plain functions, NOT class members: they return via REPLY / __m_* scratch
# globals and rely on dynamic scoping — zero subshells on the Tier-A paths.
# ===========================================================================

# Character semantics are part of the kcl contract (README §1.6); an empty
# environment means the C locale. math itself is ASCII-only, but a caller that
# sources it first must not inherit a broken ctype from it.
# The settings hook (kkore kk.settings; kklass/docs/dev/archive/IMAGE_PLAN.md §5)
# applies it: kk.localeDefault exports LC_CTYPE=C.UTF-8 when none of LC_ALL,
# LC_CTYPE, LANG is set.
math._settings() {
    kk.localeDefault
    return 0
}
kk.settings math._settings LC_CTYPE || return

# MATH_DIR = this folder, kept for RUN time (C19, pattern rule 5): the float
# engine's temp-file fallback (math._fe_start) probes it. KK_UNIT_DIR names
# the folder only while this unit loads, so the copy is taken before kk.uses.
MATH_DIR=$KK_UNIT_DIR
# A unit (kklass/USES_PLAN.md §7.4, phase U4): the two header lines at the
# top load kbool.sh when needed and make a repeated `source` a no-op, also
# under `set -eu` (they replaced the D7 re-source guard). Dependencies come
# through kk.uses.
kk.uses kklass_pascal || return

# ---- Mathematical + IEEE constants (readonly __MATH_* process globals) ------
# Pi/E to Extended precision (FPC values). The IEEE range constants are
# INFORMATIONAL string tokens (bash cannot overflow/denormalise a native
# float); NaN/±Inf are the literal tokens the engine emits and IsNan/IsInfinite
# recognise. They are also the tokens the engine ACCEPTS (math._is_num
# normalises them to the signed form gawk understands).
# Assigned once per process (uses U4, pattern rule 10; the same for the two
# readonly blocks below): a reload after `kk.unit --forget math` (U24') keeps
# the readonly constants instead of failing on `readonly variable` (under
# `set -e` that exited the caller). `${x@a}` is guarded by `${x+x}`: under
# `set -u` it is unbound for an unset name.
if [[ -z ${__MATH_PI+x} || ${__MATH_PI@a} != *r* ]]; then
    __MATH_PI='3.1415926535897932385'
    __MATH_E='2.7182818284590452354'
    __MATH_INFINITY='inf'
    __MATH_NEG_INFINITY='-inf'
    __MATH_NAN='nan'
    __MATH_MIN_SINGLE='1.1754943508e-38'
    __MATH_MAX_SINGLE='3.4028234664e+38'
    __MATH_MIN_DOUBLE='2.2250738585072014e-308'
    __MATH_MAX_DOUBLE='1.7976931348623157e+308'
    __MATH_MIN_EXTENDED='3.36210314311209350626e-4932'
    __MATH_MAX_EXTENDED='1.18973149535723176502e+4932'

    readonly __MATH_PI __MATH_E __MATH_INFINITY __MATH_NEG_INFINITY __MATH_NAN \
             __MATH_MIN_SINGLE __MATH_MAX_SINGLE __MATH_MIN_DOUBLE \
             __MATH_MAX_DOUBLE __MATH_MIN_EXTENDED __MATH_MAX_EXTENDED
fi

# Largest / smallest int64 — the boundary the pure-bash exact paths must not
# cross silently (M8). $(( )) is intmax_t and wraps past these.
if [[ -z ${__MATH_INT64_MAX+x} || ${__MATH_INT64_MAX@a} != *r* ]]; then
    __MATH_INT64_MAX=9223372036854775807
    __MATH_INT64_MIN=-9223372036854775808
    readonly __MATH_INT64_MAX __MATH_INT64_MIN
fi

# The engine's state (pid, fds, temp file) is set once per PROCESS like the
# constants (uses U4-G2): a reload after `kk.unit --forget math` while the
# engine runs must keep its pid/fds — reset, math._fe_start would spawn a
# SECOND `coproc MATH_FE` ("coproc [pid:MATH_FE] still exists") and leave the
# first awk running. And it is never taken from the ENVIRONMENT (U4 final
# review R1): "set in this process" is the assoc __MATH_FE_OWN, which no
# environment can supply (bash exports no arrays), so an inherited
# __MATH_FE_* — a hostile export, or a `set -a` parent whose fds this process
# does not hold — is reset here. The assoc also records what THIS process
# started: [pid] the awk, [in]/[out] its fds, [prog] the fallback temp file;
# math._fe_drop / math._fe_cleanup kill, close and remove only those, whatever
# the __MATH_FE_* scalars say. A `( )` / `$( )` subshell inherits the assoc and
# shares the co-process's fds, which is right.
# math._fe_own -> rc 0 when this shell owns the state; else it initialises the
# state (no kill, no close, no rm) and returns 1. Ownership first (R14):
# nothing subscripts __MATH_FE_OWN before it is known to be an assoc.
math._fe_own() {
    [[ ${__MATH_FE_OWN[@]@a} == A* ]] && return 0
    unset __MATH_FE_OWN
    declare -gA __MATH_FE_OWN=([pid]="" [in]="" [out]="" [prog]="")
    __MATH_FE_UP=""       # non-empty once the co-process has been spawned
    __MATH_FE_IN=""       # fd to write requests to (awk stdin)
    __MATH_FE_OUT=""      # fd to read answers from (awk stdout)
    __MATH_FE_PID=""      # awk co-process pid
    __MATH_FE_PROGFILE="" # temp file holding the awk program (fallback path only)
    __MATH_FE_TRAPPED=""  # non-empty once the EXIT trap chain has been armed
    # Answer timeout in seconds, used on the start probe always and on every call
    # when __MATH_FE_STRICT is non-empty (see math._fe for why it is not the
    # default: `read -t` costs ~410 us a call on this platform).
    __MATH_FE_TIMEOUT=10
    __MATH_FE_STRICT="${__MATH_FE_STRICT:-}"
    # Why the last engine start failed ("" when it did not): "no awk: ..." or
    # "<awk> (<path>, <its -W version line>) cannot run the engine: ...".
    # While it is set, a Tier-B call does not start the engine again (each
    # failed start can cost two start timeouts); math.feStart does (L2.7-M2,
    # Finding 8).
    MATH_FE_ERROR=""
    # The longest request line the running engine reads, in characters
    # WITHOUT the newline ("" = no limit). mawk 1.3.4 20240123 (kb-ubuntu)
    # under `-W interactive` reads stdin through a 4096-byte buffer: a request
    # of 4095 characters (4096 bytes with its newline) is answered, one of
    # 4096 is never - the engine blocks, and the calls after it too (probed
    # 2026-10-22: 4093..4095 answer, 4096 and 4097 do not). math._fe refuses
    # a longer request (rc 1) instead. mawk 1.3.4 20250131 (kb-debian) has no
    # such limit (a 360005-character request answered). So math._fe_spawn
    # sets 4095 only for a mawk whose `-W version` date is before 20250131,
    # or cannot be read; none for 20250131 and later, nor for a non-mawk awk.
    __MATH_FE_LINEMAX=""
    # The first line of `<awk> -W version` (math._fe_awk_id), cached for the
    # awk name + PATH it was taken under (__MATH_FE_AWKID_KEY).
    __MATH_FE_AWKID=""
    __MATH_FE_AWKID_KEY=""
    return 1
}
math._fe_own || :
# The awk prelude: derived functions built from awk primitives + a dispatch
# loop. Single-quoted so awk's $1/$2 fields are NOT expanded by bash.
#
# R11 — THE ENGINE NEVER DIES. gawk treats a division by zero as a FATAL
# error, so a single `1/0` anywhere in here killed the co-process and every
# later call answered an empty line (M1). Therefore: this program divides ONLY
# through _dv(), which returns the IEEE value FPC's FPU would produce with the
# zero-divide exception masked (+inf / -inf / nan). `math/tests/014` asserts
# structurally that no other `/` survives in this string.
#
# The non-finite values themselves are built in BEGIN (1e308*10 overflows to
# +inf; inf-inf is nan) rather than written as literals, because gawk parses a
# bare `inf` token as 0.
#
# PORTABLE AWK (L2.7-M). (1) The dispatch is FLAT — one `if (op==X) { S;
# fflush(); next }` per op, ERR last: mawk's parser overflowed on the old
# 81-link `else if` chain. (2) No answer may depend on how the awk orders NaN:
# mawk says nan == 0 (and <=, >=) is TRUE, gawk 5.0 orders NaN ABOVE every
# number (nan > 0), gawk 5.2+ is IEEE. So every compare that can see a NaN is
# preceded by _isnan()/_nf() (the %g spelling — `x != x` is false in mawk),
# and every loop whose bound comes from an argument (_ipow's exponent, via
# _fv/_pvf/_pmtf too) is entered only for a finite value: `_ipow(b, nan|inf)`
# looped forever on gawk (2026-10-22). _frexp's loops run only after its
# x==0/_nf(x) exit; _irate's loop is capped at 20; the N-ary loops run to NF.
# (3) mawk keeps a field such as `+inf` a STRING in a compare (`"+inf" < 0` is
# true), so a helper that compares a raw $N coerces it first (`x+=0`). (4) The
# unit sends non-finite operands as `+nan` `-nan` `+inf` `-inf`; gawk and mawk
# 1.3.4 20240123 parse them, mawk 1.3.4 20250131 (Debian 13) reads all four as
# 0, and `-0` as +0 (atan2 0 -0 must be pi; `-0.0` `-.0` `-0.` `-0e0` `-00`
# it reads as -0, probed 2026-10-22) — so the dispatch rewrites such a field
# to the BEGIN-built value first (only when the line holds "nan", "inf" or
# " -0" at all; no op name contains any of them). BWK awk (one-true-awk:
# FreeBSD, macOS) stores every computed -0 as +0 (tran.c setfval) but reads a
# field `-0` as -0, so the rewrite runs only where _NZ really is -0 (launch
# L3.5-b): _NZOK, set in BEGIN. The operands are validated
# tokens (math._is_num: an unsigned or "-" decimal, or +nan -nan +inf -inf),
# so the field test looks at the first two characters instead of matching
# regexes (L2.7-M2, Finding 5): an unsigned number costs one substr.
if [[ -z ${__MATH_AWK_PROG+x} || ${__MATH_AWK_PROG@a} != *r* ]]; then
    __MATH_AWK_PROG='
function _dv(a,b) { if (b == 0 && !_isnan(b)) { if (_isnan(a) || a == 0) return _NAN; return (a < 0 ? _NINF : _INF) } return a/b }
function _isnan(x,  s){ s=sprintf("%g",x); return (index(s,"nan") > 0) }
function _nf(x,     s){ s=sprintf("%g",x); return (index(s,"nan") > 0 || index(s,"inf") > 0) }
function _pn(x)     { if (x == 0 && !_isnan(x)) x = 0; printf "%.17g\n", x }
function _pd(x,  ax){ if (_isnan(x)) { print "nan"; return } ax=(x<0?-x:x); if (ax >= 9.2233720368547758e18) { printf "%.17g\n", x; return } if (x == 0) x = 0; printf "%d\n", x }
function _pi(       ) { return 4*atan2(1,1) }
function _tan(x     ) { return _dv(sin(x),cos(x)) }
function _hypot(x,y, t,r){ x+=0; y+=0; if(_isnan(x) || _isnan(y)) return _NAN; x=(x<0?-x:x); y=(y<0?-y:y); if(x<y){t=x;x=y;y=t} if(x==0)return 0; r=_dv(y,x); return x*sqrt(1+r*r) }
function _log10(x   ) { return _dv(log(x),log(10)) }
function _log2(x    ) { return _dv(log(x),log(2)) }
function _ipow(b,e,  r){ if(_nf(e)) return _NAN; if(e<0){b=_dv(1.0,b);e=-e} r=1.0; while(e>0){ if(e%2==1) r=r*b; e=int(_dv(e,2)); b=b*b } return r }
function _cosh(x)   { return _dv(exp(x)+exp(-x),2) }
function _sinh(x)   { return _dv(exp(x)-exp(-x),2) }
function _tnh(x,  t){ x+=0; if(_isnan(x)) return x; if(x>10)return 1; if(x<-10)return -1; if(x<0){t=exp(2*x);return _dv(t-1,1+t)} t=exp(-2*x); return _dv(1-t,1+t) }
function _asin(x)   { return atan2(x, sqrt((1-x)*(1+x))) }
function _acos(x)   { return atan2(sqrt((1-x)*(1+x)), x) }
function _arsinh(x) { x+=0; return (x<0?-1:1)*log((x<0?-x:x)+sqrt(1+x*x)) }
function _arcosh(x) { return log(x+sqrt((x-1)*(x+1))) }
function _artanh(x) { return 0.5*log(_dv(1+x,1-x)) }
function _lnxp1(x,  y,r){ x+=0; if(_isnan(x)) return x; if(x>=4) return log(1+x); y=1+x; if(y==1) return x; r=log(y); if(y>0) r+=_dv(x-(y-1),y); return r }
function _expm1(x,  u){ x+=0; if(_isnan(x)) return x; u=exp(x); if(u==1) return x; if(u-1==-1) return -1; return _dv((u-1)*x,log(u)) }
function _power(b,e){ b+=0; e+=0; if(_isnan(e)) return _NAN; if(e==0) return 1; if(b==0 && !_isnan(b) && e>0) return 0; if(!_nf(e) && e==int(e) && e<=2147483647 && e>=-2147483647) return _ipow(b,int(e)); return exp(e*log(b)) }
function _frexp(x,  a){ if(x==0 || _nf(x)){ _fr_m=x; _fr_e=0; return }
  _fr_m=x; _fr_e=0; a=(x<0?-x:x)
  while(a>=1){ if(a>=_P256){_fr_m=_fr_m*_M256;_fr_e+=256} else if(a>=_P32){_fr_m=_fr_m*_M32;_fr_e+=32} else {_fr_m=_fr_m*0.5;_fr_e+=1} a=(_fr_m<0?-_fr_m:_fr_m) }
  while(a<0.5){ if(a<_M256){_fr_m=_fr_m*_P256;_fr_e-=256} else if(a<_M32){_fr_m=_fr_m*_P32;_fr_e-=32} else {_fr_m=_fr_m*2;_fr_e-=1} a=(_fr_m<0?-_fr_m:_fr_m) } }
function _asum(    i,s){ s=0; for(i=2;i<=NF;i++) s+=$i; return s }
function _amean(      ){ return _dv(_asum(),NF-1) }
function _asumsq(  i,s){ s=0; for(i=2;i<=NF;i++) s+=$i*$i; return s }
function _atotvar(i,mu,s){ if(NF<2) return _NAN; mu=_amean(); s=0; for(i=2;i<=NF;i++) s+=($i-mu)*($i-mu); return s }
function _sgn(x){ if(_isnan(x)) return 0; return (x>0)-(x<0) }
function _fv(rate,n,pmt,pv,pt,   q,qn,f){ rate+=0; n+=0; if(rate==0 && !_isnan(rate))return -pv-pmt*n; if(_nf(n)) return _NAN; q=1+rate; qn=_ipow(q,int(n)); f=_dv(qn-1,q-1); if(pt==1)f=f*q; return -(pv*qn+pmt*f) }
function _pvf(rate,n,pmt,fv,pt,  q,qn,f){ rate+=0; n+=0; if(rate==0 && !_isnan(rate))return -fv-pmt*n; if(_nf(n)) return _NAN; q=1+rate; qn=_ipow(q,int(n)); f=_dv(qn-1,q-1); if(pt==1)f=f*q; return _dv(-(fv+pmt*f),qn) }
function _pmtf(rate,n,pv,fv,pt,  q,qn,f){ rate+=0; n+=0; if(rate==0 && !_isnan(rate))return _dv(-(fv+pv),n); if(_nf(n)) return _NAN; q=1+rate; qn=_ipow(q,int(n)); f=_dv(qn-1,q-1); if(pt==1)f=f*q; return _dv(-(fv+pv*qn),f) }
function _irate(n,pmt,pv,fv,pt,  r1,r2,dr,f1,f2,it){ it=0; r1=0.05; do{ r2=r1+0.001; f1=_fv(r1,n,pmt,pv,pt); f2=_fv(r2,n,pmt,pv,pt); dr=_dv(fv-f1,f2-f1)*0.001; r1=r1+dr; it++ }while(!((dr<0?-dr:dr)<1e-9||it>=20)); return r1 }
BEGIN { srand(); _INF=1e308*10; _NINF=-_INF; _NAN=_INF-_INF; _NZ=_dv(-1,_INF); _NZOK=(atan2(0,_NZ) > 3); _P32=2^32; _M32=2^-32; _P256=2^256; _M256=2^-256 }
{
  op=$1
  if (index($0,"nan") || index($0,"inf") || index($0," -0")) for (i=2;i<=NF;i++) { c=substr($i,1,1); if (c=="-") { c=substr($i,2,1); if (c=="n") $i=_NAN; else if (c=="i") $i=_NINF; else if (c=="0" && $i+0==0 && _NZOK) $i=_NZ } else if (c=="+") { if (substr($i,2,1)=="n") $i=_NAN; else $i=_INF } }
  if (op=="sin") { _pn(sin($2)); fflush(); next }
  if (op=="cos") { _pn(cos($2)); fflush(); next }
  if (op=="tan") { _pn(_tan($2)); fflush(); next }
  if (op=="sqrt") { _pn(sqrt($2)); fflush(); next }
  if (op=="exp") { _pn(exp($2)); fflush(); next }
  if (op=="ln") { _pn(log($2)); fflush(); next }
  if (op=="log10") { _pn(_log10($2)); fflush(); next }
  if (op=="log2") { _pn(_log2($2)); fflush(); next }
  if (op=="atan2") { _pn(atan2($2,$3)); fflush(); next }
  if (op=="pow") { _pn($2^$3); fflush(); next }
  if (op=="hypot") { _pn(_hypot($2,$3)); fflush(); next }
  if (op=="pi") { _pn(_pi()); fflush(); next }
  if (op=="sincos") { { printf "%.17g %.17g\n", sin($2), cos($2) }; fflush(); next }
  if (op=="cmp") { { a=$2+0; b=$3+0; if(_isnan(a)||_isnan(b)) print "2"; else printf "%d\n", (a<b?-1:(a>b?1:0)) }; fflush(); next }
  if (op=="cmpd") { { a=$2+0; b=$3+0; d=$4+0; e=a-b; if(_isnan(e)) print "1"; else { if(e<0)e=-e; printf "%d\n", ((!_isnan(d) && e<=d)?0:(a<b?-1:1)) } }; fflush(); next }
  if (op=="iszero") { { a=$2+0; e=$3+0; if(e==0 && !_isnan(e))e=1e-12; aa=(a<0?-a:a); printf "%s\n", ((!_isnan(aa) && !_isnan(e) && aa<=e)?"true":"false") }; fflush(); next }
  if (op=="samev") { { a=$2+0; b=$3+0; e=$4+0; if(e==0 && !_isnan(e)){ma=(a<0?-a:a);mb=(b<0?-b:b);mn=(ma<mb?ma:mb);e=mn*1e-12; if(e<1e-12)e=1e-12} if(a>b) dd=a-b; else dd=b-a; printf "%s\n", ((!_isnan(dd) && !_isnan(e) && dd<=e)?"true":"false") }; fflush(); next }
  if (op=="ceil") { { x=$2+0; if(_nf(x)) _pn(x); else { t=int(x); _pd(x>t?t+1:t) } }; fflush(); next }
  if (op=="floor") { { x=$2+0; if(_nf(x)) _pn(x); else { t=int(x); _pd(x<t?t-1:t) } }; fflush(); next }
  if (op=="roundto") { { v=$2+0; rv=_ipow(10,int($3)); q=_dv(v,rv); if(_nf(q)) _pn(q*rv); else _pn((sprintf("%.0f",q)+0)*rv) }; fflush(); next }
  if (op=="sround") { { v=$2+0; d=(NF>=3?int($3):-2); rv=_ipow(10,-d); t=v*rv; if(_nf(t)) _pn(_dv(t,rv)); else { if(t<0) r=int(t-0.5); else r=int(t+0.5); _pn(_dv(r,rv)) } }; fflush(); next }
  if (op=="fmod") { { a=$2+0; b=$3+0; if(_isnan(b) || b==0) _pn(_NAN); else if(_nf(a)) _pn(_NAN); else _pn(a-b*int(_dv(a,b))) }; fflush(); next }
  if (op=="ipow") { _pn(_ipow($2+0, int($3))); fflush(); next }
  if (op=="d2r") { _pn($2*_dv(_pi(),180.0)); fflush(); next }
  if (op=="r2d") { _pn($2*_dv(180.0,_pi())); fflush(); next }
  if (op=="g2r") { _pn($2*_dv(_pi(),200.0)); fflush(); next }
  if (op=="r2g") { _pn($2*_dv(200.0,_pi())); fflush(); next }
  if (op=="d2g") { _pn($2*_dv(200.0,180.0)); fflush(); next }
  if (op=="g2d") { _pn($2*_dv(180.0,200.0)); fflush(); next }
  if (op=="c2d") { _pn($2*360.0); fflush(); next }
  if (op=="d2c") { _pn($2*_dv(1,360.0)); fflush(); next }
  if (op=="c2g") { _pn($2*400.0); fflush(); next }
  if (op=="g2c") { _pn($2*_dv(1,400.0)); fflush(); next }
  if (op=="c2r") { _pn($2*2*_pi()); fflush(); next }
  if (op=="r2c") { _pn($2*_dv(1,2*_pi())); fflush(); next }
  if (op=="dnorm") { { x=$2+0; if(_nf(x)) _pn(_NAN); else { r=x-int(_dv(x,360))*360; if(r<0)r+=360; _pn(r) } }; fflush(); next }
  if (op=="cotan") { _pn(_dv(cos($2),sin($2))); fflush(); next }
  if (op=="sec") { _pn(_dv(1,cos($2))); fflush(); next }
  if (op=="csc") { _pn(_dv(1,sin($2))); fflush(); next }
  if (op=="asin") { _pn(_asin($2)); fflush(); next }
  if (op=="acos") { _pn(_acos($2)); fflush(); next }
  if (op=="atan") { _pn(atan2($2,1)); fflush(); next }
  if (op=="cosh") { _pn(_cosh($2)); fflush(); next }
  if (op=="sinh") { _pn(_sinh($2)); fflush(); next }
  if (op=="tanh") { _pn(_tnh($2)); fflush(); next }
  if (op=="sech") { _pn(_dv(1,_cosh($2))); fflush(); next }
  if (op=="csch") { _pn(_dv(1,_sinh($2))); fflush(); next }
  if (op=="coth") { _pn(_dv(_cosh($2),_sinh($2))); fflush(); next }
  if (op=="arsinh") { _pn(_arsinh($2)); fflush(); next }
  if (op=="arcosh") { _pn(_arcosh($2)); fflush(); next }
  if (op=="artanh") { _pn(_artanh($2)); fflush(); next }
  if (op=="arcsec") { _pn(_acos(_dv(1,$2))); fflush(); next }
  if (op=="arccsc") { _pn(_asin(_dv(1,$2))); fflush(); next }
  if (op=="arccot") { { x=$2+0; _pn((x==0 && !_isnan(x)) ? 2*atan2(1,1) : atan2(_dv(1,x),1)) }; fflush(); next }
  if (op=="arcsech") { { x=$2+0; _pn(log(_dv(1+sqrt(1-x*x),x))) }; fflush(); next }
  if (op=="arccsch") { { x=$2+0; _pn(log(_dv(1,x)+sqrt(_dv(1,x*x)+1))) }; fflush(); next }
  if (op=="arccoth") { { x=$2+0; _pn(0.5*log(_dv(x+1,x-1))) }; fflush(); next }
  if (op=="logn") { _pn(_dv(log($3),log($2))); fflush(); next }
  if (op=="lnxp1") { _pn(_lnxp1($2)); fflush(); next }
  if (op=="expm1") { _pn(_expm1($2)); fflush(); next }
  if (op=="power") { _pn(_power($2,$3)); fflush(); next }
  if (op=="frexp") { { _frexp($2+0); printf "%.17g %d\n", _fr_m, _fr_e }; fflush(); next }
  if (op=="ldexp") { _pn($2*(2^int($3))); fflush(); next }
  if (op=="asum") { _pn(_asum()); fflush(); next }
  if (op=="amean") { _pn(_amean()); fflush(); next }
  if (op=="asumsq") { _pn(_asumsq()); fflush(); next }
  if (op=="asumsandsq") { { printf "%.17g %.17g\n", _asum(), _asumsq() }; fflush(); next }
  if (op=="atotvar") { _pn(_atotvar()); fflush(); next }
  if (op=="avariance") { { n=NF-1; _pn(n<1 ? _NAN : (n==1?0:_dv(_atotvar(),n-1))) }; fflush(); next }
  if (op=="apopnvar") { { n=NF-1; _pn(n<1 ? _NAN : _dv(_atotvar(),n)) }; fflush(); next }
  if (op=="astddev") { { n=NF-1; _pn(n<1 ? _NAN : sqrt(n==1?0:_dv(_atotvar(),n-1))) }; fflush(); next }
  if (op=="apopnstddev") { { n=NF-1; _pn(n<1 ? _NAN : sqrt(_dv(_atotvar(),n))) }; fflush(); next }
  if (op=="ameanstddev") { { n=NF-1; printf "%.17g %.17g\n", _amean(), (n<1 ? _NAN : sqrt(n==1?0:_dv(_atotvar(),n-1))) }; fflush(); next }
  if (op=="anorm") { _pn(sqrt(_asumsq())); fflush(); next }
  if (op=="amoments") { { n=NF-1; if(n<1){ printf "%.17g %.17g %.17g %.17g %.17g %.17g\n", _NAN,_NAN,_NAN,_NAN,_NAN,_NAN } else { mu=_amean(); tm2=0;tm3=0;tm4=0; for(i=2;i<=NF;i++){d=$i-mu;d2=d*d;tm2+=d2;tm3+=d2*d;tm4+=d2*d2} m2=_dv(tm2,n);m3=_dv(tm3,n);m4=_dv(tm4,n); printf "%.17g %.17g %.17g %.17g %.17g %.17g\n", mu,m2,m3,m4, _dv(m3,sqrt(m2)*m2), _dv(m4,m2*m2) } }; fflush(); next }
  if (op=="randg") { { do{u1=2*rand()-1;u2=2*rand()-1;s2=u1*u1+u2*u2}while(s2>=1||s2==0); _pn(sqrt(_dv(-2*log(s2),s2))*u1*$3+$2) }; fflush(); next }
  if (op=="fv") { _pn(_fv($2,$3,$4,$5,$6)); fflush(); next }
  if (op=="pv") { _pn(_pvf($2,$3,$4,$5,$6)); fflush(); next }
  if (op=="pmt") { _pn(_pmtf($2,$3,$4,$5,$6)); fflush(); next }
  if (op=="irate") { _pn(_irate($2,$3,$4,$5,$6)); fflush(); next }
  if (op=="nper") { { r=$2+0;pmt=$3+0;pv=$4+0;fv=$5+0;pt=$6+0; if(r==0 && !_isnan(r)){_pn(_dv(-(pv+fv),pmt))} else {q=1+r; if(pt==1)pmt=pmt*q; x1=pmt-fv*r; x2=pmt+pv*r; if((x2==0 && !_isnan(x2))||_sgn(x1)*_sgn(x2)<0) _pn(_INF); else _pn(_dv(log(_dv(x1,x2)),log(q)))} }; fflush(); next }
  printf "ERR\n"
  fflush()
}'
    readonly __MATH_AWK_PROG
fi
# ---------------------------------------------------------------------------
# Class interface (grows per implementation phase; P0 = constants + engine).
# ---------------------------------------------------------------------------
class math
    public
        # mathematical + IEEE constant getters (FPC exposes the same names)
        static proc pi
        static proc e
        static proc infinity
        static proc negInfinity
        static proc nan
        static proc minSingle
        static proc maxSingle
        static proc minDouble
        static proc maxDouble
        static proc minExtended
        static proc maxExtended
        # float-engine lifecycle (kcl extension — see header)
        static proc feStart
        static proc feStop
        static proc feActive
        # --- P1: integer/decimal core ---
        static proc min
        static proc max
        static proc minValue
        static proc maxValue
        static proc minIntValue
        static proc maxIntValue
        static proc sign
        static proc inRange
        static proc ensureRange
        static proc isZero
        static proc sameValue
        static proc compareValue
        static proc ifThen
        # --- P2: rounding & number conversion ---
        static proc ceil
        static proc ceil64
        static proc floor
        static proc floor64
        static proc roundTo
        static proc simpleRoundTo
        static proc divMod
        static proc fmod
        static proc intPower
        # --- P3: angle conversions ---
        static proc degToRad
        static proc radToDeg
        static proc gradToRad
        static proc radToGrad
        static proc degToGrad
        static proc gradToDeg
        static proc cycleToDeg
        static proc degToCycle
        static proc cycleToGrad
        static proc gradToCycle
        static proc cycleToRad
        static proc radToCycle
        static proc degNormalize
        # --- P4: trig, inverse, hyperbolic, area ---
        static proc sin
        static proc cos
        static proc tan
        static proc cotan
        static proc cot
        static proc sinCos
        static proc secant
        static proc cosecant
        static proc sec
        static proc csc
        static proc arcSin
        static proc arcCos
        static proc arcTan
        static proc arcTan2
        static proc cosh
        static proc sinh
        static proc tanh
        static proc secH
        static proc cscH
        static proc cotH
        static proc arcCosH
        static proc arcSinH
        static proc arcTanH
        static proc arCosH
        static proc arSinH
        static proc arTanH
        static proc arcSec
        static proc arcCsc
        static proc arcCot
        static proc arcSecH
        static proc arcCscH
        static proc arcCotH
        # --- P5: logs, exponentials, powers, misc ---
        static proc log10
        static proc log2
        static proc logN
        static proc lnXP1
        static proc expM1
        static proc power
        static proc hypot
        static proc frexp
        static proc ldexp
        static proc sqrt
        static proc exp
        static proc ln
        # --- P6: statistics ---
        static proc sum
        static proc sumInt
        static proc mean
        static proc sumOfSquares
        static proc sumsAndSquares
        static proc variance
        static proc totalVariance
        static proc popnVariance
        static proc stdDev
        static proc popnStdDev
        static proc meanAndStdDev
        static proc momentSkewKurtosis
        static proc norm
        static proc randG
        # --- P7: financial ---
        static proc futureValue
        static proc presentValue
        static proc payment
        static proc interestRate
        static proc numberOfPeriods
        # --- P7: RNG + IEEE predicates ---
        static proc randomRange
        static proc randomFrom
        static proc isNan
        static proc isInfinite
        # --- P7: FPU control (wontfix stubs — no FPU in bash) ---
        static proc getRoundMode
        static proc setRoundMode
        static proc getPrecisionMode
        static proc setPrecisionMode
        static proc getExceptionMask
        static proc setExceptionMask
        static proc clearExceptions
end

# ===========================================================================
# Internal helpers (plain functions, NOT class members).
# ===========================================================================

# ---- Return contract (D3, kcl/README.md §1.1) ------------------------------

# math._ret VALUE [STATUS]
#   RESULT = VALUE; print it ONLY inside a $( ) subshell; return STATUS.
math._ret() {
    RESULT="$1"
    if (( BASH_SUBSHELL > 0 )); then
        printf '%s' "$1"
    fi
    return "${2:-0}"
}

# math._retBool 0|nonzero — R8: the exit status IS the answer, RESULT carries
# the word so `$( )` callers keep working. math._ret's two lines are INLINED
# here: every boolean member goes through this, and a second function call is
# ~5 us on a shell this size.
math._retBool() {
    if [[ "$1" == "0" ]]; then
        RESULT="true"
        if (( BASH_SUBSHELL > 0 )); then printf '%s' "true"; fi
        return 0
    fi
    RESULT="false"
    if (( BASH_SUBSHELL > 0 )); then printf '%s' "false"; fi
    return 1
}

# math._err — the one error exit: rc 1, RESULT cleared, nothing printed (§1.2).
math._err() { RESULT=""; return 1; }

# ---- Numeric argument validation (D1 + M14) --------------------------------

# math._is_num VALUE -> rc 0 and __m_num = the token to send to the engine.
# kk.isNum owns real numbers (and deliberately refuses inf/nan, which are this
# unit's business). gawk parses a BARE `inf`/`nan` as 0 and only recognises the
# signed spellings, so the token is normalised to `+inf` / `-inf` / `+nan`.
math._is_num() {
    if kk.isNum "${1:-}"; then __m_num="$__KK_NUM"; return 0; fi
    local __m_t="${1:-}" __m_sgn='+'
    case $__m_t in
        -*) __m_sgn='-'; __m_t="${__m_t#-}" ;;
        +*) __m_t="${__m_t#+}" ;;
    esac
    case $__m_t in
        [iI][nN][fF]|[iI][nN][fF][iI][nN][iI][tT][yY]) __m_num="${__m_sgn}inf"; return 0 ;;
        [nN][aA][nN])                                  __m_num="${__m_sgn}nan"; return 0 ;;
    esac
    __m_num=""
    return 1
}

# ---- Pure-bash decimal helpers (Tier A, zero forks) -----------------------

# Split a signed decimal string into normalised magnitude parts.
# <value> -> __m_sign (1|-1)   __m_int (no leading zeros)   __m_frac (no trailing zeros)
math._dec_split() {
    local v=$1
    __m_sign=1
    case $v in
        -*) __m_sign=-1; v=${v#-} ;;
        +*) v=${v#+} ;;
    esac
    local ip fp
    if [[ $v == *.* ]]; then ip=${v%%.*}; fp=${v#*.}; else ip=$v; fp=; fi
    while [[ ${#ip} -gt 1 && $ip == 0* ]]; do ip=${ip#0}; done
    [[ -z $ip ]] && ip=0
    while [[ $fp == *0 ]]; do fp=${fp%0}; done
    __m_int=$ip
    __m_frac=$fp
}

# Compare two magnitudes (already split). <ai> <af> <bi> <bf> -> REPLY -1|0|1
math._mag_cmp() {
    local ai=$1 af=$2 bi=$3 bf=$4
    if (( ${#ai} != ${#bi} )); then
        (( ${#ai} > ${#bi} )) && REPLY=1 || REPLY=-1; return
    fi
    if [[ $ai != "$bi" ]]; then
        [[ $ai > $bi ]] && REPLY=1 || REPLY=-1; return
    fi
    # equal integer parts: right-pad the shorter fraction with zeros, compare
    while (( ${#af} < ${#bf} )); do af+=0; done
    while (( ${#bf} < ${#af} )); do bf+=0; done
    if   [[ $af == "$bf" ]]; then REPLY=0
    elif [[ $af >  "$bf" ]]; then REPLY=1
    else                          REPLY=-1
    fi
}

# Compare two signed decimal strings numerically. <a> <b> -> REPLY -1|0|1
# Pure bash, overflow-safe (string comparison), handles negatives, -0, and
# differing precision (1.5 == 1.50). Plain decimals only (no exponent/inf/nan).
math._dec_cmp() {
    local as ai af bs bi bf az=0 bz=0
    math._dec_split "$1"; as=$__m_sign; ai=$__m_int; af=$__m_frac
    math._dec_split "$2"; bs=$__m_sign; bi=$__m_int; bf=$__m_frac
    [[ $ai == 0 && -z $af ]] && az=1
    [[ $bi == 0 && -z $bf ]] && bz=1
    if (( az && bz )); then REPLY=0; return; fi          # 0 == -0
    if (( az )); then (( bs > 0 )) && REPLY=-1 || REPLY=1; return; fi
    if (( bz )); then (( as > 0 )) && REPLY=1 || REPLY=-1; return; fi
    if (( as != bs )); then (( as > 0 )) && REPLY=1 || REPLY=-1; return; fi
    math._mag_cmp "$ai" "$af" "$bi" "$bf"
    if (( as < 0 )); then REPLY=$(( -REPLY )); fi
    return 0                    # X-SETE (M7): never fail the caller under set -e
}

# Is <value> an integer literal? (status only)
math._is_int() { [[ $1 =~ ^[+-]?[0-9]+$ ]]; }

# Integer part toward zero. <value> -> REPLY
math._trunc() {
    local v=$1 s=
    case $v in -*) s=-; v=${v#-} ;; +*) v=${v#+} ;; esac
    v=${v%%.*}
    while [[ ${#v} -gt 1 && $v == 0* ]]; do v=${v#0}; done
    [[ -z $v ]] && v=0
    REPLY=$s$v
    [[ $REPLY == -0 ]] && REPLY=0
    return 0                    # X-SETE (M7): never fail the caller under set -e
}

# Signed fractional part (value - trunc(value)). <value> -> REPLY (0 if none)
math._frac() {
    local v=$1 s=
    case $v in -*) s=-; v=${v#-} ;; +*) v=${v#+} ;; esac
    local fp=
    [[ $v == *.* ]] && fp=${v#*.}
    while [[ $fp == *0 ]]; do fp=${fp%0}; done
    if [[ -z $fp ]]; then REPLY=0; else REPLY=${s}0.$fp; fi
}

# Absolute value (magnitude token). <value> -> REPLY
math._abs() { local v=${1#-}; REPLY=${v#+}; }

# base^exp by squaring, EXACT in int64. <base> <exp>=0 -> __m_ip, or rc 1 when
# the result (or an intermediate square that is still needed) leaves int64
# (M8). FPC's IntPower returns a FLOAT (math.pp:1044), so overflow is not a
# wrap there and must not be one here: the caller falls through to the engine.
math._ipow_i() {
    local __m_b=$1 __m_e=$2 __m_r=1 __m_t
    while (( __m_e > 0 )); do
        if (( __m_e % 2 == 1 )); then
            __m_t=$(( __m_r * __m_b ))
            if (( __m_b != 0 && (__m_t / __m_b != __m_r || (__m_b == -1 && __m_r == __MATH_INT64_MIN)) )); then
                return 1
            fi
            __m_r=$__m_t
        fi
        __m_e=$(( __m_e / 2 ))
        if (( __m_e > 0 )); then
            __m_t=$(( __m_b * __m_b ))
            if (( __m_b != 0 && __m_t / __m_b != __m_b )); then return 1; fi
            __m_b=$__m_t
        fi
    done
    __m_ip=$__m_r
    return 0
}

# Numeric compare with engine fallback for exotic operands (exponent, inf, nan).
# <a> <b> -> REPLY -1|0|1|2, rc 1 when either operand is not a number.
# REPLY=2 means UNORDERED (a NaN is involved): FPC's comparisons are all false
# there, so each caller decides what that means for it — Min/Max take the
# second operand (math.pp:2033 `if a>b then a else b`), Sign is 0 (:729
# `ord(v>0)-ord(v<0)`), InRange is false (:2157), EnsureRange passes the value
# through (:2185) and CompareValue is GreaterThanValue (:2576).
math._num_cmp() {
    # integer fast path (the common case): plain integers within 64-bit are
    # compared with arithmetic — much faster than the decimal split, and the
    # pattern itself is the validation.
    if [[ $1 =~ ^[+-]?[0-9]{1,18}$ && $2 =~ ^[+-]?[0-9]{1,18}$ ]]; then
        # The regex admits leading zeros, and `(( 08 ))` is an octal parse error,
        # not 8 (M4). `10#` cannot follow a sign, so the sign is lifted out of
        # the base prefix: `-10#08` is unary minus applied to `10#08`.
        # `return 0`: a bare `return` here reports the last arithmetic status and
        # aborts the caller under `set -e` (M7).
        local __m_a=$(( ${1%%[0-9]*}10#${1#[-+]} )) __m_b=$(( ${2%%[0-9]*}10#${2#[-+]} ))
        (( __m_a < __m_b )) && REPLY=-1 || { (( __m_a > __m_b )) && REPLY=1 || REPLY=0; }
        return 0
    fi
    # plain decimal path: exact, fork-free, and the test IS the validation
    # (M14 — `abc`, `0x10`, `1.2.3`, `+-5` used to reach the engine as 0).
    # Globs, not `[[ =~ ]]`: an ERE costs ~12 us against ~6 us for this pair of
    # case tests, and _num_cmp is the hottest Tier-A helper in the unit.
    local __m_dec=1
    case $1 in ""|*[!0-9.+-]*) __m_dec=0 ;;
               *) case ${1#[-+]} in ""|.|*[-+]*|*.*.*) __m_dec=0 ;; esac ;; esac
    case $2 in ""|*[!0-9.+-]*) __m_dec=0 ;;
               *) case ${2#[-+]} in ""|.|*[-+]*|*.*.*) __m_dec=0 ;; esac ;; esac
    if (( __m_dec )); then
        math._dec_cmp "$1" "$2"
        return 0
    fi
    # exponent / inf / nan: validate, then let the engine compare as Doubles
    local __m_x __m_y
    math._is_num "${1:-}" || { REPLY=0; return 1; }; __m_x="$__m_num"
    math._is_num "${2:-}" || { REPLY=0; return 1; }; __m_y="$__m_num"
    math._fe cmp "$__m_x" "$__m_y" || { REPLY=0; return 1; }
    return 0
}

# ---- Float engine (Tier B) ------------------------------------------------

# Reap the co-process and forget it, so the next start is clean and silent
# (M9: bash warns `execute_coproc: coproc [pid:MATH_FE] still exists` if the
# slot is still occupied).
math._fe_drop() {
    # only what THIS process started (R1): a numeric pid, all-digit fds, as
    # math._fe_start recorded them in __MATH_FE_OWN. `|| :` (R2): `wait` of
    # the awk just killed returns 143, `kill` of one already gone 1 — neither
    # may end a `set -e` caller.
    if math._fe_own; then
        local __m_p=${__MATH_FE_OWN[pid]} __m_i=${__MATH_FE_OWN[in]} __m_o=${__MATH_FE_OWN[out]}
        if [[ -n $__m_p && $__m_p != *[!0-9]* ]]; then
            kill "$__m_p" 2>/dev/null || :
            wait "$__m_p" 2>/dev/null || :
        fi
        if [[ -n $__m_i && $__m_i != *[!0-9]* ]]; then eval "exec $__m_i>&-" 2>/dev/null || :; fi
        if [[ -n $__m_o && $__m_o != *[!0-9]* ]]; then eval "exec $__m_o<&-" 2>/dev/null || :; fi
        __MATH_FE_OWN[pid]="" __MATH_FE_OWN[in]="" __MATH_FE_OWN[out]=""
    fi
    __MATH_FE_UP=""; __MATH_FE_IN=""; __MATH_FE_OUT=""; __MATH_FE_PID=""; __MATH_FE_LINEMAX=""
    return 0
}

# Remove the fallback temp file (no-op on the process-substitution path) —
# only the one this process wrote (R1): recorded in __MATH_FE_OWN[prog] and
# named */.math_fe_$$.awk ($$ is the top shell also in a `$( )` subshell).
math._fe_cleanup() {
    if math._fe_own; then
        local __m_f=${__MATH_FE_OWN[prog]}
        if [[ -n $__m_f && $__m_f == */.math_fe_"$$".awk ]]; then rm -f -- "$__m_f" 2>/dev/null || :; fi
        __MATH_FE_OWN[prog]=""
    fi
    __MATH_FE_PROGFILE=""
    return 0
}

# Remove the fallback temp files of DEAD processes in folder $1 (ktests round
# 5, E1/DE1): a process killed by a signal runs no EXIT trap on bash 5.2 and
# left its .math_fe_<pid>.awk behind. Run before this process writes its own
# file there. Only a regular file (not a symlink) named .math_fe_<digits>.awk
# whose pid is not this process ($$, also in a subshell) and not alive is
# removed (R14); nothing is taken from the environment. AND only a file older
# than 5 minutes (ktests round 5 review R3): another MSYS runtime sharing the
# folder has pids `kill -0` cannot see, and its engine may be starting right
# now (its file written, awk not yet reading it). The age is read by ONE `find`
# — on the fallback path only; the process-substitution path never gets here.
math._fe_sweep() {
    local __m_d=$1 __m_f __m_p
    local -A __m_old=()
    # absolute: /…, C:/…, C:\… (review round 2, N2: a drive-letter TMPDIR or
    # MATH_DIR used to become ./C:/… and nothing was swept); else ./ so a
    # leading `-` is never a find option
    [[ $__m_d == /* || $__m_d == [A-Za-z]:/* || $__m_d == [A-Za-z]:"\\"* ]] || __m_d=./$__m_d
    while IFS= read -r __m_f; do
        __m_old["${__m_f##*/}"]=1
    done < <(command find "$__m_d/" -maxdepth 1 -type f -name '.math_fe_*.awk' -mmin +5 2>/dev/null)
    for __m_f in "${!__m_old[@]}"; do
        [[ $__m_f == .math_fe_*.awk ]] || continue
        __m_p=${__m_f#.math_fe_}; __m_p=${__m_p%.awk}
        [[ -n $__m_p && $__m_p != *[!0-9]* && $__m_p != "$$" ]] || continue
        [[ -f $__m_d/$__m_f && ! -L $__m_d/$__m_f ]] || continue
        kill -0 "$__m_p" 2>/dev/null && continue
        rm -f -- "$__m_d/$__m_f" 2>/dev/null || :
    done
    return 0
}

# Arm the EXIT trap for the fallback temp file, CHAINING whatever the caller
# had installed rather than replacing it (§1.9).
math._fe_arm_trap() {
    [[ -n "$__MATH_FE_TRAPPED" ]] && return 0
    __MATH_FE_TRAPPED=1
    local __m_prev
    __m_prev="$(trap -p EXIT)"
    if [[ -n "$__m_prev" ]]; then
        # `trap -p` prints  trap -- 'BODY' EXIT
        __m_prev="${__m_prev#*\'}"
        __m_prev="${__m_prev%\'*}"
        trap "math._fe_cleanup; $__m_prev" EXIT
    else
        trap 'math._fe_cleanup' EXIT
    fi
    return 0
}

# math._fe_pfopen PATH — open the program substitution PATH (`<(printf …)`)
# as __m_pf in the co-process's shell (math._fe_spawn). Where `<( )` is a FIFO
# in TMPDIR (FreeBSD's pkg bash, PORTING H14/H44) the shell that made it
# unlinks it only after its writer ended — never, when that shell `exec`s the
# awk: one `sh-np.*` was left per spawn attempt (launch L3.5-a-o5). So a PATH
# named like bash's FIFOs (`sh-np.XXXXXX`, or `sh-np-N` where bash has no
# mktemp(3)) is unlinked right after the open, which pairs with the writer's
# (the fd stays valid; awk reads /dev/fd/$__m_pf). Any other PATH — /dev/fd/N
# (Linux, cygwin), /proc/self/fd/N — is opened exactly as `exec {fd}< <(…)`
# opened it, nothing more; the unlink is the only fork this adds, and only on
# a FIFO bash. rc 1: no open.
math._fe_pfopen() {
    exec {__m_pf}<"$1" || return 1
    if [[ ${1##*/} == sh-np[.-]* ]]; then command rm -f -- "$1" 2>/dev/null || :; fi
    return 0
}

# math._fe_spawn AWK SRC [FLAG...] — start AWK on the engine program and send
# it the start probe (`pi`). SRC `-` hands the program through process
# substitution, anything else is the path of the fallback file. rc 0: the
# engine answered and is up; rc 1: it exited (or never read its input) before
# answering — awk rejected a flag, could not read the program, or could not
# parse it; rc 2: it is alive but gave no answer within $__MATH_FE_TIMEOUT s —
# its input is block-buffered (mawk without `-W interactive`) or it is wedged.
# On rc 1/2 the co-process is already dropped. AWK is called by NAME (no
# `command`), so a test's `awk`/`gawk` function shadows it.
math._fe_spawn() {
    local __m_awk=$1 __m_src=$2 __m_probe="" __m_rc=0
    shift 2
    # LC_ALL=C (M15): gawk honours LC_NUMERIC under POSIXLY_CORRECT and would
    # print `2,5` in a comma locale. A readonly LC_ALL (the co-process is a
    # subshell: it stays readonly there, and an `export LC_ALL=C` fails —
    # under `set -e` the co-process ends before awk runs): no assignment,
    # awk is exec'd through `env LC_ALL=C` (env execs awk: the same pid, no
    # fork more); a test's awk FUNCTION then runs in the caller's locale.
    # `exec` (L2.7-M2, P1): the co-process IS the awk, so $MATH_FE_PID — what
    # math._fe_drop kills — is the awk itself. Without it the pid was the
    # coproc's bash subshell with awk as its child: the kill ended the
    # subshell, and a healthy awk then exited on EOF, but a WEDGED one (busy,
    # never reading) was left running. A test's `awk`/`gawk` FUNCTION cannot be
    # exec'd: it runs in the subshell as before (tests only). On the process-
    # substitution path the `printf` child becomes the awk's child and stays a
    # zombie until the awk exits (it is reaped with it).
    if [[ $__m_src == - ]]; then
        coproc MATH_FE {
            if [[ ${LC_ALL[@]@a} != *r* ]]; then export LC_ALL=C; fi
            # the co-process's own shell OPENS the substitution and awk reads
            # it as /dev/fd/N (launch L3.5, PORTING H44): a bash without
            # /dev/fd (FreeBSD's pkg bash) makes `<( )` a FIFO whose writer
            # blocks in open() until a reader comes — an awk that exited
            # before opening `-f FIFO` (BWK awk takes `-W interactive` for
            # its program) left that writer blocked for ever, holding the
            # caller's pipes. Opened here, the writer never waits for awk: it
            # fills the pipe, and an awk that never reads ends it (EOF of the
            # read side, SIGPIPE) when this process exits. math._fe_pfopen
            # opens it (and unlinks such a FIFO: this shell `exec`s, so bash
            # never would — launch L3.5-7).
            # The writer's own stderr goes to /dev/null (launch L5.4-4, C2):
            # under a parent that IGNORES SIGPIPE (a CI runner; bash cannot
            # restore it) a writer whose awk refused the program gets EPIPE
            # instead of dying, and printed `printf: Broken pipe` twice into
            # the caller's stderr.
            math._fe_pfopen <(printf '%s\n' "$__MATH_AWK_PROG" 2>/dev/null) || exit 1
            if declare -F -- "$__m_awk" >/dev/null; then
                "$__m_awk" "$@" -f "/dev/fd/$__m_pf" 2>/dev/null
            elif [[ ${LC_ALL[@]@a} != *r* ]]; then
                exec "$__m_awk" "$@" -f "/dev/fd/$__m_pf" 2>/dev/null
            else
                exec env LC_ALL=C "$__m_awk" "$@" -f "/dev/fd/$__m_pf" 2>/dev/null
            fi
        }
    else
        coproc MATH_FE {
            if [[ ${LC_ALL[@]@a} != *r* ]]; then export LC_ALL=C; fi
            if declare -F -- "$__m_awk" >/dev/null; then
                "$__m_awk" "$@" -f "$__m_src" 2>/dev/null
            elif [[ ${LC_ALL[@]@a} != *r* ]]; then
                exec "$__m_awk" "$@" -f "$__m_src" 2>/dev/null
            else
                exec env LC_ALL=C "$__m_awk" "$@" -f "$__m_src" 2>/dev/null
            fi
        }
    fi
    # `-` defaults (launch L3.5-5): bash disposes of a co-process it has reaped
    # at the next command boundary — it CLOSES MATH_FE's fds and UNSETS MATH_FE
    # and MATH_FE_PID. An awk that exits at once (it rejected a flag, could not
    # read the program) can be gone already here, and a `set -u` caller would
    # die on the unbound names; empty fds make the probe below fail -> rc 1.
    __MATH_FE_IN=${MATH_FE[1]-}; __MATH_FE_OUT=${MATH_FE[0]-}; __MATH_FE_PID=${MATH_FE_PID-}
    __MATH_FE_OWN[pid]=$__MATH_FE_PID __MATH_FE_OWN[in]=$__MATH_FE_IN __MATH_FE_OWN[out]=$__MATH_FE_OUT
    # The probe is written in a SUBSHELL (launch L5.4-4, C7): a co-process
    # that has already exited leaves the pipe without a reader, and the write
    # raises SIGPIPE in the process that does it — in this shell it killed
    # the whole caller (default disposition) before the fallback could run.
    # The subshell dies instead and its failure is rc 1 here, as a refused
    # write always was. One fork per spawn attempt, i.e. per engine START —
    # never per call (math._fe's request write stays in this shell).
    # A COMMAND substitution, not `( )`: bash closes a co-process's fds in
    # every subshell except command and process substitutions (`( printf
    # >&fd )` fails with `Bad file descriptor`). Nothing reaches its stdout
    # (printf writes to the fd), so __m_probe stays "".
    # `2>/dev/null` FIRST: redirections apply left to right, so a bad fd (the
    # co-process already disposed of, see above) made `>&fd 2>/dev/null` print
    # `Bad file descriptor` before stderr was redirected (launch L3.5-5)
    # unquoted on purpose: bash 5.1 declare -f prints >&"W" as &> W (launch L4.3)
    if __m_probe=$(printf 'pi\n' 2>/dev/null >&$__MATH_FE_IN); then
        IFS= read -r -t "$__MATH_FE_TIMEOUT" -u "$__MATH_FE_OUT" __m_probe 2>/dev/null || __m_rc=$?
        if (( __m_rc == 0 )) && [[ -n $__m_probe ]]; then
            __MATH_FE_UP=1
            __MATH_FE_LINEMAX=""
            # the line limit is mawk's (Finding 4): an awk that merely accepts
            # -W (busybox, a gawk named awk) is not held to it
            # — and only mawk older than 20250131 has it: the YYYYMMDD after
            # "mawk 1.3.4" decides; a date that cannot be read counts as old
            # (unknown -> safe). Owner decision 2026-10-22 (L2.7-M2).
            if [[ ${1:-} == -W ]]; then
                math._fe_awk_id "$__m_awk"
                if [[ $__MATH_FE_AWKID == mawk* ]]; then
                    local __m_re='^mawk [0-9.]+ ([0-9]{8})' __m_dt=""
                    [[ $__MATH_FE_AWKID =~ $__m_re ]] && __m_dt=${BASH_REMATCH[1]}
                    if [[ -z $__m_dt ]] || (( 10#$__m_dt < 20250131 )); then
                        __MATH_FE_LINEMAX=4095
                    fi
                fi
            fi
            return 0
        fi
    fi
    math._fe_drop
    (( __m_rc > 128 )) && return 2      # `read -t` timed out: alive, silent
    return 1
}

# math._fe_awk_id AWK — __MATH_FE_AWKID = the first line of `AWK -W version`
# (gawk/mawk print their name, busybox 1.37 `awk: warning: option -W is
# ignored`; stdin is /dev/null, so an awk that takes `version` for a program
# still ends at once). One fork per awk name + PATH and process: the answer
# is cached under that key. A readonly LC_ALL: no prefix (it would print
# "readonly variable" and, under `set -e` + inherit_errexit, end the
# substitution before awk runs): `env LC_ALL=C` gives awk C (exec: still
# one fork); a test's awk FUNCTION runs as it is.
math._fe_awk_id() {
    local __m_k="$1|$PATH"
    [[ -n $__MATH_FE_AWKID_KEY && $__MATH_FE_AWKID_KEY == "$__m_k" ]] && return 0
    if [[ ${LC_ALL[@]@a} != *r* ]]; then
        __MATH_FE_AWKID=$(LC_ALL=C "$1" -W version </dev/null 2>&1) || :
    elif declare -F -- "$1" >/dev/null; then
        __MATH_FE_AWKID=$("$1" -W version </dev/null 2>&1) || :
    else
        __MATH_FE_AWKID=$(exec env LC_ALL=C "$1" -W version </dev/null 2>&1) || :
    fi
    __MATH_FE_AWKID=${__MATH_FE_AWKID%%$'\n'*}
    __MATH_FE_AWKID_KEY=$__m_k
    return 0
}

# math._fe_try SRC — one program source, every awk flag variant still in
# __m_vs (math._fe_start's locals, seen here by bash's dynamic scope). A
# variant that stayed SILENT is dropped from __m_vs: another source of the
# same program would be just as silent, and each silence costs the timeout.
math._fe_try() {
    local __m_src=$1 __m_v __m_rc
    local -a __m_keep=()
    for __m_v in "${__m_vs[@]}"; do
        __m_rc=0
        if [[ $__m_v == W ]]; then
            math._fe_spawn "$__m_awk" "$__m_src" -W interactive || __m_rc=$?
        else
            math._fe_spawn "$__m_awk" "$__m_src" || __m_rc=$?
        fi
        (( __m_rc == 0 )) && return 0
        if (( __m_rc == 2 )); then
            __m_why[$__m_v]="no answer within ${__MATH_FE_TIMEOUT} s"
        else
            __m_keep+=("$__m_v")
            __m_why[$__m_v]="exited before answering"
        fi
    done
    __m_vs=("${__m_keep[@]}")
    return 1
}

# Start the awk co-process if not already running. Reuses an inherited,
# still-alive co-process (so a $() subshell doesn't spawn a second one).
# Returns 1 (no spawn) when no awk can run the engine; MATH_FE_ERROR then says
# why (one kk.debug line too), and it is "" after every successful start.
#
# Which awk (L2.7-M): `gawk` when `command -v gawk` finds one — the awk the
# engine was developed against — else `awk`. Any other awk (mawk on
# Debian/Ubuntu) is first started with `-W interactive`: mawk reads a pipe in
# blocks and answers nothing until its buffer fills, `-W interactive` makes it
# read line by line. An awk that rejects the flag exits at once and is started
# again without it. gawk is never given the flag (it ignores it with a
# warning). One identity fork (`awk -W version`, math._fe_awk_id, cached) is
# spent when `awk -W interactive` answers — to learn whether it is mawk and
# its line limit applies (L2.7-M2, Finding 4) — and to NAME a failed awk in
# MATH_FE_ERROR; never on the gawk path that works.
#
# `math._fe_start implicit` (math._fe, every Tier-B call) does not try again
# while MATH_FE_ERROR is set — a failed start costs up to two start timeouts,
# and it would be paid on every call (L2.7-M2, Finding 8). math.feStart (no
# argument) always tries; so does any call after MATH_FE_ERROR is cleared.
math._fe_start() {
    # up = this process's engine (R1): the scalars still name what
    # __MATH_FE_OWN recorded, and the awk is alive
    if math._fe_own && [[ -n $__MATH_FE_UP && $__MATH_FE_PID == "${__MATH_FE_OWN[pid]}" \
          && $__MATH_FE_IN == "${__MATH_FE_OWN[in]}" && $__MATH_FE_OUT == "${__MATH_FE_OWN[out]}" ]] \
       && kill -0 "$__MATH_FE_PID" 2>/dev/null; then
        return 0
    fi
    [[ ${1:-} == implicit && -n ${MATH_FE_ERROR:-} ]] && return 1
    math._fe_drop
    MATH_FE_ERROR=""
    local __m_awk __m_d __m_path __m_id
    local -a __m_vs
    local -A __m_why=()
    if command -v gawk >/dev/null 2>&1; then
        __m_awk=gawk; __m_vs=(-)
    elif command -v awk >/dev/null 2>&1; then
        __m_awk=awk; __m_vs=(W -)
    else
        __MATH_FE_UP=""
        MATH_FE_ERROR="no awk: neither gawk nor awk is on PATH"
        kk.debug "math: float engine not started: $MATH_FE_ERROR"
        return 1
    fi

    # Preferred: hand the program to awk through PROCESS SUBSTITUTION. Nothing
    # is written to disk (M6), and a large program cannot be truncated the way
    # a command-line argument is on cygwin. Probed on bash 5.2.37 and 5.3.9 on
    # this machine: awk reads /dev/fd/N to EOF at start-up and the co-process
    # then lives independently of the substitution.
    math._fe_try - && return 0

    # Fallback: a temp file plus an EXIT trap. Some setups resolve /tmp
    # differently for bash and for a native awk, so each candidate directory is
    # PROBED rather than assumed.
    for __m_d in "${TMPDIR:-/tmp}" "$MATH_DIR" /tmp; do
        (( ${#__m_vs[@]} )) || break
        [[ -d "$__m_d" && -w "$__m_d" ]] || continue
        math._fe_sweep "$__m_d"
        __MATH_FE_PROGFILE="$__m_d/.math_fe_$$.awk"
        __MATH_FE_OWN[prog]=$__MATH_FE_PROGFILE
        printf '%s\n' "$__MATH_AWK_PROG" > "$__MATH_FE_PROGFILE" 2>/dev/null \
            || { math._fe_cleanup; continue; }
        math._fe_arm_trap
        math._fe_try "$__MATH_FE_PROGFILE" && return 0
        math._fe_cleanup
    done
    __MATH_FE_UP=""
    # name the awk that failed: where it is, and its own first line of
    # `-W version` (math._fe_awk_id)
    __m_path=$(command -v "$__m_awk" 2>/dev/null)
    math._fe_awk_id "$__m_awk"
    __m_id=$__MATH_FE_AWKID
    MATH_FE_ERROR="$__m_awk (${__m_path:-?}${__m_id:+, $__m_id}) cannot run the engine:"
    if [[ $__m_awk == gawk ]]; then
        MATH_FE_ERROR+=" ${__m_why[-]:-no answer}"
    else
        MATH_FE_ERROR+=" with -W interactive ${__m_why[W]:-no answer}; without it ${__m_why[-]:-no answer}"
    fi
    kk.debug "math: float engine not started: $MATH_FE_ERROR"
    return 1
}

# Normalise the engine's IEEE spellings to this unit's tokens: gawk prints
# `+inf` / `-inf` / `-nan`, the unit publishes `inf` / `-inf` / `nan` (M5), and
# a multi-field answer is normalised field by field. `-0` is already folded to
# `0` by the prelude's _pn (M11); a multi-field answer is folded here.
math._fe_norm() {
    local IFS=$' \t\n'
    local __m_o="" __m_t
    for __m_t in $REPLY; do
        case $__m_t in
            +inf|inf|+Inf|Inf|+INF|INF|+infinity|infinity) __m_t=inf ;;
            -inf|-Inf|-INF|-infinity)                      __m_t=-inf ;;
            nan|+nan|-nan|NaN|+NaN|-NaN|NAN|+NAN|-NAN)     __m_t=nan ;;
            -0|-0.0)                                       __m_t=0 ;;
        esac
        __m_o+="${__m_o:+ }$__m_t"
    done
    REPLY="$__m_o"
    return 0
}

# One request/response round-trip. <op> [args...] -> REPLY (answer line).
# Returns 1 if the engine is unavailable, the request is unsendable, or the
# answer does not arrive within $__MATH_FE_TIMEOUT seconds. Arguments are
# expected to be pre-validated tokens (math._is_num); the newline guard is the
# belt to that brace, because ONE stray newline desynchronises the pipe for the
# rest of the process (M3).
math._fe() {
    math._fe_start implicit || { REPLY=""; return 1; }
    # the request is "$*": joined with a space whatever IFS the caller has
    # (L2.7-M2, Finding 6)
    local IFS=' '
    local __m_req="$*"
    case $__m_req in
        *$'\n'*) REPLY=""; return 1 ;;
    esac
    # mawk before 20250131 -W interactive never answers a request of 4096+
    # characters, newline not counted (see __MATH_FE_LINEMAX): refuse it here
    # rather than block the caller forever
    if [[ -n ${__MATH_FE_LINEMAX:-} ]] && (( ${#__m_req} > __MATH_FE_LINEMAX )); then
        kk.debug "math: request of ${#__m_req} characters exceeds this awk's line buffer ($__MATH_FE_LINEMAX)"
        REPLY=""; return 1
    fi
    # unquoted on purpose: bash 5.1 declare -f prints >&"W" as &> W (launch L4.3)
    printf '%s\n' "$__m_req" 2>/dev/null >&$__MATH_FE_IN || {
        math._fe_drop; REPLY=""; return 1
    }
    # `read -t` costs ~410 us per call on BOTH bashes here (measured 5.2.37 and
    # 5.3.9, and the figure does not depend on the timeout value — bash's timed
    # read polls per byte), against ~105 us for the whole round trip. It is
    # therefore used where it buys something and not on the hot path:
    #   * the START PROBE always uses it, so a co-process that never speaks is
    #     caught at birth;
    #   * a DEAD engine needs no timeout at all — the pipe is closed, `read`
    #     sees EOF and fails at once, which is the case R11 is really about;
    #   * `__MATH_FE_STRICT=1` turns it on for every call, for a caller whose
    #     awk might be stopped or wedged from outside.
    # No `2>/dev/null` on the read: the fd was just validated by _fe_start, and
    # EOF (the engine died) makes `read` fail SILENTLY. The printf above keeps
    # its redirect because a write to a broken pipe does talk.
    if [[ -n "${__MATH_FE_STRICT:-}" ]]; then
        if ! IFS= read -r -t "$__MATH_FE_TIMEOUT" -u "$__MATH_FE_OUT" REPLY; then
            math._fe_drop; REPLY=""; return 1
        fi
    elif ! IFS= read -r -u "$__MATH_FE_OUT" REPLY; then
        math._fe_drop; REPLY=""; return 1
    fi
    case $REPLY in
        ""|ERR)          REPLY=""; return 1 ;;
        *[!0-9.eE+-]*)   math._fe_norm ;;
    esac
    return 0
}

# Stop the co-process (it also dies with the shell).
math._fe_stop() {
    math._fe_drop
    math._fe_cleanup
    return 0
}

# ---- Tier-B call shims -----------------------------------------------------
# Validate, call, answer. One shim per arity keeps the 90 Tier-B bodies to one
# line each and makes "every argument is validated" a property of four
# functions instead of ninety.

# math._fe1 OP A
math._fe1() {
    math._is_num "${2:-}" || { RESULT=""; return 1; }
    math._fe "$1" "$__m_num" || { RESULT=""; return 1; }
    math._ret "$REPLY"
}

# math._fe2 OP A B
math._fe2() {
    local __m_a
    math._is_num "${2:-}" || { RESULT=""; return 1; }; __m_a="$__m_num"
    math._is_num "${3:-}" || { RESULT=""; return 1; }
    math._fe "$1" "$__m_a" "$__m_num" || { RESULT=""; return 1; }
    math._ret "$REPLY"
}

# math._feN OP ARG... — the statistics family (the array IS the argument list).
math._feN() {
    local __m_op="$1" __m_x; shift
    local -a __m_args=()
    for __m_x in "$@"; do
        math._is_num "$__m_x" || { RESULT=""; return 1; }
        __m_args+=("$__m_num")
    done
    math._fe "$__m_op" "${__m_args[@]}" || { RESULT=""; return 1; }
    math._ret "$REPLY"
}

# math._feFin OP A B C D [PTYPE] — the annuity family: four numbers plus the
# 0/1 TPaymentTime flag.
math._feFin() {
    local __m_op="$1" __m_x; shift
    local -a __m_args=()
    local __m_i
    for __m_i in 1 2 3 4; do
        math._is_num "${!__m_i:-}" || { RESULT=""; return 1; }
        __m_args+=("$__m_num")
    done
    local __m_pt="${5:-0}"
    [[ "$__m_pt" == 0 || "$__m_pt" == 1 ]] || { RESULT=""; return 1; }
    math._fe "$__m_op" "${__m_args[@]}" "$__m_pt" || { RESULT=""; return 1; }
    math._ret "$REPLY"
}

# ===========================================================================
# Public method bodies. All are `static proc`s on the D3 return contract:
# RESULT + silence, print once under $( ), rc 1 + RESULT='' on error.
# ===========================================================================

# ---- constant getters ------------------------------------------------------
math.pi()          { math._ret "$__MATH_PI"; }
math.e()           { math._ret "$__MATH_E"; }
math.infinity()    { math._ret "$__MATH_INFINITY"; }
math.negInfinity() { math._ret "$__MATH_NEG_INFINITY"; }
math.nan()         { math._ret "$__MATH_NAN"; }
math.minSingle()   { math._ret "$__MATH_MIN_SINGLE"; }
math.maxSingle()   { math._ret "$__MATH_MAX_SINGLE"; }
math.minDouble()   { math._ret "$__MATH_MIN_DOUBLE"; }
math.maxDouble()   { math._ret "$__MATH_MAX_DOUBLE"; }
math.minExtended() { math._ret "$__MATH_MIN_EXTENDED"; }
math.maxExtended() { math._ret "$__MATH_MAX_EXTENDED"; }

# ---- float-engine lifecycle (kcl extension) --------------------------------
# feStart: start the shared engine now (opt-in for persistence across $()).
#          rc 0 if the engine is up, 1 if no awk is available. No value.
math.feStart() { math._fe_start; }
# feStop: shut the engine down and remove anything it left on disk. rc 0.
math.feStop()  { math._fe_stop; }
# feActive: is the engine running? rc (R8) + true/false in RESULT.
math.feActive() {
    if math._fe_own && [[ -n $__MATH_FE_UP && $__MATH_FE_PID == "${__MATH_FE_OWN[pid]}" ]] \
       && kill -0 "$__MATH_FE_PID" 2>/dev/null; then
        math._retBool 0
    else
        math._retBool 1
    fi
}

# ===========================================================================
# P1 — integer/decimal core.
# Tier A (pure-bash, zero-fork) for comparison-based ops on plain numbers;
# the engine handles only float-epsilon predicates (isZero/sameValue), the
# CompareValue tolerance form, and exotic-notation operands (via _num_cmp).
# REPLY == 2 from _num_cmp means UNORDERED (NaN); each member below follows
# what FPC's `<` / `>` chain does in that case — see math._num_cmp.
# ===========================================================================

# Min/Max of two operands. FPC math.pp:2033 `if a>b then a else b`
# (ties and unordered pairs -> the SECOND operand).
math.min() {
    math._num_cmp "${1:-}" "${2:-}" || { RESULT=""; return 1; }
    if (( REPLY == -1 )); then math._ret "$1"; else math._ret "$2"; fi
}
math.max() {
    math._num_cmp "${1:-}" "${2:-}" || { RESULT=""; return 1; }
    if (( REPLY == 1 )); then math._ret "$1"; else math._ret "$2"; fi
}

# Min/Max over the argument list (returns the winning argument verbatim).
math.minValue() {
    local __m_best="${1:-}" __m_x
    (( $# > 0 )) || { RESULT=""; return 1; }
    shift
    for __m_x in "$@"; do
        math._num_cmp "$__m_x" "$__m_best" || { RESULT=""; return 1; }
        if (( REPLY == -1 )); then __m_best="$__m_x"; fi
    done
    math._num_cmp "$__m_best" "$__m_best" || { RESULT=""; return 1; }
    math._ret "$__m_best"
}
math.maxValue() {
    local __m_best="${1:-}" __m_x
    (( $# > 0 )) || { RESULT=""; return 1; }
    shift
    for __m_x in "$@"; do
        math._num_cmp "$__m_x" "$__m_best" || { RESULT=""; return 1; }
        if (( REPLY == 1 )); then __m_best="$__m_x"; fi
    done
    math._num_cmp "$__m_best" "$__m_best" || { RESULT=""; return 1; }
    math._ret "$__m_best"
}

# Integer-array reducers (pure integer arithmetic).
math.minIntValue() {
    local __m_best __m_x
    kk.isInt "${1:-}" __m_best || { RESULT=""; return 1; }
    shift
    for __m_x in "$@"; do
        kk.isInt "$__m_x" __m_x || { RESULT=""; return 1; }
        if (( __m_x < __m_best )); then __m_best=$__m_x; fi
    done
    math._ret "$__m_best"
}
math.maxIntValue() {
    local __m_best __m_x
    kk.isInt "${1:-}" __m_best || { RESULT=""; return 1; }
    shift
    for __m_x in "$@"; do
        kk.isInt "$__m_x" __m_x || { RESULT=""; return 1; }
        if (( __m_x > __m_best )); then __m_best=$__m_x; fi
    done
    math._ret "$__m_best"
}

# Sign: -1 / 0 / 1 (TValueSign). FPC math.pp:729 `ord(v>0)-ord(v<0)`, so an
# unordered (NaN) operand is 0.
math.sign() {
    math._num_cmp "${1:-}" 0 || { RESULT=""; return 1; }
    if (( REPLY == 2 )); then math._ret 0; else math._ret "$REPLY"; fi
}

# InRange: FPC math.pp:2157 `(v>=min) and (v<=max)` — false for NaN. R8.
math.inRange() {
    math._num_cmp "${1:-}" "${2:-}" || { RESULT=""; return 1; }
    if (( REPLY == -1 || REPLY == 2 )); then math._retBool 1; return $?; fi
    math._num_cmp "${1:-}" "${3:-}" || { RESULT=""; return 1; }
    if (( REPLY == 1 || REPLY == 2 )); then math._retBool 1; else math._retBool 0; fi
}

# EnsureRange: FPC math.pp:2185 — clamp with `<` and `>` only, so NaN passes
# through untouched.
math.ensureRange() {
    math._num_cmp "${1:-}" "${2:-}" || { RESULT=""; return 1; }
    if (( REPLY == -1 )); then math._ret "$2"; return 0; fi
    math._num_cmp "${1:-}" "${3:-}" || { RESULT=""; return 1; }
    if (( REPLY == 1 )); then math._ret "$3"; else math._ret "$1"; fi
}

# CompareValue: FPC math.pp:2576 — GreaterThanValue unless |a-b| <= delta
# (EqualsValue) or a < b (LessThanValue). An unordered pair is therefore 1.
math.compareValue() {
    local __m_d="${3:-}"          # X-SETU (D7): the tolerance is optional
    if [[ -n $__m_d && ! $__m_d =~ ^[+-]?0*[.]?0*$ ]]; then
        local __m_a __m_b
        math._is_num "${1:-}" || { RESULT=""; return 1; }; __m_a="$__m_num"
        math._is_num "${2:-}" || { RESULT=""; return 1; }; __m_b="$__m_num"
        math._is_num "$__m_d" || { RESULT=""; return 1; }
        math._fe cmpd "$__m_a" "$__m_b" "$__m_num" || { RESULT=""; return 1; }
        math._ret "$REPLY"
        return $?
    fi
    math._num_cmp "${1:-}" "${2:-}" || { RESULT=""; return 1; }
    if (( REPLY == 2 )); then math._ret 1; else math._ret "$REPLY"; fi
}

# IfThen: ternary. cond is true/1 => iftrue, else iffalse (default 0).
# `${3-0}` and not `${3:-0}` (M12): an EXPLICIT empty third argument is a
# value the caller chose, not an absent argument.
math.ifThen() {
    if [[ "${1:-}" == true || "${1:-}" == 1 ]]; then
        math._ret "${2:-}"
    else
        math._ret "${3-0}"
    fi
}

# IsZero: |value| <= epsilon (default 1e-12, the FPC Double resolution).
# FPC math.pp:2222 `Abs(A) <= Epsilon` — false for NaN. R8.
math.isZero() {
    if [[ -z "${2:-}" ]] && math._is_int "${1:-}"; then
        case "$1" in
            0|-0|+0) math._retBool 0; return $? ;;
            *)       math._retBool 1; return $? ;;
        esac
    fi
    local __m_a __m_e=0
    math._is_num "${1:-}" || { RESULT=""; return 1; }; __m_a="$__m_num"
    if [[ -n "${2:-}" ]]; then
        math._is_num "$2" || { RESULT=""; return 1; }
        __m_e="$__m_num"
    fi
    math._fe iszero "$__m_a" "$__m_e" || { RESULT=""; return 1; }
    if [[ "$REPLY" == true ]]; then math._retBool 0; else math._retBool 1; fi
}

# SameValue: FPC math.pp:2382 — epsilon defaults to
# Max(Min(|a|,|b|)*1e-12, 1e-12); the comparison is one-sided, so NaN is
# false. Float-tolerance predicate -> engine. R8.
math.sameValue() {
    local __m_a __m_b __m_e=0
    math._is_num "${1:-}" || { RESULT=""; return 1; }; __m_a="$__m_num"
    math._is_num "${2:-}" || { RESULT=""; return 1; }; __m_b="$__m_num"
    if [[ -n "${3:-}" ]]; then
        math._is_num "$3" || { RESULT=""; return 1; }
        __m_e="$__m_num"
    fi
    math._fe samev "$__m_a" "$__m_b" "$__m_e" || { RESULT=""; return 1; }
    if [[ "$REPLY" == true ]]; then math._retBool 0; else math._retBool 1; fi
}

# ===========================================================================
# P2 — rounding & number conversion.
# Tier A (pure-bash, zero-fork): ceil/ceil64/floor/floor64, divMod, and integer
# intPower. Tier B (engine, exact FPC-Double parity): roundTo (banker's),
# simpleRoundTo (arithmetic), fmod, and float/negative-exponent intPower.
# ===========================================================================

# Ceil: round toward +inf. FPC math.pp:1077 Trunc(x)+ord(Frac(x)>0).
math.ceil() {
    local __m_t __m_dec=1
    case ${1:-} in ""|*[!0-9.+-]*) __m_dec=0 ;;
                   *) case ${1#[-+]} in ""|.|*[-+]*|*.*.*) __m_dec=0 ;; esac ;; esac
    if (( __m_dec )); then
        math._trunc "$1"; __m_t=$REPLY
        math._frac "$1"
        if [[ $REPLY != 0 && $REPLY != -* ]]; then __m_t=$(( __m_t + 1 )); fi
        math._ret "$__m_t"
        return 0
    fi
    math._is_num "${1:-}" || { RESULT=""; return 1; }
    math._fe ceil "$__m_num" || { RESULT=""; return 1; }
    math._ret "$REPLY"
}
math.ceil64() { math.ceil "${1:-}"; }

# Floor: round toward -inf. FPC math.pp:1089 Trunc(x)-ord(Frac(x)<0).
math.floor() {
    local __m_t __m_dec=1
    case ${1:-} in ""|*[!0-9.+-]*) __m_dec=0 ;;
                   *) case ${1#[-+]} in ""|.|*[-+]*|*.*.*) __m_dec=0 ;; esac ;; esac
    if (( __m_dec )); then
        math._trunc "$1"; __m_t=$REPLY
        math._frac "$1"
        if [[ $REPLY == -* ]]; then __m_t=$(( __m_t - 1 )); fi
        math._ret "$__m_t"
        return 0
    fi
    math._is_num "${1:-}" || { RESULT=""; return 1; }
    math._fe floor "$__m_num" || { RESULT=""; return 1; }
    math._ret "$REPLY"
}
math.floor64() { math.floor "${1:-}"; }

# DivMod: integer division + remainder. FPC math.pp:2463 negates BOTH result
# and remainder for a negative dividend, i.e. truncation toward zero with the
# remainder taking the dividend's sign — exactly bash `/` and `%`.
# Returns "quot rem"; division by zero is rc 1 (FPC raises EDivByZero).
math.divMod() {
    local __m_a __m_b
    kk.isInt "${1:-}" __m_a || { RESULT=""; return 1; }
    kk.isInt "${2:-}" __m_b || { RESULT=""; return 1; }
    if (( __m_b == 0 )); then RESULT=""; return 1; fi
    math._ret "$(( __m_a / __m_b )) $(( __m_a % __m_b ))"
}

# RoundTo: FPC math.pp:2606 `RV := IntPower(10,Digits); Round(AValue/RV)*RV`.
# Round is half-to-even, and so is awk's sprintf("%.0f") -> exact parity.
math.roundTo() {
    local __m_v
    math._is_num "${1:-}" || { RESULT=""; return 1; }; __m_v="$__m_num"
    kk.isInt "${2:-}" || { RESULT=""; return 1; }
    math._fe roundto "$__m_v" "$__KK_INT" || { RESULT=""; return 1; }
    math._ret "$REPLY"
}

# SimpleRoundTo: Int(value*RV +/- 0.5)/RV, RV=10^(-digits) — arithmetic
# rounding (half away from zero). Default digits = -2. Engine.
math.simpleRoundTo() {
    local __m_v
    math._is_num "${1:-}" || { RESULT=""; return 1; }; __m_v="$__m_num"
    if [[ -n "${2:-}" ]]; then
        kk.isInt "$2" || { RESULT=""; return 1; }
        math._fe sround "$__m_v" "$__KK_INT" || { RESULT=""; return 1; }
    else
        math._fe sround "$__m_v" || { RESULT=""; return 1; }
    fi
    math._ret "$REPLY"
}

# FMod: floating-point modulo, a - b*Int(a/b). A zero divisor is nan (IEEE);
# FPC with its default unmasked FPU exceptions raises EZeroDivide instead.
math.fmod() { math._fe2 fmod "${1:-}" "${2:-}"; }

# IntPower: base^exponent (integer exponent). FPC math.pp:1044 returns a
# FLOAT, so the exact integer path here is an optimisation, not the semantics:
# once the result leaves int64 the engine answers the Double (M8).
math.intPower() {
    local __m_b="${1:-}" __m_e="${2:-}" __m_ip __m_fast=1
    # Fast path: a plain 18-digit-or-less base and a small non-negative
    # exponent. The two case tests validate AND are ~20 us cheaper than two
    # kk.isInt calls, which matters because intPower is a Tier-A hot path.
    # 18 digits is the widest that cannot overflow int64 on the way IN; the
    # overflow of the RESULT is what math._ipow_i reports.
    local __m_bs="${__m_b#[-+]}"
    case $__m_bs in ""|*[!0-9]*) __m_fast=0 ;; esac
    case $__m_e  in ""|*[!0-9]*) __m_fast=0 ;; esac
    if (( __m_fast )) && (( ${#__m_bs} <= 18 && ${#__m_e} <= 3 )); then
        local __m_bi=$(( ${__m_b%%[0-9]*}10#$__m_bs )) __m_ei=$(( 10#$__m_e ))
        # |b| < 10^len, so |b|^e < 10^(len*e): when len*e <= 18 the result
        # cannot leave int64 and bash's own `**` is the cheapest exact answer.
        if (( ${#__m_bs} * __m_ei <= 18 )); then
            math._ret "$(( __m_bi ** __m_ei ))"
            return 0
        fi
        if math._ipow_i "$__m_bi" "$__m_ei"; then
            math._ret "$__m_ip"
            return 0
        fi
    fi
    local __m_x
    math._is_num "${1:-}" || { RESULT=""; return 1; }; __m_x="$__m_num"
    kk.isInt "${2:-}" || { RESULT=""; return 1; }
    math._fe ipow "$__m_x" "$__KK_INT" || { RESULT=""; return 1; }
    math._ret "$REPLY"
}

# ===========================================================================
# P3 — angle conversions (engine; pi is irrational and FPC returns Double).
# 1 cycle = 360 deg = 400 grad = 2pi rad.
# ===========================================================================
math.degToRad()    { math._fe1 d2r "${1:-}"; }
math.radToDeg()    { math._fe1 r2d "${1:-}"; }
math.gradToRad()   { math._fe1 g2r "${1:-}"; }
math.radToGrad()   { math._fe1 r2g "${1:-}"; }
math.degToGrad()   { math._fe1 d2g "${1:-}"; }
math.gradToDeg()   { math._fe1 g2d "${1:-}"; }
math.cycleToDeg()  { math._fe1 c2d "${1:-}"; }
math.degToCycle()  { math._fe1 d2c "${1:-}"; }
math.cycleToGrad() { math._fe1 c2g "${1:-}"; }
math.gradToCycle() { math._fe1 g2c "${1:-}"; }
math.cycleToRad()  { math._fe1 c2r "${1:-}"; }
math.radToCycle()  { math._fe1 r2c "${1:-}"; }
# DegNormalize: wrap degrees into [0,360). Deg - Int(Deg/360)*360, +360 if <0.
math.degNormalize() { math._fe1 dnorm "${1:-}"; }

# ===========================================================================
# P4 — trig, inverse trig, hyperbolic, area (all engine).
# sin/cos/arcTan are System-unit elementaries (not in math.pp) exposed for
# convenience. ArcSin/ArcCos use FPC's numerically-stable sqrt((1-x)(1+x))
# form (math.pp:900); tanh is FPC's robust large-x formula; ArcSinH preserves
# sign. Cotan/Sec/Csc divide by sin/cos, so their poles answer +-inf (R11)
# where FPC raises EZeroDivide.
# ===========================================================================
math.sin()      { math._fe1 sin "${1:-}"; }
math.cos()      { math._fe1 cos "${1:-}"; }
math.tan()      { math._fe1 tan "${1:-}"; }
math.cotan()    { math._fe1 cotan "${1:-}"; }
math.cot()      { math._fe1 cotan "${1:-}"; }
math.sinCos()   { math._fe1 sincos "${1:-}"; }   # returns "sin cos"
math.secant()   { math._fe1 sec "${1:-}"; }
math.cosecant() { math._fe1 csc "${1:-}"; }
math.sec()      { math._fe1 sec "${1:-}"; }
math.csc()      { math._fe1 csc "${1:-}"; }
math.arcSin()   { math._fe1 asin "${1:-}"; }
math.arcCos()   { math._fe1 acos "${1:-}"; }
math.arcTan()   { math._fe1 atan "${1:-}"; }
math.arcTan2()  { math._fe2 atan2 "${1:-}" "${2:-}"; }
math.cosh()     { math._fe1 cosh "${1:-}"; }
math.sinh()     { math._fe1 sinh "${1:-}"; }
math.tanh()     { math._fe1 tanh "${1:-}"; }
math.secH()     { math._fe1 sech "${1:-}"; }
math.cscH()     { math._fe1 csch "${1:-}"; }
math.cotH()     { math._fe1 coth "${1:-}"; }
math.arcCosH()  { math._fe1 arcosh "${1:-}"; }
math.arcSinH()  { math._fe1 arsinh "${1:-}"; }
math.arcTanH()  { math._fe1 artanh "${1:-}"; }
math.arCosH()   { math._fe1 arcosh "${1:-}"; }
math.arSinH()   { math._fe1 arsinh "${1:-}"; }
math.arTanH()   { math._fe1 artanh "${1:-}"; }
math.arcSec()   { math._fe1 arcsec "${1:-}"; }
math.arcCsc()   { math._fe1 arccsc "${1:-}"; }
math.arcCot()   { math._fe1 arccot "${1:-}"; }
math.arcSecH()  { math._fe1 arcsech "${1:-}"; }
math.arcCscH()  { math._fe1 arccsch "${1:-}"; }
math.arcCotH()  { math._fe1 arccoth "${1:-}"; }

# ===========================================================================
# P5 — logarithms, exponentials, powers, misc (engine; integer ** via P2
# intPower). sqrt/exp/ln are System-unit elementaries.
# ===========================================================================
math.log10() { math._fe1 log10 "${1:-}"; }
math.log2()  { math._fe1 log2 "${1:-}"; }
math.logN()  { math._fe2 logn "${1:-}" "${2:-}"; }   # logN base value
math.lnXP1() { math._fe1 lnxp1 "${1:-}"; }           # ln(1+x), accurate near 0
math.expM1() { math._fe1 expm1 "${1:-}"; }           # exp(x)-1, accurate near 0
math.power() { math._fe2 power "${1:-}" "${2:-}"; }
math.hypot() { math._fe2 hypot "${1:-}" "${2:-}"; }
# Frexp: FPC math.pp:1118 halves/doubles X until |X| is in [0.5,1). That loop
# never terminates for +-inf, so this port takes the C `frexp` answer for the
# non-finite cases instead: the value itself with exponent 0 (M2).
math.frexp() { math._fe1 frexp "${1:-}"; }           # returns "mantissa exponent"
math.ldexp() {                                        # x * 2^p, p an integer
    local __m_x
    math._is_num "${1:-}" || { RESULT=""; return 1; }; __m_x="$__m_num"
    kk.isInt "${2:-}" || { RESULT=""; return 1; }
    # |p| > 2100 is clamped: 2^p is inf / 0 in a double long before that, so
    # the answer is the same — but gawk 5.2.1 never returns from
    # 2^-9223372036854775808 (probed 2026-10-22: killed by a 10 s timeout), so
    # `ldexp 1 -9223372036854775808` stalled the engine (L2.7-M2)
    if (( __KK_INT > 2100 )); then __KK_INT=2100; elif (( __KK_INT < -2100 )); then __KK_INT=-2100; fi
    math._fe ldexp "$__m_x" "$__KK_INT" || { RESULT=""; return 1; }
    math._ret "$REPLY"
}
math.sqrt()  { math._fe1 sqrt "${1:-}"; }
math.exp()   { math._fe1 exp "${1:-}"; }
math.ln()    { math._fe1 ln "${1:-}"; }

# ===========================================================================
# P6 — statistics. Arrays are passed as the argument list; the engine computes
# each statistic in one awk pass. sumInt is pure-bash integer (zero-fork).
# Sample Variance/StdDev use N-1; PopnVariance/PopnStdDev use N. An EMPTY
# argument list divides by zero in FPC (math.pp:1249 `mean := sum/N`); here it
# answers nan, except sum/sumOfSquares/norm, which are 0 over an empty set.
# ===========================================================================
math.sum()            { math._feN asum "$@"; }
math.mean()           { math._feN amean "$@"; }
math.sumOfSquares()   { math._feN asumsq "$@"; }
math.sumsAndSquares() { math._feN asumsandsq "$@"; }   # "sum sumOfSquares"
math.variance()       { math._feN avariance "$@"; }    # sample (N-1)
math.totalVariance()  { math._feN atotvar "$@"; }      # Sum((x-mean)^2)
math.popnVariance()   { math._feN apopnvar "$@"; }     # population (N)
math.stdDev()         { math._feN astddev "$@"; }
math.popnStdDev()     { math._feN apopnstddev "$@"; }
math.meanAndStdDev()  { math._feN ameanstddev "$@"; }  # "mean stddev"
math.momentSkewKurtosis() { math._feN amoments "$@"; } # "m1 m2 m3 m4 skew kurt"
math.norm()           { math._feN anorm "$@"; }        # euclidean L2
math.randG()          { math._fe2 randg "${1:-}" "${2:-}"; }  # gaussian(mean,sd)

# SumInt: FPC math.pp:1224 accumulates in Int64 and wraps. bash's $(( )) is
# intmax_t and wraps identically, but a wrapped total is indistinguishable
# from a real one, so P7/M8 routes an overflow to the engine and answers the
# Double (a deliberate divergence, README "Differences from FPC").
math.sumInt() {
    local __m_s=0 __m_x __m_t
    for __m_x in "$@"; do
        kk.isInt "$__m_x" __m_x || { RESULT=""; return 1; }
        __m_t=$(( __m_s + __m_x ))
        if (( (__m_s > 0 && __m_x > 0 && __m_t < 0) || (__m_s < 0 && __m_x < 0 && __m_t >= 0) )); then
            math._feN asum "$@"
            return $?
        fi
        __m_s=$__m_t
    done
    math._ret "$__m_s"
}

# ===========================================================================
# P7 — financial (annuity), RNG, IEEE predicates, FPU stubs.
# Financial: engine. APaymentTime is a 0/1 flag (0=ptEndOfPeriod default,
# 1=ptStartOfPeriod). RNG + predicates are pure-bash (zero-fork).
# ===========================================================================
math.futureValue()     { math._feFin fv "$@"; }     # rate n payment presentValue [ptype]
math.presentValue()    { math._feFin pv "$@"; }     # rate n payment futureValue [ptype]
math.payment()         { math._feFin pmt "$@"; }    # rate n presentValue futureValue [ptype]
math.interestRate()    { math._feFin irate "$@"; }  # nPeriods payment pv fv [ptype]
math.numberOfPeriods() { math._feFin nper "$@"; }   # rate payment pv fv [ptype]

# RandomRange: FPC math.pp:1405 `Random(Abs(aFrom-aTo)) + Min(aTo,aFrom)` —
# upper-exclusive. Pure bash, zero fork.
# M13: the old body drew 30 bits from two $RANDOM and took `% n`, so the top of
# any range wider than 2^30 was UNREACHABLE and every non-power-of-two range
# was biased. Now: 63 bits from five $RANDOM, masked down to the next power of
# two and REJECTION-SAMPLED, which is exactly uniform.
math.randomRange() {
    local __m_from __m_to __m_lo __m_hi __m_n __m_m __m_r
    kk.isInt "${1:-}" __m_from || { RESULT=""; return 1; }
    kk.isInt "${2:-}" __m_to   || { RESULT=""; return 1; }
    if (( __m_from < __m_to )); then __m_lo=$__m_from; __m_hi=$__m_to
    else                             __m_lo=$__m_to;   __m_hi=$__m_from; fi
    __m_n=$(( __m_hi - __m_lo ))
    # FPC computes the span in Int64 too and wraps for a span wider than
    # Int64; a wrapped span is not a range, so it is rc 1 here.
    if (( __m_n < 0 )); then RESULT=""; return 1; fi
    if (( __m_n == 0 )); then math._ret "$__m_lo"; return 0; fi
    (( __m_m = __m_n - 1,
       __m_m |= __m_m >> 1,  __m_m |= __m_m >> 2,  __m_m |= __m_m >> 4,
       __m_m |= __m_m >> 8,  __m_m |= __m_m >> 16, __m_m |= __m_m >> 32 )) || :
    while (( (__m_r = (((RANDOM & 7) << 60) | (RANDOM << 45) | (RANDOM << 30) \
                       | (RANDOM << 15) | RANDOM) & __m_m) >= __m_n )); do :; done
    math._ret "$(( __m_lo + __m_r ))"
}

# RandomFrom: a uniformly random element of the argument list. Zero-fork.
math.randomFrom() {
    local -a __m_vals=()
    __m_vals=("$@")
    local __m_n=${#__m_vals[@]} __m_m __m_r
    if (( __m_n == 0 )); then RESULT=""; return 1; fi
    (( __m_m = __m_n - 1,
       __m_m |= __m_m >> 1,  __m_m |= __m_m >> 2,  __m_m |= __m_m >> 4,
       __m_m |= __m_m >> 8,  __m_m |= __m_m >> 16, __m_m |= __m_m >> 32 )) || :
    while (( (__m_r = (((RANDOM & 7) << 60) | (RANDOM << 45) | (RANDOM << 30) \
                       | (RANDOM << 15) | RANDOM) & __m_m) >= __m_n )); do :; done
    math._ret "${__m_vals[__m_r]}"
}

# IsNan / IsInfinite: test for the nan / +-inf tokens the engine emits, in
# every spelling it or a caller may use. Pure-bash predicates (R8).
math.isNan() {
    local __m_re='^[+-]?([nN][aA][nN])$'
    if [[ "${1:-}" =~ $__m_re ]]; then math._retBool 0; else math._retBool 1; fi
}
math.isInfinite() {
    local __m_re='^[+-]?([iI][nN][fF]|[iI][nN][fF][iI][nN][iI][tT][yY])$'
    if [[ "${1:-}" =~ $__m_re ]]; then math._retBool 0; else math._retBool 1; fi
}

# FPU control — WONTFIX: bash has no FPU control word. Getters report the
# conventional default (informational only); setters are rc 1;
# clearExceptions is a no-op (there are no pending FPU exceptions in bash).
math.getRoundMode()     { math._ret "rmNearest"; }
math.setRoundMode()     { math._err; }
math.getPrecisionMode() { math._ret "pmDouble"; }
math.setPrecisionMode() { math._err; }
math.getExceptionMask() { math._ret "[exInvalidOp,exDenormalized,exZeroDivide,exOverflow,exUnderflow,exPrecision]"; }
math.setExceptionMask() { math._err; }
math.clearExceptions()  { math._ret ""; }

build math
