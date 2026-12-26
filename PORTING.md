# Porting Nitrarchy to another Acer laptop

This guide is for a coding AI working on the owner's laptop, and for the owner following along. Nitrarchy was tested only on the **Acer Nitro ANV16-42-R2JV**. Everything else here is a starting point to verify, not a promise.

**Owner:** open your AI in a clone of this repository, on the laptop itself, and say: *"Read PORTING.md and adapt Nitrarchy to my laptop."* You will need to watch the mode light, listen to the fans, press a few keys, and approve each `sudo` command.

## Rules for the AI

1. **Check before changing.** Finish step 1, which only reads, before running anything else.
2. **Ask the owner before every `sudo` command**, and say what it does and how to undo it.
3. **Try first, keep later.** Load driver options by hand, so a restart undoes them. Write to `/etc` only after every test has passed.
4. **Never copy `force_caps=0x1c26`.** It is a list of features for the ANV16-42. Work out this laptop's own value in step 4.
5. **Read back every write.** The driver offers five modes whatever the firmware supports, so a mode in the list proves nothing.
6. **Stay with `acer_wmi`.** No `ec_sys`, `acpi_call`, `ec_raw_mode`, direct embedded controller writes, or changes to the BIOS or UEFI variables. If `acer_wmi` can't do something, leave that feature out.
7. **Don't guess.** Write down what was measured, and mark the rest as unknown.

What can go wrong: a wrong option can make the driver fail to load, take away its Wi-Fi or Bluetooth switches, or leave the fans at a bad speed. Test on the charger, with work saved and nothing heavy running.

**The way back**, at any point in steps 3 to 5 (in step 5, turn the limit off first): restart the laptop. If something was already saved in `/etc`:

```bash
sudo rm -f /etc/modprobe.d/nitrarchy-acer.conf /etc/modprobe.d/nitrarchy-battery.conf
```

Then restart. If the laptop does not start normally, add `modprobe.blacklist=acer_wmi` to the kernel line in the boot menu for one start, and remove the file.

## 1. Look, without changing anything

```bash
cat /sys/class/dmi/id/{sys_vendor,product_name,board_name,bios_version}; uname -r
lscpu | grep 'Model name'; lspci -nn | grep -iE 'vga|3d|display'
modinfo -F parm acer_wmi; grep . /sys/module/acer_wmi/parameters/*
ls /sys/bus/wmi/devices
grep . /sys/class/platform-profile/*/{name,choices} /sys/firmware/acpi/platform_profile*
grep . /sys/class/hwmon/hwmon*/name
rfkill -n -o TYPE,DEVICE
ls /sys/class/backlight /sys/class/power_supply
grep -H HID_ID /sys/class/hidraw/hidraw*/device/uevent
ls /etc/modprobe.d; lsmod | grep -iE 'acer|linuwu'
```

Save the output. Stop here if the vendor is not Acer. If `linuwu_sense` or another Acer fan tool is loaded, tell the owner: two programs must not control the same hardware.

Then see which models the running kernel knows:

```bash
zstdcat "$(modinfo -n acer_wmi)" | strings | grep -E '^(Nitro|Predator|Aspire) ' | sort -u
```

(Use `xzcat` or `cat` if the file does not end in `.zst`.)

## 2. Find your case

