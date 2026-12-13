# GooseOS

A personal NixOS laptop setup: Hyprland (Lua config) + Quickshell bar, launcher and login screen,
styled as the "Flock Command" military terminal described in [`DESIGN.md`](DESIGN.md).

## What's in here

```
gooseos/
  nixos/        System config. /etc/nixos is a symlink to this folder.
                configuration.nix, hardware-configuration.nix (per machine!),
                greeter/ (Quickshell login screen), cursor/ (login-screen cursor copy), goose-art.txt
  dotfiles/     GNU Stow packages, one per app. dotfiles/<pkg>/ mirrors your home folder:
                bash fontconfig fonts foot hypr icons kitty mako nvim quickshell
  assets/       Wallpaper, emblem, cursor drawing + build scripts
  DESIGN.md     Colours, fonts and layout rules for the whole desktop
```

**How Stow works:** `stow -t ~ hypr` creates `~/.config/hypr -> ~/gooseos/dotfiles/hypr/.config/hypr`.
You edit files in the repo and the apps see the changes at once, and `git` tracks every edit.

**The repo must live at `~/gooseos`.** hyprpaper, hyprlock and the greeter preview use that path.

---

## Installing on a new machine

### 0. Before you start

- The laptop must boot in **UEFI** mode (the config uses systemd-boot).
- Have the repo pushed somewhere you can clone from (GitHub, etc.), or copy it over on a USB stick.

### 1. Install plain NixOS

Use the official NixOS **graphical installer** ISO for your CPU (most laptops: `x86_64`).
Write it to a USB stick, boot it and install normally:

- Username: **`goose`** (the config is written for this user).
- Desktop: choose **"No desktop"**. GooseOS supplies its own.
- Note the NixOS version the installer uses (for example 26.05). You'll need it in step 4.

Reboot into the new system and log in at the text prompt as `goose`.

### 2. Get the repo

```bash
nix-shell -p git stow          # temporary shell with git + stow (they get installed for real in step 5)
git clone <your-repo-url> ~/gooseos
cd ~/gooseos
```

### 3. Generate this laptop's hardware config

`hardware-configuration.nix` describes the disks, CPU and kernel modules of **one** machine.
The copy in the repo came from the VMware VM (an ARM `aarch64` Mac VM) and **will not boot a real laptop**.

```bash
sudo nixos-generate-config --show-hardware-config > ~/gooseos/nixos/hardware-configuration.nix
```

### 4. Edit `nixos/configuration.nix` for real hardware

Open it with `nvim ~/gooseos/nixos/configuration.nix` and:

1. **Delete the VM-only bits.** Search for `VM ONLY`:
   - the `virtualisation.vmware.guest...` block,
   - `xclip clipnotify` in `environment.systemPackages`.
   (The VMware check in the greeter script detects the VM automatically and can stay.)
2. **`system.stateVersion`**: set it to the version from step 1, the same value as in the installer's
   `/etc/nixos/configuration.nix`. It records which NixOS version first installed this machine and must not be bumped later.
3. **Graphics:** for an Intel laptop, uncomment the `hardware.graphics` block.
4. **Lid behaviour:** uncomment the `services.logind.settings.Login` block if you want suspend-on-lid-close on battery.
5. Check `time.timeZone`.

### 5. Point `/etc/nixos` at the repo and rebuild

```bash
sudo mv /etc/nixos /etc/nixos.orig            # keep the installer's config as a backup
sudo ln -s ~/gooseos/nixos /etc/nixos
sudo nixos-rebuild test                        # try it without making it the boot default
```

If `test` finishes without errors, make it permanent:

```bash
sudo nixos-rebuild switch
```

The first build downloads many packages (the security tools are large), so expect it to take a while.

### 6. Link the dotfiles

```bash
cd ~/gooseos/dotfiles
stow -t ~ bash fontconfig fonts foot hypr icons kitty mako nvim quickshell
fc-cache -f                                    # pick up the IBM 3270 font
```

If Stow complains about an **"existing target"**, a real file is already there
(for example a default `~/.bashrc` or `~/.config/hypr`). Move it aside and run the command again:

```bash
mv ~/.bashrc ~/.bashrc.orig
```

### 7. Laptop-specific Hyprland edits

In `dotfiles/hypr/.config/hypr/`:

- **`hyprland.lua`**
  - `local mainMod = "ALT"` → `"SUPER"` (ALT was only needed because VMware Fusion grabs the Command key).
  - `local lockCmd = "env LIBGL_ALWAYS_SOFTWARE=1 hyprlock"` → `"hyprlock"`.
- **`hypridle.conf`**: the `lock_cmd` VM-only line detects VMware and can stay, or shorten it to
  `lock_cmd = pidof hyprlock || hyprlock`.
- **`lid-watch.sh`** assumes the laptop screen is `eDP-1`. Check with `hyprctl monitors` and change `PANEL=` if it differs.
  - The `vmware-user-suid-wrapper` and `vm-clipboard-sync.sh` autostart lines only run inside VMware,
    so they're harmless. Delete them (and `vm-clipboard-sync.sh`) for a tidier config.
- **`monitors.lua` / `monitors.conf`** describe the VM's `Virtual-1` screen. After first login,
  run `nwg-displays`, arrange your screens and click Apply to regenerate them for the laptop (usually `eDP-1`).

### 8. Reboot and log in

```bash
sudo reboot
```

You should get the Flock Command login screen (it falls back to the text login `tuigreet` if the graphical one fails).
Log in and Hyprland starts with the Quickshell bar.

**Quick checks:**

```bash
hyprctl configerrors        # should report no errors
qs                          # run the bar in a terminal to see QML errors (kill the autostarted one first: pkill qs)
```

### 9. Set up Git and commit the laptop changes

```bash
git config --global user.name  "Your Name"
git config --global user.email "you@example.com"   # use the email on your GitHub account so commits link to you
cd ~/gooseos
git add -A
git commit -m "Laptop: hardware config, remove VM-only settings"
git push
```

---

## Day-to-day

| Task | Command |
|---|---|
| Edit system config | `edit-config` (alias), or edit `~/gooseos/nixos/configuration.nix` directly |
| Try a system change | `sudo nixos-rebuild test` |
| Apply it permanently | `nrs` (alias for `sudo nixos-rebuild switch`) |
| Reload Hyprland | `hyprctl reload && hyprctl configerrors` |
| Add a new file to a stow package | `cd ~/gooseos/dotfiles && stow -R -t ~ <pkg>` |
| Rebuild the cursor after editing `goose-arrow.svg` | `~/gooseos/assets/cursor/make-cursor.sh` |
| Preview the login screen | `qs -p ~/gooseos/nixos/greeter/shell.qml` |

**Commit before and after every change** (`git add -A && git commit -m "..."`), so you can always go back.

## Roll back if something breaks

- **Bad system rebuild:** reboot and pick an older generation in the boot menu, then fix the config.
  Or run `sudo nixos-rebuild switch --rollback`.
- **Bad dotfile edit:** `cd ~/gooseos && git diff` to see what changed, `git checkout -- <file>` to undo it.
- **No graphical login:** the greeter falls back to `tuigreet`. Switch to a TTY with `Ctrl+Alt+F2` if you need a shell.

## Known to-dos

- Bluetooth/VPN dropdowns and a Pomodoro module in Quickshell.
- Third external monitor stuck at `0x0` on the dock.
- Battery/touchpad tuning (tlp).
