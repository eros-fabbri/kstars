/*
    SPDX-FileCopyrightText: 2026 Eros Fabbri

    SPDX-License-Identifier: GPL-2.0-or-later
*/

#include "modulebridges.h"

#include "ekos/align/align.h"
#include "ekos/capture/capture.h"
#include "ekos/focus/focus.h"
#include "ekos/focus/focusmodule.h"
#include "ekos/guide/guide.h"
#include "ekos/mount/mount.h"
#include "ekos/scheduler/scheduler.h"
#include "ekos/scheduler/schedulerjob.h"
#include "ekos/scheduler/schedulermodulestate.h"
#include "ekos/scheduler/schedulerprocess.h"
#include "indi/indimount.h"
#include "skypoint.h"

#include <QJsonObject>
#include <QTime>
#include <QUrl>

#include <cmath>

namespace EkosQuick
{

ModuleBridge::ModuleBridge(QObject *parent) : QObject(parent)
{
}

void ModuleBridge::attach(QObject *module)
{
    if (module == m_Module)
        return;

    if (m_Module)
        m_Module->disconnect(this);

    m_Module = module;
    clear();
    setStatusText(module ? tr("Idle") : QString());

    if (module)
    {
        // Ekos deletes its modules when it stops: the bridge then becomes unavailable. A widget emits
        // destroyed() before QPointer is cleared, so clear it here for available() to be false already.
        connect(module, &QObject::destroyed, this, [this]()
        {
            m_Module = nullptr;
            clear();
            setStatusText(QString());
            Q_EMIT availableChanged();
        });
        connectModule(module);
    }

    Q_EMIT availableChanged();
}

void ModuleBridge::setStatusText(const QString &text)
{
    if (text == m_StatusText)
        return;

    m_StatusText = text;
    Q_EMIT statusTextChanged();
}

// Mount

MountBridge::MountBridge(QObject *parent) : ModuleBridge(parent)
{
}

Ekos::Mount *MountBridge::mount() const
{
    return qobject_cast<Ekos::Mount *>(m_Module.data());
}

void MountBridge::connectModule(QObject *module)
{
    auto mountModule = qobject_cast<Ekos::Mount *>(module);
    if (mountModule == nullptr)
        return;

    connect(mountModule, &Ekos::Mount::newStatus, this, [this](ISD::Mount::Status status)
    {
        setState(status);
    });

    connect(mountModule, &Ekos::Mount::newCoords, this,
            [this](const SkyPoint & position, ISD::Mount::PierSide side, const dms & ha)
    {
        m_RA = position.ra().toHMSString();
        m_Dec = position.dec().toDMSString();
        m_Alt = position.alt().toDMSString();
        m_Az = position.az().toDMSString();
        m_HourAngle = ha.toHMSString();
        switch (side)
        {
            case ISD::Mount::PIER_EAST:
                m_PierSide = tr("East");
                break;
            case ISD::Mount::PIER_WEST:
                m_PierSide = tr("West");
                break;
            default:
                m_PierSide = tr("Unknown");
                break;
        }
        Q_EMIT coordsChanged();
    });

    setState(mountModule->status());
}

void MountBridge::clear()
{
    m_RA.clear();
    m_Dec.clear();
    m_Alt.clear();
    m_Az.clear();
    m_HourAngle.clear();
    m_PierSide.clear();
    m_Parked = m_Tracking = m_Slewing = false;
    Q_EMIT coordsChanged();
    Q_EMIT stateChanged();
}

void MountBridge::setState(int status)
{
    const auto mountStatus = static_cast<ISD::Mount::Status>(status);
    m_Parked = mountStatus == ISD::Mount::MOUNT_PARKED;
    m_Tracking = mountStatus == ISD::Mount::MOUNT_TRACKING;
    m_Slewing = mountStatus == ISD::Mount::MOUNT_SLEWING || mountStatus == ISD::Mount::MOUNT_MOVING
                || mountStatus == ISD::Mount::MOUNT_PARKING;
    setStatusText(ISD::Mount::getMountStatusString(mountStatus));
    Q_EMIT stateChanged();
}

bool MountBridge::canPark() const
{
    auto mountModule = mount();
    return mountModule && mountModule->canPark();
}

bool MountBridge::gotoTarget(const QString &name)
{
    auto mountModule = mount();
    return mountModule && !name.trimmed().isEmpty() && mountModule->gotoTarget(name.trimmed());
}

bool MountBridge::park()
{
    auto mountModule = mount();
    return mountModule && mountModule->park();
}

bool MountBridge::unpark()
{
    auto mountModule = mount();
    return mountModule && mountModule->unpark();
}

bool MountBridge::abort()
{
    auto mountModule = mount();
    return mountModule && mountModule->abort();
}

void MountBridge::setTracking(bool enabled)
{
    if (auto mountModule = mount())
        mountModule->setTrackEnabled(enabled);
}

// Capture

CaptureBridge::CaptureBridge(QObject *parent) : ModuleBridge(parent)
{
    m_ProgressTimer.setInterval(1000);
    connect(&m_ProgressTimer, &QTimer::timeout, this, &CaptureBridge::refreshProgress);
}

Ekos::Capture *CaptureBridge::capture() const
{
    return qobject_cast<Ekos::Capture *>(m_Module.data());
}

void CaptureBridge::connectModule(QObject *module)
{
    auto captureModule = qobject_cast<Ekos::Capture *>(module);
    if (captureModule == nullptr)
        return;

    connect(captureModule, &Ekos::Capture::newStatus, this,
            [this](Ekos::CaptureState state, const QString &, int)
    {
        setState(state);
        refreshProgress();
    });

    m_ProgressTimer.start();
    refreshProgress();
}

void CaptureBridge::clear()
{
    m_ProgressTimer.stop();
    m_Running = m_Paused = false;
    m_Camera.clear();
    m_TargetName.clear();
    m_Remaining.clear();
    m_ActiveJob.clear();
    m_Progress = 0;
    m_JobCount = m_PendingJobCount = 0;
    Q_EMIT stateChanged();
    Q_EMIT progressChanged();
    Q_EMIT targetNameChanged();
}

void CaptureBridge::setState(int state)
{
    const auto captureState = static_cast<Ekos::CaptureState>(state);
    m_Paused = captureState == Ekos::CAPTURE_PAUSED || captureState == Ekos::CAPTURE_PAUSE_PLANNED;
    m_Running = captureState != Ekos::CAPTURE_IDLE && captureState != Ekos::CAPTURE_ABORTED
                && captureState != Ekos::CAPTURE_COMPLETE && captureState != Ekos::CAPTURE_PAUSED;
    setStatusText(Ekos::getCaptureStatusString(captureState));
    Q_EMIT stateChanged();
}

void CaptureBridge::refreshProgress()
{
    auto captureModule = capture();
    if (captureModule == nullptr)
        return;

    m_Camera = captureModule->camera();
    const QString targetName = captureModule->getTargetName();
    if (targetName != m_TargetName)
    {
        m_TargetName = targetName;
        Q_EMIT targetNameChanged();
    }
    m_JobCount = captureModule->getJobCount();
    m_PendingJobCount = captureModule->getPendingJobCount();
    m_Progress = m_JobCount > 0 ? captureModule->getProgressPercentage() : 0;

    const int remainingSeconds = m_Running ? captureModule->getOverallRemainingTime() : 0;
    m_Remaining = remainingSeconds > 0 ? QTime(0, 0).addSecs(remainingSeconds).toString("hh:mm:ss") : QString();

    const int jobID = captureModule->getActiveJobID();
    if (m_Running && jobID >= 0)
        m_ActiveJob = tr("%1 · %2 of %3").arg(captureModule->getJobFilterName(jobID))
                      .arg(captureModule->getJobImageProgress(jobID))
                      .arg(captureModule->getJobImageCount(jobID));
    else
        m_ActiveJob.clear();

    Q_EMIT progressChanged();
}

void CaptureBridge::setTargetName(const QString &name)
{
    auto captureModule = capture();
    if (captureModule == nullptr || name == m_TargetName)
        return;

    captureModule->setTargetName(name);
    m_TargetName = name;
    Q_EMIT targetNameChanged();
}

void CaptureBridge::start()
{
    auto captureModule = capture();
    if (captureModule == nullptr)
        return;

    // toggleSequence() resumes a paused sequence; start() would restart it.
    if (m_Paused)
        captureModule->toggleSequence();
    else
        captureModule->start();
}

void CaptureBridge::pause()
{
    if (auto captureModule = capture())
        captureModule->pause();
}

void CaptureBridge::abort()
{
    if (auto captureModule = capture())
        captureModule->abort();
}

bool CaptureBridge::loadSequence(const QUrl &fileUrl)
{
    auto captureModule = capture();
    return captureModule && fileUrl.isLocalFile() && captureModule->loadSequenceQueue(fileUrl.toLocalFile());
}

// Align

AlignBridge::AlignBridge(QObject *parent) : ModuleBridge(parent)
{
}

Ekos::Align *AlignBridge::align() const
{
    return qobject_cast<Ekos::Align *>(m_Module.data());
}

void AlignBridge::connectModule(QObject *module)
{
    auto alignModule = qobject_cast<Ekos::Align *>(module);
    if (alignModule == nullptr)
        return;

    connect(alignModule, &Ekos::Align::newStatus, this, [this](Ekos::AlignState state)
    {
        setState(state);
    });
    connect(alignModule, &Ekos::Align::newSolution, this, [this](const QVariantMap & solution)
    {
        m_Solution = solution;
        Q_EMIT solutionChanged();
    });

    alignModule->setSolverAction(m_SolverAction);
    setState(alignModule->status());
}

void AlignBridge::clear()
{
    m_Busy = false;
    m_Solution.clear();
    Q_EMIT stateChanged();
    Q_EMIT solutionChanged();
}

void AlignBridge::setState(int state)
{
    const auto alignState = static_cast<Ekos::AlignState>(state);
    m_Busy = alignState == Ekos::ALIGN_PROGRESS || alignState == Ekos::ALIGN_SYNCING
             || alignState == Ekos::ALIGN_SLEWING || alignState == Ekos::ALIGN_ROTATING;
    setStatusText(Ekos::getAlignStatusString(alignState));
    Q_EMIT stateChanged();
}

void AlignBridge::setSolverAction(int action)
{
    if (action < SyncAction || action > NothingAction || action == m_SolverAction)
        return;

    m_SolverAction = action;
    if (auto alignModule = align())
        alignModule->setSolverAction(action);
    Q_EMIT solverActionChanged();
}

QString AlignBridge::solutionRA() const
{
    return m_Solution.value("ra").toString();
}

QString AlignBridge::solutionDec() const
{
    return m_Solution.value("de").toString();
}

double AlignBridge::positionAngle() const
{
    return m_Solution.value("PA").toDouble();
}

double AlignBridge::pixelScale() const
{
    return m_Solution.value("pix").toDouble();
}

QString AlignBridge::fieldOfView() const
{
    return m_Solution.value("fov").toString();
}

double AlignBridge::targetError() const
{
    return m_Solution.value("targetDiff").toDouble();
}

bool AlignBridge::captureAndSolve()
{
    auto alignModule = align();
    return alignModule && alignModule->captureAndSolve();
}

void AlignBridge::abort()
{
    if (auto alignModule = align())
        alignModule->abort();
}

// Guide

GuideBridge::GuideBridge(QObject *parent) : ModuleBridge(parent)
{
}

Ekos::Guide *GuideBridge::guideModule() const
{
    return qobject_cast<Ekos::Guide *>(m_Module.data());
}

void GuideBridge::connectModule(QObject *module)
{
    auto guide = qobject_cast<Ekos::Guide *>(module);
    if (guide == nullptr)
        return;

    connect(guide, &Ekos::Guide::newStatus, this, [this](Ekos::GuideState state)
    {
        setState(state);
    });
    connect(guide, &Ekos::Guide::newAxisSigma, this, [this](double ra, double de)
    {
        m_RmsRA = ra;
        m_RmsDE = de;
        Q_EMIT rmsChanged();
    });

    setState(guide->status());
}

void GuideBridge::clear()
{
    m_Guiding = m_Busy = false;
    m_RmsRA = m_RmsDE = 0;
    Q_EMIT stateChanged();
    Q_EMIT rmsChanged();
}

void GuideBridge::setState(int state)
{
    const auto guideState = static_cast<Ekos::GuideState>(state);
    m_Guiding = guideState == Ekos::GUIDE_GUIDING || guideState == Ekos::GUIDE_DITHERING
                || guideState == Ekos::GUIDE_DITHERING_SETTLE || guideState == Ekos::GUIDE_REACQUIRE;
    m_Busy = m_Guiding || guideState == Ekos::GUIDE_CALIBRATING || guideState == Ekos::GUIDE_CAPTURE
             || guideState == Ekos::GUIDE_LOOPING || guideState == Ekos::GUIDE_STAR_SELECT;
    setStatusText(Ekos::getGuideStatusString(guideState));
    Q_EMIT stateChanged();
}

double GuideBridge::rmsTotal() const
{
    return std::hypot(m_RmsRA, m_RmsDE);
}

bool GuideBridge::guide()
{
    auto guide = guideModule();
    return guide && guide->guide();
}

bool GuideBridge::calibrate()
{
    auto guide = guideModule();
    return guide && guide->calibrate();
}

bool GuideBridge::dither()
{
    auto guide = guideModule();
    return guide && guide->dither();
}

bool GuideBridge::abort()
{
    auto guide = guideModule();
    return guide && guide->abort();
}

////////////////////////////////////////////////////////////////////////////
// Focus
////////////////////////////////////////////////////////////////////////////

namespace
{
// How many HFR values the focus history keeps.
constexpr int FocusHistoryLength = 120;
}

FocusBridge::FocusBridge(QObject *parent) : ModuleBridge(parent)
{
}

Ekos::FocusModule *FocusBridge::focusModule() const
{
    return qobject_cast<Ekos::FocusModule *>(m_Module.data());
}

bool FocusBridge::follows(const QString &trainName)
{
    // Until the bridge knows the main train, it follows the first train it hears about.
    if (m_Train.isEmpty() && !trainName.isEmpty())
    {
        m_Train = trainName;
        Q_EMIT stateChanged();
    }
    return trainName.isEmpty() || trainName == m_Train;
}

void FocusBridge::connectModule(QObject *module)
{
    auto focus = qobject_cast<Ekos::FocusModule *>(module);
    if (focus == nullptr)
        return;

    // Do not use mainFocuser(): it creates a focuser when there is none yet.
    if (focus->focuserCount() > 0)
        m_Train = focus->focuser(0)->opticalTrain();

    connect(focus, &Ekos::FocusModule::newStatus, this, [this](Ekos::FocusState state, const QString & trainName)
    {
        if (follows(trainName))
            setState(state);
    });
    connect(focus, &Ekos::FocusModule::newHFR, this, [this](double hfr, int position, bool inAutofocus,
            const QString & trainName)
    {
        if (!follows(trainName))
            return;

        m_HFR = hfr;
        if (position >= 0)
            m_Position = position;
        // A failed measurement is reported with a negative HFR.
        if (hfr > 0)
        {
            m_History.append(hfr);
            while (m_History.size() > FocusHistoryLength)
                m_History.removeFirst();
            if (inAutofocus)
            {
                m_Curve.append(QVariantMap{{QStringLiteral("position"), position}, {QStringLiteral("hfr"), hfr}});
                Q_EMIT curveChanged();
            }
        }
        Q_EMIT measurementChanged();
    });
    connect(focus, &Ekos::FocusModule::newFocusTemperatureDelta, this, [this](double, double absTemperature,
            const QString & trainName)
    {
        if (!follows(trainName))
            return;
        m_HasTemperature = !std::isnan(absTemperature) && absTemperature > -273;
        m_Temperature = absTemperature;
        Q_EMIT measurementChanged();
    });
    connect(focus, &Ekos::FocusModule::autofocusStarting, this, [this](double, const QString &, Ekos::AutofocusReason,
            const QString &, const QString & trainName)
    {
        if (!follows(trainName))
            return;
        m_Curve.clear();
        m_AutofocusRunning = true;
        m_LastResult.clear();
        Q_EMIT curveChanged();
        Q_EMIT stateChanged();
    });
    connect(focus, &Ekos::FocusModule::autofocusComplete, this, [this](double, const QString &, const QString &,
            const bool, const QString &, const QString &, const QString & trainName)
    {
        if (!follows(trainName))
            return;
        m_AutofocusRunning = false;
        m_LastResult = tr("Autofocus complete at position %1, HFR %2")
                       .arg(m_Position).arg(m_HFR, 0, 'f', 2);
        Q_EMIT stateChanged();
    });
    connect(focus, &Ekos::FocusModule::autofocusAborted, this, [this](const QString &, const QString &, const bool,
            const Ekos::AutofocusFailReason, const QString & failInfo, const QString & trainName)
    {
        if (!follows(trainName))
            return;
        m_AutofocusRunning = false;
        m_LastResult = failInfo.isEmpty() ? tr("Autofocus failed") : tr("Autofocus failed: %1").arg(failInfo);
        Q_EMIT stateChanged();
    });

    if (!m_Train.isEmpty())
        setState(focus->status(m_Train));
    Q_EMIT stateChanged();
}

void FocusBridge::clear()
{
    m_Train.clear();
    m_Busy = m_AutofocusRunning = false;
    m_HFR = 0;
    m_Position = 0;
    m_HasTemperature = false;
    m_Temperature = 0;
    m_Curve.clear();
    m_History.clear();
    m_LastResult.clear();
    Q_EMIT stateChanged();
    Q_EMIT measurementChanged();
    Q_EMIT curveChanged();
}

void FocusBridge::setState(int state)
{
    const auto focusState = static_cast<Ekos::FocusState>(state);
    m_Busy = focusState == Ekos::FOCUS_PROGRESS || focusState == Ekos::FOCUS_FRAMING
             || focusState == Ekos::FOCUS_WAITING || focusState == Ekos::FOCUS_CHANGING_FILTER;
    if (!m_Busy)
        m_AutofocusRunning = false;
    setStatusText(Ekos::getFocusStatusString(focusState));
    Q_EMIT stateChanged();
}

bool FocusBridge::autoFocus()
{
    auto focus = focusModule();
    return focus && !m_Train.isEmpty() && focus->start(m_Train);
}

bool FocusBridge::capture()
{
    auto focus = focusModule();
    return focus && !m_Train.isEmpty() && focus->capture(m_Train);
}

bool FocusBridge::focusIn(int steps)
{
    auto focus = focusModule();
    return focus && !m_Train.isEmpty() && focus->focusIn(m_Train, steps > 0 ? steps : -1);
}

bool FocusBridge::focusOut(int steps)
{
    auto focus = focusModule();
    return focus && !m_Train.isEmpty() && focus->focusOut(m_Train, steps > 0 ? steps : -1);
}

void FocusBridge::abort()
{
    auto focus = focusModule();
    if (focus && !m_Train.isEmpty())
        focus->abort(m_Train);
}

////////////////////////////////////////////////////////////////////////////
// Scheduler
////////////////////////////////////////////////////////////////////////////

SchedulerBridge::SchedulerBridge(QObject *parent) : ModuleBridge(parent)
{
    updateNight();
}

Ekos::Scheduler *SchedulerBridge::scheduler() const
{
    return qobject_cast<Ekos::Scheduler *>(m_Module.data());
}

void SchedulerBridge::connectModule(QObject *module)
{
    auto scheduler = qobject_cast<Ekos::Scheduler *>(module);
    if (scheduler == nullptr)
        return;

    connect(scheduler, &Ekos::Scheduler::newStatus, this, [this](Ekos::SchedulerState state)
    {
        setState(state);
    });
    connect(scheduler, &Ekos::Scheduler::newTarget, this, [this](const QString & target)
    {
        m_CurrentTarget = target;
        Q_EMIT stateChanged();
    });
    connect(scheduler, &Ekos::Scheduler::jobsUpdated, this, &SchedulerBridge::setJobs);

    setState(scheduler->moduleState()->schedulerState());
    setJobs(scheduler->moduleState()->getJSONJobs());
    updateNight();
}

void SchedulerBridge::clear()
{
    m_State = Idle;
    m_CurrentTarget.clear();
    m_Jobs.clear();
    Q_EMIT stateChanged();
    Q_EMIT jobsChanged();
}

void SchedulerBridge::setState(int state)
{
    m_State = static_cast<State>(state);
    if (!running())
        m_CurrentTarget.clear();

    static const QStringList names =
    {
        tr("Idle"), tr("Starting up"), tr("Running"), tr("Paused"), tr("Shutting down"), tr("Aborted"), tr("Loading")
    };
    setStatusText(names.value(state));
    Q_EMIT stateChanged();
}

void SchedulerBridge::setJobs(const QJsonArray &jobs)
{
    m_Jobs.clear();
    for (const auto &value : jobs)
    {
        const QJsonObject job = value.toObject();
        const int state = job[QStringLiteral("state")].toInt();
        const int required = job[QStringLiteral("sequenceCount")].toInt();
        const int completed = job[QStringLiteral("completedCount")].toInt();

        QString status = Ekos::SchedulerJob::jobStatusString(static_cast<Ekos::SchedulerJobStatus>(state));
        // The Scheduler names states in capitals ("SCHEDULED"): show them as words.
        if (!status.isEmpty())
            status = status.at(0) + status.mid(1).toLower();

        const auto text = [&job](const char *key)
        {
            const QString value = job[QLatin1String(key)].toString();
            return value == QLatin1String("--") ? QString() : value;
        };
        // Invalid when the job has no schedule.
        const auto time = [&text](const char *key)
        {
            return QDateTime::fromString(text(key), Qt::ISODate);
        };

        m_Jobs.append(QVariantMap
        {
            {QStringLiteral("name"), job[QStringLiteral("name")].toString()},
            {QStringLiteral("state"), state},
            {QStringLiteral("status"), status},
            {QStringLiteral("altitude"), job[QStringLiteral("altitude")].toDouble()},
            {QStringLiteral("startup"), text("startupFormatted")},
            {QStringLiteral("end"), text("endFormatted")},
            {QStringLiteral("startTime"), time("startupTime")},
            {QStringLiteral("endTime"), time("completionTime")},
            {QStringLiteral("progress"), required > 0 ? qBound(0.0, double(completed) / required, 1.0) : 0.0},
            {QStringLiteral("frames"), QString("%1/%2").arg(completed).arg(required)},
            {QStringLiteral("repeats"), job[QStringLiteral("repeatsRequired")].toInt()},
            {QStringLiteral("minAltitude"), job[QStringLiteral("minAltitude")].toDouble()},
            {QStringLiteral("sequence"), QUrl(job[QStringLiteral("sequence")].toString()).fileName()},
        });
    }
    Q_EMIT jobsChanged();
}

void SchedulerBridge::updateNight()
{
    QDateTime dawn, dusk;
    Ekos::SchedulerModuleState::calculateDawnDusk(QDateTime(), dawn, dusk);
    if (dawn == m_Dawn && dusk == m_Dusk)
        return;
    m_Dawn = dawn;
    m_Dusk = dusk;
    Q_EMIT nightChanged();
}

void SchedulerBridge::start()
{
    if (auto scheduler = this->scheduler())
        scheduler->process()->start();
}

void SchedulerBridge::stop()
{
    if (auto scheduler = this->scheduler())
        scheduler->process()->stop();
}

void SchedulerBridge::pause()
{
    if (auto scheduler = this->scheduler())
        scheduler->process()->setPaused();
}

bool SchedulerBridge::loadSchedule(const QUrl &fileUrl)
{
    auto scheduler = this->scheduler();
    return scheduler && fileUrl.isLocalFile() && scheduler->process()->loadScheduler(fileUrl.toLocalFile());
}

void SchedulerBridge::evaluate()
{
    if (auto scheduler = this->scheduler())
        scheduler->process()->startJobEvaluation();
    updateNight();
}

}
