# dim-line-numbers

An Emacs global minor mode that dims the line numbers of inactive windows, so the selected
window stands out without making the text of any window harder to read.

Mode line colors can show the selected window too, but they sit below the window and are easy
to miss.  Line numbers run down the side of the text, right where you are looking.

![screenshot](screenshot.png)

The top window is selected.  Its line numbers are a medium gray, and line 40, the line
holding point, is orange.  The bottom window is inactive.  Its line numbers are dimmed to a
darker gray, and line 155, which holds that window's point, is a slightly lighter gray, so
you can still find point.  The difference is subtle on purpose: it draws the eye to the
selected window without pulling attention from the text.  Customize the faces (below) for
more contrast.

## How it differs from other packages

- **Only line numbers change.**  [auto-dim-other-buffers] and [dimmer] dim every face in the
  other windows or buffers, which makes the text there harder to read.
- **Per window, not per buffer.**  When one buffer is shown in two windows, only the selected
  one keeps its normal line numbers.  dimmer works per buffer, so both windows look the same.
- **Point stays visible.**  In inactive windows the line holding point uses a slightly brighter
  face, so you can still see where each window's point is.
- **Minibuffer aware.**  While the minibuffer is active, the window you entered it from keeps
  its normal line numbers.

[auto-dim-other-buffers]: https://github.com/mina86/auto-dim-other-buffers.el
[dimmer]: https://github.com/gonewest818/dimmer.el

## Installation

Requires Emacs 27.1 or later, and line numbers from `display-line-numbers-mode`.

Until it is on MELPA, install it from GitHub, with `M-x package-vc-install` on Emacs 29 and
later, or with `use-package` on Emacs 30 and later:

```elisp
(use-package dim-line-numbers
  :vc (:url "https://github.com/mkleehammer/dim-line-numbers")
  :config
  (dim-line-numbers-mode 1))
```

Once it is on MELPA:

```elisp
(use-package dim-line-numbers
  :ensure t
  :config
  (dim-line-numbers-mode 1))
```

## Faces

In the selected window, line numbers use the built-in `line-number` faces as usual.  In
inactive windows they use:

| Face                                | Used for                                               |
|-------------------------------------|--------------------------------------------------------|
| `dim-line-numbers-inactive`         | Line numbers, including tick lines                     |
| `dim-line-numbers-inactive-current` | The line number of the line holding the window's point |

Both have light and dark background variants.  Customize them to suit your theme with
`M-x customize-group RET dim-line-numbers`.

Each dimmed face is drawn over `line-number`, so a font or gutter background set on
`line-number` still applies in inactive windows.  The current-line highlight and the
`display-line-numbers-major-tick` / `minor-tick` highlights don't show in inactive windows.

## Tip: Emacs 31

On Emacs 31 and later, setting `global-hl-line-sticky-flag` to `window` highlights the point
line in non-selected windows as well, using the `hl-line-nonselected` face.  It pairs well with
this mode.

## Development

`make check` byte-compiles the package with warnings as errors and runs checkdoc,
package-lint and the ERT tests, the same checks CI runs.  `make lint` uses an installed
package-lint if it finds one, and otherwise installs the latest into `.elpa/`.

## License

MIT.  See [LICENSE](LICENSE).
