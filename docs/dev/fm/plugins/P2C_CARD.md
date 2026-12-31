# P2c — places of plugins in the history, a plugin's own lists

Plan: [PLAN.md](PLAN.md) §6.1 to §6.3, §3.3 (`Title`, `Lists`, `Pick`), §4, facts F18, F21, F23, F25. Where this card is more exact, the card counts.
Base: P2b ([P2B_CARD.md](P2B_CARD.md)), closed. This card has been through a critic (2026-12-31: no S1, 5 S2, 11 S3, all taken over).

## Goal

1. A plugin's place is recorded in the panel's places like a folder, by the same thinning, and Alt+Down leads back to it; it is shown by its title.
2. Ctrl+D proposes the title as the name of a bookmark.
3. A plugin may have lists of its own (SQL, hosts): Alt+Down opens its first one, Tab goes round through all of them, the places and the commands; Enter hands the row to the plugin.

The registry stays empty in the product: without a plugin every list, file and key is as before, byte for byte.

## Places

New state `__FV_FM_RCL[N]`, the label of the place held for the first row (beside `RCP`, `RCE`): in `_swap`'s list, emptied where `RCP` is.

| function | change |
|---|---|
| `_rcAdd N TEXT ENTRY [LABEL]` | LABEL goes to `Add`; cut to 200 characters, for over 900 bytes a record loses its entry first. The class writes a label equal to the value as empty, nothing to do here |
| `_rcLeft N OLD ENTRY [LABEL [WAY]]` | the fourth word was the plugin's name: now the title OLD had. WAY `down`, `up` or `jump`; `''`: by the two texts (`_rcWay`), as today for folders. The rest is one rule for folders and plugins: recorded by the table of §6.2, held for the first row with its label |
| `_did N` | a plugin's panel too, with its title |
| `_rcEnd` | a plugin's panel too |
| `_rcRows` | the first row shows `RCL`, or the text when that is empty. A list row's label counts only when its value is `NAME:...` with `_nameOk NAME`, in the registry or not (F23): else the row shows the value, or a damaged file shows `/work` and goes to `/other` |
| `_rcForget` | empties `RCL` with `RCP` |

**Who gives the label and the way**. The label is `PT[N]`, taken **before** the change, for a folder `''`.

| caller | way |
|---|---|
| `_go`: from a folder | `''` |
| `_go`: out of a plugin (`cd`, a drive, a place). Told by `PL[N]` as it was before `_load`, not by an empty label | `jump` |
| `_leave N [ENTRY]` (`..` at a plugin's top; it calls `_load`, or `_climb` when the base folder is gone, never `_go`): before the load it takes `_place N`, `PT[N]` and `_rcAt N`; after a good `_load` **or a good `_climb`** `_rcLeft N OLD ENTRY LABEL jump` in place of its own `RCW=... RCD=...`; rc 1: nothing. `_climb` itself stays as it is: `_reread` uses it too and records nothing | `jump` |
| `_plOpen`: from anywhere | `jump` |
| `_plGo N PLACE [ENTRY [WAY]]`: from `_enter` | `down` |
| from `_up` | `up` |
| from `_goPlace` (`Has`), WAY not given | `jump` |

A mark, a typed command (it runs in the base folder, and somebody worked while this place was shown) and F3 to F8 count as done, as in a folder; in this version the gate refuses F3 to F8 in a plugin's panel, so nothing is noted for them.
The place shown now is never a row; Ctrl+R records nothing.

**`_goPlace` with a name no plugin has** (a row or a bookmark written by a kfm that had it): today "this is not the full path of a folder". New: when the text begins with `NAME:` and `_nameOk NAME`, the box `Cannot go to TEXT: this kfm has no plugin NAME`, REPLY `text` as before; the row stays, no question.

**`_books`**: the name proposed is `PT[N]` in a plugin's panel.

**`fv.fm.recentFile`**: REPLY = `readonly` when the settings are read only (`CFGRO`), else `''`: a plugin makes its list so, as kfm its own (PLAN §6.1).

## Lists

`fv.fm._plLists N`: rc 0 and the array of the caller `__fvm_ls` = name, object, name, object ... In a folder's panel empty, no call. Else `_plCall PO Lists __FMPL_lists`: a global of kfm's, emptied before and unset after, so that no local of kfm's stands before the plugin's nameref; read by a dense copy (`("${__FMPL_lists[@]}")`). A pair is taken when

* the name is not empty and one line (`_plLine`),
* no pair before it has this name,
* the object is a name (`[A-Za-z_][A-Za-z0-9_]*`) and `OBJECT.List` and `OBJECT.Remove` are functions.

Others are left out, an odd last element too. rc not 0 (an error in the plugin): no lists of its own; no box, for the key has to open the places in any case. Said in the class's comment.

**`_recents N WHAT`** makes the round once: the plugin's lists in their order, then `places`, then `cmds`. WHAT `places` (Alt+Down, the menu's Places) begins at the first of the plugin's lists, or at the places when there are none; WHAT `cmds` (Alt+H) at the commands. Tab goes on, from the last to the first. `Lists` is asked once per window, not per Tab.

