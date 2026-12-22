# Claude Remote Control as a user service

`claude-remote-control.service` runs `claude remote-control --name workspace --spawn same-dir`
in the workspace folder as a systemd user unit, so the session is served without a terminal open.
It restarts on failure (`Restart=always`, `RestartSec=10`, `StartLimitIntervalSec=0`).

## Install and disable (no sudo)

    make claude-remote-control-install   # checks ~/.local/bin/claude, backs up a differing unit, installs, daemon-reload, enable --now
    make claude-remote-control-disable   # disable --now; keeps the unit file so re-enable is one command

`install` does not restart a running service. A differing unit already in `~/.config/systemd/user/`
is copied to `~/.local/state/claude-remote-control/` with a timestamp before it is replaced.

## Check

    systemctl --user status claude-remote-control.service
    journalctl --user -u claude-remote-control.service -n 50 --no-pager

## Boot without login (linger)

A user service only runs while the user manager is up. Without linger it starts at login, not at boot.
The install target does not set linger. The owner runs this once by hand:

    sudo loginctl enable-linger "$USER"

Check the current value with `loginctl show-user "$USER" -p Linger`.

## WSL (human-run, not tested on the workstation)

The workstation runs a native Linux kernel, so these steps are documented but not exercised there.

1. Enable systemd in the distro: `/etc/wsl.conf` with `[boot]` and `systemd=true`, then `wsl --shutdown` from Windows.
2. Enable linger for the distro user (command above).
3. Make Windows start the distro at boot, for example a Task Scheduler task at startup that runs
   `wsl -d <distro-name> --exec true`, with `<distro-name>` replaced by the local distro name.
   Lingering then keeps the user manager, and this unit, running after that start.

## Still to verify by a human

- Reboot and suspend/resume: the service comes back, and the session reappears in claude.ai/code or the app.
- Remote connection from another device.
- Restart after a real failure (kill the process and confirm it returns after about 10 seconds).
  This is verified only by the unit configuration until it is run live.
- Sustained-active check: the session stays active over time. This cannot be proven while a terminal
  session already serves the same folder, because the service then exits as already-served.
