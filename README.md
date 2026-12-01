# eina.nvim

A pixel-art pet that lives in Neovim.

![eina blinking and looking around in its habitat](demo.gif)

## The idea

You feed eina political books. Each book nudges it on a two-axis grid:

- **economic:** left ↔ right
- **social:** authority ↔ freedom

Where it ends up decides which of 5 forms it takes: authoritarian-left,
authoritarian-right, libertarian-left, libertarian-right, or moderate in the
center. Every direction is equally silly, so anyone can laugh at their own pet.

## Status

Early days. What works today:

- eina in a habitat window in the center of the screen
- an idle animation: it blinks, glances left and right, and shivers
- mood and satiety bars
- feeding eina books, which moves it on the grid
- eina remembers where it is between Neovim sessions
- a Stats map showing where eina is on the grid

Not yet: `[b] Books` says "coming soon", the bars stay full, and eina doesn't
change form yet.

## Requirements

- Neovim 0.10 or newer
- A terminal with true color (24-bit) support

## Installation

With [lazy.nvim](https://github.com/folke/lazy.nvim):

```lua
{ "jimmynando/eina.nvim" }
```

## Usage

`:Eina` opens eina and puts your cursor in it. Run it again to close eina, or,
if you've moved to another window meanwhile, to jump back in.

Inside eina's window:

| Key | Does |
|---|---|
| `f` | Feed: opens the book list. `j`/`k` to pick, `Enter` to feed, `Esc` to go back |
| `b` | Books (coming soon) |
| `s` | Stats: a map of the grid with eina as a dot. `s` or `Esc` to go back |
| `q` or `Esc` | Close eina and go back to your code |

You can also feed eina from the command line with `:Eina feed <book>` (Tab
completes the titles). Either way, it tells you where eina landed:

```
eina ate Leviathan → econ 0, social +2 (moderate)
```

The books, and how far each one moves eina, are in `lua/eina/books.lua`.
eina only takes a corner form once it's more than 3 steps from the middle on
both axes; until then it's moderate.

eina's position is saved after every meal in Neovim's data folder, usually
`~/.local/share/nvim/eina.json`. To start over from the middle, delete that
file.

eina doesn't set any keymaps on its own. To add one:

```lua
vim.keymap.set("n", "<leader>pp", "<cmd>Eina<CR>", { desc = "Toggle eina pet" })
```

## Customizing colors

The habitat borrows its colors from your colorscheme. To change one, set the
highlight group in your config:

| Group | Used for | Default |
|---|---|---|
| `EinaMood` | mood bar | `DiagnosticOk` (green) |
| `EinaSatiety` | satiety bar | `DiagnosticInfo` (blue) |
| `EinaLow` | any bar below 30% | `DiagnosticError` (red) |
| `EinaKey` | the keys in `[f] Feed` | `Special` |
| `EinaBarEmpty` | the empty part of a bar | `NonText` |
| `EinaFloor` | the floor line | `FloatBorder` |

For example:

```lua
vim.api.nvim_set_hl(0, "EinaMood", { fg = "#00ff00" })
```

## How eina is drawn

Sprites are plain text in `lua/eina/sprite.lua`, one character per pixel:
`.` is empty, and any other character is a color from the palette. Two pixels
share one terminal cell using half-blocks (`▀` `▄`), which keeps them square.
A `_` draws a line thinner than a pixel, used for the closed eyes. The
animation is a list of frames and how long each one shows, in the same file.

## Updating the demo GIF

`demo.gif` is recorded with [VHS](https://github.com/charmbracelet/vhs) from
`demo.tape`. After changing how eina looks, run this from the repo root:

```sh
vhs demo.tape
```
