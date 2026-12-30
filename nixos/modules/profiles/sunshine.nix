{...}: {
  services.sunshine = {
    enable = true;
    autoStart = true;
    # capture straight from the compositor; the portal probe pops up a
    # "select what to share" window on every login
    settings.capture = "wlr";
  };
}
