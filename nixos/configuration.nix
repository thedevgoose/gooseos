{ config, lib, pkgs, ... }:

let
  # Old text login (tuigreet). Now only the fallback if the graphical login fails.
  tuigreetCmd = "${pkgs.tuigreet}/bin/tuigreet --time --issue --greet-align center --theme 'border=yellow;text=white;prompt=lightmagenta;time=cyan;action=yellow;button=yellow;container=black;input=white' --cmd start-hyprland";

  # Graphical "Flock Command" login: the Quickshell greeter in nixos/greeter/
  # (installed to /etc/greetd/goose-greeter) inside cage, a one-window kiosk compositor.
  # GooseOS amber arrow for the login screen. nixos/cursor/ is a copy written by
  # assets/cursor/make-cursor.sh (the greeter user can't see ~/.local/share/icons).
  gooseCursor = pkgs.runCommand "gooseos-cursor" { } ''
    mkdir -p $out/share/icons
    cp -a ${./cursor/GooseOS} $out/share/icons/GooseOS
  '';

  gooseGreeter = pkgs.writeShellScript "goose-greeter" ''
    export PATH=${lib.makeBinPath (with pkgs; [ coreutils gnugrep iproute2 ])}:$PATH
    # Cursor: GooseOS arrow; other shapes (text, hand) come from Bibata, which it inherits.
    export XCURSOR_PATH=${gooseCursor}/share/icons:${pkgs.bibata-cursors}/share/icons
    export XCURSOR_THEME=GooseOS XCURSOR_SIZE=24
    # the greeter user has no home folder; keep Quickshell's cache/state in RAM
    base=''${XDG_RUNTIME_DIR:-/tmp}/goose-greeter
    mkdir -p "$base"
    export XDG_CACHE_HOME="$base/cache" XDG_STATE_HOME="$base/state"

    # ---- VM ONLY (VMware, auto-detected; does nothing on real hardware) ----
    # Qt's GPU renderer hits wl_surface.attach errors in the VM; draw in software.
    if [ "$(${pkgs.systemd}/bin/systemd-detect-virt)" = vmware ]; then
      export QT_QUICK_BACKEND=software WLR_NO_HARDWARE_CURSORS=1 WLR_RENDERER_ALLOW_SOFTWARE=1
    fi
    # ---- end VM ONLY ----

    ${pkgs.dbus}/bin/dbus-run-session ${pkgs.cage}/bin/cage -s -d -- \
      ${pkgs.quickshell}/bin/qs -p /etc/greetd/goose-greeter/shell.qml && exit 0

    # Graphical login failed: fall back to the text login instead of a bare TTY.
    exec ${tuigreetCmd}
  '';

  # IBM 3270 for the login screen (the greeter user can't see ~/.local/share/fonts).
  # Only the Regular files: the Condensed ones report the same width and get picked by accident.
  font3270 = pkgs.runCommand "nerd-fonts-3270-regular" { } ''
    mkdir -p $out/share/fonts/truetype
    find ${pkgs.nerd-fonts._3270} -name '*-Regular.ttf' -exec cp {} $out/share/fonts/truetype/ \;
  '';
