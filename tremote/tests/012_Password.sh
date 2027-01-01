#!/usr/bin/env bash
# Password - a login by password. Only root's sshd can check one, so there has to be one, made for it: KT_SSHD_USER on 127.0.0.1:KT_SSHD_PORT
# with KT_SSHD_PASS, the host key's public half in /etc/ssh/kt_host.pub (.github/ci/sshtools.sh -u). Without it: a skip.
source "$(dirname "${BASH_SOURCE[0]}")/trm_testlib.sh"
t_init Password "$0" "$@"
source "$TRM_TESTS/trm_sshd.sh"
if [[ -z ${KT_SSHD_USER-} ]]; then skip "a login by password" "no KT_SSHD_USER here"; t_done
else
    HOME_SSH=$(home_ssh) CLI=$(type -P ssh) PORT=$KT_SSHD_PORT P=$KT_SSHD_PASS
    unset KT_SSHD_PASS
    mkdir "$S"; chmod 700 "$S"; cp /etc/ssh/kt_host.pub "$S/hk.pub"
    client "$KT_SSHD_USER"; conf 'PubkeyAuthentication no' 'PasswordAuthentication yes'; knows "[127.0.0.1]:$PORT" hk
    n=0
    ask() { n=$(( n + 1 )) says="$1|$2" RESULT=$A; }
    login() { n=0; r.Close; call r.Connect ask; }
    TRemote.new r; r.Init "$KT_SSHD_USER@127.0.0.1"; r.Limit = 40
    call r.Connect; is "nobody to be asked" "${R%% (*}" '1 127.0.0.1 has refused the login'
    # (one wrong one and no more: an sshd since 9.8 shuts out who fails often)
    r.KeepSecret; A="${P}x"; login; is "a wrong one: one question" "$n ${R%% (*}" '1 1 127.0.0.1 has refused the login'
    is "... the words" "$says" "secret|$KT_SSHD_USER@127.0.0.1's password: "
    A=$P; login; is "the right one" "$n $R" '1 0 |old'
    call r.List / A; is "... a listing" "${R##*|}" /
    A=never; login; is "kept" "$n ${R%%|*}" '0 0 '
    r.ForgetSecret; A=$P; login; is "forgotten: asked again" "$n ${R%%|*}" '1 0 '
    a=$(grep -rlF -- "$P" "$TMPDIR" 2>/dev/null); is "in no file" "$a" ''
    r.delete
    is "known_hosts of this user is as before" "$(home_ssh)" "$HOME_SSH"
    t_done
fi
