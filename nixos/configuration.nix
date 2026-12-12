{ config, lib, pkgs, ... }:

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
  time.timeZone = "America/Detroit";

  nix.settings.experimental-features = [ "nix-command" "flakes" ];
  nixpkgs.config.allowUnfree = true;
  nixpkgs.config.allowUnsupportedSystem = true;

  # --- Hardware ---
  #hardware.graphics = {
  #  enable = true;
  #  extraPackages = with pkgs; [ intel-compute-runtime ];
  #};
  hardware.bluetooth = {
    enable = true;
    powerOnBoot = true;
  };
  services.blueman.enable = true;
  services.upower.enable = true;

  # Lid: sleep on battery, stay awake on AC or docked
  #services.logind.settings.Login = {
  #  HandleLidSwitch = "suspend";
  #  HandleLidSwitchExternalPower = "ignore";
  #  HandleLidSwitchDocked = "ignore";
  #};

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

  services.greetd = {
    enable = true;
    settings.default_session.command = "${pkgs.tuigreet}/bin/tuigreet --time --issue --greet-align center --theme 'border=yellow;text=white;prompt=lightmagenta;time=cyan;action=yellow;button=yellow;container=black;input=white' --cmd start-hyprland";
  };
  environment.etc.issue.source = lib.mkForce ./goose-art.txt;

  fonts.packages = with pkgs; [ nerd-fonts.jetbrains-mono ];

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

  # --- Packages ---
  programs.nix-ld.enable = true;
  environment.systemPackages = with pkgs; [
    # Basics
    foot discord fastfetch neovim vim git curl tree kitty vscodium firefox nodejs claude-code
    kdePackages.dolphin pavucontrol google-chrome

    # Desktop
    quickshell wofi hypridle hyprpaper mako brightnessctl grim slurp wl-clipboard
    nwg-displays bibata-cursors networkmanagerapplet

    # Security
    nmap masscan whatweb nikto                       # recon/scanning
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

  services.openssh.enable = true;

  system.stateVersion = "26.05";
}

