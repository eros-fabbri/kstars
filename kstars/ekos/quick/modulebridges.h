/*
    SPDX-FileCopyrightText: 2026 Eros Fabbri

    SPDX-License-Identifier: GPL-2.0-or-later
*/

#pragma once

#include "imagebridge.h"

#include <QDateTime>
#include <QJsonArray>
#include <QObject>
#include <QPointer>
#include <QSet>
#include <QStringList>
#include <QTimer>
#include <QVariantList>
#include <QVariantMap>
#include <QSharedPointer>

class FITSView;

namespace Ekos
{
class Mount;
class Capture;
class Camera;
class Align;
class PolarAlignmentAssistant;
class Guide;
class FocusModule;
class Focus;
class Scheduler;
}

namespace EkosQuick
{

/**
 * @brief ModuleBridge is the base of the objects that expose one Ekos module to the QML user interface.
 *
 * Ekos creates its modules when it starts and deletes them when it stops, while the QML interface keeps
 * one bridge per module for its whole life. A bridge is therefore attached to a module when the module
 * appears, reports whether it is available, and detaches itself when the module is deleted.
 */
class ModuleBridge : public QObject
{
        Q_OBJECT
        Q_PROPERTY(bool available READ available NOTIFY availableChanged)
        Q_PROPERTY(QString statusText READ statusText NOTIFY statusTextChanged)

    public:
        explicit ModuleBridge(QObject *parent = nullptr);

        bool available() const
        {
            return !m_Module.isNull();
        }
        QString statusText() const
        {
            return m_StatusText;
        }

        /** Attaches the bridge to a module, or detaches it when module is null. */
        void attach(QObject *module);

    Q_SIGNALS:
        void availableChanged();
        void statusTextChanged();
        /** The module failed in a way the user should hear about, e.g. guiding stopped by itself. */
        void alert(const QString &text);

    protected:
        /** Connects the bridge to the signals of the module it was just attached to. */
        virtual void connectModule(QObject *module) = 0;
        /** Resets the values the bridge shows when its module goes away. */
        virtual void clear() = 0;

        void setStatusText(const QString &text);
        /**
         * Records the module state, and raises an alert with text when the module enters a failure state,
         * unless the user just asked for it (see expectStop()).
         */
        void noteState(int state, bool failure, const QString &text);
        /** The user asked to stop or abort: the failure state that follows is no surprise. */
        void expectStop();

        QPointer<QObject> m_Module;

    private:
        QString m_StatusText;
        int m_LastState {-1};
        qint64 m_StopExpectedUntil {0};
};

/** Exposes the Ekos Mount module: position, status, goto, park and tracking. */
class MountBridge : public ModuleBridge
{
        Q_OBJECT
        Q_PROPERTY(QString ra READ ra NOTIFY coordsChanged)
        Q_PROPERTY(QString dec READ dec NOTIFY coordsChanged)
        Q_PROPERTY(QString alt READ alt NOTIFY coordsChanged)
        Q_PROPERTY(QString az READ az NOTIFY coordsChanged)
        Q_PROPERTY(QString hourAngle READ hourAngle NOTIFY coordsChanged)
        Q_PROPERTY(QString pierSide READ pierSide NOTIFY coordsChanged)
        Q_PROPERTY(bool parked READ parked NOTIFY stateChanged)
        Q_PROPERTY(bool tracking READ tracking NOTIFY stateChanged)
        Q_PROPERTY(bool slewing READ slewing NOTIFY stateChanged)
        Q_PROPERTY(bool canPark READ canPark NOTIFY stateChanged)
        /** The speeds of the mount for manual moves, slowest first, as the driver names them. */
        Q_PROPERTY(QStringList slewRates READ slewRates NOTIFY slewRateChanged)
        Q_PROPERTY(int slewRate READ slewRate WRITE setSlewRate NOTIFY slewRateChanged)
        /**
         * The meridian flip and the limits: flip (bool), flipOffset (degrees past the meridian), altitudeLimits
         * (bool), minAltitude, maxAltitude (degrees), haLimit (bool), maxHourAngle (hours).
         */
        Q_PROPERTY(QVariantMap safety READ safety NOTIFY safetyChanged)
        /** What the meridian flip is doing, as the Mount module says it. */
        Q_PROPERTY(QString flipStatus READ flipStatus NOTIFY flipStatusChanged)

