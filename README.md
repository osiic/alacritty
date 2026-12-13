# Alacritty Configuration (Catppuccin + JetBrainsMono Nerd Font)

Portable [Alacritty](https://alacritty.org/) (`v0.17+` TOML) configuration featuring [Catppuccin](https://github.com/catppuccin/alacritty) themes and **JetBrainsMono Nerd Font**.

## Structure

```text
.
├── alacritty.toml               # Main entry point (imports theme & fonts)
├── fonts.toml                   # JetBrainsMono Nerd Font configuration
├── themes/
│   ├── catppuccin-mocha.toml    # Active default
│   ├── catppuccin-macchiato.toml
│   ├── catppuccin-frappe.toml
│   └── catppuccin-latte.toml
├── .gitignore
└── README.md
```

## Switching Catppuccin Flavor

Edit `import` inside `alacritty.toml` to point to the flavor you want:

```toml
import = [
  "themes/catppuccin-macchiato.toml",
  "fonts.toml",
]
```

## Font Setup

`fonts.toml` uses **JetBrainsMono Nerd Font** at `size = 7.5` (calibrated for `1.67x` X11 display scaling; on `1.0x` displays you may prefer `9.5`–`10.5`).
- To adjust size, change `size` in `fonts.toml` (Alacritty reloads automatically).
- If you prefer single-cell-width icons, switch `family` to `"JetBrainsMono Nerd Font Mono"`.

## Usage on a New Machine

```bash
git clone <your-repo-url> ~/.config/alacritty
```
