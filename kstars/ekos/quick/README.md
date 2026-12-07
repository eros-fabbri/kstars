# Ekos Quick: experimental QML interface

A new Ekos interface written in QML, running next to the classic Ekos window and driving the same
`Ekos::Manager`. Open it from **Tools → Ekos (New Interface, Experimental)**, or start KStars with
`--ekos-quick`.

## Layout

| Part | Where | Role |
|---|---|---|
| `EkosQuick::Window` | `ekosquickwindow.*` | Owns the QML engine. Created on demand, released before Ekos when KStars closes. |
| `EkosQuick::EkosBridge` | `ekosbridge.*` | The `ekos` context property: profiles, INDI and device status, start/stop, connect, log, latest image. |
| `EkosQuick::*Bridge` | `modulebridges.*` | One per module (mount, capture, align, guide). Attached when Ekos creates the module, unavailable when it deletes it. |
| `PreviewImageProvider` | `ekosbridge.*` | Serves the latest frame as `image://ekos/preview/<revision>[/night]`. |
| QML | `kstars/data/qml/ekosquick/` | Pages and components, bundled in `kstars.qrc`. `Theme` is a singleton with a red night mode. |

The bridges only call the public (mostly D-Bus scriptable) API of the modules, and expose plain QML-friendly
properties with change signals. QML never touches Ekos objects directly.

## Pages

- **Session**: latest frame, and the state and main controls of mount, capture, guide and align.
- **Mount**: position, go to an object by name, tracking, park, stop.
- **Capture**: load an `.esq` sequence, target name, start, pause, resume, abort, progress.
- **Align**: capture and solve, solver action, last solution.
- **Guide**: calibrate, guide, dither, stop, RMS and its history.
- **Log**: the Ekos log.

Settings the interface does not have yet are reached through **Classic Ekos** in the top bar.

## Next steps

- Equipment profile editor and optical train selection.
- Focus page (autofocus, HFR history).
- Scheduler page: night plan with twilight limits, park at dawn and meridian handling.
- Start KStars in this interface only, without the sky map.