    public:
        explicit MountBridge(QObject *parent = nullptr);

        QString ra() const
        {
            return m_RA;
        }
        QString dec() const
        {
            return m_Dec;
        }
        QString alt() const
        {
            return m_Alt;
        }
        QString az() const
        {
            return m_Az;
        }
        QString hourAngle() const
        {
            return m_HourAngle;
        }
        QString pierSide() const
        {
            return m_PierSide;
        }
        bool parked() const
        {
            return m_Parked;
        }
        bool tracking() const
        {
            return m_Tracking;
        }
        bool slewing() const
        {
            return m_Slewing;
        }
        bool canPark() const;

        /** Slews to a named object (for example "M 42" or "NGC 7000"). Returns false if it is unknown. */
        Q_INVOKABLE bool gotoTarget(const QString &name);
        Q_INVOKABLE bool park();
        Q_INVOKABLE bool unpark();
        /** Stops any motion of the mount. */
        Q_INVOKABLE bool abort();
        Q_INVOKABLE void setTracking(bool enabled);

        QStringList slewRates() const;
        int slewRate() const;
        void setSlewRate(int index);
        /**
         * Starts or stops a manual move: direction is "N", "S", "E" or "W". The mount moves until the matching
         * stop, or stopMoving().
         */
        Q_INVOKABLE void move(const QString &direction, bool start);
        /** Stops the manual moves on both axes. */
        Q_INVOKABLE void stopMoving();

        QVariantMap safety() const;
        /** Changes one value of safety, through the Mount module, which saves it. */
        Q_INVOKABLE void setSafety(const QString &key, const QVariant &value);
        QString flipStatus() const
        {
            return m_FlipStatus;
        }

    Q_SIGNALS:
        void coordsChanged();
        void stateChanged();
        void slewRateChanged();
        void safetyChanged();
        void flipStatusChanged();

    protected:
        void connectModule(QObject *module) override;
        void clear() override;

    private:
        Ekos::Mount *mount() const;
        void setState(int status);

        QString m_RA, m_Dec, m_Alt, m_Az, m_HourAngle, m_PierSide, m_FlipStatus;
        bool m_Parked {false};
        bool m_Tracking {false};
        bool m_Slewing {false};
};

/** Exposes the Ekos Capture module: sequence status, progress and controls. */
class CaptureBridge : public ModuleBridge
{
        Q_OBJECT
        Q_PROPERTY(bool running READ running NOTIFY stateChanged)
        Q_PROPERTY(bool paused READ paused NOTIFY stateChanged)
        Q_PROPERTY(QString camera READ camera NOTIFY progressChanged)
        Q_PROPERTY(QString targetName READ targetName WRITE setTargetName NOTIFY targetNameChanged)
        Q_PROPERTY(double progress READ progress NOTIFY progressChanged)
        Q_PROPERTY(QString remaining READ remaining NOTIFY progressChanged)
        Q_PROPERTY(int jobCount READ jobCount NOTIFY progressChanged)
        Q_PROPERTY(int pendingJobCount READ pendingJobCount NOTIFY progressChanged)
        Q_PROPERTY(QString activeJob READ activeJob NOTIFY progressChanged)
        Q_PROPERTY(QVariantList sequence READ sequence NOTIFY sequenceChanged)
        Q_PROPERTY(QVariantMap jobOptions READ jobOptions NOTIFY sequenceChanged)
        Q_PROPERTY(bool previewing READ previewing NOTIFY stateChanged)
        Q_PROPERTY(bool looping READ looping NOTIFY stateChanged)

    public:
        explicit CaptureBridge(QObject *parent = nullptr);

        bool running() const
        {
            return m_Running;
        }
        bool paused() const
        {
            return m_Paused;
        }
        QString camera() const
        {
            return m_Camera;
        }
        QString targetName() const
        {
            return m_TargetName;
        }
        void setTargetName(const QString &name);
        double progress() const
        {
            return m_Progress;
        }
        QString remaining() const
        {
            return m_Remaining;
        }
        int jobCount() const
        {
            return m_JobCount;
        }
        int pendingJobCount() const
        {
            return m_PendingJobCount;
        }
        QString activeJob() const
        {
            return m_ActiveJob;
        }