A plugin's list:

* rows by **one** `_plDo OBJECT.List __FMPL_rows` a window, a global as above, copied densely, then unset (value, label, extra: what `_rbox` takes); it fails or its number is no multiple of three: no rows. Never called outside `_plDo`: an error of bash's own there would end kfm (P1b's S1);
* title: its name; the empty line: `No entries yet`; the cut of a row `_nm`; the note: `reason` of the object is read before and after that one `List`, and `_rcNote BEFORE AFTER`, split from `_rcWhy`, turns the two words into the text and calls nothing; no such property: no note. `_rcWhy` keeps its own `List` (049's stand-in passes unchanged);
* Del: `_plDo OBJECT.Remove VALUE`, rc 0 always;
* Enter: the window is closed, then `_plCall PO Pick NAME VALUE`. rc 1 and a RESULT: the box `Cannot use this entry in PLUGIN: RESULT`; all else: nothing. kfm does nothing more: no place change, nothing on the command line, nothing recorded.

Every other thing in the window is H3's: the search, 16 rows, Esc, the double click.

`README.md`, "Internals": the paragraphs on places and on plugins. Stale there and in comments: the row of `_goPlace` ("anything but an absolute path"), of `_place` ("today its folder"), `_recents` ("the two lists"); `_leave`, `_plOpen`, `_plFresh`, `_did`, `_rcLeft` ("P2c", "nothing recorded").

The class's comment, which is the contract:

* `Title`: it is stored as the label, so no password;
* `Lists`: asked on the key itself, so quick, no job, no connection. The object is made in `Open` with a name built from `$this` (the plugin may be in both panels: a second `new` of one name replaces the first silently), deleted in `Close`; its file by `fv.fm.recentFile`. The names differ;
* `Pick LIST VALUE`: no panel number; it may open a modal box or a job, and what it leaves open is ended; it never calls `fv.fm.*` (a change of the panel would delete the object whose member is running) and never touches the command line; the panel is not read again after it.

## Tests

`fm_tstplug.sh`: `Lists` as a member: knob `T_LISTS` (code that fills the array; its log `ListsK` only when the knob is set); `Pick` logs `PickK LIST VALUE` when `T_LISTS` is set.
Changed on purpose, each named in the report; they now want what is below:

* 051: lines 191 (`I_RC` after a mark and `_leave`), 254, 265, and the title of that section;
* 053: "nothing of the plugin" (27), 95 (the place shown at the end comes behind), "nothing of the old plugin's place" (186);
* 055: "nothing of the plugin's places" (43); 056: "holds nothing of the plugin's" (145), and line 84: of `BADS` only `nope:x` gets the new box, the other six keep the old text.

046 to 050 and 054 unchanged.
What a step has recorded is looked at with `peek` **before** the end, for the end itself records the place shown. Labels by `rows` or by the bytes of the file: `places` prints none.

New `fv.fm/tests/063_PluginPlaces.sh`:

* the table of §6.2 for a plugin, each row, by the keys Enter and Backspace; with a mark; `x` → `x/zq_dir` → its child, then `cd $D2`: of the plugin's places only the last one is kept (the folder it was opened from is there too, by its jump);
* the way is the caller's word, not the texts': a plugin whose `Enter` goes to a shorter place and whose `Up` goes to a longer one;
* `cd tst:x`, then `cd tst:x/zq_dir` with `Has` rc 1 and nothing done: `tst:x` is kept (the word is `jump`, the texts say `down`);
* into a plugin from a folder, out of it by `..` with the base folder there and with it gone, by `cd`, by a bookmark, one plugin in place of another: the place left and the label, the entry in the third field;
* Alt+Down in the folder after `..` out: the first row is the plugin's title; Enter: `Open`, `Read`, the focus on the entry; Alt+Down, Enter: back in the folder. In one object: `Has`, no second `Open`;
* the file `SETTINGS.places.a`, by its bytes: value, label, entry; a title equal to the text: an empty label; a title with a TAB and `%`; a title of 950 characters: cut, the entry is there;
* a file written by hand: `/other TAB /work TAB` shows `/other`, `zzz:x TAB Title TAB` shows `Title`;
* kfm ended in a plugin's place and started again: the panel in the base folder, the place is the first row, Enter opens it;
* the closed window (F14): after a mark the record is in the file before the end;
* Ctrl+U: the letters, `RCL` and the held row go with the panel;
* a place `zzz:x` of no plugin: the new box, the row stays; Del takes a plugin's row out;
* Ctrl+R records nothing; a failed `Enter`, `Up`, `Open` and `Read` record nothing;
* Ctrl+D, `Add this place...`: the title is the name proposed, the value the text.

New `fv.fm/tests/064_PluginLists.sh`:

* no lists: Alt+Down and Alt+H as before, `Lists` asked once, in a folder's panel never (counted on `_plCall`: the log would not show a call without an object);
* two lists: Alt+Down the first; Tab: second, places, commands, first; Alt+H: commands, Tab: first;
* the title with the text typed, the search, the empty line, a note (a file that is not ours), Del (gone from the file too), Esc;
* Enter: `Pick` once with the list's name and the value, byte for byte: a line break, `%09`, `$(touch x)`, a leading `-`, a trailing blank; nothing is run, the command line and the places stay;
* `Pick` with rc 1 and a reason; with an error of bash's own; with rc 0: no box; one that opens a box, one that leaves a job open (`T_PICK_DO`): both gone, kfm goes on;
* bad pairs one by one: empty name, a line break in it, an object that is not there, `a;b` as an object, the same name twice, an odd number, an array with holes; `Lists` with an error of bash's own: the places open;
* a `List` that fails, gives four elements, gives holes, or makes an error of bash's own (`$(( 08 ))`): `No entries yet`, kfm lives; `List` is called once a window;
* `recentFile` with settings that are read only: REPLY `readonly`;
* the global is unset after the call; a member that uses the names of kfm's locals as its own.

Without a plugin: the start, Alt+Down, Enter and Backspace in a folder, the files of the places: as before (046 to 050 green unchanged, and one run compared byte for byte with the base's).

Mutants, each killed by a named test: the label left out in `Add`, in the first row, taken after the change; WAY left out in `_enter`, `_up`, `_plOpen`; `_leave` recording nothing, only after `_load`; the rule for labels from the file; the cut of a long label; `_did`, `_rcEnd` still without plugins; `RCL` not swapped, not emptied; the new box's test before the registry's; `Lists` called at each Tab, in a folder's panel; each test of a pair left out; the round's order; `Pick` before the window is closed, with the label for the value; the choice put on the command line; `Remove` not called; `List` outside `_plDo`. Equivalent, not to be hunted: `jump` left out in `_go` and `_leave` (a plugin's text and a folder never lie below one another), a label stored that is the text.

## Rules

As in [P2A_CARD.md](P2A_CARD.md), "Rules".
Times, without a plugin, median of 5 on Git-bash before and after: Enter into a folder, Backspace, a mark, Alt+Down until the window is there. More than 1 ms: say where it goes. No fork is added.

## Done when

1. The new tests, 001, 028, 043, 045 to 050, 051 to 060, 062 and fileops 061 are green on Git-bash, one at a time; the new ones, 001, 046, 049 on Cygwin; counts. ShellCheck (the CI's lists, on the changed files); `kcl/tests` lints 002, 016, 017.
2. The mutants are killed, a table with their tests.
3. The times.
4. A report: changes with line numbers, counts, mutants, times, deviations with reasons, unclear points.
