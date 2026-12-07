/*
    SPDX-FileCopyrightText: 2026 Eros Fabbri

    SPDX-License-Identifier: GPL-2.0-or-later
*/

#include "modulebridges.h"

#include "ekos/align/align.h"
#include "ekos/capture/capture.h"
#include "ekos/guide/guide.h"
#include "ekos/mount/mount.h"
#include "indi/indimount.h"
#include "skypoint.h"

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

}
