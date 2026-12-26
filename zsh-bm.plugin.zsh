# zsh-bm - bookmark directories and files, pick them with fzf.
# https://github.com/Maxproto/zsh-bm
#
# Copyright (C) 2026 Maxproto
# SPDX-License-Identifier: GPL-3.0-only

# A bookmark is one whole line of $BM_BOOKMARKS_FILE. No path is ever split on
# whitespace, and every path that goes onto the command line is quoted.

typeset -g BM_BOOKMARKS_FILE=${BM_BOOKMARKS_FILE:-$HOME/.bookmarks}
typeset -g _bm_plugin=${${(%):-%x}:a}

# Print one "<mark><TAB><path>" row per bookmark. The mark is d for a directory,
# f for a file and ? for a path that no longer exists; the path is everything
# after the first tab. With -d or -f, print only existing directories or files.
_bm_rows() {
  local mark p
  local -a lines
  [[ ! -e $BM_BOOKMARKS_FILE ]] || lines=(${(f)"$(<$BM_BOOKMARKS_FILE)"}) || return
  for p in $lines; do
    if [[ -d $p ]]; then mark=d
    elif [[ -e $p ]]; then mark=f
    else mark='?'
    fi
    [[ -n $1 && $1 != -$mark ]] || print -r -- $mark$'\t'$p
  done
}

