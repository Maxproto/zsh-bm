<div align="center">

<img src=".github/logo.svg" width="72" alt="">

# zsh-bm

**Bookmarks for zsh.**<br>
Mark the directories and files you keep going back to, then jump to them or drop
them into a command with [fzf](https://github.com/junegunn/fzf).

[![Tests on macOS and Linux](https://img.shields.io/github/actions/workflow/status/Maxproto/zsh-bm/ci.yml?branch=main&label=tests%20on%20macOS%20and%20Linux&style=flat-square)](https://github.com/Maxproto/zsh-bm/actions/workflows/ci.yml?query=branch%3Amain)
[![License: GPL-3.0](https://img.shields.io/badge/license-GPL--3.0-blue?style=flat-square)](LICENSE)
[![Shell: zsh](https://img.shields.io/badge/shell-zsh-8957e5?style=flat-square)](https://www.zsh.org/)

[Install and update](#install-and-update) • [Usage](#usage) • [Configuration](#configuration) • [Contributing](#contributing)

<img src=".github/demo.webp" width="832" alt="An animated demo. bm add . bookmarks the current directory. Ctrl+P lists the bookmarked directories beside a preview of the highlighted one, and Enter jumps there. bm add todo.md bookmarks a file. Ctrl+O lists files and directories, and Enter drops the highlighted one into the command being typed. Ctrl+O, then Tab picks more than one. Ctrl+O or Ctrl+P, then Ctrl+X removes a bookmark, also a stale one, which is marked with a question mark. The preview is on by default; with BM_PREVIEW=hidden in ~/.zshrc it goes away, and the list takes the whole width.">

</div>

## Features

<table>
<tr><td width="50%" valign="top">

**Two keys**<br>
<kbd>Ctrl+P</kbd> jumps to a bookmarked directory. <kbd>Ctrl+O</kbd> drops
bookmarks into the command you are typing.

</td><td width="50%" valign="top">

**Preview**<br>
Look into a bookmark before you pick it: the names in a directory, the text of
a file.

</td></tr>
<tr><td valign="top">

**Any path**<br>
Spaces, quotes, `~`, non-ASCII names: whatever lands on the command line is
quoted.

</td><td valign="top">

**No stale entries**<br>
A bookmark whose path is gone is marked `?`. <kbd>Ctrl+X</kbd> removes it on the
spot, and any other bookmark too.

</td></tr>
<tr><td valign="top">

**Plain text**<br>
One path per line in `~/.bookmarks`. It goes into your dotfiles like any other
file.

</td><td valign="top">

**Small**<br>
One file of plain zsh, about 240 lines. It needs only fzf, and no setup.

</td></tr>
</table>

## Why not zoxide?

[zoxide](https://github.com/ajeetdsouza/zoxide) learns the directories you
visit and guesses the one you mean. <b>zsh-bm</b> holds only the paths you add, files
as well as directories, in a plain text file you can read and edit by hand.

## Install and update

zsh-bm needs [zsh](https://www.zsh.org/) and [fzf](https://github.com/junegunn/fzf#installation).
If you have [bat](https://github.com/sharkdp/bat) too, the preview shows files in color.

Install zsh-bm in one of these ways. After installing or updating, open a new
shell. An update keeps your bookmarks and settings.

<details open>
<summary><b>Homebrew</b></summary>

<br>

To install:

```zsh
brew install maxproto/tap/zsh-bm
echo "source $(brew --prefix)/share/zsh-bm/zsh-bm.plugin.zsh" >> ~/.zshrc
```

To update:

```zsh
brew upgrade zsh-bm
```

</details>

<details>
<summary><b>Oh My Zsh</b></summary>

<br>

To install:

```zsh
git clone https://github.com/Maxproto/zsh-bm ${ZSH_CUSTOM:-~/.oh-my-zsh/custom}/plugins/zsh-bm
```

Then add `zsh-bm` to the `plugins=(...)` list in `~/.zshrc`.

To update:

```zsh
git -C ${ZSH_CUSTOM:-~/.oh-my-zsh/custom}/plugins/zsh-bm pull
```

</details>

<details>
<summary><b>Zim</b></summary>

<br>

To install, add this line to the end of `~/.zimrc`, then run `zimfw install`:

```zsh
zmodule Maxproto/zsh-bm
```

To update:

```zsh
zimfw update
```

</details>

<details>
<summary><b>Antidote, Zinit, Antigen, zplug, Sheldon, zgenom</b></summary>

<br>

| Manager | Install | Update |
| --- | --- | --- |
| Antidote | `Maxproto/zsh-bm` in `~/.zsh_plugins.txt` | `antidote update` |
| Zinit | `zinit light Maxproto/zsh-bm` | `zinit update Maxproto/zsh-bm` |
| Antigen | `antigen bundle Maxproto/zsh-bm@main` | `antigen update` |
| zplug | `zplug "Maxproto/zsh-bm", at:main` | `zplug update` |
| Sheldon | `sheldon add zsh-bm --github Maxproto/zsh-bm` | `sheldon lock --update` |
| zgenom | `zgenom load Maxproto/zsh-bm`, then run `zgenom reset` | `zgenom update` |

</details>

<details>
<summary><b>No plugin manager</b></summary>

<br>

To install:

```zsh
git clone https://github.com/Maxproto/zsh-bm ~/.zsh/zsh-bm
echo 'source ~/.zsh/zsh-bm/zsh-bm.plugin.zsh' >> ~/.zshrc
```

To update:

```zsh
git -C ~/.zsh/zsh-bm pull
```

</details>

## Usage

### Keys

| Key | Where | What it does |
| --- | --- | --- |
| <kbd>Ctrl+P</kbd> | at the prompt | Pick a bookmarked directory and `cd` to it. Only directories are listed. |
| <kbd>Ctrl+O</kbd> | at the prompt | Pick bookmarked files and directories, and insert them at the cursor, quoted. |
| <kbd>Tab</kbd> | in a list | Pick more than one, with <kbd>Ctrl+O</kbd> and `bm select`. |
| <kbd>Ctrl+X</kbd> | in a list | Remove the highlighted bookmark. The list stays open. |
| <kbd>Shift+↑</kbd> <kbd>Shift+↓</kbd> | in a list | Scroll the preview. The mouse wheel does it too. |

The mark in front of a bookmark says what it is:

| Mark | The bookmark is |
| :---: | --- |
| `d` | a directory |
| `f` | a file |
| `?` | stale: its path no longer exists |

### Commands

| Command | What it does |
| --- | --- |
| `bm add <path>...` | Bookmark directories and files. `bm add .` bookmarks the directory you are in. |
| `bm list [-f\|-d]` | List the bookmarks. |
| `bm select [-f\|-d]` | Pick bookmarks from the list and print them, one per line.<br>`vim "$(bm select -f)"` opens the file you pick. |
| `bm query [-f\|-d] <pattern>` | Print the bookmark that contains `<pattern>`. The list opens only if several do.<br>`cd "$(bm query -d dotfiles)"` goes to your `dotfiles` directory. |
| `bm edit` | Open the bookmarks file in `$EDITOR`. |
| `bm help` | Show a summary. |

`-f` shows files only, `-d` directories only.

## Configuration

To change a default, add a line to `~/.zshrc`. By default there is no
configuration: zsh-bm never adds any on its own.

| Line | What it does |
| --- | --- |
| `BM_BOOKMARKS_FILE=~/.config/bookmarks` | Keep the bookmarks in another file. The default is `~/.bookmarks`. |
| `BM_PREVIEW=hidden` | Turn the preview off. |
| `BM_PREVIEW=down` | Put the preview below the list. `up` and `left` work too. |
| `BM_PREVIEW=right,70%` | Give the preview 70% of the width. The default is `right,50%`. |

`BM_PREVIEW` takes any value of fzf's
[`--preview-window`](https://github.com/junegunn/fzf#preview-window).

## Contributing

Something does not work for you?
[Open an issue](https://github.com/Maxproto/zsh-bm/issues/new), or send a
[pull request](https://github.com/Maxproto/zsh-bm/pulls) if you have the fix.
Both are welcome.

GitHub tests every pull request on macOS and Linux. To run the tests yourself:

```zsh
zsh -f tests/unit.zsh  # every bm command, with a stand-in for fzf
zsh -f tests/e2e.zsh   # the keys and the lists, in a real zsh (needs fzf and tmux)
```

Both work in a temporary home directory, so your own bookmarks are safe.

---

<div align="center">

[GPL-3.0](LICENSE) © Maxproto • Inspired by [zfm](https://github.com/pabloariasal/zfm)

</div>
