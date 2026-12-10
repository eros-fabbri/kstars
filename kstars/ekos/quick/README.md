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
| `SettingsForm` | `SettingsForm.qml` | Draws module settings that a bridge describes as fields (kind, value, range, choices) and writes them back through the module's own `setAllSettings()`. |
| `EkosQuick::ImageBridge` | `imagebridge.*` | One Ekos FITS view (every frame, or the focus frames): revision, size, statistics, histogram, stars with their HFR, stretch on or off. |
| `PreviewImageProvider` | `ekosbridge.*` | Serves the frames as `image://ekos/<source>/<revision>[/night]`. |
| QML | `kstars/data/qml/ekosquick/` | Pages and components, bundled in `kstars.qrc`. `Theme` is a singleton with a red night mode. |

The bridges only call the public (mostly D-Bus scriptable) API of the modules, and expose plain QML-friendly
properties with change signals. QML never touches Ekos objects directly.

## Pages

Every page with a frame uses the same viewer: zoom with the wheel, a pinch or a double click, fit or 100%,
auto stretch on or off, the stars Ekos finds with their HFR, corners and center side by side to see tilt and
coma, and the statistics with the histogram.

- **Session**: latest frame, and the state and main controls of mount, capture, guide and align.
- **Mount**: position, go to an object by name or plan it in the scheduler, a move pad (hold a direction) with the mount speeds,
  tracking, park, stop, the meridian flip (on or off, degrees past the meridian), the altitude limits and
  the hour angle limit.
- **Capture**: the sequence as a job list (type, filter, exposure, count, ISO or gain, binning, delay) to add,
  edit and remove jobs, with the folder, the file name format and where the frames are saved; load and save
  `.esq` files; target name, start, pause, resume, abort, progress.
- **Align**: capture and solve, solver action, load an image and go where it was taken, the capture
  settings (exposure, binning, ISO or gain, filter, accuracy, settling, dark frame), last solution; in a second tab the polar alignment
  assistant: the three images (automatic or manual RA rotations), then the remaining error in azimuth and
  altitude with the arrows of Classic Ekos while the knobs are turned, and its settings.
- **Focus**: the focus frame with its stars, autofocus, single frames, a loop of frames to focus by hand while
  watching the HFR, manual moves in or out, HFR and temperature, the HFR history and the autofocus curve. A choice of optical train when the profile has more than one focuser. A Settings tab
  with the autofocus settings of that train: frames, algorithm, star measure and detection, curve fit,
  step size, number of steps, travel, backlash, settling, and options.
- **Guide**: calibrate, guide, dither, stop, RMS and its history. A Settings tab with the guide frames, the
  calibration, the dithering and the internal guider's aggressiveness; options change while guiding too.
- **Scheduler**: the astronomical night with the jobs placed on it and the current time, the altitude of
  every target and of the Moon (with its illumination) through the night, start, pause, stop,
  load and save `.esl` schedules, the job list with status, altitude, times and frames, a job editor (target
  from the catalogs, sequence, minimum altitude, Moon separation, twilight, steps, start as soon as possible or at a time, run once, repeat, loop, or loop
  until a time) and the night
  options (dusk and dawn offsets, pre-dawn margin, startup and shutdown procedures, remembered progress).
- **Equipment**: profiles (local or remote INDI server, Web Manager, auto connect, guiding, drivers picked
  from the catalog with a search) and, in a second tab, the optical trains of the running profile: add,
  rename, remove, and pick mount, scope, camera, filter wheel, focuser, rotator, guider, caps and reducer.
- **Log**: the Ekos log.

A status bar at the bottom always shows the mount, the meridian flip, the capture with its progress, the
guiding RMS, the last HFR and the scheduler target; each part opens its page. When something goes wrong by
itself (guide star lost, guide calibration, plate solving or autofocus failed, a sequence or the scheduler
aborted, a mount error, drivers or devices that did not start) a banner says so until it is dismissed, and the
page concerned gets a red dot. Aborts the user asked for are not reported.

Actions that are hard to undo (stop Ekos, disconnect, abort a sequence, clear it, remove a job, stop the
scheduler) ask first; stopping the mount never does. The brightness slider dims the whole interface, and at
night the file dialogs are drawn in red by the interface instead of the system. Night mode and brightness
are remembered.

Settings the interface does not have yet are reached through **Classic Ekos** in the top bar.

## Next steps

- Scheduler: mosaics, framing with rotation, and reordering jobs by dragging them.
- Capture: calibration (flats by ADU, dark library).
- Solver profiles (StellarSolver options) and guide algorithms other than the default, now only in Classic Ekos.
- Test on a real night with the OAT, then show the Ekos developers.