# Remove the bookmark shown in the given row. The file is rewritten in place,
# so a bookmarks file that is a symlink (into a dotfiles repo, say) stays one.
_bm_delete() {
  local p=${1#*$'\t'}
  [[ -n $p && -f $BM_BOOKMARKS_FILE ]] || return
  local -a lines=("${(@f)$(<$BM_BOOKMARKS_FILE)}")
  (( $lines[(Ie)$p] )) && print -rC1 -- "${(@)lines:#$p}" >| $BM_BOOKMARKS_FILE
}

# Show what the bookmark in the given row holds: the names in a directory, or the
# start of a file, highlighted if bat is there (Debian and Ubuntu call it batcat).
_bm_preview() {
  local p=${1#*$'\t'}
  if [[ -d $p ]]; then
    # On its own, ls would fill the width of the terminal, not of the preview.
    COLUMNS=$FZF_PREVIEW_COLUMNS ls -ACp --color=always -- $p
  elif [[ -e $p ]]; then
    # A limit in bytes, not lines: fzf hangs while it wraps a line of many MB.
    local -a args=(-pp --color=always --file-name=$p)
    head -c 20000 -- $p | { bat $args || batcat $args || cat; } 2> /dev/null
  else
    print 'no longer exists'
  fi
}

# fzf runs its preview, and the commands of its execute and reload actions, in a
# new shell that knows none of these functions. So they run this file as a script:
#   zsh -f <this file> rows|delete|preview [argument]
if [[ $ZSH_EVAL_CONTEXT == toplevel ]]; then
  [[ -z $1 ]] || _bm_$1 $2
  return
fi

# Pick bookmarks with fzf and print the chosen paths, one per line.
# Usage: _bm_pick <-d|-f|''> [fzf option ...]
_bm_pick() {
  local filter=$1 rows out version
  # When the bookmarks cannot be read, fail the way fzf fails: with status 2.
  rows=$(_bm_rows $filter) || return 2
  # The preview takes up half of the width, so long paths are wrapped. fzf can
  # do that since 0.54; since 0.21 it can at least show the end of a path.
  version=$(command fzf --version 2> /dev/null)
  [[ $version == (0.<21->|<1->.)* ]] && set -- "$@" --keep-right
  [[ $version == (0.<54->|<1->.)* ]] && set -- "$@" --wrap
  # The list opens below the command line, as fzf's own Ctrl+T does. The preview
  # goes where $BM_PREVIEW says; before 0.27, fzf wanted ":" in there, not ",".
  out=$(
    print -rC1 -- ${(f)rows} |
      BM_BOOKMARKS_FILE=$BM_BOOKMARKS_FILE _bm_plugin=$_bm_plugin \
      command fzf --height=40% --reverse --delimiter='\t' --nth=2.. --tabstop=3 \
        --preview='zsh -f "$_bm_plugin" preview {}' --preview-window=wrap:${BM_PREVIEW//,/:} \
        --bind='ctrl-x:execute-silent(zsh -f "$_bm_plugin" delete {})+reload(zsh -f "$_bm_plugin" rows '$filter')' \
        "${@:2}"
  ) || return
  print -rC1 -- ${${(f)out}#*$'\t'}
}

# "function bm", not "bm()": an alias called bm cannot break this definition.
function bm {
  emulate -L zsh
  local cmd=$1 filter
  (( $# )) && shift
  if [[ $cmd == (list|select|query) && $1 == -[fd] ]]; then
    filter=$1
    shift
  fi

  case "$cmd $#" in
    'list 0')
      local -a rows
      rows=(${(f)"$(_bm_rows $filter)"}) || return
      if [[ -t 1 ]]; then
        # As ls does on a terminal: control characters are shown as "?".
        print -rC1 -- ${${rows/$'\t'/  }//[[:cntrl:]]/?}
      else
        print -rC1 -- ${rows#*$'\t'}
      fi ;;
    'add '<1->)
      local -a lines said
      local arg p ret=0
      [[ ! -s $BM_BOOKMARKS_FILE ]] || lines=("${(@f)$(<$BM_BOOKMARKS_FILE)}") || return
      local -i before=$#lines
      for arg; do
        # The path as typed, from $PWD: the names of symlinks stay in it. Only
        # if that is another file (".." after a symlink) are they resolved.
        [[ $arg == /* ]] && p=$arg || p=$PWD/$arg
        p=${p:a:a}  # twice: the first ":a" makes "//x" of "/../x"
        [[ $p -ef $arg ]] || p=${arg:P}
        if [[ ! $p -ef $arg ]]; then
          print -ru2 -- "bm: no such file or directory: $arg"; ret=1
        elif [[ $p == *$'\n'* ]]; then
          print -ru2 -- "bm: path contains a newline: ${(q+)p}"; ret=1
        elif (( $lines[(Ie)$p] )); then
          said+=("already bookmarked: $p")
        else
          lines+=($p)
          said+=("bookmarked: $p")
        fi
      done
      if (( $#lines > before )); then
        print -rC1 -- "${(@)lines}" >| $BM_BOOKMARKS_FILE || return
      fi
      print -rC1 -- $said
      return ret ;;
    'select 0')
      _bm_pick "$filter" --multi ;;
    'query '<1->)
      # --exact: a fuzzy match somewhere in a long path is no match here.
      _bm_pick "$filter" --no-multi --exact --query="${(j: :)@}" --select-1 --exit-0 ;;
    'edit 0')
      "${(@Q)${(z)EDITOR:-vi}}" $BM_BOOKMARKS_FILE ;;
    'help 0'|'-h 0'|' 0')
      print -r -- 'usage: bm <command>

  list   [-f|-d]             list bookmarks
  add    <path>...           bookmark directories and files
  select [-f|-d]             pick bookmarks with fzf and print them
  query  [-f|-d] <pattern>   print the bookmark that matches <pattern>
  edit                       open the bookmarks file in $EDITOR
  help                       show this help

  -f  files only    -d  directories only

keys:
  ctrl-p   cd to a bookmarked directory
  ctrl-o   insert bookmarks at the cursor
  ctrl-x   in any list: remove the highlighted bookmark

marks: d directory, f file, ? no longer exists
bookmarks are kept one path per line in $BM_BOOKMARKS_FILE (default ~/.bookmarks)
the preview is where $BM_PREVIEW says: right (default), left, up, down or hidden' ;;
    *)
      print -ru2 -- "bm: invalid usage, see 'bm help'"
      return 2 ;;
  esac
}

# For the two keys: pick bookmarks into $reply, then put the screen in order.
_bm_zle_pick() {
  local out ret
  out=$(_bm_pick "$@")
  ret=$?
  reply=(${(f)out})
  if (( ret > 1 && ret != 130 )); then
    # fzf has failed and said why: leave that, a new prompt starts below it.
    zle -I
  else
    # Draw the command line again where fzf was. "zle reset-prompt" would also
    # evaluate the user's prompt again, in here, under these options.
    zle redisplay
  fi
  return ret
}

# Paths are quoted with (q-), which leaves plain ones bare. With EXTENDED_GLOB
# on it quotes "~" as well, which is glob syntax for anyone who has that option.

# Ctrl+P: pick a bookmarked directory and cd to it.
_bm_cd() {
  emulate -L zsh -o extendedglob
  local -a reply
  # Every row is a directory here, so the mark column is left out.
  _bm_zle_pick -d --no-multi --with-nth=2.. --nth=1.. || return 0
  # Whatever is typed is set aside; it returns at the next prompt.
  [[ -n $BUFFER ]] && zle push-line
  BUFFER="cd ${(q-)reply[1]}"
  zle accept-line
}

# Ctrl+O: pick bookmarks and insert them at the cursor.
_bm_insert() {
  emulate -L zsh -o extendedglob
  local -a reply
  _bm_zle_pick '' --multi || return 0
  # In vi command mode the cursor is on a character: insert after it, like "p".
  [[ $KEYMAP == vicmd && -n $RBUFFER ]] && (( CURSOR++ ))
  LBUFFER+=${(j: :)${(@q-)reply}}
}

zle -N bm-cd _bm_cd
zle -N bm-insert _bm_insert

# Zim, for one, binds keys when the first prompt comes up, after every plugin
# and ~/.zshrc, and Ctrl+P goes to its history search. So that bm keeps its
# keys, the first hook to run at that prompt notes which of the two are still
# bm's (a bindkey line in ~/.zshrc may have given one away), and the last hook
# binds those again. Then both hooks are gone.
_bm_keys_save() {
  emulate -L zsh
  local keymap
  # Each is the command that binds a key: bindkey -M <keymap> "<key>" <widget>
  _bm_keys=(${(M)${(f)"$(
    for keymap in emacs viins vicmd; do
      bindkey -LM $keymap '^P'
      bindkey -LM $keymap '^O'
    done
  )"}:#* bm-(cd|insert)})
}
_bm_keys_restore() {
  emulate -L zsh
  eval ${(F)_bm_keys}
  precmd_functions=(${precmd_functions:#_bm_keys_(save|restore)})
  unset _bm_keys
  unfunction _bm_keys_save _bm_keys_restore
}

() {
  emulate -L zsh
  local keymap
  for keymap in emacs viins vicmd; do
    bindkey -M $keymap '^P' bm-cd
    bindkey -M $keymap '^O' bm-insert
  done
  precmd_functions=(_bm_keys_save ${precmd_functions:#_bm_keys_(save|restore)} _bm_keys_restore)
}