        /** Starts the sequence queue, or resumes it when it is paused. */
        Q_INVOKABLE void start();
        /** Pauses after the current exposure. */
        Q_INVOKABLE void pause();
        /** Aborts the sequence queue. */
        Q_INVOKABLE void abort();
        /** Loads an .esq sequence file into the queue. */
        Q_INVOKABLE bool loadSequence(const QUrl &fileUrl);

        /**
         * The jobs of the main camera's queue, as maps: type, filter, exposure (seconds), count, completed,
         * delay (seconds), iso (empty when the camera has no ISO), gain (-1 when unset), binning, status (text)
         * and state (Ekos::JOBStatus).
         */
        QVariantList sequence() const;
        /**
         * What a job can be set to on the main camera: types, filters and isos (lists of names), hasGain,
         * gainMin, gainMax, binMax, exposureMin and exposureMax.
         */
        QVariantMap jobOptions() const;
        /** The settings of one job, as in sequence(). */
        Q_INVOKABLE QVariantMap jobSettings(int index) const;

        /**
         * Adds a job, or changes the job at index, with settings as in sequence(). Jobs are made by the
         * camera's own job editor, so they are checked and stored as when made in Classic Ekos.
         * Each returns an empty string on success, or why it failed.
         */
        Q_INVOKABLE QString addJob(const QVariantMap &settings);
        Q_INVOKABLE QString updateJob(int index, const QVariantMap &settings);
        Q_INVOKABLE QString removeJob(int index);
        Q_INVOKABLE QString clearSequence();
        /** Saves the queue as an .esq file, which the Scheduler can use. */
        Q_INVOKABLE QString saveSequence(const QUrl &fileUrl);

        /** True while a preview frame, or the loop of preview frames, is being taken. */
        bool previewing() const;
        bool looping() const;
        /**
         * Takes one preview frame with the main camera, or frames until stopPreview() for the loop, with
         * settings as in sequence() (count is not needed). Preview frames are shown, not saved as a job.
         * Each returns an empty string on success, or why it failed.
         */
        Q_INVOKABLE QString preview(const QVariantMap &settings);
        Q_INVOKABLE QString startLoop(const QVariantMap &settings);
        Q_INVOKABLE void stopPreview();

    Q_SIGNALS:
        void stateChanged();
        void progressChanged();
        // Separate from progressChanged(), which fires every second: a field bound to the target name
        // would otherwise lose what the user is typing.
        void targetNameChanged();
        void sequenceChanged();

    protected:
        void connectModule(QObject *module) override;
        void clear() override;

    private:
        Ekos::Capture *capture() const;
        /** The main camera, or null when Ekos has none yet. */
        Ekos::Camera *mainCamera() const;
        /** Why the queue cannot be edited now, or an empty string. */
        QString editBlocker() const;
        /** Fills the camera's job editor with settings. */
        QString applySettings(Ekos::Camera *camera, const QVariantMap &settings) const;
        QString startPreview(const QVariantMap &settings, bool loop);
        void setState(int state);
        void refreshProgress();

        // Capture has no change notifications for its progress, so it is read periodically.
        QTimer m_ProgressTimer;
        bool m_Running {false};
        bool m_Paused {false};
        QString m_Camera, m_TargetName, m_Remaining, m_ActiveJob;
        double m_Progress {0};
        int m_JobCount {0};
        int m_PendingJobCount {0};
};

/** Exposes the Ekos Align module: plate solving and its last solution. */
class AlignBridge : public ModuleBridge
{
        Q_OBJECT
        Q_PROPERTY(bool busy READ busy NOTIFY stateChanged)
        Q_PROPERTY(int solverAction READ solverAction WRITE setSolverAction NOTIFY solverActionChanged)
        Q_PROPERTY(bool hasSolution READ hasSolution NOTIFY solutionChanged)
        Q_PROPERTY(QString solutionRA READ solutionRA NOTIFY solutionChanged)
        Q_PROPERTY(QString solutionDec READ solutionDec NOTIFY solutionChanged)
        Q_PROPERTY(double positionAngle READ positionAngle NOTIFY solutionChanged)
        Q_PROPERTY(double pixelScale READ pixelScale NOTIFY solutionChanged)
        Q_PROPERTY(QString fieldOfView READ fieldOfView NOTIFY solutionChanged)
        Q_PROPERTY(double targetError READ targetError NOTIFY solutionChanged)

