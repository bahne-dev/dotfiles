"""Glue for a writable add-ons folder that also holds Nix add-ons (../default.nix).

- installs the AnkiWeb add-ons listed in $ANKI_WEB_ADDONS if they're missing
- stops Anki from writing settings into the read-only Nix add-ons
"""

import os

from aqt import gui_hooks, mw
from aqt.addons import InstallOk, download_addons
from aqt.qt import QTimer
from aqt.utils import showInfo, tooltip

mgr = mw.addonManager
_write_meta = mgr.writeAddonMeta


def write_meta(module: str, meta: dict) -> None:
    if os.path.islink(mgr.addonsFolder(module)):
        tooltip(f"{module} is managed by Nix, change it in packages/anki")
        return
    _write_meta(module, meta)


mgr.writeAddonMeta = write_meta


def on_done(log: list) -> None:
    ok = [r.name for _, r in log if isinstance(r, InstallOk)]
    failed = [str(i) for i, r in log if not isinstance(r, InstallOk)]
    if ok:
        showInfo(f"Installed {', '.join(ok)}. Restart Anki to use it.")
    if failed:
        tooltip(f"Couldn't install add-on {', '.join(failed)}, retrying next start")


def install_missing() -> None:
    wanted = os.environ.get("ANKI_WEB_ADDONS", "").split()
    missing = [int(i) for i in wanted if not os.path.isdir(mgr.addonsFolder(i))]
    if missing:
        download_addons(mw, mgr, missing, on_done)


# a few seconds late, so it doesn't fight the startup sync for the progress window
gui_hooks.main_window_did_init.append(lambda: QTimer.singleShot(5000, install_missing))
