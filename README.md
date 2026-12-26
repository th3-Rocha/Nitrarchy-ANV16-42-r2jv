# Nitrarchy

**A NitroSense-style control panel for Omarchy, made for one Acer Nitro laptop.**

NitroSense is Acer's Windows app for power modes, fans and temperatures. It does not exist on Linux. Nitrarchy brings the parts that matter to [Omarchy](https://github.com/omacom/omarchy), as a native plugin of its shell. The laptop's NitroSense key opens it.

![Nitrarchy home screen in Performance mode](docs/images/home-performance.jpg)

**This is an unofficial fan project.** It is not made, endorsed or supported by Acer. It contains no Acer code, fonts or images. The N in the panel is our own drawing, shaped after the Nitro emblem, because the panel only makes sense on Acer's hardware. NitroSense, Nitro, Predator and that emblem belong to Acer, and the N will be removed if Acer asks.

## Is this for my laptop?

It was built and tested on exactly one machine:

| | |
|---|---|
| Model | **Acer Nitro V 16 AI, ANV16-42-R2JV** (part number `NH.QYWET.00D`) |
| Name the system reports | `Nitro ANV16-42` |
| Processor and graphics | AMD Ryzen 7 260 with Radeon 780M, NVIDIA GeForce RTX 5050 Laptop |
| BIOS | V1.08 |
| System | Omarchy 4.6.3, kernel `7.3.10-6-omarchy` |

See what yours reports:

```bash
cat /sys/class/dmi/id/product_name
```

**On another Acer that came with NitroSense or PredatorSense, there is a chance, but nobody has tried it.** The panel talks to the hardware through `acer_wmi`, a driver that is already part of Linux, so what counts is whether that driver understands your model:

| Your laptop | What to expect |
|---|---|
| `Nitro ANV16-42` | The tested model. Other versions of it (another GPU or BIOS) should behave the same, but were not tested. |
| `Nitro AN515-58`, `AN16-41`, `ANV15-51`<br>`Predator PH16-72`, `PHN16-72`, `PT14-51` | **Good chance** for modes, fan speeds and fan control. Omarchy's 7.3.10 kernel already knows these models. Don't install `nitrarchy-acer.conf` on them. |
| `Predator PHN16-71`, `PH16-71`, `PH18-71` | **Good chance** for modes and fan speeds. The driver leaves fan control off. |
| `Nitro AN16-51`, `ANV16-71`<br>`Predator PHN16-73` | Listed in newer kernel source (7.4 development), not in the 7.3.10 kernel checked here. **Good chance** once your kernel has them. |
| Any other recent Nitro or Predator with NitroSense | **Possible, unknown.** The ANV16-42 is not on the driver's list either, and works with an option turned on by hand. Yours may accept the same option, accept part of it, or refuse it. |
| `Predator PH315-53`, and older models in general | **Unlikely.** They use an older interface without these power modes. |
| Not an Acer | No. Only the temperatures and usage would show. |

"Good chance" comes from reading the driver's source, not from testing. The NitroSense key, the mode button and some sensors can differ even on a listed model.

### Adapting it with an AI

Don't run the installation below on a different model. Give your coding AI this repository and ask it to follow **[PORTING.md](PORTING.md)**. The guide has it check your laptop without changing anything, try each step in a way a restart undoes, and keep the result in a fork named after your model.

## What it does

| Eco | Quiet | Balanced | Performance | Turbo |
|:---:|:---:|:---:|:---:|:---:|
| ![Eco](docs/images/mode-eco.jpg) | ![Quiet](docs/images/mode-quiet.jpg) | ![Balanced](docs/images/mode-balanced.jpg) | ![Performance](docs/images/mode-performance.jpg) | ![Turbo](docs/images/mode-turbo.jpg) |

- **Power modes:** Quiet, Balanced, Performance and Turbo when plugged in; Eco and Balanced on battery. As in NitroSense, Turbo needs the charger and more than 40% of battery.
- **Charger:** unplugging switches to Eco, and plugging back in restores the last mode used there.
- **Fans:** Auto, Max, or a fixed speed from 10% to 100% for each fan. A fixed speed goes back to Auto above 90 °C, when the charger is unplugged, and after a restart.
- **Monitoring:** temperature, usage, clock and fan speed of the CPU and GPU, plus memory, network and battery. It does not wake a sleeping NVIDIA GPU.
- **Laptop keys:** the NitroSense key opens the panel. The mode button goes through the modes, or only turns Turbo on and off if you choose that.
- **Scenario profiles:** save a mode and fan setting under a name, and pick it again later.
- **Screen:** Bluelight Shield, with adjustable strength, and an option to run the laptop screen at 60 Hz on battery.
- **Checkup:** battery, storage and memory health, system information, and Quick Cleanup. The cleanup only knows caches that programs build again by themselves, and shows the list before deleting anything.
- **Battery:** hold the charge at 80% to make the battery last longer, and a guided calibration that tells you when to plug and unplug. Both need the extra command in step 2.
- **Sticky keys:** press shortcut keys one at a time instead of together.
- **Side panel:** checks for Omarchy updates and opens the updater, and keeps four app shortcuts.

