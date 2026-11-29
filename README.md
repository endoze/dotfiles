# dotfiles

A Nix flake that configures my machines: nix-darwin on macOS, NixOS on Linux,
and standalone home-manager on both. Every machine has a home-manager
configuration; most also have a system one. The machine list is the
`machines` set in `flake.nix`, and each machine's name is both its flake
output name and its hostname.

This README covers what the code can't tell you: how to bring up a machine
that has nothing but Nix, and the steps that span several files. For
anything else, read the code.

## Bootstrap a fresh machine

A new machine is brought up with help from one that already has access: it
needs its own SSH and age keys registered, and a copy of my GPG key. Clone
over SSH only. Some flake inputs (`shirase`, used by every home
configuration, and `monban`) are private and fetched over `git+ssh` by the
user who runs the build, so the SSH key must be loaded in your agent.

If the machine isn't in `flake.nix` yet, add it first (see
[Add a machine](#add-a-machine)).

### 1. Install Nix

- **macOS:** install Determinate Nix, then [Homebrew](https://brew.sh). The
  darwin config sets `nix.enable = false` and writes its cache settings to
  Determinate's config files, so the upstream installer won't work.
  nix-darwin manages Homebrew packages but doesn't install Homebrew.

  ```sh
  curl -fsSL https://install.determinate.systems/nix | sh -s -- install --determinate
  ```

- **NixOS:** install with the stock installer and boot it. A stock install
  has flakes off, no `git`, and doesn't trust your user to add binary caches.
  Add this to `/etc/nixos/configuration.nix` and run
  `sudo nixos-rebuild switch` (it builds nothing new):

  ```nix
  nix.settings = {
    experimental-features = [ "nix-command" "flakes" ];
    trusted-users = [ "root" "endoze" ];
  };
  environment.systemPackages = [ pkgs.git ];
  ```

- **Other Linux** (`os = "home"`, e.g. Arch): install Determinate Nix as on
  macOS.

On macOS and other Linux, check that `nix config show trusted-users` lists
you. If it doesn't, add `trusted-users = root <you>` to
`/etc/nix/nix.custom.conf` and restart the Nix daemon. Nix ignores the binary
cache in [step 6](#6-use-the-binary-cache) from an untrusted user.

### 2. Create the machine's keys

On the new machine:

```sh
ssh-keygen -t ed25519
mkdir -p ~/.config/sops/age
nix shell nixpkgs#age -c age-keygen -o ~/.config/sops/age/keys.txt
```

The age key path is the machine's `sops.age.keyFile`; m3-nix uses
`/var/lib/sops-nix/key.txt` instead. `age-keygen` prints the public key.

### 3. Register them from a machine with access

1. Add the new SSH public key to GitHub.
2. Update the `sha256` in `modules/system/common/github-keys.nix`. It pins
   `https://github.com/endoze.keys`, which just changed, so every system
   build fails until it matches. The new hash is the `got:` value in the
   mismatch error from any system build.
3. Add the age public key to `.sops.yaml`, under `keys` and every
   `creation_rules` entry the machine needs, then re-encrypt each of those
   files:

   ```sh
   sops updatekeys secrets/shared.enc.yaml
   ```

4. Commit and push.

### 4. Copy the GPG key

On the machine with access, export the key whose ID is `gpgKey` in
`flake.nix`:

```sh
gpg --export-secret-keys --armor <key-id> > gpg-key.asc
```

Copy `gpg-key.asc` to the new machine, then import it, mark it ultimately
trusted (`trust`, then `5`), and delete the file on both machines:

```sh
gpg --import gpg-key.asc
gpg --edit-key <key-id> trust
```

### 5. Clone

The repo must live at `~/.dotfiles`. Configs under `config/` are symlinked
to that path rather than copied into the store, so a clone anywhere else
produces broken links.

```sh
git clone git@github.com:endoze/dotfiles.git ~/.dotfiles
cd ~/.dotfiles
```

### 6. Use the binary cache

The attic cache at `cache.kahdu.org` holds everything my machines have built,
but the config only adds it at switch time. Point Nix at it now so the first
build downloads instead of compiling. The cache needs a login, which comes
from the sops secrets (use the age key path from step 2):

```sh
key=$(SOPS_AGE_KEY_FILE=~/.config/sops/age/keys.txt nix shell nixpkgs#sops -c \
  sops -d --extract '["attic-admin-key"]' secrets/shared.enc.yaml)
(umask 077; printf 'machine cache.kahdu.org\nlogin attic\npassword %s\n' "$key" > /tmp/attic-netrc)
export NIX_CONFIG='extra-substituters = https://cache.kahdu.org/main
extra-trusted-public-keys = main:ch1Il2WBscgvKTDg00wIqQCT/wSyqlA7lD0n2m2VkOg=
netrc-file = /tmp/attic-netrc'
```

Run step 7 in this same shell. Once the system has switched, it renders its
own netrc from sops, so delete `/tmp/attic-netrc`.

### 7. Switch

Apply the system config first, then home-manager.

macOS (`--flake` evaluates as root here, which works because the darwin
configs use no private inputs):

```sh
nix build .#darwinConfigurations.<host>.system
sudo --preserve-env=NIX_CONFIG ./result/sw/bin/darwin-rebuild switch --flake .#<host>
```

If activation stops on existing files in `/etc`, rename each one as the error
says (`<file>.before-nix-darwin`) and run the command again.

NixOS (`--sudo` evaluates as you, so your SSH agent can fetch the private
inputs, and uses root only for activation):

```sh
nixos-rebuild switch --flake ~/.dotfiles#<host> --sudo
```

Home-manager, on every machine:

```sh
nix build .#homeConfigurations.<host>.activationPackage
HOME_MANAGER_BACKUP_EXT=backup ./result/activate
```

`HOME_MANAGER_BACKUP_EXT` moves files already in the way (a stock
`~/.zshrc`, say) to `<file>.backup` instead of aborting. After this, use the
commands in [Day to day](#day-to-day).

## Day to day

The fish functions `nix-home` and `nix-system` pick the config from the
hostname and switch. They are equivalent to:

```sh
home-manager switch --flake ~/.dotfiles#<host>
sudo darwin-rebuild switch --flake ~/.dotfiles#<host>      # macOS
nixos-rebuild switch --flake ~/.dotfiles#<host> --sudo     # NixOS
```

To update inputs, run `nix flake update` (or `nix flake update <input>` for a
single input), then switch.

## Check a change without switching

Build into `./result` without activating anything:

```sh
home-manager build --flake .#<host>
nixos-rebuild build --flake .#<host>
darwin-rebuild build --flake .#<host>       # macOS only
```

A config for another OS or architecture can't be built locally, but it can
be evaluated, which catches most errors:

```sh
nix eval --raw .#darwinConfigurations.<host>.system.drvPath
nix eval --raw .#nixosConfigurations.<host>.config.system.build.toplevel.drvPath
```

## Add a machine

1. Add an entry to `machines` in `flake.nix`. `os` is `"darwin"`, `"nixos"`,
   or `"home"`.
2. Create `modules/machines/<host>/home.nix`, plus `system.nix` unless `os` is
   `"home"`. On NixOS, copy `/etc/nixos/hardware-configuration.nix` from the
   new machine into that directory and import it from `system.nix`.
3. Add the hostname to the `switch` in `config/fish/functions/nix-home.fish`,
   and in `nix-system.fish` if it has a system config.
4. Register its keys (see [step 3](#3-register-them-from-a-machine-with-access)).

## Secrets

Secrets are encrypted with [sops-nix](https://github.com/Mic92/sops-nix) and
live in `secrets/*.enc.yaml`. `.sops.yaml` lists which age keys can decrypt
each file, and each machine has its own key. Without its key, a machine's
secrets don't decrypt, and secret-backed config (weechat, the attic binary
cache) won't work.

Edit a secret with `sops secrets/<file>.enc.yaml`. After changing the keys in
`.sops.yaml`, run `sops updatekeys` on each affected file. Never commit the
decrypted files; `.gitignore` lists the known ones.

## Docker image

`Dockerfile` builds a container with the minimal `docker` home-manager config
and fish as its entrypoint. CI (`.github/workflows/docker-publish.yml`)
publishes it to `ghcr.io/endoze/dotfiles` on pushes to `master`. To build it
locally from the attic cache, pass a netrc for `cache.kahdu.org` as a build
secret:

```sh
docker build --secret id=attic-netrc,src=/path/to/netrc -t dotfiles .
```