        // Polar alignment assistant.
        /** False when the assistant cannot run, e.g. the mount is not equatorial. */
        Q_PROPERTY(bool polarAvailable READ polarAvailable NOTIFY polarChanged)
        /** PolarAlignmentAssistant::Stage: 0 idle, 1-11 measuring, 12 ready to refresh, 13 refreshing, 14 done. */
        Q_PROPERTY(int polarStage READ polarStage NOTIFY polarChanged)
        Q_PROPERTY(QString polarStageText READ polarStageText NOTIFY polarChanged)
        /** The assistant's instructions, as plain text. */
        Q_PROPERTY(QString polarMessage READ polarMessage NOTIFY polarChanged)
        /** True while a manual rotation is awaited: the user turns the RA axis, then calls polarRotationDone(). */
        Q_PROPERTY(bool polarAwaitingRotation READ polarAwaitingRotation NOTIFY polarChanged)
        /**
         * The polar error in degrees: measured (bool), total, azimuth, altitude, and updated (bool), the errors
         * being those of the refresh when it is true, or of the measurement.
         */
        Q_PROPERTY(QVariantMap polarError READ polarError NOTIFY polarErrorChanged)
        /**
         * The assistant's settings: direction ("west" or "east"), rotation (degrees) with rotationMin and
         * rotationMax, manualSlew, exposure (seconds), refreshAlgorithm (0 plate solve, 1 move star, 2 move star
         * and compute the error), speeds and speed (mount speed index).
         */
        Q_PROPERTY(QVariantMap polarSettings READ polarSettings NOTIFY polarSettingsChanged)

        /**
         * The capture and solve settings: exposure (s) with exposureMin and exposureMax, hasGain and gain,
         * isos and iso (when the camera has ISO), binnings and binning (index), filters and filter (text,
         * when there is a filter wheel), accuracy ("), settling (ms), darkFrame.
         */
        Q_PROPERTY(QVariantMap solverSettings READ solverSettings NOTIFY solverSettingsChanged)

    public:
        /** What Align does with a solution, as in the Align module (GOTO_SYNC, GOTO_SLEW, GOTO_NOTHING). */
        enum SolverAction
        {
            SyncAction = 0,
            SlewToTargetAction = 1,
            NothingAction = 2
        };
        Q_ENUM(SolverAction)

        explicit AlignBridge(QObject *parent = nullptr);

        bool busy() const
        {
            return m_Busy;
        }
        int solverAction() const
        {
            return m_SolverAction;
        }
        void setSolverAction(int action);
        bool hasSolution() const
        {
            return !m_Solution.isEmpty();
        }
        QString solutionRA() const;
        QString solutionDec() const;
        double positionAngle() const;
        double pixelScale() const;
        QString fieldOfView() const;
        double targetError() const;

        /** Captures an image and solves it, then applies the solver action. */
        Q_INVOKABLE bool captureAndSolve();
        Q_INVOKABLE void abort();

        bool polarAvailable() const;
        int polarStage() const;
        QString polarStageText() const;
        QString polarMessage() const
        {
            return m_PolarMessage;
        }
        bool polarAwaitingRotation() const;
        QVariantMap polarError() const
        {
            return m_PolarError;
        }
        QVariantMap polarSettings() const;

        Q_INVOKABLE bool startPolarAlignment();
        Q_INVOKABLE void stopPolarAlignment();
        /** The manual rotation of the RA axis is done. */
        Q_INVOKABLE void polarRotationDone();
        /** Starts the refresh: capture again and again while the knobs are turned. */
        Q_INVOKABLE void startPolarRefresh();
        Q_INVOKABLE void setPolarSetting(const QString &key, const QVariant &value);

        QVariantMap solverSettings() const;
        Q_INVOKABLE void setSolverSetting(const QString &key, const QVariant &value);
        /** Solves an image file, then syncs the mount and slews to where the image was taken. */
        Q_INVOKABLE bool loadAndSlew(const QUrl &fileUrl);

    Q_SIGNALS:
        void stateChanged();
        void solverActionChanged();
        void solutionChanged();
        void polarChanged();
        void polarErrorChanged();
        void polarSettingsChanged();
        void solverSettingsChanged();

    protected:
        void connectModule(QObject *module) override;
        void clear() override;

    private:
        Ekos::Align *align() const;
        void setState(int state);

