# Unit tests: everything that needs no terminal - the commands, the callbacks
# that fzf runs (the plugin as a script), and the way fzf itself gets called.
#
#   zsh -f tests/unit.zsh

source ${0:A:h}/helper.zsh

# A stand-in for fzf. It records its arguments, environment and input, prints
# the input lines picked by the sed script in $FAKE_PICK, and exits with
# $FAKE_STATUS. Asked for its version, it prints $FAKE_VERSION.
mkdir $sandbox/bin
print -r -- '#!/bin/sh
[ "$*" = "--version" ] && echo "$FAKE_VERSION" && exit
printf "%s\n" "$@" > "$HOME/fzf.args"
env > "$HOME/fzf.env"
cat > "$HOME/fzf.input"
sed -n "${FAKE_PICK:-d}" "$HOME/fzf.input"
exit "${FAKE_STATUS:-0}"' > $sandbox/bin/fzf
chmod +x $sandbox/bin/fzf
path=($sandbox/bin $path)

# run <command>...: call it the way a user's shell would, with that shell's
# options switched on. The test code itself always runs with zsh's defaults.
run() { setopt localoptions $=opts; "$@" }

# check <what> <status> <command>... -- [<stdout line>...]
# What the command writes to stderr is left in $sandbox/stderr; a command that
# is expected to succeed must not write anything there.
check() {
  local what="[${opts:-default options}] $1" out
  local -i split=${@[(i)--]}
  out=$(run "${@[3,split-1]}" 2> $sandbox/stderr)
  is "$what: exit status" $? $2
  is "$what" "$out" "${@[split+1,-1]}"
  (( $2 )) || is "$what: nothing on stderr" "$(stderr)"
}
stderr() { print -r -- "$(<$sandbox/stderr)" }

# rows <path>...: the rows fzf should be given for these bookmarks.
rows() {
  local p mark
  for p; do
    if [[ -d $p ]]; then mark=d; elif [[ -e $p ]]; then mark=f; else mark='?'; fi
    print -r -- $mark$'\t'$p
  done
}

