{pkgs, ...}: let
  touchpad-abs =
    pkgs.writers.writePython3Bin "touchpad-abs" {
      libraries = [pkgs.python3Packages.evdev];
      flakeIgnore = ["E501"];
    } ''
      import evdev
      from evdev import UInput, ecodes as e

      tp = next(d for d in map(evdev.InputDevice, evdev.list_devices())
                if "touchpad" in d.name.lower())

      ui = UInput({
          e.EV_KEY: [e.BTN_TOOL_PEN, e.BTN_TOUCH, e.BTN_STYLUS],
          e.EV_ABS: [(e.ABS_X, tp.absinfo(e.ABS_X)),
                     (e.ABS_Y, tp.absinfo(e.ABS_Y))],
      }, name="touchpad-abs")

      tp.grab()
      try:
          for ev in tp.read_loop():
              if ev.type == e.EV_ABS and ev.code in (e.ABS_X, e.ABS_Y):
                  ui.write(e.EV_ABS, ev.code, ev.value)
              elif ev.type == e.EV_KEY and ev.code == e.BTN_TOOL_FINGER:
                  ui.write(e.EV_KEY, e.BTN_TOOL_PEN, ev.value)
              elif ev.type == e.EV_KEY and ev.code == e.BTN_LEFT:
                  ui.write(e.EV_KEY, e.BTN_TOUCH, ev.value)
              elif ev.type == e.EV_SYN:
                  ui.syn()
      finally:
          tp.ungrab()
    '';
in {
  hardware.uinput.enable = true;
  users.users.teodor.extraGroups = ["input" "uinput"]; # or route through your main-user option

  environment.systemPackages = [touchpad-abs];

  # Has no wantedBy, so it only runs when you start it
  systemd.user.services.touchpad-abs = {
    description = "Touchpad as absolute pointer on focused monitor";
    serviceConfig = {
      ExecStart = "${touchpad-abs}/bin/touchpad-abs";
      Restart = "no";
    };
  };
}
