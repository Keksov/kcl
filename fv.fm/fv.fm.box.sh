#!/usr/bin/env bash
[[ ${__KK_UNITS[@]@a} == A* ]] || source "${BASH_SOURCE%fv.fm.box.sh}../../kbool.sh" || return
kk.unit fv.fm.box || return $__kk_unit_rc

# A part of fv.fm, loaded by fv.fm.sh: `kk.uses fv.fm`, never this unit alone
# (that gives its functions without the rest of kfm). In it:
# the menu, the key list, the settings and their box, bookmarks, places
# and their window

# ---- the menu, the key list, F2 (stage 21) --------------------------------------------
# F9 (and a click on `9PullDn`) posts cmMenu; fv.fm._menu makes a TMenuBar from
# the present settings, runs it and removes it, so nothing is kept from one
# opening to the next. A menu item's command is the key bar's where there is
# one, else a cmFm… command that names its target value; fv.fm._mcmd calls the
# function the key calls.

# fv.fm._menu — cmMenu: nothing while no panel is the desktop's current window
# (a dialog). The bar is made over row 0 of the application (the desktop is not
# moved), its first highlight on the active panel's item (the top menu's
# Default, the one entry of the bar's model written here), run by its own
# HandleEvent (FV DoSelect: modal, the chosen command posted), then removed
fv.fm._menu() {
    local __fvm_an __fvm_b __fvm_r=${RESULT-}
    local -a __fvm_l=()
    fv.fm._act
    [[ -n $__fvm_an ]] || return 0
    fv.fm._mlist
    local -n __fvm_ad=${__FV_FM_APP}_data
    fv.views._newReserved "$__FV_FM_APP" fmmenu TMenuBar 0 0 "${__fvm_ad[SizeX]:-0}" 1 "${__fvm_l[@]}" || return 0
    __fvm_b=$RESULT
    if fv.views.insert "$__FV_FM_APP" "$__fvm_b"; then
        if (( __fvm_an )); then
            local -n __fvm_ml=${__fvm_b}_mlast __fvm_md=${__fvm_b}_mdef
            __fvm_md[0]=${__fvm_ml[0]}
        fi
        __FV_FM_KM=menu __FV_FM_MOFF=0
        FV_EV_WHAT=evCommand FV_EV_COMMAND=cmMenu
        fv.views._virt "$__fvm_b" HandleEvent || :
        __FV_FM_KM=''
        fv.views.delete "$__FV_FM_APP" "$__fvm_b" || :
    fi
    "$__fvm_b.delete" || :
    RESULT=$__fvm_r
}

# fv.fm._mlist — the caller's __fvm_l = the menu's LIST (fv.menus). An F-key is
# an item's KEY (it chooses the item while the menu is open), but not F10: there
# it closes the menu (fv.fm._kmap)
fv.fm._mlist() {
    # (__fvm_av: the rows a box has between the bar and the key bar, frame
    # included. A box that does not fit loses its separators; still too high,
    # part of it goes into submenus)
    local -n __fvm_md=${__FV_FM_APP}_data
    local __fvm_av=$(( ${__fvm_md[SizeY]:-25} - 2 )) __fvm_cr REPLY
    local -a __fvm_fl=() __fvm_cl=() __fvm_cn=()
    # (its text is the plugin's row in PLN; Command is a row longer then)
    fv.fm._cnWho
    if [[ -n $REPLY ]]; then __fvm_cn=(item "${__FV_FM_PLN[$REPLY]}" Ctrl+F '' cmFmConnect ''); fi
    __fvm_cr=$(( ${#__fvm_cn[@]} > 0 ))
    # (a narrow screen: the two widest names shortened, so that Command fits)
    local __fvm_on="Insert ~o~ther panel's name" __fvm_im='Insert ~i~ts marked names'
    if (( ${__fvm_md[SizeX]:-80} < 50 )); then __fvm_on='Insert ~o~ther name' __fvm_im='Insert ~i~ts marked'; fi
    if (( __fvm_av >= 20 )); then __fvm_fl=(line); fi
    if (( __fvm_av >= 13 + __fvm_cr )); then __fvm_cl=(line); fi
    local -a __fvm_in=(item 'Insert ~n~ame' 'Ctrl+X p' '' cmFmNamesp ''
        item 'Insert mar~k~ed names' 'Ctrl+X t' '' cmFmNamest ''
        item "$__fvm_on" 'Ctrl+X Ctrl+P' '' cmFmOtherp ''
        item "$__fvm_im" 'Ctrl+X Ctrl+T' '' cmFmOthert '')
    if (( __fvm_av < 12 + __fvm_cr )); then __fvm_in=(sub '~I~nsert' "${__fvm_in[@]}" end); fi
    # (the bar's six names take 43 columns)
    local __fvm_cm='~C~ommand' __fvm_g
    local -a __fvm_rf=()
    if (( ${__fvm_md[SizeX]:-80} < 43 )); then __fvm_cm='~C~md'; fi
    __fvm_l=(sub '~L~eft')
    fv.fm._mpanel 0
    __fvm_l+=(end
        sub '~F~ile'
            item '~V~iew' F3 kbF3 cmFmView ''
            item '~E~dit' F4 kbF4 cmFmEdit '')
    if (( __fvm_av >= 18 )); then
        __fvm_l+=(item 'Ne~w~ file' Shift+F4 kbShiftF4 cmFmNew '')
    fi
    __fvm_l+=(item '~C~opy' F5 kbF5 cmFmCopy ''
            item '~R~ename or move' F6 kbF6 cmFmRenMov '')
    if (( __fvm_av >= 18 )); then
        __fvm_l+=(item 'Re~n~ame' Shift+F6 kbShiftF6 cmFmRename ''
            item 'New ~f~older' F7 kbF7 cmFmMkdir ''
            item '~D~elete' F8 kbF8 cmFmDelete ''
            item 'Pac~k~...' Alt+F5 kbAltF5 cmFmPack ''
            item 'Un~p~ack...' Alt+F9 kbAltF9 cmFmUnpack ''
            item 'Test arc~h~ive' '' '' cmFmTest ''
            ${__fvm_fl[@]+"${__fvm_fl[@]}"}
            item '~S~elect group' + '' cmFmSel1 ''
            item '~U~nselect group' - '' cmFmSel0 ''
            item '~I~nvert selection' '*' '' cmFmSeli ''
            item 'S~t~atistics' Ctrl+L '' cmFmStat ''
            ${__fvm_fl[@]+"${__fvm_fl[@]}"})
    else
        __fvm_l+=(item '~D~elete' F8 kbF8 cmFmDelete ''
            sub 'Ne~w~'
                item 'Ne~w~ file' Shift+F4 kbShiftF4 cmFmNew ''
                item 'New ~f~older' F7 kbF7 cmFmMkdir ''
                item 'Re~n~ame' Shift+F6 kbShiftF6 cmFmRename ''
                item 'Pac~k~...' Alt+F5 kbAltF5 cmFmPack ''
                item 'Un~p~ack...' Alt+F9 kbAltF9 cmFmUnpack ''
                item 'Test arc~h~ive' '' '' cmFmTest ''
            end
            sub '~S~elect'
                item '~S~elect group' + '' cmFmSel1 ''
                item '~U~nselect group' - '' cmFmSel0 ''
                item '~I~nvert selection' '*' '' cmFmSeli ''
                item 'S~t~atistics' Ctrl+L '' cmFmStat ''
            end)
    fi
    __fvm_l+=(item '~Q~uit' F10 '' cmQuit ''
        end
        sub "$__fvm_cm"
            item 'S~w~ap panels' Ctrl+U '' cmFmSwap ''
            item '~Q~uick search' Ctrl+S '' cmFmSearch ''
            item '~M~ain screen' Ctrl+O '' cmFmScreen ''
            item '~P~laces shown before' Alt+Down '' cmFmPlaces ''
            item 'Command ~h~istory' Alt+H '' cmFmHist ''
            item '~B~ookmarks' Ctrl+D '' cmFmBook ''
            ${__fvm_cn[@]+"${__fvm_cn[@]}"}
            ${__fvm_cl[@]+"${__fvm_cl[@]}"}
            "${__fvm_in[@]}"
        end
        sub '~O~ptions')
    for __fvm_g in ${__FV_FM_CFGG[@]+"${__FV_FM_CFGG[@]}"}; do
        fv.fm._cfgRow "$__fvm_g"
        __fvm_l+=(item "${__fvm_rf[1]}" '' '' "cmFmOpt_${__fvm_rf[0]}" '')
    done
    __fvm_l+=(end
        sub '~H~elp'
            item '~K~eys' F1 kbF1 cmFmHelp ''
            item '~A~bout' '' '' cmFmAbout ''
        end
        sub '~R~ight')
    fv.fm._mpanel 1
    __fvm_l+=(end)
}

# fv.fm._mpanel N — panel N's items into the caller's __fvm_l: `* ` before what
# is on. `unsorted` sorts as name does and has Name's star. Drive: the Windows
# runtimes only (as Alt+F1 / F2)
fv.fm._mpanel() {
    local __fvm_s=${__FV_FM_SORT[$1]} __fvm_m=${__FV_FM_MODE[$1]}
    if [ "$__fvm_s" = unsorted ]; then __fvm_s=name; fi
    local __fvm_dr=0 __fvm_sm=0
    local -a __fvm_ln=()
    if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]]; then __fvm_dr=1; fi
    if (( __fvm_av >= 15 + __fvm_dr )); then __fvm_ln=(line); elif (( __fvm_av < 12 + __fvm_dr )); then __fvm_sm=1; fi
    fv.fm._mi "$__fvm_m" full '~F~ull list' "cmFmSet$1_mode_full"
    fv.fm._mi "$__fvm_m" brief '~B~rief list' "cmFmSet$1_mode_brief"
    __fvm_l+=(${__fvm_ln[@]+"${__fvm_ln[@]}"})
    if (( __fvm_sm )); then __fvm_l+=(sub '  ~O~rder'); fi
    fv.fm._mi "$__fvm_s" name '~N~ame order' "cmFmSet$1_sort_name"
    fv.fm._mi "$__fvm_s" ext 'E~x~tension order' "cmFmSet$1_sort_ext"
    fv.fm._mi "$__fvm_s" size '~S~ize order' "cmFmSet$1_sort_size"
    fv.fm._mi "$__fvm_s" mtime '~T~ime order' "cmFmSet$1_sort_mtime"
    if (( __fvm_sm )); then __fvm_l+=(end sub '  Dis~p~lay'); else __fvm_l+=(${__fvm_ln[@]+"${__fvm_ln[@]}"}); fi
    fv.fm._mi "${__FV_FM_REV[$1]}" 1 '~R~everse order' "cmFmSet$1_rev_$(( ! __FV_FM_REV[$1] ))"
    fv.fm._mi "${__FV_FM_DF[$1]}" 1 'Folders f~i~rst' "cmFmSet$1_df_$(( ! __FV_FM_DF[$1] ))"
    fv.fm._mi "${__FV_FM_HID[$1]}" 1 'Show ~d~ot files' "cmFmSet$1_hid_$(( ! __FV_FM_HID[$1] ))"
    if (( __fvm_sm )); then __fvm_l+=(end); fi
    __fvm_l+=(${__fvm_ln[@]+"${__fvm_ln[@]}"} item '  Read a~g~ain' '' '' "cmFmRead$1" '')
    if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]]; then
        __fvm_l+=(item '  Dri~v~e...' "Alt+F$(( $1 + 1 ))" '' "cmFmDrive$1" '')
    fi
}
# fv.fm._mi NOW VALUE TEXT CMD — one setting's item, starred when NOW is VALUE
fv.fm._mi() {
    local __fvm_t='  '
    if [ "$1" = "$2" ]; then __fvm_t='* '; fi
    __fvm_l+=(item "$__fvm_t$3" '' '' "$4" '')
}

