{ config, pkgs, ... }:
{
  imports = [ ./hardware-configuration.nix ];

  # ───────────── Boot ─────────────
  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;

  # ───────────── Networking ─────────────
  networking.hostName = "nixos";
  networking.networkmanager.enable = true;

  # ───────────── Locale & Time ─────────────
  time.timeZone = "Asia/Kolkata";
  i18n.defaultLocale = "en_US.UTF-8";

  # ───────────── Users ─────────────
  users.users.aditya = {
    isNormalUser = true;
    extraGroups = [ "wheel" "networkmanager" ];
    initialPassword = "changeme";
  };

  # ───────────── Packages ─────────────
  nixpkgs.config.allowUnfree = true;
  environment.systemPackages = with pkgs; [
    git
    vim
    curl
    kitty
    quickshell
    nautilus
    firefox
    hyprpolkitagent
    brightnessctl
  ];

  # ───────────── Fonts ─────────────
  fonts.packages = with pkgs; [
    noto-fonts
    noto-fonts-color-emoji
    nerd-fonts.jetbrains-mono
  ];

  # ───────────── Graphics (NVIDIA) ─────────────
  hardware.graphics.enable = true;
  services.xserver.videoDrivers = [ "nvidia" ];
  hardware.nvidia = {
    open = true;
    modesetting.enable = true;
  };

  # ───────────── Audio ─────────────
  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    pulse.enable = true;
  };

  # ───────────── Power ─────────────
  services.tlp.enable = true;
  services.upower.enable = true;
  services.thermald.enable = true;

  # ───────────── Memory ─────────────
  zramSwap.enable = true;

  # ───────────── Hardware ─────────────
  hardware.bluetooth.enable = true;

  # ───────────── Services ─────────────
  services.fstrim.enable = true;   # SSD only
  services.fwupd.enable = true;
  services.udisks2.enable = true;
  services.gvfs.enable = true;
  services.flatpak.enable = true;

  # ───────────── Desktop ─────────────
  services.displayManager.ly.enable = true;
  programs.hyprland.enable = true;
  xdg.portal.extraPortals = [ pkgs.xdg-desktop-portal-gtk ];
  environment.sessionVariables.NIXOS_OZONE_WL = "1";

  # ───────────── System ─────────────
  system.stateVersion = "26.11";
}