| | |
|---|---|
| ![Mode selection](docs/images/scenario-modes.jpg) | ![Fan control](docs/images/scenario-fans.jpg) |
| ![Settings](docs/images/settings.jpg) | ![Checkup](docs/images/checkup.jpg) |
| ![Monitoring](docs/images/monitoring.jpg) | |

The screenshots use readings recorded on the ANV16-42. They were taken with the laptop idle in Performance; for the picture of each other mode, only the mode shown was changed (and, for Eco, the charger). In the Settings one, the 80% limit was set to on.

**Not working yet:** switching the GPU mode (Optimus or NVIDIA only), charging devices over USB while the laptop is off, and turning the keyboard light off after 30 seconds. The panel shows them, but can't change them. The last two need an extra driver that has never been tested and that Secure Boot blocks. It is in `integrations/extras-driver`; don't turn Secure Boot off just for it. If you also have Windows, change them in NitroSense there. The keyboard light setting made on Windows was seen to keep working in Omarchy; the USB one was not checked.

**Not tested:** a full battery calibration. Everything else listed above was used on the laptop.

## Installation (ANV16-42 only)

The panel needs Omarchy 4 with its Quickshell-based shell. Everyday use needs no root. Only step 2 uses `sudo`. Its main commands each copy one small text file into a system folder, and nothing else. Your user must be in the `wheel` group (`groups` shows it).

1. Get the code:

   ```bash
   git clone https://github.com/th3-Rocha/Nitrarchy-ANV16-42-r2jv.git
   cd Nitrarchy-ANV16-42-r2jv
   ```

2. Let the kernel driver handle this model, and let your user change modes, change fans and read the special keys:

   ```bash
   sudo install -m 644 integrations/power/nitrarchy-acer.conf /etc/modprobe.d/
   sudo install -m 644 integrations/power/61-nitrarchy-power.rules /etc/udev/rules.d/
   sudo install -m 644 integrations/power/61-nitrarchy-fans.rules /etc/udev/rules.d/
   sudo install -m 644 integrations/keys/60-nitrarchy-keys.rules /etc/udev/rules.d/
   ```

   What each one is for, in the same order. Open the files before copying them: they are a few lines each, with comments.

   | File | What it changes | Without it |
   |---|---|---|
   | `nitrarchy-acer.conf` | Tells Linux's own Acer driver to turn on power modes, fan speeds and fan control for this model. | No Quiet, Performance or real Turbo, no fan speeds, no fan control. |
   | `61-nitrarchy-power.rules` | Lets users in `wheel` change the power mode without a password. | Quiet and Performance are missing from the panel. |
   | `61-nitrarchy-fans.rules` | Lets users in `wheel` change the fan speeds without a password. | The panel shows the fans but can't change them. |
   | `60-nitrarchy-keys.rules` | Lets the logged-in user read Acer's special-keys device. It is not the typing keyboard. | The NitroSense key and the mode button do nothing. |

   To undo just one of them, delete that file and restart. For example:

   ```bash
   sudo rm /etc/udev/rules.d/61-nitrarchy-fans.rules
   ```

   **Optional: the 80% charge limit.** The first command copies one more text file, which tells Linux's own Acer battery driver to offer the limit on this model. The next two load that driver again and the last one restarts the system's battery service, so that Omarchy sees the limit without a reboot:

   ```bash
   sudo install -m 644 integrations/power/nitrarchy-battery.conf /etc/modprobe.d/
   sudo modprobe -r acer_wmi_battery
   sudo modprobe acer_wmi_battery
   sudo systemctl restart upower
   ```

   The limit starts off. **Turn it on once** in Personal Settings, under Battery & Charge, or with `omarchy battery limit on`. On this laptop, charging stopped at 80% with it on and continued with it off. Whether it stays on after a restart was not checked yet, so look at it again after your first one.

   The kernel log will say `Setting dangerous option force - tainting kernel`. That is expected: the file tells the driver to skip its list of known models, and the kernel makes a note of it.

   To undo it, **turn the limit off first**, because the laptop itself may remember it, and then delete the file and restart:

   ```bash
   omarchy battery limit off
   sudo rm /etc/modprobe.d/nitrarchy-battery.conf
   ```

   Both drivers come with the kernel and are signed, so these commands work with Secure Boot on.