suite() {
  local what="[${opts:-default options}]" p version wraps
  local -a batch left fzf_args fzf_env
  rm -rf $bookmarks $HOME/real $HOME/link $HOME/elsewhere $HOME/near $HOME/far $HOME/x
  cd $HOME

  # Nothing bookmarked yet: looking needs no file, and does not create one.
  check 'list without a bookmarks file' 0 bm list --
  check 'list -d without a bookmarks file' 0 bm list -d --
  is "$what rows without a bookmarks file" "$(zsh -f $plugin rows)"
  holds "$what looking does not create the file" [ ! -e $bookmarks ]

  # add
  cd $icloud
  check 'add . and a relative file name with a space' 0 bm add . 'my notes.md' -- \
    "bookmarked: $icloud" "bookmarked: $notes"
  is "$what bookmarks are stored as absolute paths, one per line" "$(<$bookmarks)" $icloud $notes
  check 'add what is already there, spelled differently' 0 \
    bm add $icloud/ ../playground /..$icloud './my notes.md' -- \
    "already bookmarked: "{$icloud,$icloud,$icloud,$notes}
  is "$what ... which leaves the file alone" "$(<$bookmarks)" $icloud $notes
  cd $HOME

  check 'add a missing path along with a good one' 1 bm add $gone $odd -- "bookmarked: $odd"
  is "$what ... is reported on stderr" "$(stderr)" "bm: no such file or directory: $gone"
  check 'add an empty argument' 1 bm add '' --
  mkdir -p $HOME/$'new\nline'
  check 'add a path that is not one line' 1 bm add $HOME/$'new\nline' --
  is "$what ... says why" "$(stderr)" "bm: path contains a newline: \$'$HOME/new\\nline'"
  batch=($tabbed $spaced $unicode $plain $file)
  check 'add the other awkward paths' 0 bm add $batch -- "bookmarked: "$^batch
  check 'add every one of them again' 0 bm add ${all:#$gone} -- "already bookmarked: "${^all:#$gone}
  is "$what the file holds exactly those paths" "$(<$bookmarks)" ${all:#$gone}
  is "$what ... and ends with a newline" "${"$(cat $bookmarks; print -n .)"[-2,-1]}" $'\n.'

  ln -s plain $HOME/link
  check 'add through a symlink' 0 bm add link -- "bookmarked: $HOME/link"
  is "$what ... keeps the path as it was given" "${$(<$bookmarks)##*$'\n'}" $HOME/link

  # In a directory reached through a symlink, "." is what $PWD says. But
  # "../x" is the x next to the real directory, not the one $PWD suggests.
  mkdir -p $HOME/far/deep/er
  : > $HOME/far/deep/x; : > $HOME/x
  ln -s far/deep/er $HOME/near
  cd $HOME/near
  check 'add . in a directory reached through a symlink' 0 bm add . -- "bookmarked: $HOME/near"
  check 'add ../x from there' 0 bm add ../x -- "bookmarked: $HOME/far/deep/x"
  cd $HOME
  check 'add that file again, with ".." after the symlink' 0 bm add near/../x $HOME/near/../x -- \
    "already bookmarked: $HOME/far/deep/x" "already bookmarked: $HOME/far/deep/x"
  # A directory that was removed under the shell's feet has no path any more.
  mkdir $HOME/doomed; cd $HOME/doomed; rmdir $HOME/doomed
  check 'add . in a directory that was removed' 1 bm add . --
  cd $HOME

  # An empty bookmarks file is as good as none.
  : >| $bookmarks
  check 'list with an empty bookmarks file' 0 bm list --
  is "$what rows with an empty bookmarks file" "$(zsh -f $plugin rows)"
  check 'add to an empty bookmarks file' 0 bm add $plain -- "bookmarked: $plain"
  is "$what ... which then holds just that line" "$(cat $bookmarks; print -n .)" $plain$'\n.'

  # Files edited by hand: no final newline, blank lines.
  print -rn -- $icloud >| $bookmarks
  check 'add nothing new' 0 bm add $icloud -- "already bookmarked: $icloud"
  is "$what ... does not rewrite the file" "$(cat $bookmarks; print -n .)" $icloud.
  check 'add to a file without a final newline' 0 bm add $plain -- "bookmarked: $plain"
  is "$what ... starts a new line" "$(<$bookmarks)" $icloud $plain
  print -rC1 -- $icloud '' $plain >| $bookmarks
  check 'add to a file with a blank line' 0 bm add $file -- "bookmarked: $file"
  is "$what ... keeps the blank line" "$(<$bookmarks)" $icloud '' $plain $file

  # list
  seed $all
  check 'list, captured, prints bare paths, dead ones too' 0 bm list -- $all
  check 'list -d: existing directories' 0 bm list -d -- $dirs
  check 'list -f: existing files' 0 bm list -f -- $files

  # What fzf runs to reload its list: the plugin as a script.
  is "$what rows" "$(zsh -f $plugin rows)" "${(@f)$(rows $all)}"
  is "$what rows -d" "$(zsh -f $plugin rows -d)" "${(@f)$(rows $dirs)}"
  is "$what rows -f" "$(zsh -f $plugin rows -f)" "${(@f)$(rows $files)}"
  seed /dev/null
  is "$what whatever exists and is no directory counts as a file" "$(zsh -f $plugin rows -f)" $'f\t/dev/null'
  seed $all

  # ... and what it runs for Ctrl+X: delete the bookmark of one row.
  left=($all)
  for p in $gone $spaced $tabbed $odd $icloud $plain; do
    zsh -f $plugin delete "$(rows $p)"
    left=(${left:#$p})
    is "$what delete ${(q+)p:t}" "$(<$bookmarks)" $left
  done
  zsh -f $plugin delete $'d\t/not/bookmarked'
  zsh -f $plugin delete ''
  zsh -f $plugin delete d
  is "$what delete something that is not there" "$(<$bookmarks)" $left
  print -rn -- $plain >| $bookmarks
  zsh -f $plugin delete $'d\t/not/bookmarked'
  is "$what ... does not even rewrite the file" "$(cat $bookmarks; print -n .)" $plain.
  seed $left
  for p in $left; do zsh -f $plugin delete "$(rows $p)"; done
  holds "$what delete the last one: the file is empty" [ ! -s $bookmarks ]
  holds "$what ... but still there" [ -f $bookmarks ]
  zsh -f $plugin delete $'d\t/not/bookmarked'
  holds "$what delete from an empty file leaves it empty" [ -f $bookmarks -a ! -s $bookmarks ]
  print -rC1 -- $plain '' $file $plain >| $bookmarks
  zsh -f $plugin delete "$(rows $plain)"
  zsh -f $plugin delete $'?\t'
  is "$what delete: every copy goes, blank lines stay" "$(<$bookmarks)" '' $file
  rm $bookmarks
  is "$what delete without a bookmarks file is silent" "$(zsh -f $plugin delete "$(rows $plain)" 2>&1)"
  holds "$what ... and does not create one" [ ! -e $bookmarks ]

  # A file that cannot be read is not rewritten either, and nothing is claimed
  # when writing fails. (Root can read and write anything.)
  if (( EUID )); then
    seed $plain
    chmod 200 $bookmarks
    check 'add to a bookmarks file that cannot be read' 1 bm add $file --
    check 'list a bookmarks file that cannot be read' 1 bm list --
    rm -f $HOME/fzf.args
    check 'select from it' 2 bm select --
    holds "$what ... does not start fzf" [ ! -e $HOME/fzf.args ]
    zsh -f $plugin delete "$(rows $plain)" 2> /dev/null
    chmod 400 $bookmarks
    check 'add to a bookmarks file that cannot be written' 1 bm add $file --
    chmod 600 $bookmarks
    is "$what ... leaves that file alone" "$(<$bookmarks)" $plain
  fi

  # A directory in the place of the bookmarks file is an error, not an empty list.
  rm -f $bookmarks; mkdir $bookmarks
  check 'list when the bookmarks file is a directory' 1 bm list --
  rmdir $bookmarks

  # A bookmarks file that is a symlink (into a dotfiles repository, say).
  seed $plain $gone
  mv $bookmarks $HOME/real
  ln -s real $bookmarks
  check 'add to a symlinked file' 0 bm add $file -- "bookmarked: $file"
  zsh -f $plugin delete "$(rows $gone)"
  holds "$what a symlinked bookmarks file stays a symlink" [ -L $bookmarks ]
  is "$what ... and its target is what changes" "$(<$HOME/real)" $plain $file
  rm $bookmarks

  # BM_BOOKMARKS_FILE, set after loading and not exported. No directory is
  # ever made for it: one mistake to catch is a "~" that was quoted.
  BM_BOOKMARKS_FILE='~/elsewhere/my marks'
  check 'add with a quoted "~" in BM_BOOKMARKS_FILE' 1 bm add $plain --
  holds "$what ... makes no directory called ~" [ ! -e '~' ]
  BM_BOOKMARKS_FILE="$HOME/elsewhere/my marks"
  check 'add when the directory of BM_BOOKMARKS_FILE is missing' 1 bm add $plain --
  holds "$what ... does not make it" [ ! -e $HOME/elsewhere ]
  mkdir $HOME/elsewhere
  check 'add with BM_BOOKMARKS_FILE' 0 bm add $plain -- "bookmarked: $plain"
  is "$what ... creates the file there" "$(<$BM_BOOKMARKS_FILE)" $plain
  check 'list with BM_BOOKMARKS_FILE' 0 bm list -- $plain
  is "$what rows with BM_BOOKMARKS_FILE" "$(BM_BOOKMARKS_FILE=$BM_BOOKMARKS_FILE zsh -f $plugin rows)" $'d\t'$plain
  holds "$what ... and nothing in the default place" [ ! -e $bookmarks ]
  EDITOR='print -r -- opened' check 'edit runs $EDITOR on the file' 0 bm edit -- "opened $BM_BOOKMARKS_FILE"
  EDITOR="print -r -- 'two words'" check 'edit reads $EDITOR as a command line, quotes and all' 0 \
    eval 'IFS=, bm edit' -- "two words $BM_BOOKMARKS_FILE"
  BM_BOOKMARKS_FILE=$bookmarks

  # select and query: what fzf is given, and what becomes of its answer.
  seed $all
  FAKE_PICK='1p;4p;5p' check 'select prints the picked paths without marks' 0 bm select -- \
    $icloud $tabbed $spaced
  is "$what select gives fzf every row, mark first" "$(<$HOME/fzf.input)" "${(@f)$(rows $all)}"
  fzf_args=("${(@f)$(<$HOME/fzf.args)}") fzf_env=("${(@f)$(<$HOME/fzf.env)}")
  holds "$what select allows several" [ ${fzf_args[(Ie)--multi]} -gt 0 ]
  holds "$what fzf is told that the path is what follows the first tab" \
    [ ${fzf_args[(Ie)--delimiter=\\t]} -gt 0 -a ${fzf_args[(Ie)--nth=2..]} -gt 0 ]
  holds "$what fzf is told where the bookmarks are" [ ${fzf_env[(Ie)BM_BOOKMARKS_FILE=$BM_BOOKMARKS_FILE]} -gt 0 ]
  holds "$what fzf is told where the plugin is" [ ${fzf_env[(Ie)_bm_plugin=$plugin]} -gt 0 ]
  holds "$what the list opens below the command line, as fzf's own Ctrl+T does" \
    [ ${fzf_args[(Ie)--height=40%]} -gt 0 -a ${fzf_args[(Ie)--reverse]} -gt 0 ]
  holds "$what fzf itself is run, not an alias of that name" [ "$(<$HOME/fzf.args)" != aliased ]
  holds "$what fzf is told to show the end of a path that it cannot wrap" [ ${fzf_args[(Ie)--keep-right]} -gt 0 ]
  # An fzf older than 0.54 does not know --wrap, and would not start with it.
  for version wraps in '0.44.1 (debian)' 0 '0.53.0 (c4a9ccd)' 0 '0.54.0 (3664899)' 1 0.100.0 1 1.0.0 1; do
    FAKE_VERSION=$version FAKE_PICK=1p check "select with fzf $version" 0 bm select -- $icloud
    is "$what ... which is given --wrap only if it knows that" "$(grep -cx -e --wrap $HOME/fzf.args)" $wraps
  done
  FAKE_PICK=2p check 'select -d' 0 bm select -d -- $odd
  is "$what select -d gives fzf the directories" "$(<$HOME/fzf.input)" "${(@f)$(rows $dirs)}"
  FAKE_PICK=2p check 'select -f' 0 bm select -f -- $file
  is "$what select -f gives fzf the files" "$(<$HOME/fzf.input)" "${(@f)$(rows $files)}"
  # The user's own fzf options are between them and fzf.
  FZF_DEFAULT_OPTS='--exact --prompt="my marks> "' FAKE_PICK=1p \
    check 'select with fzf options of the user' 0 bm select -- $icloud
  is "$what ... which reach fzf as they are" "$(grep '^FZF_DEFAULT_OPTS=' $HOME/fzf.env)" \
    'FZF_DEFAULT_OPTS=--exact --prompt="my marks> "'
  FAKE_STATUS=130 check 'select, cancelled' 130 bm select --
  FAKE_STATUS=1 check 'select, nothing chosen' 1 bm select --

  FAKE_PICK=1p check 'query' 0 bm query -d play ground -- $icloud
  fzf_args=("${(@f)$(<$HOME/fzf.args)}")
  is "$what query gives fzf the filtered rows" "$(<$HOME/fzf.input)" "${(@f)$(rows $dirs)}"
  holds "$what query passes the pattern on" [ ${fzf_args[(Ie)--query=play ground]} -gt 0 ]
  holds "$what query matches the pattern as it was typed, not fuzzily" [ ${fzf_args[(Ie)--exact]} -gt 0 ]
  holds "$what query takes a lone match" [ ${fzf_args[(Ie)--select-1]} -gt 0 ]
  holds "$what query gives up without a match" [ ${fzf_args[(Ie)--exit-0]} -gt 0 ]
  holds "$what query picks one" [ ${fzf_args[(Ie)--no-multi]} -gt 0 ]
  FAKE_PICK=1p check 'query with a strange IFS' 0 eval 'IFS=, bm query -d play ground' -- $icloud
  fzf_args=("${(@f)$(<$HOME/fzf.args)}")
  holds "$what ... still joins its words with spaces" [ ${fzf_args[(Ie)--query=play ground]} -gt 0 ]
  FAKE_STATUS=1 check 'query without a match' 1 bm query nothing --

  # help and misuse
  check 'help' 0 bm help -- "${(@f)$(bm help)}"
  is "$what help starts with the usage line" "${$(bm help)%%$'\n'*}" 'usage: bm <command>'
  is "$what ... and has a line for each command, the options and each key" \
    "$(bm help | sed -n 's/^  \([^ ]*\) .*/\1/p')" list add select query edit help -f ctrl-p ctrl-o ctrl-x
  check '-h' 0 bm -h -- "${(@f)$(bm help)}"
  check 'no command' 0 bm -- "${(@f)$(bm help)}"
  for p in frob 'list -x' 'list -f -d' 'list extra' 'list --files' add query 'query -d' \
           'select extra' 'select --multi' 'edit extra' 'help extra'; do
    check "misuse: bm $p" 2 bm ${=p} --
    is "$what misuse: bm $p says so" "$(stderr)" "bm: invalid usage, see 'bm help'"
  done
  check 'add treats -f as a path' 1 bm add -f --
  is "$what ... one that does not exist, named as it was typed" "$(stderr)" "bm: no such file or directory: -f"
}

# The options a user's shell may have on when the plugin is sourced and when
# bm is called: none, the two Zim sets, and a deliberately hostile mix. Each
# time there are aliases named bm and fzf, which the plugin must not pick up:
# the first when its functions are defined, the second whenever they run. And
# the plugin is sourced from inside a function, as some plugin managers do it.
for opts in '' 'noclobber extendedglob' \
    'noclobber extendedglob ksharrays shwordsplit nounset globsubst rcexpandparam errreturn nomultios warncreateglobal rcquotes cshnullglob numericglobsort ignorebraces'; do
  (
    setopt $=opts
    alias fzf='print aliased >| $HOME/fzf.args; false' bm='print aliased'
    () { source "$plugin" }
    unalias bm
    emulate -R zsh
    suite
    exit 0
  ) || fail "[$opts] the suite did not run to its end"
done

# What fzf runs for its preview: the plugin as a script, once more. These
# stand-ins for bat fail, as if it were not installed, unless $FAKE_BAT has
# their name. Then they print their name, their arguments and their input.
for tool in bat batcat; do
  print -r -- '#!/bin/sh
[ "${0##*/}" = "$FAKE_BAT" ] && printf "%s\n" "$FAKE_BAT" "$@" && cat' > $sandbox/bin/$tool
  chmod +x $sandbox/bin/$tool
done
# preview <path>: what a preview of 10 columns shows for it, without the colors.
preview() {
  COLUMNS=200 FZF_PREVIEW_COLUMNS=10 zsh -f $plugin preview "$(rows $1)" 2>&1 |
    sed $'s/\e\\[[0-9;]*m//g'
}
for p in $HOME/preview/${^dirs:t}; do
  mkdir -p $p/sub; : > $p/.about
  print -r -- $'first line\n\tand $HOME' > $p/file
  is "preview of the directory ${(q+)p:t}: the names in it" "$(preview $p)" .about file sub/
  is '... and of a file in there: its text' "$(preview $p/file)" 'first line' $'\tand $HOME'
done
p=$HOME/preview/plain/file
for tool in bat batcat; do
  is "... highlighted by $tool, if that is installed" "$(FAKE_BAT=$tool preview $p)" \
    $tool -pp --color=always --file-name=$p 'first line' $'\tand $HOME'
done
print -rn -- ${(l:1000000::x:)} > $p
out=$(preview $p)
is '... only its start, even if it is all one line' $#out 20000
if (( EUID )); then
  chmod 000 $p
  is '... or why it cannot be read' "${"$(preview $p)"##*: }" 'Permission denied'
fi
is 'preview of a dead bookmark' "$(preview $gone)" 'no longer exists'

# Loading, and the first prompt after it.
# loaded <zsh code>: run the code in a new shell, with the plugin's path as $1.
# In there, "first_prompt" does what zsh does when the first prompt comes up:
# it runs the precmd hooks, going by a copy of their list. "keys" prints what
# Ctrl+P and Ctrl+O are bound to.
loaded() {
  LC_ALL=C zsh -f -c '
    zmodload zsh/zle zsh/parameter zsh/zleparameter
    first_prompt() {
      emulate -L zsh
      local hook
      for hook in $precmd_functions; do (( $+functions[$hook] )) && $hook; done
    }
    keys() {
      emulate -L zsh
      local keymap
      for keymap in emacs viins vicmd; do
        print -r -- $keymap $(bindkey -M $keymap "^P") $(bindkey -M $keymap "^O")
      done
    }
    '$1 zsh $plugin 2>&1
}
all_keys=('emacs "^P" bm-cd "^O" bm-insert' 'viins "^P" bm-cd "^O" bm-insert' 'vicmd "^P" bm-cd "^O" bm-insert')

# The keys are bound, and once the first prompt is up, nothing is left lying
# around but the commands.
rm -f $bookmarks
is 'loading sets the keys, and two hooks that are gone after the first prompt' "$(loaded '
  before=(${(k)parameters} before functions_before precmd_functions) functions_before=(${(k)functions})
  source $1; source $1
  bm list; cd $HOME/plain && bm add . >/dev/null; bm help >/dev/null; bm frob 2>/dev/null
  print -r -- ${(o)${(k)parameters}:|before}
  print -r -- ${(o)${(k)functions}:|functions_before}
  print -r -- hooks: $precmd_functions
  keys
  first_prompt
  print -r -- ${(o)${(k)parameters}:|before}
  print -r -- ${(o)${(k)functions}:|functions_before}
  print -r -- hooks: $precmd_functions
  keys
')" \
  'BM_BOOKMARKS_FILE _bm_plugin' \
  '_bm_cd _bm_delete _bm_insert _bm_keys_restore _bm_keys_save _bm_pick _bm_preview _bm_rows _bm_zle_pick bm' \
  'hooks: _bm_keys_save _bm_keys_restore' $all_keys \
  'BM_BOOKMARKS_FILE _bm_plugin' \
  '_bm_cd _bm_delete _bm_insert _bm_pick _bm_preview _bm_rows _bm_zle_pick bm' \
  'hooks:' $all_keys

# What Zim does: a hook that was set up before the plugin loaded binds keys of
# its own when the first prompt comes up.
is 'the keys that a hook takes at the first prompt are bound again' "$(loaded '
  taker() { bindkey "^P" up-line-or-history; bindkey -M viins "^O" overwrite-mode; bindkey -M vicmd "^P" up-history }
  precmd_functions=(taker)
  source $1
  print -r -- hooks: $precmd_functions
  first_prompt
  print -r -- hooks: $precmd_functions
  keys
')" 'hooks: _bm_keys_save taker _bm_keys_restore' 'hooks: taker' $all_keys
is '... but not a key that was given away after loading, as by a line in ~/.zshrc' "$(loaded '
  taker() { bindkey "^P" up-line-or-history; bindkey "^O" overwrite-mode }
  precmd_functions=(taker)
  source $1
  bindkey "^P" down-line-or-history
  first_prompt
  keys
')" 'emacs "^P" up-line-or-history "^O" bm-insert' $all_keys[2,3]
is '... and keys that were swapped after loading stay swapped' "$(loaded '
  taker() { bindkey "^P" up-line-or-history; bindkey "^O" overwrite-mode }
  precmd_functions=(taker)
  source $1
  bindkey "^P" bm-insert; bindkey "^O" bm-cd
  first_prompt
  keys
')" 'emacs "^P" bm-insert "^O" bm-cd' $all_keys[2,3]
is '... in a shell with hostile options, where the plugin was sourced twice' "$(loaded '
  setopt ksharrays shwordsplit nounset globsubst warncreateglobal noclobber extendedglob
  taker() { bindkey "^P" up-line-or-history }
  precmd_functions=(taker)
  () { source "$1"; source "$1" } "$1"
  print -r -- hooks: "${precmd_functions[@]}"
  first_prompt
  print -r -- hooks: "${precmd_functions[@]}"
  keys
')" 'hooks: _bm_keys_save taker _bm_keys_restore' 'hooks: taker' $all_keys
is 'run as a script with nothing to do, the plugin is silent' "$(zsh -f $plugin 2>&1)"
# Loaded through a symlink (a package manager's "current version", say), the
# plugin remembers that path: the real one may be gone after an upgrade.
ln -s $plugin:h $HOME/current
is 'the plugin remembers the path it was loaded from' \
  "$(zsh -f -c 'source $1; print -r -- $_bm_plugin' zsh $HOME/current/$plugin:t)" $HOME/current/$plugin:t

summary unit
