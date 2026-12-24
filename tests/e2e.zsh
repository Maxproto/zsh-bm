# End-to-end tests: the key bindings and the fzf pickers, typed into a real
# interactive zsh that runs in a private tmux server.
#
#   zsh -f tests/e2e.zsh

source ${0:A:h}/helper.zsh

for tool in tmux fzf; do
  (( $+commands[$tool] )) || { print -u2 "tests/e2e.zsh needs $tool"; exit 1 }
done

# ---- the shell under test ---------------------------------------------------

# It has the two options Zim sets, and a hook that counts the prompts. Its
# prompt has two lines, needs PROMPT_SUBST, and reads "ready" only when it is
# evaluated with this shell's own options, not inside a widget of the plugin.
# The TEST_ variables switch on the variations tried last.
print -r -- '
setopt noclobber extendedglob promptsubst $=TEST_OPTIONS
ready() { [[ -o noclobber ]] && print -n ready || print -n in-a-widget }
PS1="two lines
\$(ready)> "
precmd() { print -r -- $(( ++prompts )) >| ~/.prompts }
[[ -n $TEST_BOOKMARKS ]] && BM_BOOKMARKS_FILE=$TEST_BOOKMARKS  # set, not exported
# As Zim does it: a hook that is set up before the plugin loads, binds keys
# when the first prompt comes up, and is gone. The widget it binds types "taken".
if [[ -n $TEST_TAKER ]]; then
  taken() { LBUFFER+=taken }
  zle -N taken
  taker() {
    bindkey "^P" taken; bindkey "^O" taken
    precmd_functions=(${precmd_functions:#taker})
  }
  precmd_functions+=(taker)
fi
source "$TEST_PLUGIN"
[[ -n $TEST_VI ]] && bindkey -v
[[ -n $TEST_TAKER ]] && bindkey "^P" up-line-or-history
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

# ---- bm list ----------------------------------------------------------------

start
seed $all
run 'bm list'
holds 'list on a terminal shows the marks' shows "?  $gone"
holds '... and a control character, such as the tab in a name, as "?"' shows "d  ${tabbed/$'\t'/?}"

# ---- Ctrl+P: pick a directory and cd there ----------------------------------

run clear
text 'print kept >| ~/out'
key C-p; await 6/6
holds 'ctrl-p opens below the command line, which stays on the screen' shows 'ready> print kept >| ~/out'
holds '... without the mark column' not shows "d  $HOME"
text playground; await 1/6
key Enter; prompt
key Enter; prompt  # the line that was being typed is back: run it
is '... and keeps the command that was being typed' "$(result)" kept
run 'pwd >| ~/out'
is 'ctrl-p changes to the directory' "$(result)" $icloud
for query dir in odd-one $odd tabbed $tabbed; do
  key C-p; await 6/6; text $query; await 1/6; key Enter; prompt
  run 'pwd >| ~/out'
  is "... also to the one matching '$query'" "$(result)" $dir
done

run clear
text 'print untouched'
key C-p; await 6/6; key Escape; gone 6/6; text ' >| ~/out'
holds 'ctrl-p, cancelled, leaves the prompt and the command line as they were' await 'ready> print untouched >| ~/out'
holds '... and draws no second prompt' once 'ready>'

# ---- Ctrl+O: insert bookmarks at the cursor ---------------------------------

key C-u; run clear
text 'print -rl -- A  Z >| ~/out'
key C-a; repeat 15 key C-f  # the cursor is now between the two spaces
key C-o; await 9/9
holds 'ctrl-o lists every bookmark with its mark' shows "?  $gone"
repeat 5 key Tab
key Enter; gone 9/9
key Enter; prompt
is 'ctrl-o inserts the picked bookmarks, quoted, at the cursor' "$(result)" A $all[1,5] Z

# Only the dead bookmark's row has a "?", and that is its mark.
key C-o; await 9/9; text '?'
holds 'searching does not look at the marks' await 0/9
key Escape; gone 0/9

# A "~" inside a name is glob syntax in a shell with EXTENDED_GLOB, such as
# this one: it is quoted even where nothing else needs quoting.
tilde=$HOME/plain~tilde
mkdir $tilde
: > $tilde/inside.txt
seed $tilde
text 'print -r -- '; key C-o; await 1/1; key Enter; gone 1/1
text '/in* >| ~/out'; key Enter; prompt
is 'ctrl-o quotes a "~", so that a glob can follow' "$(result)" $tilde/inside.txt

# ---- Ctrl+X: remove the highlighted bookmark, keep the list open ------------

seed $all
left=($all)
key C-o
for query p in gone/dir $gone odd-one $odd; do
  key C-u; await $#left/$#left; text $query; await 1/$#left
  left=(${left:#$p})
  key C-x; await 0/$#left
  is "ctrl-x removes the bookmark matching '$query'" "$(<$bookmarks)" $left
done
key C-u; await 7/7; key Down; key C-x; await 6/6; key Escape; gone 6/6
is 'ctrl-x removes the highlighted row, not the first' "$(<$bookmarks)" ${left:#$notes}

seed $all
key C-p; await 6/6; text unicode; await 1/6; key C-x; await 0/5; key Escape; gone 0/5
is 'ctrl-x works in the ctrl-p list' "$(<$bookmarks)" ${all:#$unicode}

rm $bookmarks
key C-o; await 0/0; key C-x; text x; await '> x'; key Escape; gone 0/0
holds 'the list opens without a bookmarks file, and does not create one' [ ! -e $bookmarks ]

# ---- bm select and bm query -------------------------------------------------

seed $all
text 'print -r -- "$(bm select -f)" >| ~/out'; key Enter; await 2/2; key Tab; key Tab; key Enter; prompt
is 'select prints every picked bookmark' "$(result)" $files
run 'bm query -d playground >| ~/out'
is 'query prints a lone match without asking' "$(result)" $icloud
text 'bm query playground >| ~/out'; key Enter; await 2/9; key Down; key Enter; prompt
is 'query asks when several bookmarks match' "$(result)" $notes
run 'bm query no-such-bookmark || print -r -- $? >| ~/out'
is 'query without a match fails' "$(result)" 1

# ---- the preview ------------------------------------------------------------

# In a terminal of 80 columns, half of which is not enough for these paths.
mkdir $HOME/shown
: > $HOME/shown/inside
print "text of a file ${(l:30::-:)} and its end" > $file
seed $HOME/shown $file $gone $notes
tmux resize-window -x 80 -y 40
run clear
key C-o; await 4/4
holds 'the preview shows what is in a directory' await inside
# An fzf older than 0.54 cannot wrap the list: it shows the end of a long path.
[[ $(fzf --version) == (0.<54->|<1->.)* ]] && long=$notes || long='playground/my notes.md'
holds '... and a long path beside it is wrapped' list_shows $long
key Down
holds '... the text of a file' await 'text of a file'
holds '... to the end of a long line' shows 'and its end'
key Down
holds '... and that a bookmark is dead' await 'no longer exists'
key Escape; gone 4/4
# Without a preview beside it, the list has room for this path in one line.
run 'BM_PREVIEW=hidden'
key C-o; await 4/4
holds 'BM_PREVIEW=hidden turns the preview off' shows "f  $file"

# ---- variations -------------------------------------------------------------

# BM_BOOKMARKS_FILE set without export, fzf options of the user's own, and zsh
# in place of /bin/sh for what fzf runs.
elsewhere="$HOME/else where/my marks"
mkdir -p $elsewhere:h
print -rC1 -- $dirs $gone > $elsewhere
start TEST_BOOKMARKS=$elsewhere FZF_DEFAULT_OPTS='--exact --prompt=mine:' SHELL=$commands[zsh]
key C-o; await 7/7
holds 'the lists take the fzf options of the user' shows mine:
text gone/dir; await 1/7; key C-x; await 0/6
is 'ctrl-x follows a BM_BOOKMARKS_FILE that is not exported' "$(<$elsewhere)" $dirs

# fzf fails with a message, here about an option it does not know (it would be
# the same without fzf installed). The message stays, also above a prompt of
# two lines, and the command line is drawn again below it.
start FZF_DEFAULT_OPTS=--no-such-option
text 'print typed'; key C-o; text ' again'
holds 'when fzf fails, the command line stays in working order' await 'ready> print typed again'
holds '... below what fzf said' shows 'unknown option'

# Options that change what zsh code means: the widgets must not care. And vi
# key bindings, switched on after the plugin was loaded. In command mode the
# cursor is on the last character, here a space.
start TEST_VI=1 TEST_OPTIONS='shwordsplit globsubst ksharrays'
seed $all
key C-p; await 6/6; text playground; await 1/6; key Enter; prompt
run 'pwd >| ~/out'
is 'ctrl-p works in vi insert mode, and with unusual options' "$(result)" $icloud
text '() { print -rl -- $# "$@" } '; key Escape; key C-o; await 9/9; key Tab; key Tab; key Enter; gone 9/9
text 'A >| ~/out'; key Enter; prompt
is '... and so does ctrl-o in vi command mode, where it inserts after the cursor' "$(result)" 2 $icloud $notes

# A hook that binds both keys when the first prompt comes up, as Zim's does
# with Ctrl+P: Ctrl+O is bm's again before anything can be typed. Not so
# Ctrl+P, which ~/.zshrc gave away after the plugin was loaded.
start TEST_TAKER=1
seed $all
text 'print -r -- '; key C-p; text ' '
key C-o; await 9/9; text 'my notes'; await 1/9; key Enter; gone 1/9
text ' >| ~/out'; key Enter; prompt
is 'a hook that takes both keys only gets the one given away in ~/.zshrc' "$(result)" "taken $notes"

summary e2e
