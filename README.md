<h1 align="center">🔖 zsh-bm</h1>

<p align="center">
  <b>Bookmarks for zsh.</b><br>
  Mark the directories and files you keep going back to, then jump to them<br>
  or drop them into a command with <a href="https://github.com/junegunn/fzf">fzf</a>.
</p>

<p align="center">
  <a href="https://github.com/Maxproto/zsh-bm/actions/workflows/ci.yml"><img src="https://img.shields.io/github/actions/workflow/status/Maxproto/zsh-bm/ci.yml?branch=main&label=tests&style=flat-square" alt="Tests"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-GPL--3.0-blue?style=flat-square" alt="License: GPL-3.0"></a>
  <img src="https://img.shields.io/badge/zsh-5.5%2B-8957e5?style=flat-square" alt="zsh 5.5 or later">
  <img src="https://img.shields.io/badge/platform-macOS%20%7C%20Linux-lightgrey?style=flat-square" alt="macOS and Linux">
</p>

<p align="center">
  <a href="#install">Install</a> •
  <a href="#usage">Usage</a> •
  <a href="#keys">Keys</a> •
  <a href="#configuration">Configuration</a>
</p>

<p align="center">
  <img src=".github/demo.svg" width="720" alt="A terminal session: bm add . bookmarks the current directory, Ctrl+P jumps to a bookmarked directory, Ctrl+O lists every bookmark with its mark, Ctrl+X removes one whose path is gone, and Tab picks two files that are then inserted into the command line, quoted.">
</p>

## Features

- **Two keys.** <kbd>Ctrl</kbd>+<kbd>P</kbd> jumps to a bookmarked directory.
  <kbd>Ctrl</kbd>+<kbd>O</kbd> drops bookmarks into the command you are typing.
- **Any path.** Spaces, quotes, `~`, non-ASCII names: a bookmark is one whole
  line, and it is quoted whenever it lands on the command line.
- **No stale entries.** Every bookmark shows what it is: `d` a directory, `f`
  a file, `?` gone. <kbd>Ctrl</kbd>+<kbd>X</kbd> removes one on the spot.
- **Small.** One file of plain zsh. It needs only fzf, and no setup.

## Install

zsh-bm needs zsh 5.5 or later and [fzf](https://github.com/junegunn/fzf#installation).

<details open>
<summary><b>Zim</b></summary>

<br>

Add this line to `~/.zimrc`, then run `zimfw install`:

```zsh
zmodule Maxproto/zsh-bm
```

If <kbd>Ctrl</kbd>+<kbd>P</kbd> then searches the history instead: with
`zsh-history-substring-search` installed, Zim's `input` module takes the key
when the first prompt appears. Hand it back in `~/.zshrc`, below the line that
loads Zim:

```zsh
autoload -Uz add-zsh-hook
bm-rebind() { bindkey '^P' bm-cd; add-zsh-hook -d precmd bm-rebind }
add-zsh-hook precmd bm-rebind
```

</details>

<details>
<summary><b>Oh My Zsh</b></summary>

<br>

```zsh
git clone https://github.com/Maxproto/zsh-bm ${ZSH_CUSTOM:-~/.oh-my-zsh/custom}/plugins/zsh-bm
```

Then add `zsh-bm` to the `plugins=(...)` list in `~/.zshrc`.

</details>

<details>
<summary><b>Antidote, Zinit, Antigen, zplug, Sheldon, zgenom</b></summary>

<br>

| Manager | |
| --- | --- |
| Antidote | `Maxproto/zsh-bm` in `~/.zsh_plugins.txt` |
| Zinit | `zinit light Maxproto/zsh-bm` |
| Antigen | `antigen bundle Maxproto/zsh-bm@main` |
| zplug | `zplug "Maxproto/zsh-bm", at:main` |
| Sheldon | `sheldon add zsh-bm --github Maxproto/zsh-bm` |
| zgenom | `zgenom load Maxproto/zsh-bm` |

</details>

<details>
<summary><b>No plugin manager</b></summary>

<br>

```zsh
git clone https://github.com/Maxproto/zsh-bm ~/.zsh/zsh-bm
echo 'source ~/.zsh/zsh-bm/zsh-bm.plugin.zsh' >> ~/.zshrc
```

</details>

Open a new shell and bookmark something:

```zsh
bm add .             # the directory you are in
bm add ~/notes.md    # files work too
```

From now on, <kbd>Ctrl</kbd>+<kbd>P</kbd> takes you there from anywhere.

## Usage

| Command | What it does |
| --- | --- |
| `bm add <path>...` | Bookmark directories and files. |
| `bm list [-f\|-d]` | List the bookmarks, each with its mark. |
| `bm select [-f\|-d]` | Pick bookmarks from the list and print them, one per line. |
| `bm query [-f\|-d] <pattern>` | Print the bookmark that contains `<pattern>`. The list opens only if several do. |
| `bm edit` | Open the bookmarks file in `$EDITOR`. |
| `bm help` | Show a summary. |

`-f` keeps to files, `-d` to directories. `select` and `query` print plain
paths, so they slot into other commands:

```zsh
vim "$(bm select -f)"          # one bookmark
vim ${(f)"$(bm select -f)"}    # several, picked with Tab
cd "$(bm query -d dotfiles)"
```

When nothing is picked, or nothing matches, they print nothing and fail.

## Keys

| Key | Where | What it does |
| --- | --- | --- |
| <kbd>Ctrl</kbd>+<kbd>P</kbd> | at the prompt | Pick a bookmarked directory and `cd` to it. |
| <kbd>Ctrl</kbd>+<kbd>O</kbd> | at the prompt | Pick bookmarks and insert them at the cursor, quoted. |
| <kbd>Tab</kbd> | in a list | Pick more than one, with <kbd>Ctrl</kbd>+<kbd>O</kbd> and `bm select`. |
| <kbd>Ctrl</kbd>+<kbd>X</kbd> | in a list | Remove the highlighted bookmark. The list stays open. |

The lists mark every bookmark:

| Mark | The bookmark is |
| :---: | --- |
| `d` | a directory |
| `f` | a file |
| `?` | a path that no longer exists, for <kbd>Ctrl</kbd>+<kbd>X</kbd> to clear away |

Marks are only ever shown. The bookmarks file holds nothing but paths, and
nothing but paths comes out of `bm select`, `bm query`, and `bm list` when its
output goes to a pipe or a file. <kbd>Ctrl</kbd>+<kbd>P</kbd> lists directories
only, so it leaves the marks out.

## Configuration

There is one setting. Bookmarks live in `~/.bookmarks`, one absolute path per
line. To keep them somewhere else, set `BM_BOOKMARKS_FILE` in `~/.zshrc`:

```zsh
BM_BOOKMARKS_FILE=~/.config/bookmarks
```

The two keys are ordinary widgets, `bm-cd` and `bm-insert`. Once the plugin is
loaded, `bindkey` can move them:

```zsh
bindkey '^G' bm-cd                 # Ctrl+G jumps instead
bindkey '^P' up-line-or-history    # and Ctrl+P is history again
```

The lists are fzf, so the colors and key bindings in your `FZF_DEFAULT_OPTS`
apply to them as well.

## Development

```zsh
zsh -f tests/unit.zsh
zsh -f tests/e2e.zsh    # types into a real zsh inside tmux
```

Both run in a throwaway home directory.

## Credits

Inspired by [zfm](https://github.com/pabloariasal/zfm).

## License

[GPL-3.0](LICENSE) © Maxproto