in
{
  imports = [ ./hardware-configuration.nix ];

  # --- Boot ---
  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;
  boot.kernelParams = [ "pci=noaer" ];  # silences PCIe AER log spam

  # --- System basics ---
  networking.hostName = "gooseos";
  system.nixos.distroName = "GooseOS";
  networking.networkmanager.enable = true;
  # OpenVPN plugin so nm-connection-editor (and the bar's NET panel "+ ADD VPN"
  # button, which launches it) can import .ovpn files, e.g. HTB's VPN configs.
  networking.networkmanager.plugins = with pkgs; [ networkmanager-openvpn ];
  time.timeZone = "America/Detroit";

  nix.settings.experimental-features = [ "nix-command" "flakes" ];
  nixpkgs.config.allowUnfree = true;
  nixpkgs.config.allowUnsupportedSystem = true;

  # Discord 1.0.x fix: its new updater ignores the modules nixpkgs stages in
  # ~/.config/discord/<ver>/modules and crashes with "Cannot find module
  # 'discord_desktop_core'". Point build_info.json at the bundled modules and
  # disable the updater so Discord loads them directly. Remove once nixpkgs fixes it.
  nixpkgs.overlays = [
    (final: prev: {
      discord = prev.discord.override {
        unwrappedDiscord = prev.discord.unwrappedDiscord.overrideAttrs (old: {
          postInstall = (old.postInstall or "") + ''
            bi=$out/opt/Discord/resources/build_info.json
            ${final.jq}/bin/jq --arg m "$out/opt/Discord/modules" \
              '. + { disableUpdater: true, localModulesRoot: $m }' "$bi" > "$bi.tmp"
            mv "$bi.tmp" "$bi"
          '';
        });
      };
    })
  ];

  # --- Hardware ---
  hardware.graphics = {
    enable = true;
    extraPackages = with pkgs; [ intel-compute-runtime ];
  };
  hardware.bluetooth = {
    enable = true;
    powerOnBoot = true;
  };
  services.blueman.enable = true;
  services.upower.enable = true;

  # Lid: sleep on battery, stay awake on AC or docked
  services.logind.settings.Login = {
    HandleLidSwitch = "suspend";
    HandleLidSwitchExternalPower = "ignore";
    HandleLidSwitchDocked = "ignore";
  };

  # --- Audio ---
  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
  };

  # --- User ---
  users.users.goose = {
    isNormalUser = true;
    extraGroups = [ "wheel" "networkmanager" "video" ];
    packages = with pkgs; [ tree ];
  };

  # --- Desktop ---
  programs.hyprland.enable = true;
  programs.hyprlock.enable = true;
  
  # --- Thunar File Manager ---
  programs.thunar.enable = true;
  services.gvfs.enable = true;
  services.tumbler.enable = true;

  # Login screen: matches the hyprlock lock screen (see gooseGreeter above).
  services.greetd = {
    enable = true;
    settings.default_session.command = "${gooseGreeter}";
  };
  environment.etc."greetd/goose-greeter".source = ./greeter;
  environment.etc.issue.source = lib.mkForce ./goose-art.txt;   # TTY + tuigreet fallback

  fonts.packages = with pkgs; [ nerd-fonts.jetbrains-mono font3270 ];

  programs.neovim = {
    enable = true;
    defaultEditor = true;
    viAlias = true;
    vimAlias = true;
    configure = {
      customRC = ''
        set number
	set cc=80
	set list
	set listchars=tab:→\ ,space:·,nbsp:␣,trail:•,eol:¶,precedes:«,extends:»
	if &diff
	  colorscheme blue
	endif
      '';
      packages.myVimPackage = with pkgs.vimPlugins; {
        start = [ ctrlp-vim ];
      };
    };
  };

  services.fwupd.enable = true;

  # --- Samba ---
  environment.etc."samba/smb.conf".text = ''
  [global]
    client min protocol = SMB2
'';

  # --- Packages ---
  programs.nix-ld.enable = true;
  environment.systemPackages = with pkgs; [
    # Basics
    foot fastfetch discord neovim vim git curl tree vscodium nodejs claude-code
    pavucontrol (google-chrome.override { commandLineArgs = "--force-device-scale-factor=0.9"; }) papirus-icon-theme obsidian

    # VM ONLY: for ~/.config/hypr/vm-clipboard-sync.sh (host<->VM copy/paste)
    #xclip clipnotify

    # Desktop
    quickshell wofi hypridle hyprpaper mako brightnessctl grim slurp wl-clipboard
    nwg-displays bibata-cursors networkmanagerapplet

    # Dotfiles + cursor building (stow links dotfiles/; librsvg + xcursorgen for assets/cursor/make-cursor.sh)
    stow librsvg xcursorgen

    # Security
    nmap enum4linux-ng smbmap samba masscan whatweb nikto openssl               # recon/scanning
    burpsuite sqlmap gobuster ffuf feroxbuster nuclei # web
    hashcat john hydra seclists                      # passwords
    tcpdump bettercap aircrack-ng netcat-gnu         # network/wireless
    metasploit exploitdb ghidra radare2              # exploitation/reversing
    netexec                                          # AD/post-exploitation

    # Python
    (python3.withPackages (ps: with ps; [
      requests beautifulsoup4 scapy pycryptodome impacket pwntools
    ]))
    uv pipx
  ];
    
    programs.steam = {
      enable = true;
      remotePlay.openFirewall = true; # Optional: Steam Remote Play
      dedicatedServer.openFirewall = true; # Optional: Source Dedicated Server
      localNetworkGameTransfers.openFirewall = true; # Optional: LAN transfers
    };
  services.openssh.enable = true;

  system.stateVersion = "26.05";
}

