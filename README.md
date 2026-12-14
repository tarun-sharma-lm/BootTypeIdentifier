# bootcheck.bat — User Manual

## Purpose
Checks which Android boot-reason properties correctly tell a **cold boot** (power was lost)
from a **warm boot** (software reboot) on a dashcam. Run it on every device model
(Mitac, Jimi, StSunlab) to find a property that works on all of them.

Properties checked:
1. `sys.boot.reason`
2. `sys.boot.reason.last`
3. `ro.boot.bootreason`
4. `persist.sys.boot.reason`

## Requirements
- Windows PC with `adb` installed and on the PATH (`adb devices` should list the device)
- USB debugging enabled on the device
- Access to the device's power supply (to pull power for the cold test)

## Usage
```
bootcheck.bat cold|warm [serial]
```
| Argument | Meaning |
|---|---|
| `cold` | You just pulled power and powered the device back on |
| `warm` | You just rebooted the device with `adb reboot` |
| `serial` | Optional. Device serial from `adb devices`, needed only if more than one device is connected |

The script waits for the device to come up, so you can start it while the device is booting.

## Test procedure (per device model)
1. **Warm test**
   1. Run `adb reboot`
   2. Run `bootcheck.bat warm`
2. **Cold test**
   1. With the device running, pull its power for ~10 seconds
   2. Restore power
   3. Run `bootcheck.bat cold`
3. Repeat both tests on each device model. Doing each test twice per device gives more confidence.

## Reading the output
```
Device: K245   boot_count: 43   expected: cold
-------------------------------------------------------------------------------
1) sys.boot.reason -> cold   [detected: cold]   PASS
2) sys.boot.reason.last -> cold   [detected: cold]   PASS
3) ro.boot.bootreason -> (empty)   [detected: unknown]   N/A
4) persist.sys.boot.reason -> (empty)   [detected: cold]   PASS
-------------------------------------------------------------------------------
Correct on this device: sys.boot.reason sys.boot.reason.last persist.sys.boot.reason
```
| Field | Meaning |
|---|---|
| `boot_count` | Android boot counter; must increase between tests, confirming a real reboot |
| value after `->` | Raw property value; `(empty)` means the firmware doesn't set it |
| `detected` | What the value suggests: `cold`, `warm`, or `unknown` |
| `PASS` | Detected boot type matches what you said you did |
| `FAIL` | Property reported the wrong boot type |
| `N/A` | Value is empty or not recognised |

**A property is usable only if it shows PASS in both the warm and the cold test on every device model.**

## Results file
Every run appends rows to `bootcheck_results.csv` in the script's folder:
```
model,boot_count,expected,property,value,detected,result
```
Open it in Excel and filter by `property` to compare across devices and runs.
Delete the file to start a fresh set of results.

## How values are classified
| Value starts with | Detected as |
|---|---|
| `cold`, `hard`, `power_on`, `poweron`, `pon`, `shutdown` | cold |
| `warm`, `reboot`, `recovery`, `bootloader`, `watchdog`, `kernel_panic` | warm |
| anything else | unknown |

Notes:
- An **empty** `persist.sys.boot.reason` is treated as `cold`, because Android only writes it
  on a clean shutdown/reboot. If the firmware never writes it, it will PASS cold but FAIL warm,
  so always run both tests.
- `shutdown,...` counts as `cold`: a normal power-key shutdown followed by power-on also
  looks like a cold boot for that property.

## Troubleshooting
| Problem | Fix |
|---|---|
| Script hangs at start | Device not detected; check `adb devices`, cable and USB debugging |
| `more than one device/emulator` | Pass the serial: `bootcheck.bat cold <serial>` |
| `boot_count` didn't change | The device didn't actually reboot; repeat the test |
| All properties show `(empty)` | This firmware doesn't expose boot reasons; note it for that model |
