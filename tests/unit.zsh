# Unit tests: everything that needs no terminal - the commands, the callbacks
# that fzf runs (the plugin as a script), and the way fzf itself gets called.
#
#   zsh -f tests/unit.zsh

source ${0:A:h}/helper.zsh

# A stand-in for fzf. It records its arguments and its input, prints the input
# lines picked by the sed script in $FAKE_PICK, and exits with $FAKE_STATUS.
# Asked for its version, it prints $FAKE_VERSION.
mkdir $sandbox/bin
print -r -- '#!/bin/sh
[ "$*" = "--version" ] && echo "$FAKE_VERSION" && exit
printf "%s\n" "$@" > "$HOME/fzf.args"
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
  local what="[${opts:-default options}]" p version knows
  local -a batch
  rm -rf $bookmarks $HOME/real $HOME/elsewhere $HOME/near $HOME/far $HOME/x
  cd $HOME

  # Nothing bookmarked yet: looking needs no file, and does not create one.
  check 'list without a bookmarks file' 0 bm list --
  holds "$what ... does not create the file" [ ! -e $bookmarks ]

  # add
  cd $icloud
  check 'add . and a relative file name with a space' 0 bm add . 'my notes.md' -- \
    "bookmarked: $icloud" "bookmarked: $notes"
  check 'add what is already there, spelled differently' 0 \
    bm add $icloud/ ../playground /..$icloud './my notes.md' -- \
    "already bookmarked: "{$icloud,$icloud,$icloud,$notes}
  cd $HOME
  check 'add a missing path and an empty one along with a good one' 1 bm add $gone '' $odd -- "bookmarked: $odd"
  is "$what ... reports the two on stderr" "$(stderr)" "bm: no such file or directory: "{$gone,}
  mkdir -p $HOME/$'new\nline'
  check 'add a path that is not one line' 1 bm add $HOME/$'new\nline' --
  batch=($tabbed $spaced $unicode $plain $file)
  check 'add the other awkward paths' 0 bm add $batch -- "bookmarked: "$^batch
  check 'add every one of them again' 0 bm add ${all:#$gone} -- "already bookmarked: "${^all:#$gone}
  is "$what the file holds exactly those paths" "$(<$bookmarks)" ${all:#$gone}

  # In a directory reached through a symlink, "." is what $PWD says. But
  # "../x" is the x next to the real directory, not the one $PWD suggests.
  mkdir -p $HOME/far/deep/er
  : > $HOME/far/deep/x; : > $HOME/x
  ln -s far/deep/er $HOME/near
  cd $HOME/near
  check 'add . and ../x in a directory reached through a symlink' 0 bm add . ../x -- \
    "bookmarked: $HOME/near" "bookmarked: $HOME/far/deep/x"
  cd $HOME

  # Files edited by hand: empty, with a blank line, without a final newline.
  : >| $bookmarks
  check 'add to an empty bookmarks file' 0 bm add $plain -- "bookmarked: $plain"
  is "$what ... which then holds just that line" "$(cat $bookmarks; print -n .)" $plain$'\n.'
  print -rn -- $icloud$'\n\n'$plain >| $bookmarks
  check 'add to a file with a blank line and no final newline' 0 bm add $file -- "bookmarked: $file"
  is "$what ... keeps every line as it was" "$(<$bookmarks)" $icloud '' $plain $file

  # A bookmarks file that is a symlink (into a dotfiles repository, say).
  seed $plain $gone
  mv $bookmarks $HOME/real
  ln -s real $bookmarks
  check 'add to a symlinked file' 0 bm add $file -- "bookmarked: $file"
  zsh -f $plugin delete "$(rows $gone)"
  is "$what ... and delete from it: its target is what changes" "$(<$HOME/real)" $plain $file
  rm $bookmarks

  # A file that cannot be read is not rewritten either. (Root can read anything.)
  if (( EUID )); then
    seed $plain
    chmod 200 $bookmarks
    check 'add to a bookmarks file that cannot be read' 1 bm add $file --
    check 'list a bookmarks file that cannot be read' 1 bm list --
    chmod 600 $bookmarks
    is "$what ... leaves that file alone" "$(<$bookmarks)" $plain
  fi

  # BM_BOOKMARKS_FILE, set after loading and not exported. Nothing is claimed
  # when writing fails, here because no directory is ever made for the file.
  BM_BOOKMARKS_FILE="$HOME/elsewhere/my marks"
  check 'add when the directory of BM_BOOKMARKS_FILE is missing' 1 bm add $plain --
  mkdir $HOME/elsewhere
  check 'add with BM_BOOKMARKS_FILE' 0 bm add $plain -- "bookmarked: $plain"
  is "$what ... creates the file there" "$(<$BM_BOOKMARKS_FILE)" $plain
  EDITOR="print -r -- 'two words'" check 'edit reads $EDITOR as a command line, quotes and all' 0 \
    bm edit -- "two words $BM_BOOKMARKS_FILE"
  BM_BOOKMARKS_FILE=$bookmarks

  # list
  seed $all
  check 'list, captured, prints bare paths, dead ones too' 0 bm list -- $all
  check 'list -d: existing directories' 0 bm list -d -- $dirs
  check 'list -f: existing files' 0 bm list -f -- $files

  # select and query: what fzf is given, and what becomes of its answer.
  FAKE_PICK='1p;4p;5p' check 'select prints the picked paths without marks' 0 bm select -- \
    $icloud $tabbed $spaced
  is "$what select gives fzf every row, mark first" "$(<$HOME/fzf.input)" "${(@f)$(rows $all)}"
  FAKE_STATUS=130 check 'select, cancelled' 130 bm select --
  # fzf does not start with something it does not know: --keep-right is new in
  # 0.21, "," in --preview-window (":" does the same) in 0.27, --wrap in 0.54.
  for version knows in 0.20.0 '' '0.24.3 (debian)' --keep-right 0.53.0 --keep-right \
      0.54.0 '--keep-right --wrap' 0.100.0 '--keep-right --wrap' 1.0.0 '--keep-right --wrap'; do
    BM_PREVIEW=down,30%,sharp FAKE_VERSION=$version run bm select
    is "$what fzf $version is given only what it knows" \
      "$(grep -x -e '--preview-window=.*' -e --keep-right -e --wrap $HOME/fzf.args)" \
      --preview-window=wrap:down:30%:sharp $=knows
  done
  FAKE_PICK=1p check 'query' 0 bm query -d play ground -- $icloud
  is "$what query gives fzf the filtered rows" "$(<$HOME/fzf.input)" "${(@f)$(rows $dirs)}"
  is "$what query looks for the pattern as it was typed, not fuzzily" \
    "$(grep -x -e --exact -e '--query=.*' $HOME/fzf.args)" --exact '--query=play ground'

  # help and misuse
  for p in help -h ''; do
    is "$what bm $p shows the help" "${$(run bm $=p 2>&1)%%$'\n'*}" 'usage: bm <command>'
  done
  for p in frob 'list extra' add 'query -d'; do
    check "misuse: bm $p" 2 bm ${=p} --
    is "$what ... says so" "$(stderr)" "bm: invalid usage, see 'bm help'"
  done
}

# The options a user's shell may have on when the plugin is sourced and when
# bm is called: none, and a deliberately hostile mix. Each time there are
# aliases named bm and fzf, which the plugin must not pick up: the first when
# its functions are defined, the second whenever they run. And the plugin is
# sourced from inside a function, as some plugin managers do it.
for opts in '' \
    'noclobber extendedglob ksharrays shwordsplit nounset globsubst rcexpandparam errreturn nomultios warncreateglobal rcquotes cshnullglob numericglobsort ignorebraces'; do
  (
    setopt $=opts
    alias fzf='print aliased; false' bm='print aliased'
    () { source "$plugin" }
    unalias bm
    emulate -R zsh
    suite
    exit 0
  ) || fail "[$opts] the suite did not run to its end"
done

# What fzf runs: the plugin as a script. To reload its list ...
print -rC1 -- $icloud '' $gone $file >| $bookmarks
is 'rows: one for each bookmark, none for a blank line' "$(zsh -f $plugin rows)" \
  "${(@f)$(rows $icloud $gone $file)}"

# ... for Ctrl+X, to delete the bookmark of one row ...
seed $all
left=($all)
for p in $gone $odd $tabbed $icloud; do
  zsh -f $plugin delete "$(rows $p)"
  left=(${left:#$p})
  is "delete ${(q+)p:t}" "$(<$bookmarks)" $left
done
print -rC1 -- $plain '' $file $plain >| $bookmarks
zsh -f $plugin delete "$(rows $plain)"
is 'delete: every copy goes, blank lines stay' "$(<$bookmarks)" '' $file
seed $plain
zsh -f $plugin delete "$(rows $plain)"
holds 'delete the last one: the file is still there, and empty' [ -f $bookmarks -a ! -s $bookmarks ]

# ... and for the preview. These stand-ins for bat fail, as if it were not
# installed, unless $FAKE_BAT has their name. Then they print their name, their
# arguments and their input.
for tool in bat batcat; do
  print -r -- '#!/bin/sh
[ "${0##*/}" = "$FAKE_BAT" ] || { echo "not found: $0" >&2; exit 127; }
printf "%s\n" "$FAKE_BAT" "$@"; cat' > $sandbox/bin/$tool
  chmod +x $sandbox/bin/$tool
done
# preview <path>: what a preview of 10 columns shows for it, without the colors.
preview() {
  COLUMNS=200 FZF_PREVIEW_COLUMNS=10 zsh -f $plugin preview "$(rows $1)" 2>&1 |
    sed $'s/\e\\[[0-9;]*m//g'
}
for p in $HOME/preview/{$odd:t,$tabbed:t}; do
  mkdir -p $p/sub; : > $p/.about
  print -r -- $'first line\n\tand $HOME' > $p/file
  is "preview of the directory ${(q+)p:t}: the names in it" "$(preview $p)" .about file sub/
  is '... and of a file in there: its text' "$(preview $p/file)" 'first line' $'\tand $HOME'
done
for tool in bat batcat; do
  is "... highlighted by $tool, if that is installed" "$(FAKE_BAT=$tool preview $p/file)" \
    $tool -pp --color=always --file-name=$p/file 'first line' $'\tand $HOME'
done
print -rn -- ${(l:1000000::x:)} > $p/file
out=$(preview $p/file)
is '... only its start, even if it is all one line' $#out 20000

# Loading, the commands, and the first prompt, in a new shell with hostile
# options. There, "first_prompt" does what zsh does when that prompt comes up:
# it runs the precmd hooks, going by a copy of their list. As with Zim, one that
# was set up before the plugin loaded binds keys of its own.
is 'after the first prompt the plugin has its keys, and leaves nothing lying around' "$(LC_ALL=C zsh -f -c '
  zmodload zsh/zle zsh/parameter zsh/zleparameter
  taker() { bindkey "^P" up-line-or-history; bindkey -M viins "^O" overwrite-mode; bindkey -M vicmd "^P" up-history }
  first_prompt() {
    emulate -L zsh
    local hook
    for hook in $precmd_functions; do (( $+functions[$hook] )) && $hook; done
  }
  precmd_functions=(taker)
  before=(${(k)parameters} before)
  setopt ksharrays shwordsplit nounset globsubst warncreateglobal noclobber extendedglob
  () { source "$1"; source "$1" } "$1"
  { bm add "$2"; bm list; bm select; bm query x } > /dev/null
  first_prompt
  emulate -R zsh
  print -r -- new: ${(o)${(k)parameters}:|before}
  print -r -- hooks: $precmd_functions ${(k)functions[(I)_bm_keys*]}
  for keymap in emacs viins vicmd; do
    print -r -- $keymap $(bindkey -M $keymap "^P") $(bindkey -M $keymap "^O")
  done
' zsh $plugin $plain 2>&1)" \
  'new: BM_BOOKMARKS_FILE _bm_plugin' 'hooks: taker' {emacs,viins,vicmd}' "^P" bm-cd "^O" bm-insert'

# Loaded through a symlink (a package manager's "current version", say), the
# plugin remembers that path: the real one may be gone after an upgrade.
ln -s $plugin:h $HOME/current
is 'the plugin remembers the path it was loaded from' \
  "$(zsh -f -c 'source $1; print -r -- $_bm_plugin' zsh $HOME/current/$plugin:t)" $HOME/current/$plugin:t

summary unit