        Ekos::PolarAlignmentAssistant *polar() const;
        void setPolarMessage(const QString &message);

        bool m_Busy {false};
        int m_SolverAction {SlewToTargetAction};
        QVariantMap m_Solution;
        QString m_PolarMessage;
        QVariantMap m_PolarError;
};

/** Exposes the Ekos Guide module: guiding status, RMS error and controls. */
class GuideBridge : public ModuleBridge
{
        Q_OBJECT
        Q_PROPERTY(QVariantList settings READ settings NOTIFY settingsChanged)
        Q_PROPERTY(bool guiding READ guiding NOTIFY stateChanged)
        Q_PROPERTY(bool busy READ busy NOTIFY stateChanged)
        Q_PROPERTY(double rmsRA READ rmsRA NOTIFY rmsChanged)
        Q_PROPERTY(double rmsDE READ rmsDE NOTIFY rmsChanged)
        Q_PROPERTY(double rmsTotal READ rmsTotal NOTIFY rmsChanged)

    public:
        explicit GuideBridge(QObject *parent = nullptr);

        bool guiding() const
        {
            return m_Guiding;
        }
        bool busy() const
        {
            return m_Busy;
        }
        double rmsRA() const
        {
            return m_RmsRA;
        }
        double rmsDE() const
        {
            return m_RmsDE;
        }
        double rmsTotal() const;

        Q_INVOKABLE bool guide();
        Q_INVOKABLE bool calibrate();
        Q_INVOKABLE bool dither();
        Q_INVOKABLE bool abort();

        /**
         * The guiding settings as fields, as FocusBridge::settings(): the guide frames, the calibration, the
         * dithering and the internal guider. Keys starting with "kcfg_" are KStars options.
         */
        QVariantList settings() const;
        Q_INVOKABLE QString setSetting(const QString &key, const QVariant &value);

    Q_SIGNALS:
        void settingsChanged();
        void stateChanged();
        void rmsChanged();

    protected:
        void connectModule(QObject *module) override;
        void clear() override;

    private:
        Ekos::Guide *guideModule() const;
        void setState(int state);

        bool m_Guiding {false};
        bool m_Busy {false};
        double m_RmsRA {0};
        double m_RmsDE {0};
};

/**
 * @brief Exposes the Ekos Focus module: HFR, focuser position, autofocus and manual moves.
 *
 * Ekos has one focuser per optical train. The bridge follows one train at a time: the main one, the train
 * of the first focuser, until another is chosen with setTrain().
 */
class FocusBridge : public ModuleBridge
{
        Q_OBJECT
        Q_PROPERTY(bool busy READ busy NOTIFY stateChanged)
        Q_PROPERTY(bool autofocusRunning READ autofocusRunning NOTIFY stateChanged)
        Q_PROPERTY(QString train READ train WRITE setTrain NOTIFY stateChanged)
        Q_PROPERTY(QStringList trains READ trains NOTIFY trainsChanged)
        /**
         * The autofocus settings of the followed train, as fields: key, label, group, kind ("choice", "number",
         * "integer" or "bool"), value, enabled, and items for a choice, min, max and decimals for a number.
         */
        Q_PROPERTY(QVariantList settings READ settings NOTIFY settingsChanged)
        Q_PROPERTY(double hfr READ hfr NOTIFY measurementChanged)
        Q_PROPERTY(int position READ position NOTIFY measurementChanged)
        Q_PROPERTY(bool hasTemperature READ hasTemperature NOTIFY measurementChanged)
        Q_PROPERTY(double temperature READ temperature NOTIFY measurementChanged)
        Q_PROPERTY(QVariantList curve READ curve NOTIFY curveChanged)
        Q_PROPERTY(QVariantList history READ history NOTIFY measurementChanged)
        Q_PROPERTY(QString lastResult READ lastResult NOTIFY stateChanged)
        /** The frames of the followed train's focuser, served as "image://ekos/focus/...". */
        Q_PROPERTY(EkosQuick::ImageBridge *image READ image CONSTANT)
        /** True while frames are captured in a loop, to focus by hand. */
        Q_PROPERTY(bool framing READ framing NOTIFY stateChanged)

    public:
        explicit FocusBridge(QObject *parent = nullptr);

        ImageBridge *image() const
        {
            return m_Image;
        }
        bool framing() const
        {
            return m_Framing;
        }

