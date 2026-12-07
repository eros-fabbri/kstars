# Ekos Quick: experimental QML interface

A new Ekos interface written in QML, running next to the classic Ekos window and driving the same
`Ekos::Manager`. Open it from **Tools → Ekos (New Interface, Experimental)**, or start KStars with
`--ekos-quick`. With `--ekos-only` it is the only window: the sky map stays hidden until **Sky map** in the
top bar opens it, and closing the interface closes KStars.

## Layout

| Part | Where | Role |
|---|---|---|
| `EkosQuick::Window` | `ekosquickwindow.*` | Owns the QML engine. Created on demand, released before Ekos when KStars closes. |
| `EkosQuick::EkosBridge` | `ekosbridge.*` | The `ekos` context property: profiles, INDI and device status, start/stop, connect, log, latest image. |
| `EkosQuick::*Bridge` | `modulebridges.*` | One per module (mount, capture, align, guide, focus, scheduler). Attached when Ekos creates the module, unavailable when it deletes it. |
| `EkosQuick::ProfileBridge` | `profilebridge.*` | Reads and saves equipment profiles through the same JSON as the Ekos D-Bus API; lists the INDI driver catalog and the optical trains. |
| `PreviewImageProvider` | `ekosbridge.*` | Serves the latest frame as `image://ekos/preview/<revision>[/night]`. |
| QML | `kstars/data/qml/ekosquick/` | Pages and components, bundled in `kstars.qrc`. `Theme` is a singleton with a red night mode. |

The bridges only call the public (mostly D-Bus scriptable) API of the modules, and expose plain QML-friendly
properties with change signals. QML never touches Ekos objects directly.

## Pages

- **Session**: latest frame, and the state and main controls of mount, capture, guide and align.
- **Mount**: position, go to an object by name, tracking, park, stop.
- **Capture**: load an `.esq` sequence, target name, start, pause, resume, abort, progress.
- **Align**: capture and solve, solver action, last solution.
- **Focus**: autofocus, single frames, manual moves in or out, HFR and temperature, the autofocus curve and
  the HFR history. Follows the main optical train.
- **Guide**: calibrate, guide, dither, stop, RMS and its history.
- **Scheduler**: the astronomical night with the jobs placed on it and the current time, start, pause, stop,
  load an `.esl` schedule, and the job list with status, altitude, times and frames.
- **Equipment**: profiles (local or remote INDI server, Web Manager, auto connect, guiding, drivers picked
  from the catalog with a search) and the optical trains of the running profile.
- **Log**: the Ekos log.

Settings the interface does not have yet are reached through **Classic Ekos** in the top bar.

## Next steps

- Edit optical trains here; for now **Edit** opens the classic train editor.
- Scheduler: create and edit jobs, and the startup and shutdown options (park at dawn, twilight offsets).
- Capture: edit a sequence (filters, exposures, counts) instead of loading one.
- Focus: choose the optical train when a profile has more than one focuser.
