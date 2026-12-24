# End-to-end tests: the key bindings and the fzf pickers, typed into a real
# interactive zsh that runs in a private tmux server.
#
#   zsh -f tests/e2e.zsh

source ${0:A:h}/helper.zsh

for tool in tmux fzf; do
  (( $+commands[$tool] )) || { print -u2 "tests/e2e.zsh needs $tool"; exit 1 }
done

# ---- the shell under test ---------------------------------------------------

# It has the two options Zim sets, and a hook that counts the prompts and notes
# each exit status. Its prompt needs PROMPT_SUBST, and reads "ready" only when
# it is evaluated with this shell's own options, not inside a widget of the
# plugin. The TEST_ variables switch on the variations tried last.
print -r -- '
setopt noclobber extendedglob promptsubst $=TEST_OPTIONS
ready() { [[ -o noclobber ]] && print -n ready || print -n in-a-widget }
PS1="\$(ready)> "
precmd() { print -r -- $? >| ~/.status; print -r -- $(( ++prompts )) >| ~/.prompts }
[[ -n $TEST_BOOKMARKS ]] && BM_BOOKMARKS_FILE=$TEST_BOOKMARKS  # set, not exported
# As Zim does it: a hook that is set up before the plugin loads, binds keys
# when the first prompt comes up, and is gone. The widget it binds types "taken".
if [[ -n $TEST_TAKER ]]; then
  taken() { LBUFFER+=taken }
  zle -N taken
  taker() {
    bindkey "^P" taken; bindkey "^O" taken; : >| ~/.taker-ran
    precmd_functions=(${precmd_functions:#taker})
  }
  precmd_functions+=(taker)
fi
source "$TEST_PLUGIN"
[[ -n $TEST_VI ]] && bindkey -v
[[ -n $TEST_GIVEN_AWAY ]] && bindkey "^P" up-line-or-history
' > $HOME/.zshrc

# The sockets are kept in the sandbox: tmux leaves them behind.
tmux() { command tmux -u -S $socket "$@" }
trap 'tmux kill-server 2> /dev/null; rm -rf -- $sandbox' EXIT
# The same terminal type everywhere, whatever this tmux was built to use.
print 'set -g default-terminal screen-256color' > $sandbox/tmux.conf

# start [NAME=value ...]: a new server and shell, with this extra environment.
# fzf runs the Ctrl+X command with $SHELL, so that is /bin/sh unless given.
# It matches what is typed literally here (--exact): with fuzzy matching, the
# counts awaited below would depend on the random name of the sandbox.
# The terminal is wide enough for whole paths in the half beside the preview.
start() {
  [[ -n $socket ]] && tmux kill-server
  socket=$sandbox/tmux.$(( ++started ))
  rm -f $HOME/.prompts
  prompts=0
  env -i HOME=$HOME ZDOTDIR=$HOME PATH=$PATH TERM=xterm-256color LC_ALL=$LC_ALL SHELL=/bin/sh \
    FZF_DEFAULT_OPTS=--exact TEST_PLUGIN=$plugin "$@" \
    tmux -u -S $socket -f $sandbox/tmux.conf new-session -d -x 300 -y 50 -c $HOME zsh -d -i
  prompt
}

key() { tmux send-keys "$@" }           # named keys: Enter, Escape, Tab, C-p ...
text() { tmux send-keys -l -- "$1" }    # literal text
screen() { tmux capture-pane -p -J }
shows() { [[ $(screen) == *"$1"* ]] }
# once <text>: exactly one line of the screen shows it.
once() {
  local -a lines=(${(M)${(f)"$(screen)"}:#*"$1"*})
  (( $#lines == 1 ))
}

# list_shows <path>: the list beside the preview shows all of it. Its lines are
# joined, without their first two columns, without spaces and the wrap signs.
list_shows() {
  local -a lines=(${(f)"$(tmux capture-pane -p)"})
  lines=(${${lines%%│*}#??})
  [[ ${${(j::)lines}//[ ↳]/} == *${1// /}* ]]
}

# When the screen or the shell is not where a test expects it, every later
# step would only time out as well: report what is on the screen and stop.
stuck() {
  fail "$1" 'the screen:' ${(f)"$(screen)"}
  summary e2e
  exit 1
}

# await <text>: wait until the screen shows it. gone <text>: until it does not.
await() {
  repeat 200; do shows "$1" && return; sleep 0.05; done
  stuck "the screen never showed: $1"
}
gone() {
  repeat 200; do shows "$1" || return 0; sleep 0.05; done
  stuck "the screen still shows: $1"
}

# prompt: wait until the shell has printed its next prompt.
prompt() {
  local n
  repeat 200; do
    [[ -r $HOME/.prompts ]] && n=$(<$HOME/.prompts)
    (( ${n:-0} > prompts )) && { prompts=$n; return }
    sleep 0.05
  done
  stuck 'the shell never came back to its prompt'
}

# run <command line>: type it, press Enter, wait for the next prompt.
run() { text "$1"; key Enter; prompt }
# result: what the last command wrote to ~/out. Each test reads it once.
result() { print -r -- "$(<$HOME/out)"; rm -f $HOME/out }
exit_status() { print -r -- "$(<$HOME/.status)" }

# ---- bm list ----------------------------------------------------------------

start
seed $all

run 'bm list'
holds 'list on a terminal marks the directories' shows "d  $icloud"
holds '... the files' shows "f  $notes"
holds '... and the dead bookmarks' shows "?  $gone"
holds '... and shows a control character, such as the tab in a name, as "?"' shows "d  ${tabbed/$'\t'/?}"

# ---- Ctrl+P: pick a directory and cd there ----------------------------------

run clear
text 'print kept >| ~/out'
key C-p; await 6/6
holds 'ctrl-p lists the directories' shows $unicode
holds '... below the command line, which stays on the screen' shows 'ready> print kept >| ~/out'
holds '... without the mark column' not shows "d  $HOME"
holds '... and nothing else' not shows 'playground/my notes.md'
text playground; await 1/6
key Enter; prompt
key Enter; prompt  # the line that was being typed is back: run it
is 'ctrl-p keeps the command that was being typed' "$(result)" kept
run 'pwd >| ~/out'
is 'ctrl-p changes to the directory' "$(result)" $icloud
text 'print set-aside >| ~/out'; key M-q  # push-line: the command line is empty again
key C-p; await 6/6; text plain; await 1/6; key Enter; prompt
key Enter; prompt
is '... and does not delay a line that was set aside before' "$(result)" set-aside

for query dir in odd-one $odd tabbed $tabbed 'ends with' $spaced unicode $unicode; do
  key C-p; await 6/6; text $query; await 1/6; key Enter; prompt
  run 'pwd >| ~/out'
  is "ctrl-p reaches the directory matching '$query'" "$(result)" $dir
done

run 'cd ~'
text 'print untouched'
key C-p; await 6/6; key Escape; gone 6/6; text ' >| ~/out'
holds 'ctrl-p, cancelled, leaves the prompt and the command line as they were' await 'ready> print untouched >| ~/out'
key Enter; prompt
is '... and leaves that command line alone' "$(result)" untouched
holds '... which is on the screen once: no second prompt was drawn' once 'print untouched'
run 'pwd >| ~/out'
is '... and the directory' "$(result)" $HOME

# ---- Ctrl+O: insert bookmarks at the cursor ---------------------------------

run clear
text 'print -rl -- A  Z >| ~/out'
key C-a; repeat 15 key C-f  # the cursor is now between the two spaces
key C-o; await 9/9
holds 'ctrl-o lists every bookmark, the directories marked d' shows "d  $icloud"
holds '... the files f' shows "f  $notes"
holds '... and the dead ones ?' shows "?  $gone"
repeat 5 key Tab
key Enter; gone 9/9
key Enter; prompt
is 'ctrl-o inserts the picked bookmarks, quoted, at the cursor' "$(result)" A $all[1,5] Z

key C-o; await 9/9; text 'my notes'; await 1/9; key Enter; gone 1/9
key C-a; text 'print -r -- '; key C-e; text ' >| ~/out'; key Enter; prompt
is 'ctrl-o without Tab inserts the highlighted bookmark' "$(result)" $notes

text 'print untouched'
key C-o; await 9/9; key Escape; gone 9/9; text ' >| ~/out'
holds 'ctrl-o, cancelled, leaves the prompt and the command line as they were' await 'ready> print untouched >| ~/out'
key Enter; prompt
is '... and inserts nothing' "$(result)" untouched
holds '... and draws no second prompt' once 'print untouched'

# Only the dead bookmark's row has a "?", and that is its mark.
key C-o; await 9/9; text '?'
holds 'searching does not look at the marks' await 0/9
key Escape; gone 0/9

# ---- Ctrl+X: remove the highlighted bookmark, keep the list open ------------

left=($all)
key C-o
for query p in gone/dir $gone 'ends with' $spaced tabbed $tabbed odd-one $odd unicode $unicode; do
  key C-u; await $#left/$#left; text $query; await 1/$#left
  left=(${left:#$p})
  key C-x; await 0/$#left
  is "ctrl-x removes the bookmark matching '$query'" "$(<$bookmarks)" $left
done
key C-u; await 4/4; key Down; key C-x; await 3/3
is 'ctrl-x removes the highlighted row, not the first' "$(<$bookmarks)" $icloud $plain $file
text plain/file; await 1/3; key Enter; gone 1/3
key C-a; text 'print -r -- '; key C-e; text ' >| ~/out'; key Enter; prompt
is '... and the list goes on working' "$(result)" $file

seed $all
key C-p; await 6/6; text unicode; await 1/6; key C-x; await 0/5; key Escape; gone 0/5
is 'ctrl-x works in the ctrl-p list' "$(<$bookmarks)" ${all:#$unicode}

seed $plain $gone
key C-o; await 2/2; key C-x; await 1/1; key C-x; await 0/0; key C-x
text x; await '> x'; key Escape; gone 0/0
holds 'ctrl-x down to the last bookmark leaves an empty file' [ -f $bookmarks -a ! -s $bookmarks ]
run clear
text '() { print -r -- $# >| ~/out } '; key C-o
holds 'the pickers open on an empty bookmarks file' await 0/0
key Enter; gone 0/0  # fzf ends with status 1: nothing was picked
key Enter; prompt
is '... where Enter inserts nothing' "$(result)" 0
holds '... and no second prompt is drawn' once 'print -r -- $#'
run 'bm query plain >| ~/out'
is 'query on an empty bookmarks file fails' "$(exit_status)" 1
is '... and prints nothing' "$(result)"

rm $bookmarks
key C-p; await 0/0; key C-x; text x; await '> x'; key Escape; gone 0/0
holds 'the pickers open without a bookmarks file, and do not create one' [ ! -e $bookmarks ]
run 'bm query plain >| ~/out'
is 'query without a bookmarks file fails' "$(exit_status)" 1
is '... and prints nothing' "$(result)"
text 'bm select >| ~/out'; key Enter; await 0/0; key Escape; prompt
is 'select without a bookmarks file can only be cancelled' "$(exit_status)" 130
holds '... and none of this creates the file' [ ! -e $bookmarks ]

# ---- bm select --------------------------------------------------------------

seed $all
run clear
text 'bm select -f >| ~/out'; key Enter; await 2/2
holds 'select -f lists the files, marked' shows "f  $file"
key Tab; key Tab; key Enter; prompt
is 'select prints every picked bookmark' "$(result)" $files
is '... and succeeds' "$(exit_status)" 0

text 'print -r -- "$(bm select -d)" >| ~/out'; key Enter; await 6/6
text 'ends with'; await 1/6; key Enter; prompt
is 'select works inside "$(...)"' "$(result)" $spaced

text 'bm select >| ~/out'; key Enter; await 9/9; key Escape; prompt
is 'select, cancelled, fails' "$(exit_status)" 130
is '... and prints nothing' "$(result)"

text 'bm select -f >| ~/out'; key Enter; await 2/2; key C-x; await 1/1; key Enter; prompt
is 'ctrl-x works in bm select' "$(<$bookmarks)" ${all:#$notes}
is '... which then goes on' "$(result)" $file

# ---- bm query ---------------------------------------------------------------

seed $all
run clear
run 'bm query -d playground >| ~/out'
is 'query prints a lone match without asking' "$(result)" $icloud
is '... and succeeds' "$(exit_status)" 0
run 'bm query -f my notes >| ~/out'
is 'query takes several words' "$(result)" $notes

text 'bm query playground >| ~/out'; key Enter; await 2/9
holds 'query asks when several bookmarks match, showing the marks' shows "f  $notes"
key Down; key Enter; prompt
is '... and prints the one picked' "$(result)" $notes
text 'bm query playground >| ~/out'; key Enter; await 2/9; key Tab; key Tab; key Enter; prompt
is 'query picks one bookmark, Tab or not' "$(result)" $icloud

run 'bm query no-such-bookmark >| ~/out'
is 'query without a match fails' "$(exit_status)" 1
is '... and prints nothing' "$(result)"
run "bm query '?' >| ~/out"
is 'query does not look at the marks' "$(exit_status)" 1

text 'bm query playground >| ~/out'; key Enter; await 2/9; key C-x; await 1/8; key Enter; prompt
is 'ctrl-x works in the query list' "$(<$bookmarks)" ${all:#$icloud}
is '... which then goes on' "$(result)" $notes

# ---- the preview ------------------------------------------------------------

# In a terminal of 80 columns. That is enough for all these names in one line,
# but the preview has only half of it: ls must go by that.
names=({first,second,third,fourth,fifth,sixth}-name)
mkdir $HOME/shown
touch $HOME/shown/${^names}
print "text of a file ${(l:30::-:)} and its end" > $file
seed $HOME/shown $file $gone $notes
start
tmux resize-window -x 80 -y 40
run clear
key C-o; await 4/4
for name in $names; do
  holds 'the preview shows every name in a directory' await $name
done
# An fzf older than 0.54 cannot wrap the list: it shows the end of a long path.
[[ $(fzf --version) == (0.<54->|<1->.)* ]] && long=$notes || long='playground/my notes.md'
holds '... and a long path beside it is wrapped' list_shows $long
key Down
holds '... the text of a file' await 'text of a file'
holds '... to the end of a long line' shows 'and its end'
key Down
holds '... and that a bookmark is dead' await 'no longer exists'
key C-x; await 3/3
holds '... until ctrl-x has removed it' gone 'no longer exists'
key Escape; gone 3/3
key C-p; await 1/1
holds 'ctrl-p has the preview too' await $names[1]
key Escape; gone 1/1

# Without a preview on its right, the list has room for this path in one line.
run 'BM_PREVIEW=down'
key C-o; await 3/3
holds 'BM_PREVIEW=down puts the preview below the list' shows "f  $file"
holds '... where it shows the same' await $names[1]
key Escape; gone 3/3
run 'BM_PREVIEW=hidden'
key C-o; await 3/3
holds 'BM_PREVIEW=hidden turns the preview off' shows "f  $file"
key Down; key Down; key Up; key Up; await 3/3
holds '... and it stays off' not shows $names[1]
key Escape; gone 3/3

# ---- variations -------------------------------------------------------------

# fzf runs the Ctrl+X command with $SHELL: /bin/sh so far, now zsh and bash.
for shell in $commands[zsh] $commands[bash]; do
  start SHELL=$shell
  seed $all
  key C-o; await 9/9; text gone/dir; await 1/9; key C-x; await 0/8; key Escape; gone 0/8
  is "ctrl-x works when \$SHELL is $shell" "$(<$bookmarks)" ${all:#$gone}
done

# BM_BOOKMARKS_FILE set without export, and fzf options of the user's own.
elsewhere="$HOME/else where/my marks"
mkdir -p $elsewhere:h
print -rC1 -- $dirs $gone > $elsewhere
seed $plain
start TEST_BOOKMARKS=$elsewhere FZF_DEFAULT_OPTS='--exact --multi --prompt=mine:'
key C-o; await 7/7; text gone/dir; await 1/7; key C-x; await 0/6; key Escape; gone 0/6
is 'ctrl-x follows a BM_BOOKMARKS_FILE that is not exported' "$(<$elsewhere)" $dirs
is '... and leaves the default file alone' "$(<$bookmarks)" $plain
key C-p; await 6/6
holds 'the lists take the fzf options of the user' shows mine:
key Down; key Tab; key Up; key Enter; prompt  # Tab would mark the second row
run 'pwd >| ~/out'
is '... but ctrl-p still picks a single directory' "$(result)" $dirs[1]

# fzf fails with a message, here about an option it does not know (it would be
# the same without fzf installed). The message stays, also above a prompt of
# two lines, and the command line is drawn again below it.
start FZF_DEFAULT_OPTS=--no-such-option
seed $all
run 'PS1="two lines"$'"'"'\n'"'"'$PS1'
for k in C-p C-o; do
  run clear
  text 'print typed'; key $k; text ' >| ~/out'
  holds "when fzf fails, ${k/C-/ctrl-} leaves the command line in working order" await 'ready> print typed >| ~/out'
  holds '... below what fzf said' shows 'unknown option'
  key Enter; prompt
  is '... and nothing else happens' "$(result)" typed
done

# A stand-in for an fzf that leaves the command line wiped when it closes:
# both keys draw that line again.
mkdir $HOME/bin
print -r -- "#!/bin/sh
${(q)commands[fzf]} \"\$@\"
status=\$?
printf '\\r\\033[K' > /dev/tty
exit \$status" > $HOME/bin/fzf
chmod +x $HOME/bin/fzf
start PATH=$HOME/bin:$PATH
seed $all
for k n in C-p 6/6 C-o 9/9; do
  text 'print wiped'; key $k; await $n; key Escape; gone $n; text ' again'
  holds "${k/C-/ctrl-} draws the command line again when fzf has wiped it" await 'ready> print wiped again'
  key C-u
done

# A "~" inside a name is glob syntax in a shell with EXTENDED_GLOB, such as
# this one, and a "!" is history syntax. The widgets quote both, even where
# nothing else needs quoting.
tilde=$HOME/plain~tilde bang=$HOME/wow!bang
mkdir $tilde $bang
: > $tilde/inside.txt
start
seed $tilde $bang
key C-p; await 2/2; key Enter; prompt
holds 'ctrl-p quotes a "~" that stands between other characters' shows "cd '$tilde'"
run 'pwd >| ~/out'
is '... and gets there' "$(result)" $tilde
text 'print -r -- '; key C-o; await 2/2; key Enter; gone 2/2
holds 'ctrl-o quotes it the same way' await "print -r -- '$tilde'"
text '/in* >| ~/out'; key Enter; prompt
is '... so that a glob can follow' "$(result)" $tilde/inside.txt
key C-p; await 2/2; key Down; key Enter; prompt
run 'pwd >| ~/out'
is 'ctrl-p quotes a "!"' "$(result)" $bang
text 'print -r -- '; key C-o; await 2/2; key Down; key Enter; gone 2/2
text ' >| ~/out'; key Enter; prompt
is '... and so does ctrl-o' "$(result)" $bang

# Options that change what zsh code means: the widgets must not care.
start TEST_OPTIONS='shwordsplit globsubst ksharrays'
seed $all
key C-p; await 6/6; text playground; await 1/6; key Enter; prompt
run 'pwd >| ~/out'
is 'ctrl-p works in a shell with shwordsplit, globsubst and ksharrays' "$(result)" $icloud
text '() { print -rl -- $# "$@" } '; key C-o; await 9/9; key Tab; key Tab; key Enter; gone 9/9
text ' >| ~/out'; key Enter; prompt
is '... and so does ctrl-o: two bookmarks are two words' "$(result)" 2 $icloud $notes

# vi key bindings, switched on after the plugin was loaded.
start TEST_VI=1
seed $all
key C-p; await 6/6; text playground; await 1/6; key Enter; prompt
run 'pwd >| ~/out'
is 'ctrl-p works in vi insert mode' "$(result)" $icloud
key Escape; key C-p; await 6/6; text plain; await 1/6; key Enter; prompt
run 'pwd >| ~/out'
is '... and in vi command mode' "$(result)" $plain
text 'print -r -- '; key C-o; await 9/9; text 'my notes'; await 1/9; key Enter; gone 1/9
text ' >| ~/out'; key Enter; prompt
is 'ctrl-o works in vi insert mode' "$(result)" $notes
# In command mode the cursor is on the last character, here a space.
text 'print -r -- '; key Escape; key C-o; await 9/9; text 'my notes'; await 1/9; key Enter; gone 1/9
text 'A >| ~/out'; key Enter; prompt
is '... and in vi command mode, where it inserts after the cursor' "$(result)" $notes

# A hook that binds both keys when the first prompt comes up, as Zim's does
# with Ctrl+P: the keys are bm's again before anything can be typed.
start TEST_TAKER=1
seed $all
holds 'a hook of another plugin ran at the first prompt' [ -e $HOME/.taker-ran ]
key C-p; await 6/6; text playground; await 1/6; key Enter; prompt
run 'pwd >| ~/out'
is '... and ctrl-p is still the bookmarks' "$(result)" $icloud
text 'print -r -- '; key C-o; await 9/9; text 'my notes'; await 1/9; key Enter; gone 1/9
text ' >| ~/out'; key Enter; prompt
is '... and so is ctrl-o' "$(result)" $notes

# Not so a key that ~/.zshrc gave away after the plugin was loaded.
start TEST_TAKER=1 TEST_GIVEN_AWAY=1
seed $all
text 'print -r -- '; key C-p; text ' >| ~/out'; key Enter; prompt
is 'a key that was given away in ~/.zshrc is left to the hook' "$(result)" taken
text 'print -r -- '; key C-o; await 9/9; text 'my notes'; await 1/9; key Enter; gone 1/9
text ' >| ~/out'; key Enter; prompt
is '... while the other key is still the bookmarks' "$(result)" $notes

summary e2e