        bool busy() const
        {
            return m_Busy;
        }
        bool autofocusRunning() const
        {
            return m_AutofocusRunning;
        }
        QString train() const
        {
            return m_Train;
        }
        /** Follows another optical train, forgetting the measurements of the previous one. */
        void setTrain(const QString &train);
        /** The optical trains that have a focuser. */
        QStringList trains() const;
        double hfr() const
        {
            return m_HFR;
        }
        int position() const
        {
            return m_Position;
        }
        bool hasTemperature() const
        {
            return m_HasTemperature;
        }
        double temperature() const
        {
            return m_Temperature;
        }
        /** Points of the current or last autofocus run, as {position, hfr} maps. */
        QVariantList curve() const
        {
            return m_Curve;
        }
        /** Latest HFR values, oldest first. */
        QVariantList history() const
        {
            return m_History;
        }
        QString lastResult() const
        {
            return m_LastResult;
        }

        Q_INVOKABLE bool autoFocus();
        /** Captures one frame and measures its HFR. */
        Q_INVOKABLE bool capture();
        /** Moves the focuser inward by steps, or by the default step size when steps is 0 or less. */
        Q_INVOKABLE bool focusIn(int steps = 0);
        Q_INVOKABLE bool focusOut(int steps = 0);
        Q_INVOKABLE void abort();
        /** Captures frames in a loop and measures each one, until abort(). */
        Q_INVOKABLE bool startFraming();

        QVariantList settings() const;
        /** Changes one autofocus setting of the followed train. Returns why it failed, or an empty string. */
        Q_INVOKABLE QString setSetting(const QString &key, const QVariant &value);

    Q_SIGNALS:
        void stateChanged();
        void measurementChanged();
        void curveChanged();
        void trainsChanged();
        void settingsChanged();

    protected:
        void connectModule(QObject *module) override;
        void clear() override;

    private:
        Ekos::FocusModule *focusModule() const;
        /** The Focus instance of the followed train. */
        Ekos::Focus *currentFocuser() const;
        /** Follows the settings of every focuser, including those added since. */
        void connectFocusers();
        /** A focuser has a new frame: show it if it is the followed one. */
        void focusImageReceived(const QSharedPointer<FITSView> &view);
        /** True if an event of trainName concerns the train the bridge follows. */
        bool follows(const QString &trainName);
        void setState(int state);

        QString m_Train;
        QSet<QString> m_KnownTrains;
        bool m_Busy {false};
        bool m_AutofocusRunning {false};
        double m_HFR {0};
        int m_Position {0};
        bool m_HasTemperature {false};
        double m_Temperature {0};
        QVariantList m_Curve;
        QVariantList m_History;
        QString m_LastResult;
        ImageBridge *m_Image {nullptr};
        bool m_Framing {false};
};

/** Exposes the Ekos Scheduler: the night's jobs, the astronomical night and the scheduler controls. */
class SchedulerBridge : public ModuleBridge
{
        Q_OBJECT
        Q_PROPERTY(State state READ state NOTIFY stateChanged)
        Q_PROPERTY(bool running READ running NOTIFY stateChanged)
        Q_PROPERTY(QString currentTarget READ currentTarget NOTIFY stateChanged)
        Q_PROPERTY(QVariantList jobs READ jobs NOTIFY jobsChanged)
        Q_PROPERTY(QDateTime dusk READ dusk NOTIFY nightChanged)
        Q_PROPERTY(QDateTime dawn READ dawn NOTIFY nightChanged)
        Q_PROPERTY(bool nightInProgress READ nightInProgress NOTIFY nightChanged)
        Q_PROPERTY(QVariantMap nightSettings READ nightSettings NOTIFY nightChanged)
        /**
         * The altitude of each job through the current or next night, in degrees: one map per job, in the order
         * of jobs, with name and values, one value every altitudeStep minutes from altitudeStart.
         */
        Q_PROPERTY(QVariantList altitudes READ altitudes NOTIFY altitudesChanged)
        /** The Moon over the same night: values (altitudes) and illumination (0 to 1). */
        Q_PROPERTY(QVariantMap moon READ moon NOTIFY altitudesChanged)
        Q_PROPERTY(QDateTime altitudeStart READ altitudeStart NOTIFY altitudesChanged)
        Q_PROPERTY(int altitudeStep READ altitudeStep CONSTANT)

