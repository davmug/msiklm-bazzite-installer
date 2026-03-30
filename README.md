# msiklm-bazzite-installer

A simple installer to control MSI keyboard RGB lighting on **Bazzite** and other immutable Linux distributions, using [MSIKLM](https://github.com/Gibtnix/MSIKLM) inside a [Distrobox](https://distrobox.it/) container.

Designed for consumer users: edit one config file, run one script, done. The installer files can be deleted afterwards.

---

## How it works

Immutable distributions like Bazzite do not allow installing packages directly on the host system. This installer:

1. Creates a [Fedora](https://fedoraproject.org/) container named **MSIklm** via Distrobox
2. Compiles and installs MSIKLM inside the container
3. Generates a toggle script in your home directory
4. Registers the app in the KDE application menu (System / Utility)

After installation, a single click on **MSI Keyboard Toggle** turns the keyboard lighting on or off using your configured colors and effect.

---

## Requirements

- [Bazzite](https://bazzite.gg/) or any immutable Linux distribution (Fedora Silverblue, Kinoite, Universal Blue images, etc.)
- [Distrobox](https://distrobox.it/) (pre-installed on Bazzite)
- [Podman](https://podman.io/) or [Docker](https://www.docker.com/) (pre-installed on Bazzite)
- KDE Plasma desktop environment
- A compatible MSI laptop keyboard

---

## Supported hardware

MSIKLM supports MSI laptops with SteelSeries keyboard lighting. Compatibility depends on your specific laptop model.
Refer to the [MSIKLM compatibility list](https://github.com/Gibtnix/MSIKLM#tested-devices) for tested devices.

---

## Installation

### 1. Download the installer

Download or clone this repository into any folder:

```bash
git clone https://github.com/davmug/msiklm-bazzite-installer.git
cd msiklm-bazzite-installer
```

Or download the ZIP from GitHub and extract it.

### 2. Configure your colors and effects

Open `config.env` with any text editor and set your preferences:

```bash
# Container name (default: MSIklm)
CONTAINER_NAME=MSIklm

# Fedora version used in the container
FEDORA_VERSION=latest

# Folder where the toggle script is installed
SCRIPT_DIR=$HOME/scripts

# Colors per keyboard zone: left / middle / right
# Available: red orange yellow green sky blue purple white off
# Custom RGB:  [R;G;B]   e.g. [255;0;128]
# Custom hex:  0xRRGGBB  e.g. 0xFF0080
ZONE_LEFT=red
ZONE_MIDDLE=red
ZONE_RIGHT=red

# Brightness: off low medium high
BRIGHTNESS=high

# Effect: normal gaming breathe demo wave
EFFECT=normal
```

### 3. Run the installer

```bash
bash install-msiklm.sh
```

The script will:
- Ask for your keyboard color and effect preferences interactively
- Create a udev rule to allow access to the keyboard HID device — **your system password will be required once** for this step
- Create the Distrobox container (skipped if it already exists)
- Install all dependencies and compile MSIKLM inside the container
- Generate the toggle script at `$SCRIPT_DIR/toggle_msiklm.sh`
- Register **MSI Keyboard Toggle** in the KDE application menu

### 4. Add to the taskbar (optional)

1. Open the KDE application menu
2. Search for **MSI Keyboard Toggle**
3. Right-click the icon → **Add to taskbar** or **Add to favorites**

### 5. Clean up (optional)

Once installation is complete, the installer folder can be safely deleted:

```bash
rm -rf /path/to/msiklm-bazzite-installer
```

---

## Updating your configuration

If you want to change colors, brightness, or effect after installation:

1. Edit `config.env`
2. Run `bash install-msiklm.sh` again

The script is idempotent: it skips steps that are already done (container creation, MSIKLM compilation) and only regenerates the toggle script and `.desktop` file.

---

## File structure

```
msiklm-bazzite-installer/
├── install-msiklm.sh          # Main installer script
├── uninstall-msiklm.sh        # Uninstaller script
├── config.env                 # User configuration
├── container/
│   └── init.sh                # Runs inside the container during setup
└── templates/
    ├── toggle_msiklm.sh.tpl   # Toggle script template
    └── msi-keyboard.desktop.tpl  # KDE .desktop entry template
```

### Generated files (outside installer folder)

| File | Location | Purpose |
|------|----------|---------|
| `toggle_msiklm.sh` | `$SCRIPT_DIR` (default: `~/scripts/`) | On/off toggle script |
| `msi-keyboard.desktop` | `~/.local/share/applications/` | KDE app menu entry |

---

## Toggle script behavior

The toggle script keeps track of the keyboard state using a temporary file at `/tmp/msiklm_state`.

- **First click** — turns the keyboard on with your configured zones, brightness, and effect
- **Second click** — turns the keyboard off
- The state is reset on reboot (by design — keyboard starts off)

---

## Uninstallation

### Automated (recommended)

If you still have the installer folder, run:

```bash
bash uninstall-msiklm.sh
```

The script will ask for confirmation before proceeding, then remove:
- The udev rule `/etc/udev/rules.d/99-msi-keyboard.rules` — **your system password will be required** for this step
- The Distrobox container **MSIklm** and all compiled software inside it
- The toggle script (`$SCRIPT_DIR/toggle_msiklm.sh`)
- The KDE application menu entry
- The temporary state file (`/tmp/msiklm_state`)

At the end it will print the command to delete the installer folder itself.

---

### Manual removal

If you no longer have the installer folder, remove each component individually.

**1. Remove the udev rule**

```bash
sudo rm -f /etc/udev/rules.d/99-msi-keyboard.rules
sudo udevadm control --reload-rules
```

**2. Remove the Distrobox container**

```bash
distrobox rm MSIklm --force
```

**3. Remove the toggle script**

```bash
rm -f ~/scripts/toggle_msiklm.sh
```

If you changed `SCRIPT_DIR` in `config.env`, replace `~/scripts` with the path you configured.

**4. Remove the KDE application menu entry**

```bash
rm -f ~/.local/share/applications/msi-keyboard.desktop
```

**5. Remove the temporary state file**

```bash
rm -f /tmp/msiklm_state
```

**6. Refresh the KDE application menu**

```bash
kbuildsycoca6 --noincremental
```

Or simply log out and log back in.

---

## MSIKLM command reference

| Parameter | Values |
|-----------|--------|
| Colors | `red` `orange` `yellow` `green` `sky` `blue` `purple` `white` `off` |
| Custom RGB | `[R;G;B]` e.g. `[255;0;128]` |
| Custom hex | `0xRRGGBB` e.g. `0xFF0080` |
| Brightness | `off` `low` `medium` `high` |
| Effects | `normal` `gaming` `breathe` `demo` `wave` |
| Zones | `left,middle,right` (comma-separated, no spaces) |

Full syntax:

```bash
msiklm <left>,<middle>,<right> <brightness> <effect>

# Examples:
msiklm red,green,blue high breathe
msiklm white high normal
msiklm off
```

---

## Troubleshooting

**The app does not appear in the KDE menu**
Log out and log back in, or run:
```bash
kbuildsycoca6 --noincremental
```

**`distrobox` command not found**
On non-Bazzite systems, install Distrobox first:
[https://distrobox.it/#installation](https://distrobox.it/#installation)

**The keyboard is not detected**
Verify your laptop model is supported by MSIKLM.
Inside the container you can run:
```bash
distrobox enter MSIklm -- sudo msiklm list
```

**Permission error when running `msiklm`**
MSIKLM requires `sudo` to access HID devices. If the toggle does not work when launched from the `.desktop` file, re-run `install-msiklm.sh` — a future release will include automatic sudoers configuration.

---

## Security notes

### udev rule and HID device access

The installer creates the following udev rule on the host:

```
KERNEL=="hidraw*", SUBSYSTEM=="hidraw", MODE="0666"
```

This grants read/write access to **all** HID raw devices (keyboard, mouse, gamepad, etc.) to any local user and process. This is required because rootless Podman containers — used by Distrobox on Bazzite — cannot access host hardware devices even with `sudo` inside the container. The "root" inside a rootless container maps to the host user, not real system root.

**This is a known, accepted trade-off** on single-user gaming systems like Bazzite. If you share your system with multiple users or require stricter isolation, you can manually replace the rule with a more restrictive one that limits access to the `input` group:

```bash
echo 'KERNEL=="hidraw*", SUBSYSTEM=="hidraw", MODE="0660", GROUP="input"' \
  | sudo tee /etc/udev/rules.d/99-msi-keyboard.rules
sudo usermod -aG input $USER
sudo udevadm control --reload-rules
sudo udevadm trigger --subsystem-match=hidraw
```

You will need to log out and back in for the group change to take effect.

### Sudo inside the container

During installation, passwordless `sudo` is configured inside the Distrobox container for the build process. This configuration is confined entirely within the container and has no effect on the host system.

---

## References

- [MSIKLM — MSI Keyboard LED Manager](https://github.com/Gibtnix/MSIKLM) by Gibtnix
- [Distrobox](https://github.com/89luca89/distrobox) by 89luca89
- [Bazzite](https://bazzite.gg/) — Universal Blue / Fedora Atomic gaming distribution
- [Fedora Atomic Desktops](https://fedoraproject.org/atomic-desktops/)
- [freedesktop.org Desktop Entry Specification](https://specifications.freedesktop.org/desktop-entry-spec/latest/)
- [KDE Application Menu Categories](https://specifications.freedesktop.org/menu-spec/latest/apa.html)

---

## License

This installer is released under the [MIT License](LICENSE).
MSIKLM is licensed under its own terms — see the [MSIKLM repository](https://github.com/Gibtnix/MSIKLM) for details.
