# Learning routine: lr CLI (scripts/sh/lr) + Friday / four-week review reminders.
{pkgs, ...}: let
  notify = "${pkgs.libnotify}/bin/notify-send -a lr";
in {
  environment.systemPackages = [
    (pkgs.writeShellScriptBin "lr" (builtins.readFile ../../../scripts/sh/lr))
    pkgs.libnotify
    pkgs.wl-clipboard
  ];

  # Friday reread, 10 minutes
  systemd.user.services.lr-friday.script = "${notify} 'Friday review' 'Reread this week in learning-log.md (10 min): lr week'";
  systemd.user.timers.lr-friday = {
    wantedBy = ["timers.target"];
    timerConfig = {
      OnCalendar = "Fri 15:00";
      Persistent = true;
    };
  };

  # Four-week review, one-shot
  systemd.user.services.lr-review.script = "${notify} -u critical 'Four-week review' 'List the fundamentals that kept coming up in the log. That is next month''s study plan.'";
  systemd.user.timers.lr-review = {
    wantedBy = ["timers.target"];
    timerConfig = {
      OnCalendar = "2027-01-11 10:00";
      Persistent = true;
    };
  };
}