Read `acer_quirks` and `set_quirks` in the driver source, [`drivers/platform/x86/acer-wmi.c`](https://git.kernel.org/pub/scm/linux/kernel/git/torvalds/linux.git/tree/drivers/platform/x86/acer-wmi.c), for the kernel version in use. Distributions add models of their own: Omarchy's 7.3.10 kernel lists `Nitro AN16-41` and `Nitro ANV15-51`, which plain 7.3.10 does not. When the source and the module disagree, trust the module.

| Case | What to do |
|---|---|
| **A. The model is in the list** | The driver sets itself up. **Do not use `predator_v4=1`**: it replaces the model's own settings with a generic one and can take features away. Skip the option in step 3 and go straight to "Test the modes" there. |
| **B. In newer kernel source, but not in this kernel** | Prefer waiting for that kernel. Otherwise treat it as case C, with the newer entry as a guide to what the laptop supports. |
| **C. Not listed anywhere** | This was the ANV16-42's case. Go to step 3. |

Models with modes, fan speeds and fan control in Omarchy's 7.3.10 kernel or its source: `AN515-58`, `AN16-41`, `ANV15-51`, `PH16-72`, `PHN16-72`, `PT14-51`. With modes and fan speeds only: `PHN16-71`, `PH16-71`, `PH18-71`. `PH315-53` has only an older turbo switch, which this panel does not use. The settings of `AN16-41` and `ANV15-51` were read from newer source, so confirm them on the laptop.

## 3. Try the driver option (cases B and C)

This lasts until the next restart. Wi-Fi or Bluetooth may drop for a moment.

```bash
sudo modprobe -r acer_wmi && sudo modprobe acer_wmi predator_v4=1
journalctl -k -b | grep -i acer
grep . /sys/class/platform-profile/*/{name,choices}
for h in /sys/class/hwmon/hwmon*; do [ "$(cat $h/name)" = acer ] && grep . $h/{fan,temp,pwm}*; done
```

- **A profile named `acer-wmi` with five choices:** go on and test the modes.
- **A chip named `acer` with `fan1_input` and `fan2_input`:** fan speeds work. 0 RPM can be real on a cool, idle laptop, so check again under load.
- **Errors, or neither of them:** the firmware does not speak this interface. Restart. The panel can still show temperatures and usage, but leave out modes and fans.

### Test the modes

On the charger with more than 40% of battery, write one mode at a time to the `acer-wmi` profile, read it back, and ask the owner what the mode light and the fans did:

```bash
p=$(grep -l acer-wmi /sys/class/platform-profile/*/name | xargs dirname)
echo quiet | sudo tee $p/profile; sleep 2; cat $p/profile
```

| Kernel name | Acer mode | Light on the ANV16-42 |
|---|---|---|
| `low-power` | Eco | green |
| `quiet` | Quiet | white |
| `balanced` | Balanced | orange |
| `balanced-performance` | Performance | red |
| `performance` | **Turbo** | pink |

Go in the order `balanced`, `quiet`, `low-power`, `balanced-performance`, `performance`, and finish on `balanced`. An error, or a different value when read back, means that mode is not available: remove it from the panel. Test Eco and Balanced again on battery.

Reloading the driver can leave `power-profiles-daemon` out of step until the next restart. Don't read a mismatch in Omarchy's own menu at this point as a failure.

## 4. Try fan control

If `pwm1_enable` and `pwm2_enable` already exist, skip to the test. If they don't, `force_caps` can turn them on. **It replaces the driver's whole feature list**, so it must repeat everything the laptop already uses. Add up, with the option from step 3 loaded (or the driver as it is, in case A):

| Add | If |
|---|---|
| `0x2` | `rfkill` lists `acer-wireless` |
| `0x4` | `rfkill` lists `acer-bluetooth` |
| `0x8` | `/sys/class/backlight/acer-wmi` exists |
| `0x10` | `rfkill` lists `acer-threeg` |
| `0x20` | `/sys/bus/wmi/devices` has a name starting with `61EF69EA-865C-4BC3-A502-A0DEBA0CB531` |
| `0x400` | the `acer-wmi` profile works |
| `0x800` | the `acer` chip shows fan speeds |
| `0x1000` | always: this is fan control |

On the ANV16-42 that is `0x2 + 0x4 + 0x20 + 0x400 + 0x800 + 0x1000 = 0x1c26`. Check these bits against the `ACER_CAP_` list in the source for your kernel. If the model's entry has `turbo`, a mail light or a keyboard dock, stop and leave fan control out: this table does not cover them.

```bash
sudo modprobe -r acer_wmi && sudo modprobe acer_wmi predator_v4=1 force_caps=0xYOUR_VALUE
```

In case A, leave `predator_v4=1` out. Confirm that everything from step 3 still works, then test. In `pwmN_enable`, `0` is full speed, `1` is a fixed speed and `2` is automatic. `pwmN` goes from 0 to 255.

```bash
h=$(grep -lx acer /sys/class/hwmon/hwmon*/name | xargs dirname)
echo 0 | sudo tee $h/pwm1_enable; sleep 8; grep . $h/fan*_input
echo 2 | sudo tee $h/pwm1_enable; sleep 8; grep . $h/fan*_input
```

- Repeat with `pwm2`, and note which one is the CPU fan. On the ANV16-42, 1 is the CPU and 2 is the GPU.
- Then try a fixed speed at 50% (`1` in `pwm1_enable`, `128` in `pwm1`), and lower it in small steps while watching the temperature. Find the lowest speed at which the fan still turns.
- **Always end with `2` in both files.** If automatic does not come back, restart and leave fan control out.

## 5. Try the 80% charge limit

This uses another driver, `acer_wmi_battery`, with its own list of models. See if the limit is already there:

```bash
cat /sys/class/power_supply/BAT*/charge_types
zstdcat "$(modinfo -n acer_wmi_battery)" | strings | grep -E '^(Nitro|Predator|Aspire|Swift) ' | sort -u
```

- **`charge_types` shows `Standard` and `Long Life`:** it already works. Leave `nitrarchy-battery.conf` out. Omarchy's 7.3.10 kernel lists `Nitro AN515-57`, `AN515-58`, `AN517-54`, `ANV15-51` and `Predator PHN16-71`.
- **The file is missing, but `/sys/bus/wmi/devices` has a name starting with `79772EC5-04B1-4BFD-843C-61E7F77B6CC9`:** try the option until the next restart, with the owner's approval. The kernel log will say `Setting dangerous option force - tainting kernel`. That is expected, because this skips the driver's model check.

  ```bash
  sudo modprobe -r acer_wmi_battery && sudo modprobe acer_wmi_battery force=1
  sudo systemctl restart upower
  cat /sys/class/power_supply/BAT*/charge_types
  omarchy battery limit status
  ```

- **That name is missing, or reading gives an error:** leave the limit and the calibration out.

A limit in the list proves nothing yet. Turn it on with `omarchy battery limit on`, read it back, and check with the owner that charging really stops near 80%. Then turn it off and check that charging goes on. Look at it again after a restart. On the ANV16-42 it started off, stopped at 80% when on, and charged again when off; the restart was not checked. **Always turn it off before removing the option**: the firmware may keep the limit with no driver to undo it.

The calibration needs a working limit. It is one guided cycle, up to 100%, down to 10% and up again, and does not use Acer's own calibration mode. A full cycle was not tested on any laptop yet.

**USB charging while off and the keyboard light timeout** need `integrations/extras-driver`, which was never loaded on any laptop. Its values come from other models. Secure Boot blocks it. Leave it out, and never suggest turning Secure Boot off for it. If the laptop also has Windows, the owner can change both in NitroSense there. On the ANV16-42 the keyboard light setting kept working in Omarchy; the USB one was not checked.

## 6. Adjust the code

| What | Where | ANV16-42 | On another laptop |
|---|---|---|---|
| Driver options | `integrations/power/nitrarchy-acer.conf` | `predator_v4=1 force_caps=0x1c26` | What passed in steps 3 and 4. In case A, usually no file at all. |
| Battery option | `integrations/power/nitrarchy-battery.conf` | `force=1` | Only if step 5 needed it. |
| CPU temperature | `nitro-status.py` and `hottest()` in `nitro-fan.py` | `k10temp` (AMD) | `coretemp` on Intel. **Change both:** the second one protects the laptop from overheating. |
| Slowest fixed speed | `SLOWEST` in `nitro-fan.py`, and the slider in `FanSlider.qml` | 10%, about 2700 RPM | The lowest speed that worked in step 4. |
| Fan guard | `TOO_HOT` in `nitro-fan.py` | 90 °C | Keep it, or lower it. |
| Fan order | `FANS` in `nitro-fan.py`, `fans()` in `nitro-status.py` | 1 is CPU, 2 is GPU | As measured. |
| Graphics card | `gpu()` in `nitro-status.py` | NVIDIA, through `nvidia-smi` | An AMD or Intel card needs its own reading. |
| System temperature | `status()` in `nitro-status.py` | `acpitz` | Another chip, if `acpitz` is missing or never changes. |
| Battery | `battery()` in `nitro-status.py` | `charge_full` | Some batteries have `energy_full` instead. |
| Laptop screen | `screen()` in `nitro-tools.py` | `eDP-…`, with a 60 Hz mode | Leave Display Power Saver out if `hyprctl monitors` shows no mode near 60 Hz. |
| Memory speed | `memory_speed()` in `nitro-tools.py` | DDR5, through `spd5118` | Stays empty on DDR4, which needs its own reading. |
| Battery health and storage | `checkup()` in `nitro-tools.py` | `charge_full`, first NVMe drive | Same battery change as above. Check that the drive shown is the right one. |
| Modes shown | `modes` in `NitroView.qml`, `modes()` in `nitro-mode.py` | Four plugged in, two on battery | Only the ones that passed. |
| Turbo rule | `TURBO_MIN_BATTERY` in `nitro-mode.py`, `modeAvailable` in `NitroView.qml` | Above 40% | What NitroSense does on that model. |
| Mode colors | `modeColors` in `NitroView.qml` | As in the table above | The colors of that laptop's light. |
| Special keys | `DEVICE`, `NITRO_KEY` and `MODE_KEY` in `nitro-keys.py`, and `60-nitrarchy-keys.rules` | HID device `1025:174B`, reports `04 81` and `04 85` | See below. |
| Text about the GPU and screens | "GPU Operating" in `NitroView.qml` | HDMI on the NVIDIA, USB-C on the Radeon | Check with `ls -l /sys/class/drm`, or remove it. |
| Description and tests | `manifest.json`, `tests/` | ANV16-42 | The new model. Update the tests with the code. |

Keep the plugin id `rocha.nitrarchy`, or change it in every file that `grep -rn rocha.nitrarchy .` shows.

**Special keys.** They may not be ordinary keys. Run `scripts/find-key.py` (read its opening comment first) and ask the owner to press the NitroSense key and the mode button. On some models the mode button is handled by the kernel driver, which then changes the mode by itself. If it already works, don't handle it a second time. If the key can't be found, the icon on the bar still opens the panel.

Run the tests before installing:

```bash
for t in tests/fans/test_nitro_fan.py tests/keys/test_nitro_keys.py tests/power/test_nitro_mode.py tests/tools/test_nitro_tools.py tests/tools/test_sticky_keys.py; do python3 "$t"; done
QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input tests/panel
```

## 7. Install and check

Follow the installation in the [README](README.md) with the adjusted files. In case A, skip `nitrarchy-acer.conf` unless step 4 needed a value of its own. Skip any rule whose feature did not pass.

After restarting, check with the owner: every mode button, the light, Auto, Max and Custom fans, unplugging and plugging the charger, both special keys, the screen options, Wi-Fi, Bluetooth, and sleep and wake.

## 8. Keep it in a fork named after the laptop

Each repository covers one model, and its name says which: this one is `Nitrarchy-ANV16-42-r2jv`. Name the fork the same way, with the full model from the label under the laptop, for example `Nitrarchy-ANV15-51-XXXX`. Never put the serial number in it.

Creating a fork publishes it on the owner's GitHub account, so **ask first**:

```bash
gh repo fork th3-Rocha/Nitrarchy-ANV16-42-r2jv --fork-name Nitrarchy-YOUR-MODEL --clone
```

In the fork:

- Put the new model, BIOS and kernel in the README, and say plainly what was tested and what was not.
- Start `docs/hardware-map.md` over, with the values measured on that laptop and the commands that showed them.
- Replace the screenshots.
- Keep the `LICENSE` file with its copyright line, the other license files, and the credit to the original project.
- Keep the README's notice that this is an unofficial fan project. The panel's N follows Acer's Nitro emblem; the shape is in `integrations/omarchy-plugin/logo.json` if the owner prefers another one.
- Don't add Acer's fonts, images or NitroSense screenshots.
