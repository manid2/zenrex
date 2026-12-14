VIMREX: Vim and Neovim Features
===============================

zenrex ships a hand-written vim and neovim configuration, installed as
real files by `scripts/config/vimrex.bash`. Pick vim, nvim or both during
`./zenmoi install` (or preset with `ZENMOI_EDITOR`); the keymaps below
work the same in both editors.

This guide shows what you get and how to use it day to day.

Fuzzy Finding
-------------

Normal-mode keymaps built on fzf, typed directly without a leader:

| Keys | Action                                |
|------|---------------------------------------|
| fzf  | find files                            |
| fgf  | find git-tracked files                |
| frg  | search content with ripgrep           |
| fbf  | switch buffers                        |
| flf  | search lines across the project       |
| fbl  | search lines in the current buffer    |
| fft  | search project tags                   |
| fgc  | search git commits                    |
| fmf  | search keymaps                        |

For example, type `frg` followed by a pattern to jump to any match in the
project, or `fbf` to switch back to a buffer by fuzzy name.

Code Navigation
---------------

* `<Leader>nt` toggles the NERDTree file explorer.
* `<Leader>tb` toggles Tagbar, `<Leader>tc` shows the current tag and
  `<Leader>ty` yanks it, e.g. for commit messages.
* With a cscope database present, `<Leader>l` + a letter looks up the
  word under the cursor: `s` symbol, `g` definition, `c` callers,
  `d` functions it calls. Results land in the quickfix list for batch
  navigation.

Git in the Editor
-----------------

Review changes without switching to a terminal:

* `<Leader>gs` git status
* `<Leader>gb` git blame
* `<Leader>gd` git diff
* `<Leader>gl` git log

`:DiffOrig` compares the buffer against the file on disk, and `:DiffGit`
against the git index.

Writing and Documentation
-------------------------

* `<Leader>m1` ... `<Leader>m5` turn the current line into a markdown
  heading of level 1-5; `<Leader>r1` ... `<Leader>r5` do the same for
  reStructuredText.
* The statusline shows a live word count, toggleable for content goals.
* `<Leader>z=` offers fzf-powered spelling suggestions for the word under
  the cursor.
* `:Dict <word>` looks up a definition with live preview.
* `:Date` inserts an ISO 8601 timestamp at the cursor.

Editing Helpers
---------------

* `:TrimTrailingWhitespace` and `:TrimLeadingWhitespace` clean up a range
  (the whole file by default) while preserving the cursor and undo
  history.
* `:VimGrep <pattern>` searches across files and fills the quickfix list;
  `:VimReplace <old> <new>` batch-replaces after you review the matches.
* `<Leader>fp` copies the current file path and `<Leader>fn` its name to
  the clipboard, handy for docs and issues.
* C/C++ files are formatted with clang-format on save.
* `z=` style spell checking runs on comments and documentation
  filetypes.

Statusline
----------

A custom statusline keeps context visible: mode, file type, modification
state, git branch, current tag, word count and cursor position.

Installation
------------

```bash
git clone https://github.com/manid2/zenrex.git ~/.zenrex
cd ~/.zenrex
./zenmoi install
```

Choose vim, nvim or both when asked; presets are available with the
`ZENMOI_EDITOR` environment variable.