3. Install the panel, its icon on the bar and the key service:

   ```bash
   scripts/install-panel.sh
   omarchy plugin enable rocha.nitrarchy
   scripts/install-keys.sh
   ```

   | Command | What it does |
   |---|---|
   | `scripts/install-panel.sh` | Copies the panel to `~/.config/omarchy/plugins/rocha.nitrarchy`. |
   | `omarchy plugin enable` | Turns the panel on and puts its icon on the bar. |
   | `scripts/install-keys.sh` | Installs and starts a small service, under your user, that listens to the two special keys. |

4. Restart the laptop, so that the driver and the permissions from step 2 take effect.

The key service also handles the charger, the 60 Hz option and the 90 °C fan guard, so install it if you use fixed fan speeds.

### Removing it

If you use the 80% limit, undo it first, as shown in step 2. Then, in order: stop the key service, delete its files, remove the panel, and delete the four system files.

```bash
systemctl --user disable --now nitrarchy-keys.service
rm ~/.config/systemd/user/nitrarchy-keys.service ~/.local/share/nitrarchy/nitro-keys.py
omarchy plugin remove rocha.nitrarchy
sudo rm /etc/modprobe.d/nitrarchy-acer.conf /etc/udev/rules.d/61-nitrarchy-power.rules /etc/udev/rules.d/61-nitrarchy-fans.rules /etc/udev/rules.d/60-nitrarchy-keys.rules
```

Then restart. The laptop goes back to the driver's normal behavior. Your panel settings stay in `~/.config/nitrarchy` and `~/.local/state/nitrarchy`; delete those folders too if you don't want them.

## How it works

| Part | Where |
|---|---|
| Panel (QML) | `integrations/omarchy-plugin/` |
| Readings, modes and fans (Python) | `nitro-status.py`, `nitro-mode.py` and `nitro-fan.py` in the same folder |
| Screen options, checkup, cleanup and updates (Python) | `nitro-tools.py` in the same folder |
| NitroSense key, mode button, charger, fan guard | `integrations/keys/` |
| Driver options and permissions | `integrations/power/` |
| Optional: Omarchy battery menu without Turbo on battery | `integrations/omarchy-power/` |
| Optional: bar icon that keeps a single monitor on | `integrations/omarchy-focus/` |

It uses only the `acer_wmi` driver shipped and signed with the kernel, so there is no extra module to build and Secure Boot can stay on. It never writes to the BIOS, the UEFI variables or the embedded controller directly.

What was measured on this laptop is in [docs/hardware-map.md](docs/hardware-map.md), and the original plan is in [docs/plano.md](docs/plano.md). Both are in Portuguese.

## License

Nitrarchy is under the [MIT license](LICENSE), Copyright (c) 2026 Rocha (th3-Rocha). You can use, change and share it, as long as you keep that notice.

These parts keep their own license:

| Part | License |
|---|---|
| The extra driver, `integrations/extras-driver/`, based on [Linuwu-Sense](https://github.com/0x7375646F/Linuwu-Sense) | [GPL-2.0-or-later](integrations/extras-driver/LICENSE) |
| The panel's font, [Saira](https://github.com/Omnibus-Type/Saira) | [SIL Open Font License](integrations/omarchy-plugin/font-LICENSE.txt) |
| The change to Omarchy's battery menu, `integrations/omarchy-power/` | [MIT, David Heinemeier Hansson](integrations/omarchy-power/LICENSE) |
| Parts of the fire effect: [Fire effect](https://godotshaders.com/shader/fire-effect/) by Tsar333 and simplex noise by Inigo Quilez | [MIT, theirs](integrations/omarchy-plugin/fire-LICENSE.txt) |
| Ideas in the fire and snow effects: "Balatro Fire Shader" by xxidbr9 and "Multilayer Snowfall Shader" | CC0 |

The N follows Acer's Nitro emblem. The MIT license covers our drawing and code, but gives no right to Acer's names, emblem or trademarks.
