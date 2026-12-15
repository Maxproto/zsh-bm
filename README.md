<h1 align="center">🔖 zsh-bm</h1>

<p align="center">
  <b>Bookmarks for zsh.</b><br>
  Mark the directories and files you keep going back to, then jump to them<br>
  or drop them into a command with <a href="https://github.com/junegunn/fzf">fzf</a>.
</p>

<p align="center">
  <a href="https://github.com/Maxproto/zsh-bm/actions/workflows/ci.yml?query=branch%3Amain"><img src="https://img.shields.io/github/actions/workflow/status/Maxproto/zsh-bm/ci.yml?branch=main&label=tests%20on%20macOS%20and%20Linux&style=flat-square" alt="Tests on macOS and Linux"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-GPL--3.0-blue?style=flat-square" alt="License: GPL-3.0"></a>
  <a href="https://www.zsh.org/"><img src="https://img.shields.io/badge/shell-zsh-8957e5?style=flat-square" alt="Shell: zsh"></a>
</p>

<p align="center">
  <a href="#install">Install</a> •
  <a href="#usage">Usage</a> •
  <a href="#keys">Keys</a> •
  <a href="#configuration">Configuration</a> •
  <a href="#contributing">Contributing</a>
</p>

<p align="center">
  <img src=".github/demo.svg" width="720" alt="A terminal session: bm add . bookmarks the current directory, Ctrl+P jumps to a bookmarked directory, Ctrl+O lists every bookmark with its mark, Ctrl+X removes one whose path is gone, and Tab picks two files that are then inserted into the command line, quoted.">
</p>

## Features

- **Two keys.** <kbd>Ctrl</kbd>+<kbd>P</kbd> jumps to a bookmarked directory.
  <kbd>Ctrl</kbd>+<kbd>O</kbd> drops bookmarks into the command you are typing.
- **Any path.** Spaces, quotes, `~`, non-ASCII names: a bookmark is one whole
  line, and it is quoted whenever it lands on the command line.
- **No stale entries.** A bookmark whose path is gone is marked `?`, and
  <kbd>Ctrl</kbd>+<kbd>X</kbd> removes it on the spot.
- **Small.** One file of plain zsh. It needs only fzf, and no setup.

## Why not zoxide?

[zoxide](https://github.com/ajeetdsouza/zoxide) learns the directories you
visit and guesses the one you mean. zsh-bm holds only the paths you add, files
as well as directories, in a plain text file you can read and edit by hand.
They do different jobs, and nothing stops you from using both :)

## Install

zsh-bm needs [zsh](https://www.zsh.org/) and [fzf](https://github.com/junegunn/fzf#installation).
Install it in one of these ways, then open a new shell.

<details>
<summary><b>Homebrew</b></summary>

<br>

```zsh
brew install maxproto/tap/zsh-bm
echo "source $(brew --prefix)/share/zsh-bm/zsh-bm.plugin.zsh" >> ~/.zshrc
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
<summary><b>Zim</b></summary>

<br>

Add this line to the end of `~/.zimrc`, then run `zimfw install`:

```zsh
zmodule Maxproto/zsh-bm
```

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
| zgenom | `zgenom load Maxproto/zsh-bm`, then run `zgenom reset` |

</details>

<details>
<summary><b>No plugin manager</b></summary>

<br>

```zsh
git clone https://github.com/Maxproto/zsh-bm ~/.zsh/zsh-bm
echo 'source ~/.zsh/zsh-bm/zsh-bm.plugin.zsh' >> ~/.zshrc
```

</details>

## Usage

| Command | What it does |
| --- | --- |
| `bm add <path>...` | Bookmark directories and files. `bm add .` bookmarks the directory you are in. |
| `bm list [-f\|-d]` | List the bookmarks. |
| `bm select [-f\|-d]` | Pick bookmarks from the list and print them, one per line. |
| `bm query [-f\|-d] <pattern>` | Print the bookmark that contains `<pattern>`. The list opens only if several do. |
| `bm edit` | Open the bookmarks file in `$EDITOR`. |
| `bm help` | Show a summary. |

`-f` shows files only, `-d` directories only.

`select` and `query` print a bookmark, so that another command can use it:

| Example | What happens |
| --- | --- |
| `vim "$(bm select -f)"` | You pick a bookmarked file from the list, and vim opens it. |
| `cd "$(bm query -d dotfiles)"` | You go to the bookmarked directory that has `dotfiles` in its path. |

## Keys

| Key | Where | What it does |
| --- | --- | --- |
| <kbd>Ctrl</kbd>+<kbd>P</kbd> | at the prompt | Pick a bookmarked directory and `cd` to it. |
| <kbd>Ctrl</kbd>+<kbd>O</kbd> | at the prompt | Pick bookmarks and insert them at the cursor, quoted. |
| <kbd>Tab</kbd> | in a list | Pick more than one, with <kbd>Ctrl</kbd>+<kbd>O</kbd> and `bm select`. |
| <kbd>Ctrl</kbd>+<kbd>X</kbd> | in a list | Remove the highlighted bookmark. The list stays open. |

<kbd>Ctrl</kbd>+<kbd>O</kbd>, `bm list` and `bm select` put a mark in front of
every bookmark:

| Mark | The bookmark is |
| :---: | --- |
| `d` | a directory |
| `f` | a file |
| `?` | gone: its path no longer exists |

## Configuration

Bookmarks are kept in `~/.bookmarks`, one path per line. To keep them somewhere
else, set `BM_BOOKMARKS_FILE` in `~/.zshrc`:

```zsh
BM_BOOKMARKS_FILE=~/.config/bookmarks
```

## Contributing

Something does not work for you?
[Open an issue](https://github.com/Maxproto/zsh-bm/issues/new), or send a
[pull request](https://github.com/Maxproto/zsh-bm/pulls) if you have the fix.
Both are welcome.

Two scripts test the plugin. GitHub runs them on macOS and Linux for every pull
request, and you can run them yourself:

| Command | What it tests | What it needs |
| --- | --- | --- |
| `zsh -f tests/unit.zsh` | Every `bm` command, with a stand-in for fzf. | zsh |
| `zsh -f tests/e2e.zsh` | The keys and the lists: it starts a real zsh inside tmux and presses the keys. | zsh, fzf, tmux |

Both work in a temporary home directory, so your own bookmarks are safe.

## Credits

Inspired by [zfm](https://github.com/pabloariasal/zfm).

## License

[GPL-3.0](LICENSE) © Maxproto
