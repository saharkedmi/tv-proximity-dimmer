# TV Proximity Dimmer

A small ultrasonic sensor pod that clips onto a docked Nintendo Switch, like a laptop webcam on a
monitor. When someone stands closer to the TV than a set distance (100 cm by default)
for 5 seconds, Home Assistant dims the TV. When they step back, the picture returns in about a second.

**Hardware:** ESP32-C3 SuperMini + HC-SR04, powered from the Switch dock's USB port.
**Software:** ESPHome firmware + a Home Assistant script/automation that dims an Android TV over ADB.

עברית: [README.he.md](README.he.md)

<p align="center">
  <img src="docs/hero.png" width="420" alt="The sensor pod: two ultrasonic eyes in a dark grille ring, lip, leg and lock pin below">
  <img src="docs/dimming.gif" width="420" alt="Simulation: a child walks up to the TV, the screen dims, then comes back">
</p>

> **Status:** printed, mounted on the Switch under a real TV (TCL 75C7K) and dimming it. See
> [What is verified and what isn't](#what-is-verified-and-what-isnt) before you build one.

---

## Contents

- [How it works](#how-it-works)
- [Repository layout](#repository-layout)
- [Bill of materials](#bill-of-materials)
- [Wiring](#wiring)
- [Firmware (ESPHome)](#firmware-esphome)
- [Home Assistant](#home-assistant)
- [Enclosure](#enclosure)
- [Printing](#printing)
- [Assembly](#assembly)
- [Animations and simulation](#animations-and-simulation)
- [Power](#power)
- [What is verified and what isn't](#what-is-verified-and-what-isnt)
- [Tuning](#tuning)

---

## How it works

```
 person ──(ultrasound)──> HC-SR04 ──> ESP32-C3 (ESPHome)
                                         │  distance, every 100 ms
                                         │  median of 5, then 1 value/s to HA
                                         │  "too close" = distance < threshold
                                         │      on after 0.2 s, off after 0.6 s
                                         ▼
                                   Home Assistant
                                         │  only while the TV is on
                                         ▼
                        Android TV integration (ADB)
                 backlight, contrast, brightness → 0        ← dim
                 the three saved levels                     ← restore
```

The board only senses. All TV control lives in Home Assistant, so the threshold, the timing and the
dimming method can change without re-flashing.

## Repository layout

| Path | What it is |
|---|---|
| `tv-proximity.yaml` | ESPHome firmware |
| `secrets.example.yaml` | Template for the secrets the firmware expects |
| `ha/tv-proximity-ha.yaml` | Home Assistant scripts, helper and automation |
| `model/print/` | **Print files from the current design:** `tv-proximity-clip.3mf` (laid out, with settings), `tv-proximity-clip.step`, and one STL per printed part |
| `model/renders/` | Renders of the current design: four views, front/back/sides, section |
| `model/source/` | The parametric source of the current design (3D Builds / Partdown): parts, assembly, Try it and Build it tabs |
| `enclosure/` | **Earlier OpenSCAD version** of the enclosure (`tv-proximity.scad` + STLs). Kept for reference; its leg is longer than the current design's |
| `docs/` | Wiring diagram, animations, pictures used in this README |

## Bill of materials

| Qty | Part | Notes |
|---|---|---|
| 1 | ESP32-C3 SuperMini | 22.5 × 18 mm, USB-C, blue LED on GPIO8 |
| 1 | HC-SR04 ultrasonic sensor | 45 × 20 mm PCB, Ø16 mm cans at 26 mm pitch. **5 V part** |
| 1 | 1 kΩ resistor, 1/4 W | echo divider |
| 1 | 2 kΩ resistor, 1/4 W | echo divider |
| 1 | Small self-adhesive rubber bumper, ~10 mm | leg foot, rests on the console's back |
| — | Thin stranded wire 26–28 AWG, 4 colours, ~15 cm each | |
| — | Heat-shrink 1.5 mm, ~10 cm | |
| 1 | Short USB-A → USB-C cable, ~30 cm | dock USB → pod |
| — | PETG or PLA filament, light grey | pod, lid, leg, lock pin |
| — | PETG or PLA filament, dark grey | grille ring |
| — | Gel super glue (CA) | grille ring |

Tools: 3D printer, soldering iron, wire stripper, 2.5 mm hex key, 5.5 mm spanner or pliers, flush cutters.

## Wiring

![Wiring diagram](docs/wiring.svg)

| HC-SR04 | ESP32-C3 SuperMini | Note |
|---|---|---|
| VCC | 5V | USB 5 V from the dock |
| GND | G | |
| TRIG | GPIO4 | 3.3 V logic is enough to trigger the HC-SR04 |
| ECHO | GPIO5 **through 1 kΩ**, with **2 kΩ from GPIO5 to GND** | ECHO swings 5 V; the divider brings it to ≈3.3 V. **The C3 is not 5 V tolerant** |
| — | GPIO8 | on-board blue LED (active low), lit while someone is too close |

```
USB (dock) ──> C3 SuperMini USB-C
C3 5V    ─────> HC-SR04 VCC
C3 GND   ─────> HC-SR04 GND
C3 GPIO4 ─────> HC-SR04 TRIG
HC-SR04 ECHO ─[1k]─┬──> C3 GPIO5
                   └─[2k]─> GND
```

**Power the HC-SR04 from 5V.** The one tested here gave no echo at all from 3.3 V and worked at once from
5 V. Modules marked HC-SR04P (3–5.5 V) can run from 3V3, and then need no divider.

Solder the wires straight onto the HC-SR04 pins (bend them back 90°) instead of using Dupont
connectors: there is only about 6 mm behind the sensor board. Solder the resistors in-line and sleeve
each joint in heat-shrink.

## Firmware (ESPHome)

`tv-proximity.yaml` targets `esp32-c3-devkitm-1` (variant `esp32c3`, Arduino framework), logging over
the C3's built-in USB-Serial-JTAG.

1. Copy `secrets.example.yaml` to `secrets.yaml` in your ESPHome folder and fill in your Wi-Fi and a
   fallback-AP password. `secrets.yaml` is git-ignored.
2. Compile and flash from the ESPHome Builder add-on in Home Assistant (first flash over USB, later OTA).
3. Adopt the device in Home Assistant.

What it exposes:

| Entity | Type | What |
|---|---|---|
| `מרחק מהטלוויזיה` (distance) | sensor, cm | HC-SR04 every 100 ms, ×100 to cm, median of 5. The board decides on that fast reading; HA gets 2 averaged values per second. Timeout 3 m; nothing in range reads as unknown |
| `סף קרבה` (threshold) | number, 40–250 cm, step 5 | default 100 cm, survives restarts, adjustable from HA |
| `קרוב מדי לטלוויזיה` (too close) | binary sensor, occupancy | `distance < threshold`, and 10 cm more than that to turn off; `delayed_on: 200ms`, `delayed_off: 600ms`. Drives the blue LED |
| WiFi signal | sensor | every 60 s |
| Restart | button | diagnostic |

Wi-Fi TX power is set to 15 dB (small USB supply, short distance to the router). If Wi-Fi fails, the
board opens a fallback AP called `TV-Proximity-Setup` with a captive portal.

## Home Assistant

`ha/tv-proximity-ha.yaml` contains:

- **`script.tv_dim_close`**: one ADB command that saves the current backlight, contrast and brightness in a
  small file on the TV, then sets all three to 0.
- **`script.tv_dim_restore`**: puts the saved levels back and deletes the file. Does nothing if the screen is
  not dimmed.
- **Automation "טלוויזיה - עמעום כשעומדים קרוב"**: too-close turning `on` dims, turning `off` restores,
  and so does the sensor dropping off the network for 10 seconds. It runs only while the TV is on. When the TV
  turns on, it renews the ADB connection and undoes a dim left over from before.

### How the dimming works on TCL

Android's `screen_brightness` and the `picture_backlight` / `backlight_level` settings accept new values on
this TV, but the picture does not change. The real backlight sits behind TCL's own display service:

```
service call tcl_tv_display 101                                backlight, read (hex, second word)
service call tcl_tv_display 100 i32 0 i32 LEVEL i32 0          backlight, set
service call tcl_tv_display 32 i32 0                           contrast, read
service call tcl_tv_display 31 i32 0 i32 0 i32 LEVEL i32 0     contrast, set
service call tcl_tv_display 30 i32 0                           brightness, read
service call tcl_tv_display 29 i32 0 i32 0 i32 LEVEL i32 0     brightness, set
```

Backlight 0 alone is a weak dim: the panel keeps a minimum light output, so contrast and brightness go to 0
as well. The last `0` means "apply without saving", but with the TV's light sensor on, the TV itself saves the
backlight level anyway. That is why the dim is always undone, also after a power cycle.

**Speed:** the scripts use the ADB integration's `remote` entity (about 0.1 s per command). The same command
through `androidtv.adb_command` blocks for about 2.7 s, because the media player refreshes itself after it.

These numbers were read from `com.tcl.tv.display.jar` on a TCL 75C7K (Android 14). **Check them on any other
model, and again after a TV firmware update:** a wrong number calls a different display function. For other
brands, replace the two commands in the scripts.

Setup:

1. Add the **Android TV** integration (ADB) for the TV and approve the debugging prompt on the TV.
2. Match the entity ids to yours: `media_player.family_room_tv_adb` (the ADB entity),
   `media_player.family_room_tv_tcl` (shows whether the TV is on) and `binary_sensor.tv_proximity_too_close`.
3. Paste the scripts, helper and automation into your configuration, or recreate them in the UI.

## Enclosure

<p align="center"><img src="model/renders/views.png" width="640" alt="Four views of the pod"></p>

A soft-cornered pod in warm light grey that sits on the console's top edge, like a webcam on a monitor:

- **Front:** the two HC-SR04 cans end flush with the face, inside a dark grey grille ring (a separate
  print, glued in).
- **Front lip:** hangs 6 mm down over the screen bezel.
- **Air gap:** the body is raised 5 mm above the console's top so the **Switch's top exhaust vent stays
  open**. Only a narrow strip of the bridge touches the console.
- **Back lid:** the ESP32-C3 slides into rails on the lid, components facing the sensor, and its USB-C
  socket lines up with a slot in the right wall. The lid snaps on with two small ridges, and a fingernail
  notch on its lower edge lets you pry it off.
- **Rear leg:** a short leg that reaches 14 mm below its pin and rests on the back of the console through
  a rubber bumper. A square heel on its top meets the pod's underside, so it can't swing back.
- **Lock pin:** a printed push-in pin with a split tip holds the leg; no screw or nut. It fits the same
  3.3 mm holes as the earlier M3 screw, so an already printed pod needs only a new leg and pin.

Main parameters (in `model/source/*.part.txt`, editable in the 3D Builds page):

| Parameter | Default | Range | What |
|---|---|---|---|
| `body.console_t` | 14 mm | 12–16 | **Console thickness at the top edge: measure yours** |
| `body.gap` | 5 mm | 3–8 | Air gap over the top vent |
| `body.lip_drop` | 6 mm | 3–10 | Front lip drop over the bezel |
| `body.corner_r` | 8 mm | 5–12 | Pod corner radius |
| `leg.leg_len` | 14 mm | 13–30 | Leg reach below the pin |
| `leg.bumper_t` | 2.5 mm | 1.5–4 | Bumper thickness |
| `leg.heel_gap` | 0.3 mm | 0.1–0.8 | Heel play under the pod |
| `lock_pin.pin_d` | 2.9 mm | 2.7–3.1 | Pin diameter |
| `lock_pin.barb_d` | 3.8 mm | 3.6–4 | Barb diameter: larger holds harder |
| `lid.lid_gap` | 0.15 mm | 0.1–0.3 | Clearance round the lid |
| `lid.snap_h` | 0.5 mm | 0.3–0.6 | Snap ridge height |

<p align="center">
  <img src="model/renders/front-back.png" width="640" alt="Front, back, right and left views">
  <br>
  <img src="model/renders/section.png" width="420" alt="Side section through the middle">
</p>

## Printing

Files are in `model/print/`. The 3MF is laid out with the parts' settings and colours.
Already printed the first version? Print only `leg.3mf` and `lock_pin.3mf`.

| Part | File | Orientation | Supports |
|---|---|---|---|
| Pod | `pod.stl` | face down | small ones under the hinge knuckles only |
| Lid | `lid.stl` | on its back | none |
| Leg | `leg.stl` | on its side | none |
| Lock pin | `lock_pin.stl` | lying on its flat side | none (PETG, 100% infill) |
| Grille ring | `grille.stl` | flat | none (print in dark grey) |

PETG or PLA, 0.2 mm layers, 3 walls. **Before printing, measure the docked Switch's thickness across
its top edge** and set `console_t` to match.

## Assembly

1. **Measure** the docked Switch's thickness across its top edge and set *Console thickness* if it isn't 14 mm.
2. **Glue the grille ring in:** clean off any stringing, a few dots of gel CA in the front recess, press the ring in flush with the eye holes lined up.
3. **Wire the sensor to the C3:** bend the HC-SR04 pins back 90°. VCC to 5V, GND to G, TRIG to GPIO4, ECHO to GPIO5 through 1 kΩ with 2 kΩ from GPIO5 to G. Heat-shrink every joint.
4. **Push the sensor in from behind:** cans through the eye holes, until the board's side edges sit on the two stops. The can tips end flush with the front.
5. **Slide the C3 into the lid:** components facing the sensor, in from the left along both rails, USB-C at the right.
6. **Snap the lid on:** tuck the wires between the boards, line the USB-C up with the right-wall slot, press until both ridges click. The lid's fingers hold the sensor on its stops.
7. **Stick the bumper on the leg:** on the face toward the console, near the foot.
8. **Fit the leg between the knuckles:** foot pointing down, bumper facing the front, square heel up under the pod.
9. **Push the lock pin in:** line the three holes up and push it in from the left, slit end first, until the tip clicks out at the right. To take it out, pinch the tip and push it back.
10. **Clip it on and plug in:** lip over the front bezel, leg down the back, cable into the dock's USB port.

## Animations and simulation

**Try it scene.** A simulation of the pod on a docked Switch on a TV sideboard in a living room. A
child walks up to the TV; after he comes inside the 100 cm limit the screen dims, and it comes back
after he steps away (the clip still shows the first version's slower timing and longer leg). The sensor is modelled as seeing 3 m in a 15° beam.

![Try it frames](docs/try-it-strip.png)

The scene was also run with the threshold at 40 cm and at 250 cm. It is an illustration of the
behaviour, **not a test of the real TV**: the console and dock in it are drawn, with guessed sizes.

## Power

- ESP32-C3 with Wi-Fi: about 80–130 mA at transmit peaks. HC-SR04: about 15 mA. Well within a
  standard 500 mA USB port.
- The dock's USB port keeps powering the sensor while the Switch is asleep, so dimming also works when
  watching regular TV (checked in use).
- **Not verified:** whether the port stays powered when the Switch is fully off. If not, the sensor turns
  off with it. That does no harm, but there is no dimming until the Switch is back on. A separate USB
  charger avoids that.

## What is verified and what isn't

| | Status |
|---|---|
| Enclosure builds as clean solids; parts don't collide | ✅ checked in CAD |
| Lock pin fits the pod's holes | ✅ printed and fitted |
| Leg clears the dock's back wall | ✅ the longer first leg did in the simulation, **with guessed dock sizes** |
| Snap fit of the lid, grille glue gap | ✅ printed and mounted on the Switch |
| Console thickness 14 mm | ⚠️ **a guess: measure yours** |
| Firmware compiles and runs on the C3 | ✅ ESPHome 2026.12.2, flashed over USB |
| Distance readings | ✅ steady against a wall at about 206 cm (within ~1 cm). Distance not checked against a tape measure yet |
| Reaction time from the board's report to the TV | ✅ 0.1-0.2 s both ways, measured on the TV |
| Detecting a real person in front of the TV | ✅ from about 35 cm to 2.6 m |
| HA dims and restores the real TV | ✅ TCL 75C7K, from the live sensor, by moving the threshold |
| Sensor keeps working while the Switch sleeps (dock USB) | ✅ checked in use |
| Dock USB powered while the Switch is fully off | ❌ not verified |

Have someone qualified check the design before it's used.

## Tuning

- **Threshold:** change *סף קרבה* in Home Assistant (40–250 cm). No re-flash needed.
- **Timing:** `for: 5` seconds on the `close` trigger of the automation (walking past does not dim); `delayed_on` /
  `delayed_off` in the firmware's binary sensor smooth the reading itself.
- **Dim level:** the three `0` levels in the second half of the command in `script.tv_dim_close`.
- **Fit:** `console_t`, `gap`, `lip_drop`, `leg_len` in the design's parameters.