# fv.fm._mcmd APP CMD — the commands of the menu that are not the key bar's,
# and F1's and F2's; nothing while no panel is the desktop's current window.
# cmFmMenuOff (fv.fm._kmap) is here for nothing: it only closed the menu
fv.fm._mcmd() {
    local __fvm_an __fvm_x
    fv.fm._act
    [[ -n $__fvm_an ]] || return 0
    case $2 in
        cmFmSet[01]_*) __fvm_x=${2#cmFmSet?_}
            fv.fm._set "${2:7:1}" "${__fvm_x%_*}" "${__fvm_x#*_}" ;;
        cmFmRead[01]) fv.fm._again "${2: -1}" ;;
        cmFmDrive[01]) fv.fm._drive "${2: -1}" || : ;;
        cmFmSel[01i]) fv.fm._sel "$__fvm_an" "${2: -1}" ;;
        cmFmStat) fv.fm._stats "$__fvm_an" ;;
        cmFmTest) fv.fm._test ;;
        cmFmSwap) fv.fm._swap ;;
        cmFmSearch)
            # (the search's own start, as the key makes it)
            local FV_EV_WHAT=evKeyDown FV_EV_KEY=kbCtrlS FV_EV_CHAR=''
            fv.fm._qs "$1" ;;
        cmFmScreen) fv.app.showMainScreen || : ;;
        cmFmPlaces) fv.fm._recents "$__fvm_an" places ;;
        cmFmHist) fv.fm._recents "$__fvm_an" cmds ;;
        cmFmBook) fv.fm._books "$__fvm_an" ;;
        cmFmConnect) fv.fm._connect "$__fvm_an" ;;
        cmFmNames[pt]) fv.fm._names "$__fvm_an" "${2: -1}" ;;
        cmFmOther[pt]) fv.fm._names "$(( 1 - __fvm_an ))" "${2: -1}" ;;
        cmFmHelp) fv.fm._keys ;;
        cmFmAbout) fv.fm._about ;;
        cmFmOpt_*) fv.fm._sbox "${2#cmFmOpt_}" ;;
        cmFmUserMenu) fv.msgbox.messageBox $'There is no user menu yet.\nF9 opens the menu.' "$(( FV_MF_INFORMATION | FV_MF_OKBUTTON ))" || : ;;
    esac
}

# fv.fm._about — Help > About
fv.fm._about() {
    fv.msgbox.messageBox 'kfm %s\nA two-panel file manager in bash\nhttps://github.com/Keksov/kbool' \
        "$(( FV_MF_INFORMATION | FV_MF_OKBUTTON ))" -- "$__FV_FM_VER" || :
}

# fv.fm._kmap — a key read while the menu or the key list runs (KM). The menu:
# F9, F10 and Ctrl+C close all of it and do nothing else (a command no menu
# level knows goes up through all of them). The key list: F1, F10 and Ctrl+C
# close it. Ctrl+C is counted in NCC
fv.fm._kmap() {
    local __fvm_c='' __fvm_k=$FV_EV_KEY __fvm_f=kbF1 __fvm_m=cmCancel
    if [ "$__FV_FM_KM" = menu ]; then __fvm_f=kbF9 __fvm_m=cmFmMenuOff; fi
    if [ "$__fvm_k" = "$__fvm_f" ] || [ "$__fvm_k" = kbF10 ] || [ "$__fvm_k" = kbCtrlC ]; then __fvm_c=$__fvm_m; fi
    [[ -n $__fvm_c ]] || return 0
    if [ "$FV_EV_KEY" = kbCtrlC ]; then __FV_FM_NCC=$(( __FV_FM_NCC + 1 )); fi
    fv.drivers.clearEvent
    FV_EV_WHAT=evCommand FV_EV_COMMAND=$__fvm_c FV_EV_INFO='' RESULT=evCommand
}

# fv.fm._klist — __FMFV_keys: the key list's rows, at most 70 cells, ASCII; a
# heading at column 0, a key indented (its names before column 26, split by
# `, `). README "Keys" says the same
fv.fm._klist() {
    local REPLY
    __FMFV_keys=('Panels'
        '  Tab                     the other panel'
        '  Up, Down, PgUp, PgDn    move in the list'
        '  Home, End               move in the list (empty command line)'
        '  Left, Right             the other column of the brief list'
        '  Enter                   into a folder or an archive; run a program'
        '  Ctrl+PgDn               into a folder, or an archive by its content'
        '  Ctrl+PgUp               up one folder'
        '  Backspace               up one folder (empty command line)'
        '  Ctrl+R                  read the folder again'
        '  Ctrl+U                  swap the panels'
        '  Ctrl+D                  the bookmarks: go to one, add this folder'
        '  Alt+Down                the places shown before: go to one'
        '  Alt+.                   show or hide the dot files')
    # (only where a plugin has it: without one the key does nothing)
    fv.fm._cnWho
    if [[ -n $REPLY ]]; then __FMFV_keys+=('  Ctrl+F                  connect to a server'
        '                          (F3, F5 and Space work there so far)'); fi
    if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]]; then
        __FMFV_keys+=('  Alt+F1, Alt+F2          the drives of the left / right panel')
    fi
    __FMFV_keys+=('  Ctrl+S, Alt+letter      quick search; Ctrl+S again: the next match'
        '  Esc                     end the quick search'
        '  Mouse                   click, double click (Enter), wheel'
        ''
        'Marks'
        '  Ins                     mark and move down'
        "  Space                   mark, count a folder's size (empty line)"
        '  +, -                    select / unselect by a mask (empty line)'
        '  *                       invert the marks of the files (empty line)'
        '  Mouse                   a right click marks the row'
        '  Ctrl+L                  count the files, folders and bytes'
        ''
        'Files'
        '  F3, F4                  view / edit the file'
        '  Shift+F4                a new file'
        '  F5                      copy'
        '  F6, Shift+F6            move or rename / rename'
        '  F7                      make a folder'
        '  F8                      delete'
        '  Alt+F5                  pack the entry, or the marked ones'
        '  Alt+F9                  unpack the archive, or the marked ones'
        '  Esc, Ctrl+C             in a progress box: cancel the job'
        ''
        'Command line'
        '  letters                 type into the line'
        '  Enter                   run the line'
        '  Left, Right, Home, End  move in the line'
        '  Ctrl+Left, Ctrl+Right   move by words'
        '  Backspace, Del          delete a character'
        '  Ctrl+Y                  delete the whole line'
        '  Ctrl+C                  empty the line'
        '  Shift+Ins               paste'
        '  Ctrl+X p, Alt+Enter     insert the name'
        '  Ctrl+X t                insert the marked names'
        "  Ctrl+X Ctrl+P           insert the other panel's name"
        "  Ctrl+X Ctrl+T           insert the other panel's marked names"
        '  Alt+P, Alt+N            the previous / next command'
        '  Alt+H                   the commands typed (Tab: the next list)'
        ''
        'Menu and other'
        '  F1                      this list'
        '  F2                      the user menu (there is none yet)'
        '  F9                      the menu'
        '  Ctrl+O                  the main screen, until any key'
        '  F10, Alt+X              quit'
        ''
        'Good to know'
        '  A file named like an archive (.zip, .tar.gz ...) is never run by'
        '  Enter. Ctrl+PgDn on a file that is no archive: a box says so.'
        '  In an archive F3, F5 to F8 and Shift+F6 work, F4 does not yet.'
        '  F5 and F6 in a folder go into the archive of the other panel.'
        '  File, Test archive in the menu checks one.'
        '  mintty may not send Alt+F5 and Alt+F9: the menu File has them.'
        '  A copy of a hard-linked file is a separate file.'
        '  Delete is permanent.'
        '  A move to another disk compares names, kinds and sizes, not the'
        '  contents, before the originals are deleted.'
        '  F3 and F4 run the programs set in the menu Options, else'
        '  $PAGER or less, and $VISUAL, $EDITOR or vi.'
        "  The settings and the last folders are kept in"
        '  ~/.config/kfm/settings ($XDG_CONFIG_HOME/kfm/settings, or the'
        '  file KFM_SETTINGS names), the bookmarks in a second file beside'
        '  it, with the same name and .bookmarks after it. The folders each'
        '  panel has shown are in two more, .places.a and .places.b.')
}

# fv.fm._keys — F1: the key list in a dialog: a TListBox with a scroll bar and
# OK; Esc, Enter, F1, F10, Ctrl+C and OK close it
fv.fm._keys() {
    local __fvm_sw __fvm_sh __fvm_w __fvm_h __fvm_x __fvm_d __fvm_b __fvm_r=${RESULT-}
    fv.fm._scr
    __fvm_w=$(( __fvm_sw > 76 ? 76 : __fvm_sw )) __fvm_h=$__fvm_sh
    fv.fm._klist
    fv.fm._kfit "$(( __fvm_w - 6 ))"
    __fvm_x=$(( (__fvm_sw - __fvm_w) / 2 ))
    fv.views._newReserved "$FV_DESKTOP" fmhelp TDialog "$__fvm_x" 0 "$(( __fvm_x + __fvm_w ))" "$__fvm_h" 'Keys' || return 0
    __fvm_d=$RESULT
    fv.views._newReserved "$__fvm_d" bar TScrollBar "$(( __fvm_w - 3 ))" 1 "$(( __fvm_w - 2 ))" "$(( __fvm_h - 3 ))" || :
    __fvm_b=$RESULT
    fv.views.insert "$__fvm_d" "$__fvm_b" || :
    fv.views._newReserved "$__fvm_d" list TListBox 2 1 "$(( __fvm_w - 3 ))" "$(( __fvm_h - 3 ))" 1 "$__fvm_b" || :
    fv.views.insert "$__fvm_d" "$RESULT" || :
    fv.dialogs.newList "$RESULT" __FMFV_keys || :
    __fvm_x=$(( (__fvm_w - 10) / 2 ))
    fv.views._newReserved "$__fvm_d" ok TButton "$__fvm_x" "$(( __fvm_h - 3 ))" "$(( __fvm_x + 10 ))" "$(( __fvm_h - 1 ))" 'O~K~' cmOK "$FV_BF_DEFAULT" || :
    fv.views.insert "$__fvm_d" "$RESULT" || :
    fv.views.selectNext "$__fvm_d" 0 || :
    __FV_FM_KM=keys
    fv.views.execView "$FV_DESKTOP" "$__fvm_d" || :
    __FV_FM_KM=''
    if [[ -n ${__FV_VW_LIVE[$__fvm_d]-} ]]; then "$__fvm_d.delete" || :; fi
    RESULT=$__fvm_r
}

# ---- the settings (stage 21) -------------------------------------------------------------
# Kept for the user: per panel the list, order, reverse, folders first and dot
# files, the two folders and the active side; no mark or command (a command may
# hold a password). The file is data: never sourced, only known keys with known
# values count. A changed setting goes through fv.fm._set / _swap, which write
# the whole file; the folders and the side are written with it and at the
# session's end (fv.fm._cfgEnd), not on each change of folder. In a value
# (a folder's name, a program) `%`, LF and CR are %25, %0A and %0D, every
# other byte itself.
# The settings box's values (PLAN §8.7): fv.fm._cfgSet changes one and marks it
# pending, one fv.fm._cfgSave follows. They, and the lines this kfm does not
# know, are read again right before each write (another kfm's stay); a pending
# one is not, until a write has taken it. Root leaves the programs.* of a file
# that is not root's as they are: whoever writes them chooses what runs.

# The settings table, one row a setting, read at each use:
# KEY|TYPE|DEFAULT|VALUES|VARIABLE|GROUP|LABEL|SHORT. TYPE text, bool or list;
# VALUES `VALUE[=TEXT];…` (a text row: none). A row without a GROUP is a
# panel's: the file has `left.KEY` and `right.KEY`, VARIABLE is an array (panel
# 0, 1), no box. A row with one is one key and a scalar; LABEL, and SHORT for a
# narrow screen, are its box's. `folder` and `active` are not rows
declare -ga __FV_FM_CFGT=(
    'list|list|full|full;brief|__FV_FM_MODE'
    'sort|list|name|name;ext;size;mtime;unsorted|__FV_FM_SORT'
    'reverse|bool|0|0;1|__FV_FM_REV'
    'foldersfirst|bool|1|0;1|__FV_FM_DF'
    'dotfiles|bool|1|0;1|__FV_FM_HID'
    'programs.viewer|text|||__FV_FM_PGV|programs|~V~iewer (F3), empty: $PAGER or less|~V~iewer; empty: $PAGER or less'
    'programs.editor|text|||__FV_FM_PGE|programs|~E~ditor (F4), empty: $VISUAL, $EDITOR or vi|~E~ditor; empty: $VISUAL, $EDITOR, vi'
)

# The groups of settings, each with its box, in the menu's order, one row each,
# read at each use: NAME|MENU|TITLE. NAME is the GROUP of the settings' rows and
# part of the menu's command (cmFmOpt_NAME), MENU the item of `Options` with its
# hot letter, TITLE the box's
declare -ga __FV_FM_CFGG=(
    'programs|~V~iewer and editor...|Viewer and editor'
)

# fv.fm._cfgRow ROW — the caller's __fvm_rf = the row's fields (split with no
# glob and no `read`: a row's texts are ASCII)
fv.fm._cfgRow() {
    local -
    local IFS='|'
    set -f
    __fvm_rf=($1)
}

