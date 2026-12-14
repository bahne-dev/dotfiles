{pkgs, ...}: {
  environment.systemPackages = with pkgs; [
    grimblast # screenshots
    wl-clipboard
    rofi
    libnotify
    mako # notification daemon (config/mako/config)
    fastfetch
    ironbar
    swww
    bibata-cursors
    playerctl # media keys (hyprland binds)
    brightnessctl # brightness keys (laptop)
  ];
}
