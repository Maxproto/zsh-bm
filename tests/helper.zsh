# Shared by unit.zsh and e2e.zsh: a throwaway $HOME full of awkward paths, and
# a few assertions. Nothing here reads or writes the real home directory.

emulate -R zsh

plugin=${0:A:h:h}/zsh-bm.plugin.zsh

sandbox=$(mktemp -d /tmp/zsh-bm.XXXXXX) || exit 1
sandbox=${sandbox:A}  # /tmp is a symlink on macOS
trap 'rm -rf -- $sandbox' EXIT
trap 'exit 130' INT TERM

export HOME=$sandbox/home
unset BM_BOOKMARKS_FILE BM_PREVIEW FZF_DEFAULT_OPTS FZF_DEFAULT_OPTS_FILE FZF_DEFAULT_COMMAND
# The paths below are not all ASCII: use a UTF-8 locale, whatever the caller has.
locale -a | grep -qix 'en_US\.utf-\{0,1\}8' && export LC_ALL=en_US.UTF-8 || export LC_ALL=C.UTF-8
bookmarks=$HOME/.bookmarks

# Spaces and "~" as in iCloud Drive, shell syntax of every kind, a tab, a
# trailing space, non-ASCII. No "?" anywhere: only the mark of a dead bookmark
# has one, which lets a test prove that searching never looks at the marks.
icloud="$HOME/Library/Mobile Documents/com~apple~CloudDocs/Documents/playground"
notes="$icloud/my notes.md"
odd="$HOME/odd-one it's \"q\" \$HOME \`id\` (1) [2] {3} *x! #y ^z &;|<>= ~t %s \\b"
tabbed=$HOME/$'tabbed\tname'
spaced="$HOME/ends with space "
unicode="$HOME/unicode 中文 目录"
plain=$HOME/plain
file=$plain/file.txt
gone=$HOME/gone/dir  # bookmarked in the tests, but never created

dirs=($icloud $odd $tabbed $spaced $unicode $plain)
files=($notes $file)
all=($icloud $notes $odd $tabbed $spaced $unicode $plain $file $gone)
mkdir -p $dirs
: > $notes
: > $file

# seed <path>...: make these the bookmarks, in this order.
seed() { print -rC1 -- "$@" >| $bookmarks }

# Results go through a file, so that subshells can report too.
pass() { print ok >> $sandbox/results }
fail() {
  print fail >> $sandbox/results
  print -ru2 -- "not ok - $1"
  (( $# > 1 )) && print -rlu2 -- "    "${^@[2,-1]}
}

# is <what> <actual> [<expected line>...]
is() {
  local expected=${(F)@[3,-1]}
  if [[ $2 == "$expected" ]]; then
    pass
  else
    fail "$1" "expected: ${(qqqq)expected}" "     got: ${(qqqq)2}"
  fi
}

# holds <what> <command>...: the command must succeed.
holds() { if "${@[2,-1]}"; then pass; else fail "$1"; fi }
not() { ! "$@" }

# summary <name>: print the totals; fail if anything failed, or nothing ran.
summary() {
  local -a results=(${(f)"$(<$sandbox/results)"})
  local -i failed=${#${(M)results:#fail}}
  print -r -- "$1: $(( $#results - failed )) passed, $failed failed"
  (( $#results && ! failed ))
}