# fv.fm._cfgInit — every setting at its default; no unknown line, nothing pending
fv.fm._cfgInit() {
    local __fvm_r __fvm_v
    local -a __fvm_rf=()
    __FV_FM_CFGU=() __FV_FM_CFGF=() __FV_FM_CFGP=() __FV_FM_CFGW=''
    for __fvm_r in "${__FV_FM_CFGT[@]}"; do
        fv.fm._cfgRow "$__fvm_r"
        __fvm_v=${__fvm_rf[4]}
        if [[ -n ${__fvm_rf[5]-} ]]; then printf -v "$__fvm_v" '%s' "${__fvm_rf[2]}"
        else
            printf -v "${__fvm_v}[0]" '%s' "${__fvm_rf[2]}"
            printf -v "${__fvm_v}[1]" '%s' "${__fvm_rf[2]}"
        fi
    done
}

# fv.fm._cfgOk TYPE VALUES VALUE — rc 0: a value the setting takes (text: any),
# letter for letter (`[`: a caller's nocasematch does not count)
fv.fm._cfgOk() {
    local __fvm_s=$2 __fvm_v
    if [ "$1" = text ]; then return 0; fi
    while [[ -n $__fvm_s ]]; do
        __fvm_v=${__fvm_s%%;*}
        if [ "$3" = "${__fvm_v%%=*}" ]; then return 0; fi
        if [ "$__fvm_v" = "$__fvm_s" ]; then break; fi
        __fvm_s=${__fvm_s#*;}
    done
    return 1
}

# fv.fm._cfgOwn FILE — rc 0: the user's own (a test's seam)
fv.fm._cfgOwn() { [[ -O $1 ]]; }
# fv.fm._cfgForeign — rc 0: root, and the settings file is there and not root's
# (one that is not there yet: root makes it)
fv.fm._cfgForeign() {
    (( ${__FV_FM_UID:-$EUID} == 0 )) && [[ -e $__FV_FM_CFG ]] && ! fv.fm._cfgOwn "$__FV_FM_CFG"
}

# fv.fm._cfgSet KEY VALUE — a setting of a group (the box's, not a panel's)
# changed and pending; nothing written. rc 2: no such key, a value it does not
# take, or one whose line the file cannot hold (16384 bytes)
fv.fm._cfgSet() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local __fvm_r REPLY
    local -a __fvm_rf=()
    for __fvm_r in "${__FV_FM_CFGT[@]}"; do
        fv.fm._cfgRow "$__fvm_r"
        if [[ -z ${__fvm_rf[5]-} ]] || ! [ "${__fvm_rf[0]}" = "$1" ]; then continue; fi
        fv.fm._cfgOk "${__fvm_rf[1]}" "${__fvm_rf[3]}" "$2" || return 2
        fv.fm._cfgEnc "$2"
        if (( ${#1} + 1 + ${#REPLY} > 16384 )); then return 2; fi
        printf -v "${__fvm_rf[4]}" '%s' "$2"
        __FV_FM_CFGP[$1]=1
        return 0
    done
    return 2
}

# fv.fm._cfgPath HEADLESS — CFG / CFGRO for a session. KFM_SETTINGS names the
# file, set empty it turns the settings off. Unset: off headless (no test or
# script touches the user's own file), else $XDG_CONFIG_HOME/kfm/settings (an
# absolute one), else $HOME/.config/kfm/settings; no usable HOME: off. As root
# with another user's HOME (sudo) that default file is read only, so that it
# never becomes root's
fv.fm._cfgPath() {
    local __fvm_f='' __fvm_h __fvm_b='\'
    __FV_FM_CFG='' __FV_FM_CFGRO='' __FV_FM_CFGE=''
    if [[ -n ${KFM_SETTINGS+x} ]]; then
        __fvm_f=$KFM_SETTINGS
        # (its folder is told by the last `/`)
        if [[ ( $OSTYPE == cygwin* || $OSTYPE == msys* ) && ( $__fvm_f == ?:* || $__fvm_f == "$__fvm_b"* ) ]]; then __fvm_f=${__fvm_f//"$__fvm_b"/'/'}; fi
        if [[ -n $__fvm_f && $__fvm_f != /* && $__fvm_f != ?:* ]]; then __fvm_f=$PWD/$__fvm_f; fi
    elif (( $1 )); then return 0
    else
        if [[ ${XDG_CONFIG_HOME-} == /* || ${XDG_CONFIG_HOME-} == ?:[/\\]* ]]; then __fvm_f=$XDG_CONFIG_HOME/kfm/settings
        elif [[ ( ${HOME-} == /* || ${HOME-} == ?:[/\\]* ) && -d ${HOME-} ]]; then __fvm_f=${HOME%/}/.config/kfm/settings
        fi
        if (( ${__FV_FM_UID:-$EUID} == 0 )); then
            __fvm_h=~root
            if ! [[ ${HOME-} -ef $__fvm_h ]]; then __FV_FM_CFGRO=1; fi
        fi
    fi
    __FV_FM_CFG=$__fvm_f
}

# fv.fm._cfgRead [end | again] — what the file says (only a regular file this
# user may read; its first 256 lines; mapfile, so no byte of it can join two
# lines). At the start: every valid line. `end` (the session's end): the
# panels' settings, folders (KF) and side (KA) the same way; the rest, and all
# `again` reads: the values of the groups' keys and the unknown lines, only
# from a whole file. One of kfm's (its first line, CFGH, or a part of that
# alone) without the `active=` line, the last one kfm writes, is cut: written in
# place, another kfm's write may be half done. A file with another first line is
# the user's own and counts. A pending value is never taken; a key that is not
# there keeps its value
fv.fm._cfgRead() {
    local __fvm_m=${1-}
    if [ "$__fvm_m" != again ]; then __FV_FM_KF=('' '') __FV_FM_KA='' __FV_FM_KP=('' ''); fi
    [[ -n $__FV_FM_CFG && -f $__FV_FM_CFG && -r $__FV_FM_CFG ]] || return 0
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local __fvm_l __fvm_r __fvm_k __fvm_v __fvm_n __fvm_z=0 __fvm_o=0 REPLY
    local -a __fvm_t=() __fvm_rf=() __fvm_u=()
    # (the table by key: a panel's rows, the groups'; then what the file gives)
    local -A __fvm_pr=() __fvm_gr=() __fvm_gv=() __fvm_gl=()
    for __fvm_r in "${__FV_FM_CFGT[@]}"; do
        fv.fm._cfgRow "$__fvm_r"
        if [[ -z ${__fvm_rf[5]-} ]]; then __fvm_pr[${__fvm_rf[0]}]=$__fvm_r
        else __fvm_gr[${__fvm_rf[0]}]=$__fvm_r; fi
    done
    { mapfile -t -n 256 __fvm_t < "$__FV_FM_CFG"; } 2>/dev/null || return 0
    if fv.fm._cfgForeign; then __fvm_o=1; fi
    for __fvm_r in ${__fvm_t[@]+"${__fvm_t[@]}"}; do
        __fvm_l=${__fvm_r%$'\r'}
        # (no line of kfm's is longer: a path's bytes, three for one at most)
        if (( ${#__fvm_l} > 16384 )) || [[ $__fvm_l != *=* ]]; then continue; fi
        __fvm_k=${__fvm_l%%=*} __fvm_v=${__fvm_l#*=}
        # (the charset first, also before a key indexes an array: `@`, nothing.
        # A comment, kfm's header too, has no key: not kept)
        if [[ $__fvm_k != [ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789_]* \
            || $__fvm_k == *[!ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789_.-]* ]]; then continue; fi
        if [ "$__fvm_k" = active ]; then
            if [ "$__fvm_v" = left ] || [ "$__fvm_v" = right ]; then
                __fvm_z=1
                if [ "$__fvm_m" != again ]; then __FV_FM_KA=$__fvm_v; fi
            fi
            continue
        fi
        if [[ -n ${__fvm_gr[$__fvm_k]+x} ]]; then
            __fvm_gl[$__fvm_k]=$__fvm_r
            fv.fm._cfgRow "${__fvm_gr[$__fvm_k]}"
            fv.fm._cfgDec "$__fvm_v"
            if fv.fm._cfgOk "${__fvm_rf[1]}" "${__fvm_rf[3]}" "$REPLY"; then __fvm_gv[$__fvm_k]=$REPLY; fi
            continue
        fi
        if [ "${__fvm_k%%.*}" = left ]; then __fvm_n=0
        elif [ "${__fvm_k%%.*}" = right ]; then __fvm_n=1
        else __fvm_u+=("$__fvm_l"); continue; fi
        if [ "${__fvm_k#*.}" = folder ]; then
            if [ "$__fvm_m" != again ]; then fv.fm._cfgDec "$__fvm_v"; __FV_FM_KF[__fvm_n]=$REPLY; fi
            continue
        fi
        if [ "${__fvm_k#*.}" = places ]; then
            if [ "$__fvm_m" != again ] && { [ "$__fvm_v" = a ] || [ "$__fvm_v" = b ]; }; then __FV_FM_KP[__fvm_n]=$__fvm_v; fi
            continue
        fi
        __fvm_k=${__fvm_k#*.}
        if [[ -z $__fvm_k || -z ${__fvm_pr[$__fvm_k]+x} ]]; then __fvm_u+=("$__fvm_l"); continue; fi
        if [ "$__fvm_m" = again ]; then continue; fi
        fv.fm._cfgRow "${__fvm_pr[$__fvm_k]}"
        if fv.fm._cfgOk "${__fvm_rf[1]}" "${__fvm_rf[3]}" "$__fvm_v"; then printf -v "${__fvm_rf[4]}[$__fvm_n]" '%s' "$__fvm_v"; fi
    done
    if [[ -n $__fvm_m ]] && (( ! __fvm_z )); then
        __fvm_l=${__fvm_t[0]-}
        if [ "$__fvm_l" = "$__FV_FM_CFGH" ] || (( ${#__fvm_t[@]} < 2 )) && [[ $__FV_FM_CFGH == "$__fvm_l"* ]]; then return 0; fi
    fi
    __FV_FM_CFGU=() __FV_FM_CFGF=()
    for __fvm_r in ${__fvm_u[@]+"${__fvm_u[@]}"}; do __FV_FM_CFGU+=("$__fvm_r"); done
    for __fvm_k in "${!__fvm_gr[@]}"; do
        if (( __fvm_o )) && [[ $__fvm_k == programs.* ]]; then
            if [[ -n ${__fvm_gl[$__fvm_k]+x} ]]; then __FV_FM_CFGF[$__fvm_k]=${__fvm_gl[$__fvm_k]}; fi
            continue
        fi
        if [[ -z ${__fvm_gv[$__fvm_k]+x} || -n ${__FV_FM_CFGP[$__fvm_k]+x} ]]; then continue; fi
        fv.fm._cfgRow "${__fvm_gr[$__fvm_k]}"
        printf -v "${__fvm_rf[4]}" '%s' "${__fvm_gv[$__fvm_k]}"
    done
}

# fv.fm._cfgOpen — the caller's __fvm_d[N] = the kept folder of panel N, its
# side into __fvm_s (1: the right one). A folder that is gone or cannot be
# listed: its nearest parent that can; only a root left of it, or nothing kept
# (a path that is not absolute): __fvm_d[N] stays. No message
fv.fm._cfgOpen() {
    local __fvm_n __fvm_f REPLY
    if [ "$__FV_FM_KA" = right ]; then __fvm_s=1; fi
    for __fvm_n in 0 1; do
        __fvm_f=${__FV_FM_KF[__fvm_n]}
        fv.fm._isAbs "$__fvm_f" || continue
        fv.fm._abs "$__fvm_f"
        __fvm_f=$REPLY
        while ! [[ -d $__fvm_f && -r $__fvm_f && -x $__fvm_f ]]; do
            __fvm_f=${__fvm_f%/*}
            fv.fm._abs "${__fvm_f:-/}"
            __fvm_f=$REPLY
            if tpath.isRoot "$__fvm_f"; then __fvm_f=''; break; fi
        done
        if [[ -n $__fvm_f ]]; then __fvm_d[__fvm_n]=$__fvm_f; fi
    done
}

# fv.fm._cfgEnc PATH — REPLY = PATH as a line of the file holds it
fv.fm._cfgEnc() {
    [[ ${LC_ALL[@]@a} == *r* ]] || local LC_ALL=C
    local __fvm_l=$'\n' __fvm_c=$'\r'
    REPLY=${1//'%'/'%25'}
    REPLY=${REPLY//"$__fvm_l"/'%0A'} REPLY=${REPLY//"$__fvm_c"/'%0D'}
}

# fv.fm._cfgDec TEXT — REPLY = TEXT of a line of the file as it was
fv.fm._cfgDec() {
    # (%25 last: `%250A` is a `%0A` of the name's own)
    local __fvm_l=$'\n' __fvm_c=$'\r'
    REPLY=${1//'%0A'/"$__fvm_l"}
    REPLY=${REPLY//'%0D'/"$__fvm_c"} REPLY=${REPLY//'%25'/'%'}
}

# fv.fm._side — the caller's __fvm_w = the active panel's side; none (no
# panel is current): the kept one
fv.fm._side() {
    local __fvm_an
    fv.fm._act
    __fvm_w=${__FV_FM_KA:-left}
    if [ "$__fvm_an" = 0 ]; then __fvm_w=left; elif [ "$__fvm_an" = 1 ]; then __fvm_w=right; fi
}

# fv.fm._cfgSave [quiet] — the file written from memory: the groups' keys (read
# again first), the panels' settings, folders and the active side, the unknown
# lines, `active=` last; 256 lines at most. In place (a symlink of the user's
# stays a link), its folder made (700) when missing: the one fork. rc 0
# written; 1 it failed (CFGW says why; told once a session, not with quiet; the
# settings still hold in it); 2 not written in this session: off, read only, or
# a program set here that root does not put into another's file (the rest is
# written). A write that worked ends the pending of what it took
fv.fm._cfgSave() {
    [[ -n $__FV_FM_CFG && -z $__FV_FM_CFGRO ]] || return 2
    local __fvm_f=$__FV_FM_CFG __fvm_d __fvm_w='' __fvm_n __fvm_k __fvm_v __fvm_t='' __fvm_lt='' __fvm_rt='' __fvm_o=0 __fvm_c=0 REPLY
    local -a __fvm_rf=()
    local -
    set +o noclobber
    __fvm_d=${__fvm_f%/*}
    fv.fm._cfgRead again
    if fv.fm._cfgForeign; then __fvm_o=1; fi
    for __fvm_k in "${__FV_FM_CFGT[@]}"; do
        fv.fm._cfgRow "$__fvm_k"
        __fvm_k=${__fvm_rf[0]} __fvm_n=${__fvm_rf[4]}
        if [[ -z ${__fvm_rf[5]-} ]]; then
            __fvm_v="${__fvm_n}[0]"
            __fvm_lt+="left.$__fvm_k=${!__fvm_v}"$'\n'
            __fvm_v="${__fvm_n}[1]"
            __fvm_rt+="right.$__fvm_k=${!__fvm_v}"$'\n'
            __fvm_c=$(( __fvm_c + 2 ))
        elif (( __fvm_o )) && [[ $__fvm_k == programs.* ]]; then
            if [[ -n ${__FV_FM_CFGF[$__fvm_k]+x} ]]; then __fvm_t+=${__FV_FM_CFGF[$__fvm_k]}$'\n' __fvm_c=$(( __fvm_c + 1 )); fi
        else
            fv.fm._cfgEnc "${!__fvm_n-}"
            __fvm_t+="$__fvm_k=$REPLY"$'\n' __fvm_c=$(( __fvm_c + 1 ))
        fi
    done
    fv.fm._base 0
    fv.fm._cfgEnc "$REPLY"
    __fvm_t+=$__fvm_lt"left.folder=$REPLY"$'\n'"left.places=${__FV_FM_RCK[0]}"$'\n'
    fv.fm._base 1
    fv.fm._cfgEnc "$REPLY"
    __fvm_t+=$__fvm_rt"right.folder=$REPLY"$'\n'"right.places=${__FV_FM_RCK[1]}"$'\n'
    # (the header, the two folders, the two lists' letters and `active=` are six more lines)
    __fvm_c=$(( 256 - 6 - __fvm_c ))
    for __fvm_v in ${__FV_FM_CFGU[@]+"${__FV_FM_CFGU[@]}"}; do
        if (( __fvm_c <= 0 )); then break; fi
        __fvm_t+=$__fvm_v$'\n' __fvm_c=$(( __fvm_c - 1 ))
    done
    fv.fm._side
    __fvm_t+="active=$__fvm_w"$'\n'
    __fvm_w=''
    if [[ -e $__fvm_f && ! -f $__fvm_f ]]; then __fvm_w='it is not a regular file'
    # (what it holds is not known: a write would drop it)
    elif [[ -e $__fvm_f && ! -r $__fvm_f ]]; then __fvm_w='it cannot be read'
    elif [[ -n $__fvm_d && ! -d $__fvm_d ]] && ! ( umask 077; exec mkdir -p -- "$__fvm_d" ) >/dev/null 2>&1; then __fvm_w='its folder cannot be made'
    elif ! { printf '%s\n%s' "$__FV_FM_CFGH" "$__fvm_t" > "$__fvm_f"; } 2>/dev/null; then __fvm_w='it cannot be written'
    fi
    __FV_FM_CFGW=$__fvm_w
    if [[ -z $__fvm_w ]]; then
        __fvm_c=0
        for __fvm_k in ${__FV_FM_CFGP[@]+"${!__FV_FM_CFGP[@]}"}; do
            if (( __fvm_o )) && [[ $__fvm_k == programs.* ]]; then __fvm_c=2
            else unset '__FV_FM_CFGP[$__fvm_k]'; fi
        done
        return "$__fvm_c"
    fi
    if [[ -n $__FV_FM_CFGE || ${1-} == quiet ]]; then return 1; fi
    __FV_FM_CFGE=1
    fv.fm._nm "$__fvm_f" 200
    fv.fm._msg 'The settings are not saved: %s: %s' "$__fvm_w" "$REPLY"
    return 1
}

# fv.fm._cfgEnd — the session's end: the file written when a value is pending or
# it does not hold these folders and this side. It is read first, so that what
# another kfm wrote meanwhile stays
fv.fm._cfgEnd() {
    [[ -n $__FV_FM_CFG && -z $__FV_FM_CFGRO ]] || return 0
    local __fvm_w __fvm_k __fvm_p='' __fvm_o=0
    fv.fm._cfgRead end
    fv.fm._side
    if fv.fm._cfgForeign; then __fvm_o=1; fi
    for __fvm_k in ${__FV_FM_CFGP[@]+"${!__FV_FM_CFGP[@]}"}; do
        if (( ! __fvm_o )) || [[ $__fvm_k != programs.* ]]; then __fvm_p=1; fi
    done
    local REPLY __fvm_l __fvm_r
    fv.fm._base 0
    __fvm_l=$REPLY
    fv.fm._base 1
    __fvm_r=$REPLY
    fv.fm._kpFirst
    if [[ -z $__fvm_p ]] && [ "${__FV_FM_KF[0]}" = "$__fvm_l" ] && [ "${__FV_FM_KF[1]}" = "$__fvm_r" ] && [ "$__FV_FM_KA" = "$__fvm_w" ] && [ "$REPLY" = "${__FV_FM_RCK[0]}" ]; then return 0; fi
    fv.fm._cfgSave quiet || :
}

# fv.fm._kpFirst — REPLY = the letter of the left panel's list by the file's two
# (KP): b when they say b and a, else a (no key, a pair that makes no sense)
fv.fm._kpFirst() {
    REPLY=a
    if [ "${__FV_FM_KP[0]}" = b ] && [ "${__FV_FM_KP[1]}" = a ]; then REPLY=b; fi
}

# ---- bookmarks (stage B4, plan docs/dev/fm/bookmarks/PLAN.md §4) ------------------------
# fv.fm._place N — REPLY = panel N's place as text: its folder's path, in a
# plugin's panel `NAME:PLACE`. This and
# fv.fm._goPlace are all that a list of places (bookmarks, a history) knows of a
# panel
fv.fm._place() {
    if [[ -n ${__FV_FM_PL[$1]-} ]]; then REPLY=${__FV_FM_PL[$1]}:${__FV_FM_PD[$1]-}; else REPLY=${__FV_FM_D[$1]}; fi
}

# fv.fm._goPlace N TEXT [ENTRY] — panel N goes to a place, the focus on ENTRY
# when it is shown there (also where the panel is already). `NAME:DATA` of a
# plugin in the registry (fv.fm._plName, on TEXT as it came): the panel's own
# object shows DATA when it serves it (Has, fv.fm._plGo), else a new one is
# opened (fv.fm._plOpen). `NAME:...` of a name no plugin has: a message that
# says so. Else an absolute path only (on the Windows runtimes
# `\` counts as `/`), any other text is a message. rc 1: the panel stays as it
# was, REPLY = why: `text` no full path, no such plugin, or DATA not one line of
# text, `plugin`
# the plugin did not come there (it said why; also the user's Esc), `gone` no
# folder there and its nearest parent that exists can be listed, `denied` every
# other case
fv.fm._goPlace() {
    local __fvm_p=$2 __fvm_e=${3-} __fvm_d __fvm_w=denied
    if fv.fm._plName "$2"; then
        __fvm_w=$REPLY __fvm_d=${2#*:}
        if ! fv.fm._plLine "$__fvm_d"; then
            fv.fm._msg 'Cannot go to %s: its place is not one line of text' "$__fvm_w"
            REPLY=text
            return 1
        fi
        fv.fm._place "$1"
        if [ "$2" = "$REPLY" ]; then
            if [[ -n $__fvm_e ]]; then fv.fm._pull "$1"; fv.fm._focus "$1" "$__fvm_e" || :; fi
            return 0
        fi
        local __fvm_h=1
        if [ "${__FV_FM_PL[$1]-}" = "$__fvm_w" ]; then
            __fvm_h=0
            fv.fm._plCall "${__FV_FM_PO[$1]}" Has "$__fvm_d" || __fvm_h=$?
        fi
        # (2, the user's Esc: nothing is opened)
        if (( __fvm_h == 2 )); then REPLY=plugin; return 1; fi
        if (( ! __fvm_h )); then
            fv.fm._plGo "$1" "$__fvm_d" "$__fvm_e" && return 0
        else
            fv.fm._plOpen "$1" "$__fvm_w" "$__fvm_d" "$__fvm_e" && return 0
        fi
        REPLY=plugin
        return 1
    fi
    # (a place written by a kfm that had the plugin; a drive is one letter)
    if [[ $2 == *:* ]] && fv.fm._nameOk "${2%%:*}"; then
        fv.fm._msg 'Cannot go to %s: this kfm has no plugin %s' "$2" "${2%%:*}"
        REPLY=text
        return 1
    fi
    if [[ $OSTYPE == cygwin* || $OSTYPE == msys* ]]; then __fvm_p=${__fvm_p//\\//}; fi
    if ! fv.fm._isAbs "$__fvm_p"; then
        fv.fm._msg 'Cannot go to %s: this is not the full path of a folder' "$2"
        REPLY=text
        return 1
    fi
    fv.fm._abs "$__fvm_p"
    __fvm_p=$REPLY
    fv.fm._place "$1"
    if [ "$__fvm_p" = "$REPLY" ] && [[ -d $__fvm_p ]]; then
        if [[ -n $__fvm_e ]]; then fv.fm._pull "$1"; fv.fm._focus "$1" "$__fvm_e" || :; fi
        return 0
    fi
    fv.fm._go "$1" "$__fvm_p" "$__fvm_e" && return 0
    if ! [[ -d $__fvm_p ]] && ! fv.fm._tooLong "$__fvm_p"; then
        __fvm_d=$__fvm_p
        until tpath.isRoot "$__fvm_d"; do
            __fvm_d=${__fvm_d%/*}
            fv.fm._abs "${__fvm_d:-/}"
            __fvm_d=$REPLY
            if [[ -e $__fvm_d ]]; then
                if [[ -d $__fvm_d && -r $__fvm_d && -x $__fvm_d ]]; then __fvm_w=gone; fi
                break
            fi
        done
    fi
    REPLY=$__fvm_w
    return 1
}

# fv.fm._isAbs PATH — rc 0: an absolute path (Windows runtimes: `C:/...` too)
fv.fm._isAbs() {
    local __fvm_l=ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz
    [[ $1 == /* || ( $OSTYPE == cygwin* || $OSTYPE == msys* ) && $1 == ["$__fvm_l"]:/* ]]
}

# fv.fm._beside SUFFIX — RESULT = the settings' name + SUFFIX, a file of kfm's
# beside them; '' while no session runs, with the settings off, and when they are
# no regular file (/dev/null)
fv.fm._beside() {
    RESULT=''
    if [[ -z $__FV_FM_CFG || -e $__FV_FM_CFG && ! -f $__FV_FM_CFG ]]; then return 0; fi
    RESULT=$__FV_FM_CFG$1
}

# fv.fm._nameOk [NAME] — rc 0: no NAME, or one that is a small letter and small
# letters or digits after it
fv.fm._nameOk() {
    local __fvm_l=abcdefghijklmnopqrstuvwxyz
    (( $# <= 1 )) || return 1
    (( $# )) || return 0
    # (`${1,,}`: under nocasematch the letters match capitals too)
    [[ $1 == ["$__fvm_l"]?* && $1 != *[!"$__fvm_l"0123456789]* ]] && [ "${1,,}" = "$1" ]
}

# fv.fm.bookmarkFile [NAME] — RESULT = the file of kfm's bookmarks, beside the
# settings: `SETTINGS.bookmarks`; of the list NAME (a plugin's own):
# `SETTINGS.bookmarks.NAME`. '' (a list for this session only) while no session
# runs, with the settings off, and when they are no regular file (/dev/null).
# rc 2: NAME is not a small letter and small letters or digits after it
fv.fm.bookmarkFile() {
    RESULT=''
    if ! fv.fm._nameOk "$@"; then
        kk.debug "Error: fv.fm.bookmarkFile: [NAME], NAME = [a-z][a-z0-9]+"
        return 2
    fi
    fv.fm._beside ".bookmarks${1+.$1}"
}

# fv.fm.recentFile NAME — RESULT = the file of a plugin's own list of recent
# things, `SETTINGS.recent.NAME`; '' and rc 2 as fv.fm.bookmarkFile. REPLY =
# `readonly` when the settings are read only, else '': a plugin makes its
# TRecentList so, as kfm its own (a member that answers in REPLY calls this
# before it sets REPLY)
fv.fm.recentFile() {
    RESULT='' REPLY=''
    if (( $# != 1 )) || ! fv.fm._nameOk "$1"; then
        kk.debug "Error: fv.fm.recentFile: NAME, NAME = [a-z][a-z0-9]+"
        return 2
    fi
    if [[ -n $__FV_FM_CFGRO ]]; then REPLY=readonly; fi
    fv.fm._beside ".recent.$1"
}

# fv.fm._books N — Ctrl+D: the bookmarks' menu over panel N, which goes to the
# one that is chosen. The first call loads the unit and makes the list; it lives
# until the session ends (fv.fm._main), with a change that could not be written
fv.fm._books() {
    local __fvm_p __fvm_t __fvm_w=${__FV_FM_W[$1]} __fvm_s=0 REPLY IFS=$' \t\n'
    local __kk_return_silent=1   # (kklass prints a method's RESULT in a subshell)
    if [[ -z $__FV_FM_BK ]]; then
        fv.fm.bookmarkFile
        __fvm_p=$RESULT
        if ! { kk.uses fv.bookmarks && fv.views._newReserved '' fmbook TBookmarks "$__fvm_p" ${__FV_FM_CFGRO:+readonly}; } >/dev/null 2>&1; then
            fv.fm._msg 'The bookmarks cannot be opened: the unit fv.bookmarks was not loaded'
            return 0
        fi
        __FV_FM_BK=$RESULT
    fi
    fv.fm._place "$1"
    __fvm_p=$REPLY __fvm_t=${REPLY##*/}
    # (a plugin's place is called by its title)
    if [[ -n ${__FV_FM_PL[$1]-} ]]; then __fvm_t=${__FV_FM_PT[$1]-}
    elif tpath.isRoot "$__fvm_p"; then __fvm_t=$__fvm_p; fi
    local -n __fvm_d=${__fvm_w}_data
    "$__FV_FM_BK.Execute" "$FV_DESKTOP" "$(( __fvm_d[OriginX] + 1 ))" "$(( __fvm_d[OriginY] + 1 ))" "$__fvm_p" "$__fvm_t" || __fvm_s=$?
    if (( __fvm_s )); then return 0; fi
    fv.fm._goPlace "$1" "$RESULT" || :
}

# ---- places (stage H2, plan docs/dev/fm/plugins/PLAN.md §6) -----------------------------
# Each panel keeps the places it has shown: a TRecentList (kcl/trecentlist) by a
# letter, `a` or `b`, in a file beside the settings, `SETTINGS.places.a` / `.b`;
# Ctrl+U takes the letter with the folder. Alt+Down shows them (below). A place is
# recorded when it is left (fv.fm._go: fv.fm._rcLeft, thinned), at the first
# thing done in it (fv.fm._did: a mark, a command, F3 / F4, a job of F5 to F8)
# and at the session's end (fv.fm._rcEnd). A record is the place's text, with
# the entry that had the focus as its extra; a plugin's place has its title as
# the label

# fv.fm._rcObj N — REPLY = the object of panel N's list, made at the first need
# (read only settings: a read only list). rc 1: no session, or it cannot be made
# (then not tried again)
fv.fm._rcObj() {
    local __fvm_k=${__FV_FM_RCK[$1]} RESULT='' IFS=$' \t\n'
    local __kk_return_silent=1   # (kklass prints a method's RESULT in a subshell)
    REPLY=''
    [[ -n $__FV_FM_APP ]] || return 1
    if [ "${__FV_FM_RCO[$__fvm_k]}" = - ]; then return 1; fi
    if [[ -z ${__FV_FM_RCO[$__fvm_k]} ]]; then
        fv.fm._beside ".places.$__fvm_k"
        if ! fv.views._newReserved '' "fmplaces$__fvm_k" TRecentList "$RESULT" ${__FV_FM_CFGRO:+readonly} >/dev/null 2>&1; then
            __FV_FM_RCO[$__fvm_k]=-
            return 1
        fi
        __FV_FM_RCO[$__fvm_k]=$RESULT
    fi
    REPLY=${__FV_FM_RCO[$__fvm_k]}
}

# fv.fm._rcAdd N TEXT ENTRY [LABEL] — the place TEXT, its focus on ENTRY, is the
# newest of panel N's list, shown as LABEL: cut to 200 characters, and by bytes
# so far that place, label and entry fit the class's record (the class would drop
# the entry first); where place and entry alone do not fit, so far that place and
# label do. What keeps a list from its file is not told here
fv.fm._rcAdd() {
    local __fvm_al=${4-} RESULT='' REPLY='' IFS=$' \t\n' __kk_return_silent=1
    fv.fm._rcObj "$1" || return 0
    local __fvm_o=$REPLY
    __fvm_al=${__fvm_al:0:200}
    # (a label equal to the place is written empty: nothing to cut)
    if [[ -n $__fvm_al ]] && ! [ "$__fvm_al" = "$2" ]; then
        fv.fm._rcCut "$2" "$__fvm_al" "$3"
        __fvm_al=$REPLY
    fi
    "$__fvm_o.Add" "$2" "$__fvm_al" "$3" >/dev/null 2>&1 || :
}

# fv.fm._rcBytes TEXT — RESULT = the bytes TEXT takes in a list's file
# (tlinefile's escapes). printf's width counts bytes in every locale, a readonly
# LC_ALL too; a text of 4000 bytes or more: 4000
fv.fm._rcBytes() {
    local __fvm_p
    tlinefile._enc "$1"
    printf -v __fvm_p '%4000s' "$REPLY"
    RESULT=$(( 4000 - ${#__fvm_p} + ${#REPLY} ))
}

# fv.fm._rcCut VALUE LABEL ENTRY — REPLY = LABEL cut at its end, by whole
# characters, to what a record of TRecentList has room for
fv.fm._rcCut() {
    local __fvm_l=$2 __fvm_room __fvm_v __fvm_k __fvm_two=$'\xc3\xa9' RESULT=''
    # (the record between its two LFs, less its two TABs)
    fv.fm._rcBytes "$1"
    __fvm_v=$RESULT
    fv.fm._rcBytes "$3"
    __fvm_room=$(( ${__TRL_LEN:-900} - 4 - __fvm_v - RESULT ))
    if (( __fvm_room < 0 )); then __fvm_room=$(( ${__TRL_LEN:-900} - 4 - __fvm_v )); fi
    while [[ -n $__fvm_l ]]; do
        fv.fm._rcBytes "$__fvm_l"
        if (( RESULT <= __fvm_room )); then break; fi
        # (no character takes more than 4 bytes, so this is never too many)
        __fvm_k=$(( ${#__fvm_l} - (RESULT - __fvm_room + 3) / 4 ))
        if (( __fvm_k < 0 )); then __fvm_k=0; fi
        # (a shell that counts bytes: not inside a character)
        if (( ${#__fvm_two} == 2 )); then
            while (( __fvm_k > 0 )) && [[ ${__fvm_l:__fvm_k:1} == [$'\x80'-$'\xbf'] ]]; do
                __fvm_k=$(( __fvm_k - 1 ))
            done
        fi
        __fvm_l=${__fvm_l:0:__fvm_k}
    done
    REPLY=$__fvm_l
}

# fv.fm._rcAt N — REPLY = the name in panel N's focused row, '' for `..` and
# for no row
fv.fm._rcAt() {
    local -n __fvm_ro=__FMFV_${1}_ord __fvm_rn=__FMFV_${1}_dn
    local __fvm_f __fvm_e
    fv.fm._pull "$1"
    REPLY=''
    __fvm_f=$(( ${__FV_FM_FOC[$1]:-0} ))
    __fvm_e=${__fvm_ro[__fvm_f]-}
    if [[ -n $__fvm_e ]] && ! fv.fm._isUp "$1" "$__fvm_e"; then REPLY=${__fvm_rn[__fvm_f]-}; fi
}

# fv.fm._did N — something is done in the place panel N shows: at the first
# time it is recorded at once, a plugin's place with its title. Not without a
# session, nor for a folder that could not be listed
fv.fm._did() {
    if [ "${__FV_FM_RCD[$1]}" = 1 ] || [[ -z $__FV_FM_APP ]] || [ "${__FV_FM_INC[$1]-}" = 2 ]; then return 0; fi
    __FV_FM_RCD[$1]=1
    local __fvm_e REPLY
    fv.fm._rcAt "$1"
    __fvm_e=$REPLY
    fv.fm._place "$1"
    fv.fm._rcAdd "$1" "$REPLY" "$__fvm_e" "${__FV_FM_PT[$1]-}"
}

# fv.fm._rcBelow A B — rc 0: the place B lies below the place A, by the two
# texts, letter for letter (on the Windows runtimes `//host/x` is not below `/`)
fv.fm._rcBelow() {
    local __fvm_p=${1%/}/
    (( ${#2} > ${#__fvm_p} )) && [ "${2:0:${#__fvm_p}}" = "$__fvm_p" ] || return 1
    if [[ $__fvm_p == / && $2 == //* && ( $OSTYPE == cygwin* || $OSTYPE == msys* ) ]]; then return 1; fi
}

# fv.fm._rcWay OLD NEW — REPLY = the way from the place OLD to NEW: down, up,
# else jump
fv.fm._rcWay() {
    REPLY=jump
    if fv.fm._rcBelow "$1" "$2"; then REPLY=down
    elif fv.fm._rcBelow "$2" "$1"; then REPLY=up; fi
}

# fv.fm._rcLeft N OLD ENTRY [LABEL [WAY]] — panel N has left OLD, its focus on
# ENTRY and LABEL its title ('' for a folder), for the place it shows now, by WAY
# (down, up, jump; '': told by the two texts, fv.fm._rcWay, as for folders). OLD
# is recorded when something was done there, or it is left by a jump, or left
# upwards after the panel came to it by `down` or `jump` (PLAN §6.2); in every
# case it is held for the first row
fv.fm._rcLeft() {
    local REPLY=${5-}
    if [[ -z $REPLY ]]; then
        fv.fm._place "$1"
        fv.fm._rcWay "$2" "$REPLY"
    fi
    if [ "${__FV_FM_RCD[$1]}" = 1 ] || [ "$REPLY" = jump ] || { [ "$REPLY" = up ] && ! [ "${__FV_FM_RCW[$1]}" = up ]; }; then
        fv.fm._rcAdd "$1" "$2" "$3" "${4-}"
    fi
    __FV_FM_RCP[$1]=$2 __FV_FM_RCE[$1]=$3 __FV_FM_RCL[$1]=${4-} __FV_FM_RCW[$1]=$REPLY __FV_FM_RCD[$1]=''
}

# fv.fm._rcRows N ARRAY — ARRAY = value, label, extra of each row of panel N's
# places, RESULT = the rows: the place shown just before, then the list without
# it; the place shown now is never a row. A row's label is its text, a plugin's
# place (`NAME:...`, whether kfm has that plugin or not) its title: a label of
# the file counts for no other value. rc 0 also without a list
fv.fm._rcRows() {
    local -n __fvm_ra=$2
    local __fvm_c __fvm_h __fvm_i __fvm_j=0 __fvm_t REPLY IFS=$' \t\n' __kk_return_silent=1
    local -a __fvm_rl=()
    __fvm_ra=()
    fv.fm._place "$1"
    __fvm_c=$REPLY __fvm_h=${__FV_FM_RCP[$1]}
    if [[ -n $__fvm_h ]] && ! [ "$__fvm_h" = "$__fvm_c" ]; then
        __fvm_ra[0]=$__fvm_h
        __fvm_ra[1]=${__FV_FM_RCL[$1]:-$__fvm_h}
        __fvm_ra[2]=${__FV_FM_RCE[$1]}
        __fvm_j=3
    fi
    if fv.fm._rcObj "$1"; then "$REPLY.List" __fvm_rl >/dev/null 2>&1 || :; fi
    for (( __fvm_i = 0; __fvm_i + 2 < ${#__fvm_rl[@]}; __fvm_i += 3 )); do
        if [ "${__fvm_rl[__fvm_i]}" = "$__fvm_c" ] || [ "${__fvm_rl[__fvm_i]}" = "$__fvm_h" ]; then continue; fi
        __fvm_t=${__fvm_rl[__fvm_i]}
        __fvm_ra[__fvm_j]=$__fvm_t
        __fvm_ra[__fvm_j + 1]=$__fvm_t
        if [[ $__fvm_t == *:* ]] && fv.fm._nameOk "${__fvm_t%%:*}"; then __fvm_ra[__fvm_j + 1]=${__fvm_rl[__fvm_i + 1]}; fi
        __fvm_ra[__fvm_j + 2]=${__fvm_rl[__fvm_i + 2]}
        __fvm_j=$(( __fvm_j + 3 ))
    done
    RESULT=$(( __fvm_j / 3 ))
}

# fv.fm._rcEnd — the session's end: each panel's place recorded, unless the
# lists have no file or are read only; the lists closed
fv.fm._rcEnd() {
    local __fvm_i __fvm_e __fvm_o RESULT='' REPLY IFS=$' \t\n' __kk_return_silent=1
    fv.fm._beside .places
    if [[ -n $RESULT && -z $__FV_FM_CFGRO ]]; then
        for __fvm_i in 0 1; do
            fv.fm._rcAt "$__fvm_i"
            __fvm_e=$REPLY
            fv.fm._place "$__fvm_i"
            fv.fm._rcAdd "$__fvm_i" "$REPLY" "$__fvm_e" "${__FV_FM_PT[__fvm_i]-}"
        done
    fi
    for __fvm_i in a b; do
        __fvm_o=${__FV_FM_RCO[$__fvm_i]}
        if [[ -n $__fvm_o ]] && ! [ "$__fvm_o" = - ]; then "$__fvm_o.Close" >/dev/null 2>&1 || :; fi
    done
}

# ---- the window of the places and of the commands (stage H3, PLAN §6.3) ----------------
# fv.fm._rcWhy N — REPLY = one line on why panel N's places are not kept, ''
# when they are or when the user asked for that (read only settings, settings
# off). The list is loaded by this; its `reason` is looked at before and after,
# for the first load forgets what an Add before it has found
fv.fm._rcWhy() {
    local __fvm_o __fvm_b __fvm_a RESULT='' IFS=$' \t\n' __kk_return_silent=1
    local -a __fvm_rl=()
    fv.fm._rcObj "$1" || { REPLY=''; return 0; }
    __fvm_o=$REPLY
    local -n __fvm_od=${__fvm_o}_data
    __fvm_b=${__fvm_od[reason]-}
    "$__fvm_o.List" __fvm_rl >/dev/null 2>&1 || :
    __fvm_a=${__fvm_od[reason]-}
    fv.fm._rcNote "$__fvm_b" "$__fvm_a"
}

# fv.fm._rcNote BEFORE AFTER — REPLY = the line under a list for a TRecentList's
# `reason`, as it was before its List and after it; '' when there is nothing to
# say. Nothing is called
fv.fm._rcNote() {
    local __fvm_a=${2-}
    if [ "$__fvm_a" = none ]; then __fvm_a=${1-}; fi
    case $__fvm_a in
        foreign) REPLY='the file is not a list of kfm' ;;
        unreadable) REPLY='the file cannot be read' ;;
        notfile) REPLY='not a regular file' ;;
        readonly) REPLY='the file is read only'
            if [[ -n $__FV_FM_CFGRO ]]; then REPLY=''; fi ;;
        folder) REPLY='its folder cannot be made' ;;
        write) REPLY='the file cannot be written' ;;
        *) REPLY='' ;;
    esac
    if [[ -n $REPLY ]]; then REPLY="Not saved: $REPLY"; fi
}

# fv.fm._rcForget N PLACE — PLACE goes out of panel N's list, and is not held
# for the first row any more
fv.fm._rcForget() {
    local RESULT='' REPLY='' IFS=$' \t\n' __kk_return_silent=1
    if [ "${__FV_FM_RCP[$1]}" = "$2" ]; then __FV_FM_RCP[$1]='' __FV_FM_RCE[$1]='' __FV_FM_RCL[$1]=''; fi
    fv.fm._rcObj "$1" || return 0
    "$REPLY.Remove" "$2" >/dev/null 2>&1 || :
}

# fv.fm._cmForget TEXT — TEXT goes out of the commands (Alt+P starts again at
# the newest: the numbers have moved)
fv.fm._cmForget() {
    local RESULT='' REPLY='' IFS=$' \t\n' __kk_return_silent=1
    __FV_FM_HI=-1
    [[ -n $__FV_FM_CH ]] || return 0
    "$__FV_FM_CH.Remove" "$1" >/dev/null 2>&1 || :
}

# fv.fm._plLists N — the lists of its own that the plugin of panel N has (its
# `Lists`), into the caller's array __fvm_ls: NAME OBJECT ...; files: none, no
# call. The member fills a global of kfm's, so that no local of kfm's stands
# before its nameref. A pair is taken when the name is one line and not empty,
# no pair before it has that name, and OBJECT is a name whose List and Remove are
# functions; others are left out, an odd last element too. An error in the
# plugin (rc not 0): none, and no box, for the key has to open the places
fv.fm._plLists() {
    __fvm_ls=()
    [[ -n ${__FV_FM_PL[$1]-} ]] || return 0
    local -
    set +u
    local __fvm_s=0 __fvm_i __fvm_k __fvm_g __fvm_o RESULT='' REPLY='' IFS=$' \t\n'
    local __kk_return_silent=1
    local __fvm_abc=ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz_
    local -a __fvm_a=() __fvm_seen=()
    unset __FMPL_lists
    declare -ga __FMPL_lists=()
    fv.fm._plCall "${__FV_FM_PO[$1]}" Lists __FMPL_lists || __fvm_s=$?
    if (( ! __fvm_s )); then __fvm_a=("${__FMPL_lists[@]}"); fi
    unset __FMPL_lists
    __fvm_ls=()
    for (( __fvm_i = 0; __fvm_i + 1 < ${#__fvm_a[@]}; __fvm_i += 2 )); do
        __fvm_g=${__fvm_a[__fvm_i]} __fvm_o=${__fvm_a[__fvm_i + 1]}
        for __fvm_k in "${__fvm_seen[@]}"; do
            if [ "$__fvm_k" = "$__fvm_g" ]; then continue 2; fi
        done
        __fvm_seen+=("$__fvm_g")
        [[ -n $__fvm_g ]] && fv.fm._plLine "$__fvm_g" || continue
        [[ $__fvm_o == ["$__fvm_abc"]* && $__fvm_o != *[!"$__fvm_abc"0123456789]* ]] || continue
        declare -F -- "$__fvm_o.List" >/dev/null && declare -F -- "$__fvm_o.Remove" >/dev/null || continue
        __fvm_ls+=("$__fvm_g" "$__fvm_o")
    done
    return 0
}

# fv.fm._plRows OBJECT — the caller's __fvm_rw = the rows of OBJECT's List (value,
# label, extra each), by one call through fv.fm._plCall into a global of kfm's;
# none when it fails, or gives an array with holes or no whole number of rows
fv.fm._plRows() {
    local -
    set +u
    local __fvm_s=0 RESULT='' REPLY='' IFS=$' \t\n'
    local __kk_return_silent=1
    unset __FMPL_rows
    declare -ga __FMPL_rows=()
    fv.fm._plCall "$1" List __FMPL_rows || __fvm_s=$?
    local __fvm_c=${#__FMPL_rows[@]} __fvm_k="${!__FMPL_rows[*]}"
    __fvm_rw=()
    if (( ! __fvm_s && __fvm_c && __fvm_c % 3 == 0 )) && [[ ${__fvm_k##* } == "$(( __fvm_c - 1 ))" ]]; then
        __fvm_rw=("${__FMPL_rows[@]}")
    fi
    unset __FMPL_rows
}

# fv.fm._plReason OBJECT — REPLY = OBJECT's `reason` (a TRecentList's), '' when it
# has none. rc 0. Only an associative array is read: of any other variable
# `reason` would be arithmetic, which runs what a variable of that name holds
fv.fm._plReason() {
    local -
    set +u
    local -n __fvm_od=${1}_data
    REPLY=''
    if [[ ${__fvm_od[@]@a} == A* ]]; then REPLY=${__fvm_od[reason]-}; fi
}

# fv.fm._plForget OBJECT VALUE — Del in a plugin's list: the record goes, by
# OBJECT's Remove; rc 0 always
fv.fm._plForget() {
    local RESULT='' REPLY='' IFS=$' \t\n' __kk_return_silent=1
    fv.fm._plCall "$1" Remove "$2" || :
}

# fv.fm._recents N WHAT — the window over panel N with a list, and Tab to the
# next one, round: the lists of the panel's plugin (fv.fm._plLists, asked once),
# the places, the commands. WHAT `places` begins at the first of these, `cmds` at
# the commands. A place is gone to, the focus on the entry it was left on; one
# that is gone can be taken out of the list. A command is put on the line, not
# run. A row of a plugin's list goes to the plugin (Pick), the window closed
fv.fm._recents() {
    local __fvm_n=$1 __fvm_i=0 __fvm_k __fvm_s __fvm_v __fvm_e __fvm_o __fvm_b __fvm_rcut __fvm_sw __fvm_sh RESULT='' REPLY=''
    local -a __fvm_rdel=() __fvm_ls=()
    local -a __fvm_rw=()
    fv.fm._plLists "$__fvm_n"
    # (the round: the plugin's lists 0 ... k-1, the places k, the commands k+1)
    __fvm_k=$(( ${#__fvm_ls[@]} / 2 ))
    if [ "$2" = cmds ]; then __fvm_i=$(( __fvm_k + 1 )); fi
    while :; do
        __fvm_s=0
        if (( __fvm_i < __fvm_k )); then
            __fvm_o=${__fvm_ls[2 * __fvm_i + 1]}
            fv.fm._plReason "$__fvm_o"
            __fvm_b=$REPLY
            fv.fm._plRows "$__fvm_o"
            fv.fm._plReason "$__fvm_o"
            fv.fm._rcNote "$__fvm_b" "$REPLY"
            __fvm_rcut=fv.fm._nm __fvm_rdel=(fv.fm._plForget "$__fvm_o")
            fv.fm._rbox "$__fvm_n" "${__fvm_ls[2 * __fvm_i]}" 'No entries yet' __fvm_rw "$REPLY" || __fvm_s=$?
        elif (( __fvm_i == __fvm_k )); then
            fv.fm._rcWhy "$__fvm_n"
            __fvm_e=$REPLY
            fv.fm._rcRows "$__fvm_n" __fvm_rw
            __fvm_rcut=fv.fm._nmid __fvm_rdel=(fv.fm._rcForget "$__fvm_n")
            fv.fm._rbox "$__fvm_n" Places 'No places yet' __fvm_rw "$__fvm_e" || __fvm_s=$?
        else
            fv.fm._cmRows __fvm_rw
            __fvm_rcut=fv.fm._nm __fvm_rdel=(fv.fm._cmForget)
            fv.fm._rbox "$__fvm_n" Commands 'No commands yet' __fvm_rw || __fvm_s=$?
        fi
        if (( __fvm_s != 3 )); then break; fi
        __fvm_i=$(( (__fvm_i + 1) % (__fvm_k + 2) ))
    done
    if (( __fvm_s )); then return 0; fi
    __fvm_v=${__fvm_rw[3 * RESULT]} __fvm_e=${__fvm_rw[3 * RESULT + 2]}
    if (( __fvm_i < __fvm_k )); then
        __fvm_s=0
        # (Pick may leave the panel: the name is gone then)
        __fvm_b=${__FV_FM_PL[__fvm_n]}
        fv.fm._plCall "${__FV_FM_PO[__fvm_n]}" Pick "${__fvm_ls[2 * __fvm_i]}" "$__fvm_v" || __fvm_s=$?
        if (( __fvm_s == 1 )) && [[ -n $RESULT ]]; then
            fv.fm._msg 'Cannot use this entry in %s: %s' "$__fvm_b" "$RESULT"
        fi
        return 0
    fi
    if (( __fvm_i > __fvm_k )); then
        __FV_FM_HI=-1
        fv.fm._clSet "$__fvm_v"
        return 0
    fi
    REPLY=''
    fv.fm._goPlace "$__fvm_n" "$__fvm_v" "$__fvm_e" && return 0
    if ! [ "$REPLY" = gone ]; then return 0; fi
    fv.fm._scr
    fv.fm._nmid "$__fvm_v" "$(( (__fvm_sw > 64 ? 64 : __fvm_sw) - 14 ))"
    if fv.fm._ask Places "Remove $REPLY from the list?"; then fv.fm._rcForget "$__fvm_n" "$__fvm_v"; fi
}

# fv.fm._rbox N TITLE EMPTY ROWS [NOTE] — a list to choose from, over panel N:
# under its window's title row, as wide as it (38 cells at least, moved left
# where that does not fit), 1 to 16 rows. ROWS: an array of value, label, extra;
# a row shows the label, cut by the function __fvm_rcut of the caller (unset:
# fv.fm._nm). Typed text: only the rows whose label holds it, case apart. Del:
# the row goes, its value given to the caller's command __fvm_rdel[] (unset or
# empty: Del does nothing). NOTE: one row under the list. rc 0: RESULT = the chosen record's index; 1: nothing
# chosen; 3: Tab, the next list
fv.fm._rbox() {
    local -n __fvm_rx=$4
    local __fvm_sw __fvm_sh __fvm_w __fvm_x __fvm_y __fvm_h __fvm_d __fvm_b __fvm_i __fvm_l __fvm_t
    local __fvm_rn=$1 __fvm_rt=$2 __fvm_re=$3 __fvm_rq='' __fvm_rv='' __fvm_o=0 __fvm_c=${__fvm_rcut:-fv.fm._nm}
    local -a __fvm_rs=() __fvm_rk=() __fvm_rm=()
    fv.fm._scr
    local -n __fvm_wd=${__FV_FM_W[__fvm_rn]}_data
    __fvm_x=${__fvm_wd[OriginX]:-0} __fvm_y=$(( ${__fvm_wd[OriginY]:-0} + 1 )) __fvm_w=${__fvm_wd[SizeX]:-0}
    if (( __fvm_w < 38 )); then __fvm_w=38; fi
    if (( __fvm_w > __fvm_sw )); then __fvm_w=$__fvm_sw; fi
    if (( __fvm_x + __fvm_w > __fvm_sw )); then __fvm_x=$(( __fvm_sw - __fvm_w )); fi
    __fvm_h=$(( ${#__fvm_rx[@]} / 3 ))
    if (( __fvm_h < 1 )); then __fvm_h=1; elif (( __fvm_h > 16 )); then __fvm_h=16; fi
    __fvm_l=0
    if [[ -n ${5-} ]]; then __fvm_l=1; fi
    __fvm_h=$(( __fvm_h + 2 + __fvm_l ))
    if (( __fvm_y + __fvm_h > __fvm_sh )); then __fvm_h=$(( __fvm_sh - __fvm_y )); fi
    # (each row's text and its label for the search, made once)
    for (( __fvm_i = 0; __fvm_i + 2 < ${#__fvm_rx[@]}; __fvm_i += 3 )); do
        __fvm_t=${__fvm_rx[__fvm_i + 1]}
        "$__fvm_c" "$__fvm_t" "$(( __fvm_w - 3 ))"
        __fvm_rs+=("$REPLY")
        __fvm_rk+=("${__fvm_t,,}")
    done
    fv.fm._rbFill
    fv.views._newReserved "$FV_DESKTOP" fmrec TFmRecent "$__fvm_x" "$__fvm_y" "$(( __fvm_x + __fvm_w ))" "$(( __fvm_y + __fvm_h ))" "$__fvm_rt" || return 1
    __fvm_d=$RESULT
    fv.views._newReserved "$__fvm_d" bar TScrollBar "$(( __fvm_w - 1 ))" 1 "$__fvm_w" "$(( __fvm_h - 1 - __fvm_l ))" || :
    __fvm_b=$RESULT
    fv.views.insert "$__fvm_d" "$__fvm_b" || :
    fv.views._newReserved "$__fvm_d" list TListBox 1 1 "$(( __fvm_w - 1 ))" "$(( __fvm_h - 1 - __fvm_l ))" 1 "$__fvm_b" || :
    __fvm_rv=$RESULT
    fv.views.insert "$__fvm_d" "$__fvm_rv" || :
    fv.dialogs.newList "$__fvm_rv" __FMFV_rb || :
    if (( __fvm_l )); then
        fv.fm._nm "$5" "$(( __fvm_w - 5 ))"
        fv.views._newReserved "$__fvm_d" note TStaticText 2 "$(( __fvm_h - 2 ))" "$(( __fvm_w - 2 ))" "$(( __fvm_h - 1 ))" "$REPLY" || :
        fv.views.insert "$__fvm_d" "$RESULT" || :
    fi
    fv.views.selectNext "$__fvm_d" 0 || :
    fv.views.execView "$FV_DESKTOP" "$__fvm_d" || :
    __fvm_t=${RESULT-}
    # (the row chosen in the list shown, then the record it stands for)
    if [ "$__fvm_t" = cmOK ]; then
        local -n __fvm_vd=${__fvm_rv}_data
        __fvm_o=${__fvm_rm[${__fvm_vd[Focused]:-0}]}
    fi
    if [[ -n ${__FV_VW_LIVE[$__fvm_d]-} ]]; then "$__fvm_d.delete" || :; fi
    case $__fvm_t in
        cmOK) RESULT=$__fvm_o; return 0 ;;
        cmFmNext) return 3 ;;
    esac
    return 1
}

# fv.fm._rbFill — the box's list, __FMFV_rb, for the typed text __fvm_rq; rm
# takes a row to its record. No record holds the text: rc 1, the list as it was
# (no record at all: the line EMPTY)
fv.fm._rbFill() {
    local __fvm_i __fvm_q=${__fvm_rq,,}
    local -a __fvm_a=() __fvm_m=()
    for __fvm_i in ${__fvm_rs[@]+"${!__fvm_rs[@]}"}; do
        [[ ${__fvm_rk[__fvm_i]} == *"$__fvm_q"* ]] || continue
        __fvm_a+=("${__fvm_rs[__fvm_i]}")
        __fvm_m+=("$__fvm_i")
    done
    if (( ! ${#__fvm_m[@]} )); then
        if (( ${#__fvm_rs[@]} )) || [[ -n $__fvm_q ]]; then return 1; fi
        __fvm_a=("$__fvm_re")
    fi
    __FMFV_rb=(${__fvm_a[@]+"${__fvm_a[@]}"})
    __fvm_rm=(${__fvm_m[@]+"${__fvm_m[@]}"})
}

# fv.fm._rbText D TEXT — the typed text becomes TEXT, unless no row holds it:
# the focus on the first row
fv.fm._rbText() {
    local __fvm_o=$__fvm_rq
    __fvm_rq=$2
    if ! fv.fm._rbFill; then __fvm_rq=$__fvm_o; return 0; fi
    fv.fm._rbShow "$1" 0 0
}

# fv.fm._rbDel D — Del: the record of the row goes, the focus on the next one
# (the last row: the one before). No row left that holds the typed text: the
# text goes too, the other rows come back
fv.fm._rbDel() {
    local -n __fvm_ld=${__fvm_rv}_data
    local __fvm_f=${__fvm_ld[Focused]:-0} __fvm_p=${__fvm_ld[TopItem]:-0} __fvm_o
    if (( ! ${#__fvm_rm[@]} )) || [[ -z ${__fvm_rdel[*]-} ]]; then return 0; fi
    __fvm_o=${__fvm_rm[__fvm_f]}
    "${__fvm_rdel[@]}" "${__fvm_rx[3 * __fvm_o]}"
    unset "__fvm_rs[$__fvm_o]" "__fvm_rk[$__fvm_o]"
    if (( ! ${#__fvm_rs[@]} )); then __fvm_rq=''; fi
    if ! fv.fm._rbFill; then __fvm_rq='' __fvm_f=0 __fvm_p=0; fv.fm._rbFill || :; fi
    if (( __fvm_f >= ${#__FMFV_rb[@]} )); then __fvm_f=$(( ${#__FMFV_rb[@]} - 1 )); fi
    fv.fm._rbShow "$1" "$__fvm_f" "$__fvm_p"
}

# fv.fm._rbShow D FOCUSED TOP — the box drawn with the list as it is now; the
# title `Places: TEXT` (too long: its end)
fv.fm._rbShow() {
    local __fvm_t=$__fvm_rt
    local -n __fvm_dd=${1}_data __fvm_ld=${__fvm_rv}_data
    if [[ -n $__fvm_rq ]]; then __fvm_t+=": $__fvm_rq"; fi
    fv.fm._lcut "$__fvm_t" "$(( ${__fvm_dd[SizeX]:-0} - 16 ))"
    __fvm_dd[Title]=$REPLY
    __fvm_ld[Focused]=$2 __fvm_ld[TopItem]=$3
    fv.views._lvSetRange "$__fvm_rv" "${#__FMFV_rb[@]}"
    fv.views.drawView "$1" || :
}

# TFmRecent.HandleEvent — the window's keys before its list gets them: a
# character and Backspace change the typed text, Enter and a double click take
# the row, Del forgets it, Tab the next list, Esc and Ctrl+C nothing; the cursor keys are the
# list's, every other key does nothing
fv.fm._rbEvent() {
    local __fvm_c=''
    local -n __fvm_ld=${__fvm_rv}_data
    if [ "$FV_EV_WHAT" = evKeyDown ]; then
        case $FV_EV_KEY in
            kbUp) fv.dialogs._dlgEvent "$@"; return ;;
            kbDown) fv.dialogs._dlgEvent "$@"; return ;;
            kbPgUp) fv.dialogs._dlgEvent "$@"; return ;;
            kbPgDn) fv.dialogs._dlgEvent "$@"; return ;;
            kbHome) fv.dialogs._dlgEvent "$@"; return ;;
            kbEnd) fv.dialogs._dlgEvent "$@"; return ;;
            kbEnter) __fvm_c=cmOK ;;
            kbTab) __fvm_c=cmFmNext ;;
            kbEsc) __fvm_c=cmCancel ;;
            kbCtrlC) __fvm_c=cmCancel ;;
            kbChar) fv.fm._rbText "$1" "$__fvm_rq$FV_EV_CHAR" ;;
            kbBack) if [[ -n $__fvm_rq ]]; then fv.fm._rbText "$1" "${__fvm_rq%?}"; fi ;;
            kbDel) fv.fm._rbDel "$1" ;;
        esac
        fv.views.clearEvent "$1"
    elif [ "$FV_EV_WHAT" = evBroadcast ] && [ "${FV_EV_COMMAND-}" = cmListItemSelected ]; then
        __fvm_c=cmOK
        fv.views.clearEvent "$1"
    else
        # (a double click below the last row is none on a row: TListViewer would
        # take the last one)
        if [ "$FV_EV_WHAT" = evMouseDown ] && [ "${FV_EV_MOUSE_DOUBLE:-0}" = 1 ]; then
            # (the cell of the press inside the list)
            local __fvm_x=$(( FV_EV_MOUSE_X - __FV_VW_AX[$__fvm_rv] )) __fvm_y=$(( FV_EV_MOUSE_Y - __FV_VW_AY[$__fvm_rv] ))
            if (( __fvm_x >= 0 )) && (( __fvm_x < __fvm_ld[SizeX] )) && (( __fvm_y < __fvm_ld[SizeY] )) && (( __fvm_y >= __fvm_ld[Range] - __fvm_ld[TopItem] )); then
                fv.views.clearEvent "$1"
                return 0
            fi
        fi
        fv.dialogs._dlgEvent "$@"
        return
    fi
    if [[ -n $__fvm_c ]]; then
        # (the line EMPTY is no row to take)
        if [ "$__fvm_c" = cmOK ] && (( ! ${#__fvm_rm[@]} )); then __fvm_c=cmCancel; fi
        fv.views._virt "$1" EndModal "$__fvm_c" || :
    fi
    return 0
}

# ---- the settings box (stage 25b, PLAN §8.7) -------------------------------------------
# fv.fm._sbItems VALUES — a list's VALUES (`VALUE[=TEXT];…`) into the caller's
# __fvm_vs and __fvm_vt
fv.fm._sbItems() {
    local __fvm_s=$1 __fvm_e
    __fvm_vs=() __fvm_vt=()
    while [[ -n $__fvm_s ]]; do
        __fvm_e=${__fvm_s%%;*}
        __fvm_vs+=("${__fvm_e%%=*}")
        __fvm_vt+=("${__fvm_e#*=}")
        if [ "$__fvm_e" = "$__fvm_s" ]; then break; fi
        __fvm_s=${__fvm_s#*;}
    done
}

# fv.fm._sbox GROUP — the box of a group: what another kfm has set is read
# first; a field a row of the table, by its type (text: a label and an input
# line; bool: a check box; list: a label and radio buttons); [OK] and [Cancel].
# The short labels where a long one does not fit; a blank line before each
# field and before the buttons where there is room (at 40 x 12: three input
# lines and no blank line; a group that does not fit is split in the table).
# Nothing changes before OK. At OK a field left as it was stays as it is (byte
# for byte, also one the line cannot show whole), the others go to
# fv.fm._cfgSet; then one write when a value changed or still waits for one,
# and what keeps it from the file is told
fv.fm._sbox() {
    local __fvm_sw __fvm_sh __fvm_w __fvm_x __fvm_y __fvm_h __fvm_d __fvm_i __fvm_j __fvm_t __fvm_k __fvm_v __fvm_n __fvm_m
    local __fvm_title='' __fvm_short='' __fvm_c=0 __fvm_gap __fvm_bot __fvm_save='' __fvm_r=${RESULT-} REPLY
    # (a field each: its row, key, view, what it showed at first, its rows; FY the texts answered Yes)
    local -a __fvm_rf=() __fvm_fr=() __fvm_fk=() __fvm_fv=() __fvm_fo=() __fvm_fn=() __fvm_fy=() __fvm_vs=() __fvm_vt=()
    for __fvm_t in ${__FV_FM_CFGG[@]+"${__FV_FM_CFGG[@]}"}; do
        fv.fm._cfgRow "$__fvm_t"
        if [ "${__fvm_rf[0]}" = "$1" ]; then __fvm_title=${__fvm_rf[2]}; fi
    done
    [[ -n $__fvm_title ]] || return 0
    fv.fm._cfgRead again
    fv.fm._jbox0
    fv.fm._scr
    __fvm_w=$(( __fvm_sw > 64 ? 64 : __fvm_sw ))
    for __fvm_t in "${__FV_FM_CFGT[@]}"; do
        fv.fm._cfgRow "$__fvm_t"
        if ! [ "${__fvm_rf[5]-}" = "$1" ]; then continue; fi
        __fvm_k=${__fvm_rf[6]//'~'/} __fvm_n=1
        if (( ${#__fvm_k} + 1 > __fvm_w - 4 )) || { [ "${__fvm_rf[1]}" = bool ] && (( ${#__fvm_k} + 5 > __fvm_w - 4 )); }; then __fvm_short=1; fi
        if [ "${__fvm_rf[1]}" = text ]; then __fvm_n=2
        elif [ "${__fvm_rf[1]}" = list ]; then
            # (radio buttons fill columns: the fewest rows whose columns fit)
            fv.fm._sbItems "${__fvm_rf[3]}"
            __fvm_m=0
            for __fvm_k in "${__fvm_vt[@]}"; do __fvm_k=${__fvm_k//'~'/}; if (( ${#__fvm_k} > __fvm_m )); then __fvm_m=${#__fvm_k}; fi; done
            for (( __fvm_n = 1; __fvm_n < ${#__fvm_vt[@]}; __fvm_n++ )); do
                if (( (${#__fvm_vt[@]} + __fvm_n - 1) / __fvm_n * (__fvm_m + 6) <= __fvm_w - 4 )); then break; fi
            done
            __fvm_n=$(( __fvm_n + 1 ))
        fi
        __fvm_fr+=("$__fvm_t")
        __fvm_fk+=("${__fvm_rf[0]}")
        __fvm_fn+=("$__fvm_n")
        __fvm_c=$(( __fvm_c + __fvm_n ))
    done
    # (the frame and the buttons are four rows)
    __fvm_gap=$(( __fvm_c + 4 + ${#__fvm_fr[@]} <= __fvm_sh ))
    __fvm_c=$(( __fvm_c + __fvm_gap * ${#__fvm_fr[@]} + 4 ))
    __fvm_bot=$(( __fvm_c + 1 <= __fvm_sh ))
    __fvm_h=$(( __fvm_c + __fvm_bot ))
    __fvm_x=$(( (__fvm_sw - __fvm_w) / 2 )) __fvm_y=$(( (__fvm_sh - __fvm_h) / 2 ))
    if (( __fvm_y < 0 )); then __fvm_y=0; fi
    fv.views._newReserved "$FV_DESKTOP" fmset TFmSettings "$__fvm_x" "$__fvm_y" "$(( __fvm_x + __fvm_w ))" "$(( __fvm_y + __fvm_h ))" "$__fvm_title" || return 0
    __fvm_d=$RESULT __fvm_y=1
    for __fvm_i in "${!__fvm_fr[@]}"; do
        fv.fm._cfgRow "${__fvm_fr[__fvm_i]}"
        __fvm_k=${__fvm_rf[6]} __fvm_v=${__fvm_rf[4]} __fvm_n=${__fvm_fn[__fvm_i]}
        if [[ -n $__fvm_short ]]; then __fvm_k=${__fvm_rf[7]}; fi
        __fvm_y=$(( __fvm_y + __fvm_gap ))
        case ${__fvm_rf[1]} in
            text) fv.views._newReserved "$__fvm_d" "f$__fvm_i" TInputLine 2 "$(( __fvm_y + 1 ))" "$(( __fvm_w - 2 ))" "$(( __fvm_y + 2 ))" 1024 || : ;;
            bool) fv.views._newReserved "$__fvm_d" "f$__fvm_i" TCheckBoxes 2 "$__fvm_y" "$(( __fvm_w - 2 ))" "$(( __fvm_y + 1 ))" "$__fvm_k" || : ;;
            list) fv.fm._sbItems "${__fvm_rf[3]}"
                fv.views._newReserved "$__fvm_d" "f$__fvm_i" TRadioButtons 2 "$(( __fvm_y + 1 ))" "$(( __fvm_w - 2 ))" "$(( __fvm_y + __fvm_n ))" "${__fvm_vt[@]}" || : ;;
        esac
        __fvm_t=$RESULT
        __fvm_fv[__fvm_i]=$__fvm_t
        if ! [ "${__fvm_rf[1]}" = bool ]; then
            fv.views._newReserved "$__fvm_d" "l$__fvm_i" TLabel 2 "$__fvm_y" "$(( __fvm_w - 2 ))" "$(( __fvm_y + 1 ))" "$__fvm_k" "$__fvm_t" || :
            fv.views.insert "$__fvm_d" "$RESULT" || :
        fi
        fv.views.insert "$__fvm_d" "$__fvm_t" || :
        case ${__fvm_rf[1]} in
            text) fv.dialogs.setText "$__fvm_t" "${!__fvm_v}" || :
                fv.dialogs.getText "$__fvm_t" || :
                __fvm_fo[__fvm_i]=$RESULT ;;
            bool) __fvm_j=0
                if [ "${!__fvm_v}" = 1 ]; then __fvm_j=1; fi
                __fvm_fo[__fvm_i]=$__fvm_j
                printf -v "${__fvm_t}_data[Value]" '%s' "$__fvm_j" ;;
            list) __fvm_fo[__fvm_i]=${!__fvm_v}
                for __fvm_j in "${!__fvm_vs[@]}"; do
                    if [ "${__fvm_vs[__fvm_j]}" = "${!__fvm_v}" ]; then
                        printf -v "${__fvm_t}_data[Value]" '%s' "$__fvm_j"
                        printf -v "${__fvm_t}_data[Sel]" '%s' "$__fvm_j"
                    fi
                done ;;
        esac
        __fvm_y=$(( __fvm_y + __fvm_n ))
    done
    __fvm_x=$(( (__fvm_w - 22) / 2 )) __fvm_y=$(( __fvm_y + __fvm_bot ))
    fv.views._newReserved "$__fvm_d" ok TButton "$__fvm_x" "$__fvm_y" "$(( __fvm_x + 10 ))" "$(( __fvm_y + 2 ))" 'O~K~' cmOK "$FV_BF_DEFAULT" || :
    fv.views.insert "$__fvm_d" "$RESULT" || :
    fv.views._newReserved "$__fvm_d" cancel TButton "$(( __fvm_x + 12 ))" "$__fvm_y" "$(( __fvm_x + 22 ))" "$(( __fvm_y + 2 ))" Cancel cmCancel "$FV_BF_NORMAL" || :
    fv.views.insert "$__fvm_d" "$RESULT" || :
    fv.views.selectNext "$__fvm_d" 0 || :
    fv.views.execView "$FV_DESKTOP" "$__fvm_d" || :
    if [ "${RESULT-}" = cmOK ]; then
        for __fvm_i in "${!__fvm_fr[@]}"; do
            fv.fm._cfgRow "${__fvm_fr[__fvm_i]}"
            __fvm_k=${__fvm_fk[__fvm_i]}
            if [ "${__fvm_rf[1]}" = text ]; then
                fv.dialogs.getText "${__fvm_fv[__fvm_i]}" || :
                __fvm_v=$RESULT
            else
                __fvm_v="${__fvm_fv[__fvm_i]}_data[Value]" __fvm_v=${!__fvm_v}
                if [ "${__fvm_rf[1]}" = bool ]; then __fvm_v=$(( __fvm_v & 1 ))
                else fv.fm._sbItems "${__fvm_rf[3]}"; __fvm_v=${__fvm_vs[__fvm_v]}; fi
            fi
            if ! [ "$__fvm_v" = "${__fvm_fo[__fvm_i]}" ]; then
                __fvm_save=1
                fv.fm._cfgSet "$__fvm_k" "$__fvm_v" || fv.fm._msg '%s is too long, it is not kept' "$__fvm_k"
            elif [[ -n ${__FV_FM_CFGP[$__fvm_k]+x} ]]; then __fvm_save=1; fi
        done
    fi
    if [[ -n ${__FV_VW_LIVE[$__fvm_d]-} ]]; then "$__fvm_d.delete" || :; fi
    if [[ -n $__fvm_save ]]; then
        __fvm_c=0
        fv.fm._cfgSave quiet || __fvm_c=$?
        if (( __fvm_c == 1 )); then
            fv.fm._nm "$__FV_FM_CFG" 200
            fv.fm._msg 'The settings are not saved: %s: %s' "$__FV_FM_CFGW" "$REPLY"
        elif (( __fvm_c == 2 )); then fv.fm._msg -i 64 'These values hold for this session only: the settings are not written.'; fi
    fi
    RESULT=$__fvm_r
}

# TFmSettings.Valid — TDialog's, then at OK the programs' texts from the top
# (fv.fm._sbox's fields): not a line left as it was or blank, nor a text answered
# Yes in this box. An open quote: a message; not found: whether to keep it. Else
# the box stays, on that line
fv.fm._sbValid() {
    fv.dialogs._dlgValid "$@" || return
    if ! [ "${2-}" = cmOK ]; then RESULT=1; return 0; fi
    local __fvm_i __fvm_t __fvm_s __fvm_y REPLY
    local -a __fvm_tw=()
    for __fvm_i in "${!__fvm_fk[@]}"; do
        [[ ${__fvm_fk[__fvm_i]} == programs.* ]] || continue
        fv.dialogs.getText "${__fvm_fv[__fvm_i]}" || :
        __fvm_t=$RESULT
        if [ "$__fvm_t" = "${__fvm_fo[__fvm_i]}" ] || [[ $__fvm_t != *[!$' \t\n']* ]]; then continue; fi
        for __fvm_y in ${__fvm_fy[@]+"${__fvm_fy[@]}"}; do
            if [ "$__fvm_y" = "$__fvm_t" ]; then continue 2; fi
        done
        __fvm_s=0
        fv.fm._pgm "$__fvm_t" || __fvm_s=$?
        if (( ! __fvm_s )); then continue; fi
        fv.fm._nm "$__fvm_t" 100
        if (( __fvm_s == 2 )); then fv.fm._msg 'A " is not closed in %s' "$REPLY"
        elif fv.fm._ask "$__fvm_title" "$REPLY was not found. Keep it anyway?"; then __fvm_fy+=("$__fvm_t"); continue
        fi
        fv.views.select "${__fvm_fv[__fvm_i]}" || :
        return 1
    done
    RESULT=1
}
