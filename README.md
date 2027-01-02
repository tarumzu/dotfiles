# dotfiles

## Setup

```sh
git clone git@github.com:tarumzu/dotfiles.git
cd dotfiles
./mac_setup.sh
```

On a fresh Mac, Xcode Command Line Tools are installed first: a system
dialog appears — accept it, and the script waits for the install to
finish before continuing. It then prompts for `user.name` / `user.email`
and writes them to `~/.gitconfig_user` (kept out of this repo).

Files that already exist where setup puts its symlinks, such as `~/.zshrc`,
are renamed with a timestamp first, so nothing is lost.

Re-runs are idempotent and show your current identity as the defaults.
Pass `-y` (or `--yes`) to skip the identity prompts and reuse the existing
values — handy for unattended re-runs:

```sh
./mac_setup.sh -y
```

### Migrating from asdf

Language versions are managed by [mise](https://mise.jdx.dev/). If asdf is
still on the machine, setup runs `asdf_to_mise.sh`, which installs every
asdf-managed version through mise, copies the global npm packages, and carries
the `~/.tool-versions` defaults over. Project `.tool-versions` files keep
working as they are.

If a version cannot be installed, asdf stays active and the next run tries
again. Otherwise asdf is uninstalled, and `~/.asdf` and `~/.tool-versions` are
renamed with a timestamp instead of being deleted.

Two things need manual work:

- Packages installed into other languages, such as gems or pip packages, are
  not carried over.
- direnv is no longer loaded. Move `.envrc` settings to `[env]` in `mise.toml`.

## Per-machine extensions

For host-specific tooling that should not live in this repo, two
optional slots are loaded automatically when present:

| Slot | What it does |
|---|---|
| `Brewfile.local` (next to `Brewfile`) | Extra `brew bundle` entries for this host. |
| `~/.zsh/local.zsh` | Additional shell functions / env for this host. |

Both are gitignored. You can drop hand-written files into those paths
directly, or have `mac_setup.sh` populate them from a private overlay
repo by setting `DOTFILES_OVERLAY`:

```sh
DOTFILES_OVERLAY=git@github.com:<you>/<private-overlay>.git ./mac_setup.sh
```

The overlay repo is cloned to `~/.dotfiles-overlay/` and its
`Brewfile.local` / `zsh/local.zsh` are symlinked into the expected
paths. Subsequent runs `git pull --ff-only` the overlay.