    public:
        /** Same values as Ekos::SchedulerState. */
        enum State
        {
            Idle,
            Startup,
            Running,
            Paused,
            Shutdown,
            Aborted,
            Loading
        };
        Q_ENUM(State)

        explicit SchedulerBridge(QObject *parent = nullptr);

        State state() const
        {
            return m_State;
        }
        bool running() const
        {
            return m_State == Startup || m_State == Running || m_State == Shutdown;
        }
        QString currentTarget() const
        {
            return m_CurrentTarget;
        }
        /**
         * The jobs in schedule order. Each is a map with name, status (text), state (Ekos::SchedulerJobStatus),
         * altitude, startup and end (text, as the Scheduler shows them), startTime and endTime (invalid when
         * the job has no schedule), progress (0-1), frames ("done/total"), repeats, minAltitude, sequence.
         */
        QVariantList jobs() const
        {
            return m_Jobs;
        }
        /**
         * The next astronomical dusk and dawn. While the night is in progress dawn comes first, and
         * nightInProgress is true.
         */
        QDateTime dusk() const
        {
            return m_Dusk;
        }
        QDateTime dawn() const
        {
            return m_Dawn;
        }
        bool nightInProgress() const
        {
            return m_Dawn.isValid() && m_Dusk.isValid() && m_Dawn < m_Dusk;
        }
        QVariantList altitudes() const
        {
            return m_Altitudes;
        }
        QVariantMap moon() const
        {
            return m_Moon;
        }
        QDateTime altitudeStart() const
        {
            return m_AltitudeStart;
        }
        int altitudeStep() const
        {
            return AltitudeStepMinutes;
        }

        Q_INVOKABLE void start();
        Q_INVOKABLE void stop();
        /** Pauses after the current job. */
        Q_INVOKABLE void pause();
        /** Loads an .esl schedule. */
        Q_INVOKABLE bool loadSchedule(const QUrl &fileUrl);
        /** Re-evaluates the jobs, to update their times. */
        Q_INVOKABLE void evaluate();
        /** Recomputes dusk and dawn for the current KStars time and location. */
        Q_INVOKABLE void updateNight();

        /**
         * A job as a map, for the job editor: name, ra and dec (J2000, as text), sequence (a path),
         * minAltitude (0 for none), moonSeparation (0 for none), twilight, track, focus, align, guide (bools),
         * completion ("once", "repeat", "loop" or "until") and repeats, startup ("asap" or "at"), startTime and
         * finishTime (local "yyyy-MM-dd HH:mm", as the Scheduler shows them). A new job has defaults for every value.
         */
        Q_INVOKABLE QVariantMap jobSettings(int index) const;
        /**
         * Adds a job (index -1) or replaces the job at index, keeping its place in the list. The target is
         * looked up by name in the KStars catalogs; when editing, an unknown name keeps the job's coordinates.
         * Returns an empty string on success, or why it failed.
         */
        Q_INVOKABLE QString saveJob(int index, const QVariantMap &settings);
        Q_INVOKABLE QString removeJob(int index);
        /** Saves the jobs as an .esl schedule. */
        Q_INVOKABLE QString saveSchedule(const QUrl &fileUrl);

        /**
         * The night settings: duskOffset and dawnOffset (hours), preDawn (minutes), startupProcedure and
         * shutdownProcedure (run the startup and shutdown queues: unpark, park, covers...), rememberProgress.
         */
        QVariantMap nightSettings() const;
        Q_INVOKABLE void setNightSetting(const QString &key, const QVariant &value);

    Q_SIGNALS:
        void stateChanged();
        void jobsChanged();
        void nightChanged();
        void altitudesChanged();

    protected:
        void connectModule(QObject *module) override;
        void clear() override;

    private:
        Ekos::Scheduler *scheduler() const;
        void setState(int state);
        void setJobs(const QJsonArray &jobs);

        State m_State {Idle};
        QString m_CurrentTarget;
        QVariantList m_Jobs;
        QDateTime m_Dusk, m_Dawn;
        /** Target coordinates of each job (J2000 hours and degrees), for the altitude curves. */
        QList<QPair<double, double>> m_JobCoords;
        QVariantList m_Altitudes;
        QVariantMap m_Moon;
        QDateTime m_AltitudeStart;
        static constexpr int AltitudeStepMinutes = 10;
        void updateAltitudes();
};

}
