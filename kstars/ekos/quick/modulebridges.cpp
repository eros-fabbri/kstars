/*
    SPDX-FileCopyrightText: 2026 Eros Fabbri

    SPDX-License-Identifier: GPL-2.0-or-later
*/

#include "modulebridges.h"

#include "ekos/align/align.h"
#include "ekos/align/polaralignmentassistant.h"
#include "ekos/capture/camera.h"
#include "ekos/capture/capture.h"
#include "ekos/capture/sequencejob.h"
#include "ekos/focus/focus.h"
#include "ekos/focus/focusmodule.h"
#include "ekos/guide/guide.h"
#include "ekos/mount/mount.h"
#include "ekos/scheduler/scheduler.h"
#include "ekos/scheduler/schedulerjob.h"
#include "ekos/scheduler/schedulermodulestate.h"
#include "ekos/scheduler/schedulerprocess.h"
#include "ekos/scheduler/schedulerutils.h"
#include "fitsviewer/fitsview.h"
#include "indi/indimount.h"
#include "kstarsdata.h"
#include "Options.h"
#include "skycomponents/skymapcomposite.h"
#include "skyobjects/ksmoon.h"
#include "skyobjects/skyobject.h"
#include "skypoint.h"

#include <QCheckBox>
#include <QDateTimeEdit>
#include <QWidget>
#include <QComboBox>
#include <QDoubleSpinBox>
#include <QFileInfo>
#include <QJsonObject>
#include <QSpinBox>
#include <QTextDocumentFragment>
#include <QTime>
#include <QUrl>

#include <cmath>
#include <memory>

namespace
{
/** How scheduler job times are exchanged with QML: local time, to the minute. */
const QString JobTimeFormat = QStringLiteral("yyyy-MM-dd HH:mm");
}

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

void ModuleBridge::noteState(int state, bool failure, const QString &text)
{
    const bool entered = state != m_LastState;
    m_LastState = state;
    if (failure && entered && QDateTime::currentMSecsSinceEpoch() > m_StopExpectedUntil)
        Q_EMIT alert(text);
}

void ModuleBridge::expectStop()
{
    // Long enough for the module to report the abort.
    m_StopExpectedUntil = QDateTime::currentMSecsSinceEpoch() + 15000;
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

    connect(mountModule, &Ekos::Mount::slewRateChanged, this, &MountBridge::slewRateChanged);
    connect(mountModule, &Ekos::Mount::newMeridianFlipText, this, [this](const QString & text)
    {
        m_FlipStatus = text;
        Q_EMIT flipStatusChanged();
    });
    m_FlipStatus = mountModule->meridianFlipStatusDescription();
    Q_EMIT flipStatusChanged();
    Q_EMIT safetyChanged();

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
    noteState(status, mountStatus == ISD::Mount::MOUNT_ERROR, tr("The mount reports an error."));
    Q_EMIT stateChanged();
    // The driver lists its speeds once connected.
    Q_EMIT slewRateChanged();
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

QStringList MountBridge::slewRates() const
{
    auto mountModule = mount();
    if (mountModule == nullptr || mountModule->activeMount() == nullptr)
        return {};
    return mountModule->activeMount()->slewRates();
}

int MountBridge::slewRate() const
{
    auto mountModule = mount();
    if (mountModule == nullptr || mountModule->activeMount() == nullptr)
        return -1;
    return mountModule->slewRate();
}

void MountBridge::setSlewRate(int index)
{
    auto mountModule = mount();
    if (mountModule && index >= 0 && index < slewRates().count())
        mountModule->setSlewRate(index);
}

void MountBridge::move(const QString &direction, bool start)
{
    auto mountModule = mount();
    if (mountModule == nullptr)
        return;

    const int command = start ? ISD::Mount::MOTION_START : ISD::Mount::MOTION_STOP;
    if (direction == QLatin1String("N"))
        mountModule->motionCommand(command, ISD::Mount::MOTION_NORTH, -1);
    else if (direction == QLatin1String("S"))
        mountModule->motionCommand(command, ISD::Mount::MOTION_SOUTH, -1);
    else if (direction == QLatin1String("W"))
        mountModule->motionCommand(command, -1, ISD::Mount::MOTION_WEST);
    else if (direction == QLatin1String("E"))
        mountModule->motionCommand(command, -1, ISD::Mount::MOTION_EAST);
}

QVariantMap MountBridge::safety() const
{
    auto mountModule = mount();
    if (mountModule == nullptr)
        return {};

    const QList<double> altitudes = mountModule->altitudeLimits();
    return
    {
        {QStringLiteral("flip"), mountModule->meridianFlipEnabled()},
        {QStringLiteral("flipOffset"), mountModule->meridianFlipValue()},
        {QStringLiteral("altitudeLimits"), mountModule->altitudeLimitsEnabled()},
        {QStringLiteral("minAltitude"), altitudes.value(0)},
        {QStringLiteral("maxAltitude"), altitudes.value(1, 90.0)},
        {QStringLiteral("haLimit"), mountModule->hourAngleLimitEnabled()},
        {QStringLiteral("maxHourAngle"), mountModule->hourAngleLimit()},
    };
}

void MountBridge::setSafety(const QString &key, const QVariant &value)
{
    auto mountModule = mount();
    if (mountModule == nullptr)
        return;

    if (key == QLatin1String("flip"))
        mountModule->setMeridianFlipValues(value.toBool(), mountModule->meridianFlipValue());
    else if (key == QLatin1String("flipOffset"))
        mountModule->setMeridianFlipValues(mountModule->meridianFlipEnabled(), qBound(0.0, value.toDouble(), 120.0));
    else if (key == QLatin1String("altitudeLimits"))
        mountModule->setAltitudeLimitsEnabled(value.toBool());
    else if (key == QLatin1String("minAltitude") || key == QLatin1String("maxAltitude"))
    {
        QList<double> altitudes = mountModule->altitudeLimits();
        if (altitudes.count() < 2)
            return;
        const double altitude = qBound(-90.0, value.toDouble(), 90.0);
        altitudes[key == QLatin1String("minAltitude") ? 0 : 1] = altitude;
        if (altitudes[0] >= altitudes[1])
            return;
        mountModule->setAltitudeLimits(altitudes);
    }
    else if (key == QLatin1String("haLimit"))
        mountModule->setHourAngleLimitEnabled(value.toBool());
    else if (key == QLatin1String("maxHourAngle"))
        mountModule->setHourAngleLimit(qBound(-2.0, value.toDouble(), 2.0));
    else
        return;

    Q_EMIT safetyChanged();
}

void MountBridge::stopMoving()
{
    auto mountModule = mount();
    if (mountModule == nullptr)
        return;
    mountModule->motionCommand(ISD::Mount::MOTION_STOP, ISD::Mount::MOTION_NORTH, ISD::Mount::MOTION_WEST);
    mountModule->motionCommand(ISD::Mount::MOTION_STOP, ISD::Mount::MOTION_SOUTH, ISD::Mount::MOTION_EAST);
}

// Settings as fields

namespace
{
/**
 * Describes the setting widget named name under root for a generic settings form: its kind, value and
 * range. Returns an empty map when there is no such widget.
 */
QVariantMap describeWidget(const QWidget *root, const QString &name, const QString &label, const QString &group)
{
    QVariantMap field
    {
        {QStringLiteral("key"), name},
        {QStringLiteral("label"), label},
        {QStringLiteral("group"), group},
    };

    if (auto combo = root->findChild<QComboBox *>(name))
    {
        QStringList items;
        for (int i = 0; i < combo->count(); ++i)
            items << combo->itemText(i);
        field[QStringLiteral("kind")] = QStringLiteral("choice");
        field[QStringLiteral("items")] = items;
        field[QStringLiteral("value")] = combo->currentText();
        field[QStringLiteral("enabled")] = combo->isEnabled() && combo->count() > 0;
    }
    else if (auto spin = root->findChild<QDoubleSpinBox *>(name))
    {
        field[QStringLiteral("kind")] = QStringLiteral("number");
        field[QStringLiteral("value")] = spin->value();
        field[QStringLiteral("min")] = spin->minimum();
        field[QStringLiteral("max")] = spin->maximum();
        field[QStringLiteral("decimals")] = spin->decimals();
        field[QStringLiteral("enabled")] = spin->isEnabled();
    }
    else if (auto spin = root->findChild<QSpinBox *>(name))
    {
        field[QStringLiteral("kind")] = QStringLiteral("integer");
        field[QStringLiteral("value")] = spin->value();
        field[QStringLiteral("min")] = spin->minimum();
        field[QStringLiteral("max")] = spin->maximum();
        field[QStringLiteral("enabled")] = spin->isEnabled();
    }
    else if (auto check = root->findChild<QCheckBox *>(name))
    {
        field[QStringLiteral("kind")] = QStringLiteral("bool");
        field[QStringLiteral("value")] = check->isChecked();
        field[QStringLiteral("enabled")] = check->isEnabled();
    }
    else
        return {};

    return field;
}

/**
 * Checks value against the widget named name under root and converts it to what its module's setAllSettings()
 * takes. Returns an invalid QVariant, and why in error, when the value does not fit.
 */
QVariant widgetValue(const QWidget *root, const QString &name, const QVariant &value, QString &error)
{
    if (auto combo = root->findChild<QComboBox *>(name))
    {
        if (combo->findText(value.toString()) < 0)
        {
            error = QObject::tr("%1 is not one of the choices.").arg(value.toString());
            return {};
        }
        return value.toString();
    }
    if (auto spin = root->findChild<QDoubleSpinBox *>(name))
    {
        bool ok = false;
        const double number = value.toDouble(&ok);
        if (!ok || number < spin->minimum() || number > spin->maximum())
        {
            error = QObject::tr("Enter a value between %1 and %2.").arg(spin->minimum()).arg(spin->maximum());
            return {};
        }
        return number;
    }
    if (auto spin = root->findChild<QSpinBox *>(name))
    {
        bool ok = false;
        const int number = value.toInt(&ok);
        if (!ok || number < spin->minimum() || number > spin->maximum())
        {
            error = QObject::tr("Enter a whole number between %1 and %2.").arg(spin->minimum()).arg(spin->maximum());
            return {};
        }
        return number;
    }
    if (root->findChild<QCheckBox *>(name))
        return value.toBool();

    error = QObject::tr("Unknown setting: %1.").arg(name);
    return {};
}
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
        // Job states and frame counts change with the capture state.
        Q_EMIT sequenceChanged();
    });
    connect(captureModule, &Ekos::Capture::sequenceChanged, this, &CaptureBridge::sequenceChanged);

    m_ProgressTimer.start();
    refreshProgress();
    Q_EMIT sequenceChanged();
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
    Q_EMIT sequenceChanged();
}

void CaptureBridge::setState(int state)
{
    const auto captureState = static_cast<Ekos::CaptureState>(state);
    m_Paused = captureState == Ekos::CAPTURE_PAUSED || captureState == Ekos::CAPTURE_PAUSE_PLANNED;
    m_Running = captureState != Ekos::CAPTURE_IDLE && captureState != Ekos::CAPTURE_ABORTED
                && captureState != Ekos::CAPTURE_COMPLETE && captureState != Ekos::CAPTURE_PAUSED;
    setStatusText(Ekos::getCaptureStatusString(captureState));
    noteState(state, captureState == Ekos::CAPTURE_ABORTED, tr("The capture sequence was aborted."));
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
    expectStop();
    if (auto captureModule = capture())
        captureModule->abort();
}

bool CaptureBridge::loadSequence(const QUrl &fileUrl)
{
    auto captureModule = capture();
    return captureModule && fileUrl.isLocalFile() && captureModule->loadSequenceQueue(fileUrl.toLocalFile());
}


Ekos::Camera *CaptureBridge::mainCamera() const
{
    auto captureModule = capture();
    // Capture::mainCamera() makes a throwaway camera when there is none: check first.
    if (captureModule == nullptr || captureModule->cameras().isEmpty())
        return nullptr;
    return captureModule->cameras().constFirst().data();
}

QVariantList CaptureBridge::sequence() const
{
    QVariantList jobs;
    auto camera = mainCamera();
    if (camera == nullptr)
        return jobs;

    for (int i = 0; i < camera->state()->allJobs().count(); ++i)
        jobs.append(jobSettings(i));
    return jobs;
}

QVariantMap CaptureBridge::jobSettings(int index) const
{
    auto camera = mainCamera();
    if (camera == nullptr || index < 0 || index >= camera->state()->allJobs().count())
        return QVariantMap();

    const auto job = camera->state()->allJobs().at(index);
    const int isoIndex = job->getCoreProperty(Ekos::SequenceJob::SJ_ISOIndex).toInt();
    const QPoint binning = job->getCoreProperty(Ekos::SequenceJob::SJ_Binning).toPoint();
    const QVariant gain = job->getCoreProperty(Ekos::SequenceJob::SJ_Gain);

    return
    {
        // The type list is indexed by CCDFrameType.
        {QStringLiteral("type"), camera->captureTypeS->itemText(job->getFrameType())},
        {QStringLiteral("filter"), job->getCoreProperty(Ekos::SequenceJob::SJ_Filter).toString()},
        {QStringLiteral("exposure"), job->getCoreProperty(Ekos::SequenceJob::SJ_Exposure).toDouble()},
        {QStringLiteral("count"), job->getCoreProperty(Ekos::SequenceJob::SJ_Count).toInt()},
        {QStringLiteral("completed"), job->getCompleted()},
        {QStringLiteral("delay"), job->getCoreProperty(Ekos::SequenceJob::SJ_Delay).toInt() / 1000},
        {QStringLiteral("iso"), isoIndex >= 0 && isoIndex < camera->captureISOS->count()
                                ? camera->captureISOS->itemText(isoIndex) : QString()},
        {QStringLiteral("gain"), gain.isValid() ? gain.toDouble() : -1.0},
        {QStringLiteral("binning"), qMax(1, binning.x())},
        {QStringLiteral("directory"), job->getCoreProperty(Ekos::SequenceJob::SJ_LocalDirectory).toString()},
        {QStringLiteral("format"), job->getCoreProperty(Ekos::SequenceJob::SJ_PlaceholderFormat).toString()},
        {QStringLiteral("suffix"), job->getCoreProperty(Ekos::SequenceJob::SJ_PlaceholderSuffix).toInt()},
        {QStringLiteral("upload"), static_cast<int>(job->getUploadMode())},
        {QStringLiteral("remoteDirectory"), job->getRemoteDirectory().toString()},
        {QStringLiteral("status"), job->getStatusString()},
        // Ekos::JOBStatus: idle, busy, error, aborted, done.
        {QStringLiteral("state"), static_cast<int>(job->getStatus())},
    };
}

QVariantMap CaptureBridge::jobOptions() const
{
    auto camera = mainCamera();
    if (camera == nullptr)
        return QVariantMap();

    const auto items = [](const QComboBox * box)
    {
        QStringList list;
        for (int i = 0; i < box->count(); ++i)
            list.append(box->itemText(i));
        return list;
    };

    return
    {
        {QStringLiteral("types"), items(camera->captureTypeS)},
        {QStringLiteral("filters"), items(camera->FilterPosCombo)},
        {QStringLiteral("isos"), camera->captureISOS->isEnabled() ? items(camera->captureISOS) : QStringList()},
        {QStringLiteral("hasGain"), camera->captureGainN->isEnabled()},
        {QStringLiteral("gainMin"), camera->captureGainN->minimum()},
        {QStringLiteral("gainMax"), camera->captureGainN->maximum()},
        {QStringLiteral("binMax"), camera->captureBinHN->maximum()},
        {QStringLiteral("exposureMin"), camera->captureExposureN->minimum()},
        {QStringLiteral("exposureMax"), camera->captureExposureN->maximum()},
        // What the job editor of Classic Ekos holds now: the defaults for a new job.
        {QStringLiteral("directory"), camera->fileDirectoryT->text()},
        {QStringLiteral("format"), camera->placeholderFormatT->text()},
        {QStringLiteral("suffix"), camera->formatSuffixN->value()},
        {QStringLiteral("uploads"), items(camera->fileUploadModeS)},
        {QStringLiteral("upload"), camera->fileUploadModeS->currentIndex()},
        {QStringLiteral("remoteDirectory"), camera->fileRemoteDirT->text()},
    };
}

QString CaptureBridge::editBlocker() const
{
    if (mainCamera() == nullptr)
        return tr("Connect a camera first.");
    if (m_Running || m_Paused)
        return tr("Stop the sequence before changing it.");
    return QString();
}

QString CaptureBridge::applySettings(Ekos::Camera *camera, const QVariantMap &settings) const
{
    const QString type = settings.value(QStringLiteral("type")).toString();
    if (camera->captureTypeS->findText(type) < 0)
        return tr("Unknown frame type: %1.").arg(type);

    const double exposure = settings.value(QStringLiteral("exposure")).toDouble();
    if (exposure < camera->captureExposureN->minimum() || exposure > camera->captureExposureN->maximum())
        return tr("The exposure must be between %1 and %2 seconds.")
               .arg(camera->captureExposureN->minimum()).arg(camera->captureExposureN->maximum());

    const int count = settings.value(QStringLiteral("count")).toInt();
    if (count < 1)
        return tr("Take at least one frame.");

    QVariantMap widgets
    {
        {QStringLiteral("captureTypeS"), type},
        {QStringLiteral("captureExposureN"), exposure},
        {QStringLiteral("captureCountN"), count},
        {QStringLiteral("captureDelayN"), settings.value(QStringLiteral("delay"), 0).toInt()},
        {QStringLiteral("captureBinHN"), settings.value(QStringLiteral("binning"), 1).toInt()},
        {QStringLiteral("captureBinVN"), settings.value(QStringLiteral("binning"), 1).toInt()},
    };

    const QString filter = settings.value(QStringLiteral("filter")).toString();
    if (!filter.isEmpty() && camera->FilterPosCombo->count() > 0)
    {
        if (camera->FilterPosCombo->findText(filter) < 0)
            return tr("Unknown filter: %1.").arg(filter);
        widgets.insert(QStringLiteral("FilterPosCombo"), filter);
    }

    const QString iso = settings.value(QStringLiteral("iso")).toString();
    if (!iso.isEmpty() && camera->captureISOS->isEnabled())
        widgets.insert(QStringLiteral("captureISOS"), iso);

    const double gain = settings.value(QStringLiteral("gain"), -1).toDouble();
    if (gain >= 0 && camera->captureGainN->isEnabled())
        widgets.insert(QStringLiteral("captureGainN"), gain);

    // Where and how the frames are saved. An empty value keeps what the editor has.
    const QString directory = settings.value(QStringLiteral("directory")).toString().trimmed();
    if (!directory.isEmpty())
        widgets.insert(QStringLiteral("fileDirectoryT"), directory);
    const QString format = settings.value(QStringLiteral("format")).toString().trimmed();
    if (!format.isEmpty())
        widgets.insert(QStringLiteral("placeholderFormatT"), format);
    if (settings.contains(QStringLiteral("suffix")))
        widgets.insert(QStringLiteral("formatSuffixN"),
                       qBound(camera->formatSuffixN->minimum(), settings.value(QStringLiteral("suffix")).toInt(),
                              camera->formatSuffixN->maximum()));
    const int upload = settings.value(QStringLiteral("upload"), -1).toInt();
    if (upload >= 0 && upload < camera->fileUploadModeS->count())
    {
        widgets.insert(QStringLiteral("fileUploadModeS"), camera->fileUploadModeS->itemText(upload));
        const QString remoteDirectory = settings.value(QStringLiteral("remoteDirectory")).toString().trimmed();
        if (upload != ISD::Camera::UPLOAD_CLIENT && !remoteDirectory.isEmpty())
            widgets.insert(QStringLiteral("fileRemoteDirT"), remoteDirectory);
    }

    // The same path EkosLive takes: fill the job editor, then let the camera make the job.
    camera->setAllSettings(widgets);
    return QString();
}

QString CaptureBridge::addJob(const QVariantMap &settings)
{
    const QString blocker = editBlocker();
    if (!blocker.isEmpty())
        return blocker;

    auto camera = mainCamera();
    const QString error = applySettings(camera, settings);
    if (!error.isEmpty())
        return error;

    if (camera->createJob().isNull())
        return tr("Ekos did not accept the job: see the log.");
    Q_EMIT sequenceChanged();
    return QString();
}

QString CaptureBridge::updateJob(int index, const QVariantMap &settings)
{
    const QString blocker = editBlocker();
    if (!blocker.isEmpty())
        return blocker;

    auto camera = mainCamera();
    // modifyJob() leaves an edit in progress (for example from Classic Ekos) and refuses once: try again.
    if (!camera->modifyJob(index) && !camera->modifyJob(index))
        return tr("This job cannot be changed now.");

    const QString error = applySettings(camera, settings);
    if (!error.isEmpty())
    {
        camera->modifyJob(index);   // Leaves the edit, unchanged.
        return error;
    }

    // Private in Camera, but invokable: it stores the editor into the job, as the Apply button does.
    QMetaObject::invokeMethod(camera, "editJobFinished");
    Q_EMIT sequenceChanged();
    return QString();
}

QString CaptureBridge::removeJob(int index)
{
    const QString blocker = editBlocker();
    if (!blocker.isEmpty())
        return blocker;

    // removeJob() also refuses once when another edit is in progress.
    auto camera = mainCamera();
    if (!camera->removeJob(index) && !camera->removeJob(index))
        return tr("This job cannot be removed now.");
    Q_EMIT sequenceChanged();
    return QString();
}

QString CaptureBridge::clearSequence()
{
    const QString blocker = editBlocker();
    if (!blocker.isEmpty())
        return blocker;

    capture()->clearSequenceQueue();
    Q_EMIT sequenceChanged();
    return QString();
}

bool CaptureBridge::previewing() const
{
    auto camera = mainCamera();
    return m_Running && camera && (camera->state()->isActiveJobPreview() || camera->state()->isLooping());
}

bool CaptureBridge::looping() const
{
    auto camera = mainCamera();
    return m_Running && camera && camera->state()->isLooping();
}

QString CaptureBridge::startPreview(const QVariantMap &settings, bool loop)
{
    auto camera = mainCamera();
    if (camera == nullptr)
        return tr("Connect a camera first.");
    if (m_Running || m_Paused)
        return tr("The camera is busy: stop the sequence first.");

    QVariantMap frame = settings;
    frame.insert(QStringLiteral("count"), 1);
    const QString error = applySettings(camera, frame);
    if (!error.isEmpty())
        return error;

    // The Preview and Loop buttons of Classic Ekos.
    if (loop)
        camera->startFraming();
    else
        camera->capturePreview();
    return QString();
}

QString CaptureBridge::preview(const QVariantMap &settings)
{
    return startPreview(settings, false);
}

QString CaptureBridge::startLoop(const QVariantMap &settings)
{
    return startPreview(settings, true);
}

void CaptureBridge::stopPreview()
{
    auto camera = mainCamera();
    if (camera == nullptr)
        return;
    // Stopping by hand is no failure to report.
    expectStop();
    camera->stop(Ekos::CAPTURE_IDLE);
}

QString CaptureBridge::saveSequence(const QUrl &fileUrl)
{
    auto captureModule = capture();
    if (captureModule == nullptr || mainCamera() == nullptr)
        return tr("Connect a camera first.");
    if (!fileUrl.isLocalFile())
        return tr("Choose a file on this computer.");

    QString path = fileUrl.toLocalFile();
    if (QFileInfo(path).suffix().isEmpty())
        path += QStringLiteral(".esq");
    return captureModule->saveSequenceQueue(path) ? QString() : tr("Could not save %1.").arg(path);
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

    if (auto paa = alignModule->polarAlignmentAssistant())
    {
        connect(paa, &Ekos::PolarAlignmentAssistant::newPAHStage, this, [this](Ekos::PolarAlignmentAssistant::Stage stage)
        {
            if (stage == Ekos::PolarAlignmentAssistant::PAH_FIRST_CAPTURE)
            {
                m_PolarError.clear();
                Q_EMIT polarErrorChanged();
            }
            Q_EMIT polarChanged();
        });
        connect(paa, &Ekos::PolarAlignmentAssistant::newPAHMessage, this, &AlignBridge::setPolarMessage);
        connect(paa, &Ekos::PolarAlignmentAssistant::PAHEnabled, this, &AlignBridge::polarChanged);
        connect(paa, &Ekos::PolarAlignmentAssistant::polarResultUpdated, this,
                [this](QLineF, double total, double az, double alt)
        {
            m_PolarError =
            {
                {QStringLiteral("measured"), true},
                {QStringLiteral("updated"), false},
                {QStringLiteral("total"), total},
                {QStringLiteral("azimuth"), az},
                {QStringLiteral("altitude"), alt},
            };
            Q_EMIT polarErrorChanged();
        });
        connect(paa, &Ekos::PolarAlignmentAssistant::updatedErrorsChanged, this, [this](double total, double az, double alt)
        {
            m_PolarError[QStringLiteral("measured")] = true;
            m_PolarError[QStringLiteral("updated")] = true;
            m_PolarError[QStringLiteral("total")] = total;
            m_PolarError[QStringLiteral("azimuth")] = az;
            m_PolarError[QStringLiteral("altitude")] = alt;
            Q_EMIT polarErrorChanged();
        });

        // Settings changed in Classic Ekos.
        for (auto combo : paa->findChildren<QComboBox *>())
            connect(combo, &QComboBox::currentIndexChanged, this, &AlignBridge::polarSettingsChanged);
        for (auto spin : paa->findChildren<QSpinBox *>())
            connect(spin, &QSpinBox::valueChanged, this, &AlignBridge::polarSettingsChanged);
        for (auto spin : paa->findChildren<QDoubleSpinBox *>())
            connect(spin, &QDoubleSpinBox::valueChanged, this, &AlignBridge::polarSettingsChanged);
        for (auto check : paa->findChildren<QCheckBox *>())
            connect(check, &QCheckBox::toggled, this, &AlignBridge::polarSettingsChanged);

        setPolarMessage(paa->getPAHMessage());
    }
    Q_EMIT polarChanged();
    Q_EMIT polarSettingsChanged();

    // Solver settings changed here, in Classic Ekos, or by a new camera or filter wheel.
    for (auto combo : {alignModule->alignBinning, alignModule->alignISO, alignModule->alignFilter})
        connect(combo, &QComboBox::currentIndexChanged, this, &AlignBridge::solverSettingsChanged);
    for (auto spin : {alignModule->alignExposure, alignModule->alignGain})
        connect(spin, &QDoubleSpinBox::valueChanged, this, &AlignBridge::solverSettingsChanged);
    for (auto spin : {alignModule->alignAccuracyThreshold, alignModule->alignSettlingTime})
        connect(spin, &QSpinBox::valueChanged, this, &AlignBridge::solverSettingsChanged);
    connect(alignModule->alignDarkFrame, &QCheckBox::toggled, this, &AlignBridge::solverSettingsChanged);
    connect(alignModule, &Ekos::Align::newStatus, this, &AlignBridge::solverSettingsChanged);
    Q_EMIT solverSettingsChanged();
}

QVariantMap AlignBridge::solverSettings() const
{
    auto alignModule = align();
    if (alignModule == nullptr)
        return {};

    auto items = [](const QComboBox * combo)
    {
        QStringList list;
        for (int i = 0; i < combo->count(); ++i)
            list << combo->itemText(i);
        return list;
    };

    QVariantMap settings =
    {
        {QStringLiteral("exposure"), alignModule->alignExposure->value()},
        {QStringLiteral("exposureMin"), alignModule->alignExposure->minimum()},
        {QStringLiteral("exposureMax"), alignModule->alignExposure->maximum()},
        {QStringLiteral("hasGain"), alignModule->alignGain->isEnabled()},
        {QStringLiteral("gain"), alignModule->alignGain->value()},
        {QStringLiteral("binnings"), items(alignModule->alignBinning)},
        {QStringLiteral("binning"), alignModule->alignBinning->currentIndex()},
        {QStringLiteral("accuracy"), alignModule->alignAccuracyThreshold->value()},
        {QStringLiteral("settling"), alignModule->alignSettlingTime->value()},
        {QStringLiteral("darkFrame"), alignModule->alignDarkFrame->isChecked()},
    };
    if (alignModule->alignISO->isEnabled() && alignModule->alignISO->count() > 0)
    {
        settings[QStringLiteral("isos")] = items(alignModule->alignISO);
        settings[QStringLiteral("iso")] = alignModule->alignISO->currentText();
    }
    if (alignModule->alignFilter->isEnabled() && alignModule->alignFilter->count() > 0)
    {
        settings[QStringLiteral("filters")] = items(alignModule->alignFilter);
        settings[QStringLiteral("filter")] = alignModule->alignFilter->currentText();
    }
    return settings;
}

void AlignBridge::setSolverSetting(const QString &key, const QVariant &value)
{
    auto alignModule = align();
    if (alignModule == nullptr || m_Busy)
        return;

    // The widgets keep their own ranges, and the Align module saves what they show.
    if (key == QLatin1String("exposure"))
        alignModule->alignExposure->setValue(value.toDouble());
    else if (key == QLatin1String("gain") && alignModule->alignGain->isEnabled())
        alignModule->alignGain->setValue(value.toDouble());
    else if (key == QLatin1String("iso") && alignModule->alignISO->isEnabled())
    {
        const int index = alignModule->alignISO->findText(value.toString());
        if (index >= 0)
            alignModule->alignISO->setCurrentIndex(index);
    }
    else if (key == QLatin1String("binning") && value.toInt() >= 0 && value.toInt() < alignModule->alignBinning->count())
        alignModule->alignBinning->setCurrentIndex(value.toInt());
    else if (key == QLatin1String("filter") && alignModule->alignFilter->isEnabled())
        alignModule->setFilter(value.toString());
    else if (key == QLatin1String("accuracy"))
        alignModule->alignAccuracyThreshold->setValue(value.toInt());
    else if (key == QLatin1String("settling"))
        alignModule->alignSettlingTime->setValue(value.toInt());
    else if (key == QLatin1String("darkFrame"))
        alignModule->alignDarkFrame->setChecked(value.toBool());
    Q_EMIT solverSettingsChanged();
}

bool AlignBridge::loadAndSlew(const QUrl &fileUrl)
{
    auto alignModule = align();
    if (alignModule == nullptr || m_Busy || !fileUrl.isLocalFile() || !QFileInfo::exists(fileUrl.toLocalFile()))
        return false;
    if (!alignModule->loadAndSlew(fileUrl.toLocalFile()))
        return false;
    // Loading an image always slews.
    m_SolverAction = SlewToTargetAction;
    Q_EMIT solverActionChanged();
    return true;
}

Ekos::PolarAlignmentAssistant *AlignBridge::polar() const
{
    auto alignModule = align();
    return alignModule ? alignModule->polarAlignmentAssistant() : nullptr;
}

void AlignBridge::setPolarMessage(const QString &message)
{
    // The assistant writes rich text for its own labels.
    m_PolarMessage = QTextDocumentFragment::fromHtml(message).toPlainText().trimmed();
    Q_EMIT polarChanged();
}

bool AlignBridge::polarAvailable() const
{
    auto paa = polar();
    return paa && paa->isEnabled();
}

int AlignBridge::polarStage() const
{
    auto paa = polar();
    return paa ? paa->getPAHStage() : Ekos::PolarAlignmentAssistant::PAH_IDLE;
}

QString AlignBridge::polarStageText() const
{
    auto paa = polar();
    return paa ? paa->getPAHStageString() : QString();
}

bool AlignBridge::polarAwaitingRotation() const
{
    auto paa = polar();
    if (paa == nullptr || !paa->pAHManualSlew->isChecked())
        return false;
    const auto stage = paa->getPAHStage();
    return stage == Ekos::PolarAlignmentAssistant::PAH_FIRST_ROTATE
           || stage == Ekos::PolarAlignmentAssistant::PAH_SECOND_ROTATE;
}

QVariantMap AlignBridge::polarSettings() const
{
    auto paa = polar();
    if (paa == nullptr)
        return {};

    QStringList speeds;
    for (int i = 0; i < paa->pAHMountSpeed->count(); ++i)
        speeds << paa->pAHMountSpeed->itemText(i);

    return
    {
        {QStringLiteral("direction"), paa->pAHDirection->currentIndex() == 1 ? QStringLiteral("east") : QStringLiteral("west")},
        {QStringLiteral("rotation"), paa->pAHRotation->value()},
        {QStringLiteral("rotationMin"), paa->pAHRotation->minimum()},
        {QStringLiteral("rotationMax"), paa->pAHRotation->maximum()},
        {QStringLiteral("manualSlew"), paa->pAHManualSlew->isChecked()},
        {QStringLiteral("exposure"), paa->pAHExposure->value()},
        {QStringLiteral("refreshAlgorithm"), paa->pAHRefreshAlgorithm->currentIndex()},
        {QStringLiteral("speeds"), speeds},
        {QStringLiteral("speed"), paa->pAHMountSpeed->currentIndex()},
    };
}

bool AlignBridge::startPolarAlignment()
{
    auto paa = polar();
    if (paa == nullptr || !paa->isEnabled() || paa->getPAHStage() != Ekos::PolarAlignmentAssistant::PAH_IDLE)
        return false;
    m_PolarError.clear();
    Q_EMIT polarErrorChanged();
    paa->startPAHProcess();
    return true;
}

void AlignBridge::stopPolarAlignment()
{
    if (auto paa = polar())
        paa->stopPAHProcess();
}

void AlignBridge::polarRotationDone()
{
    if (auto paa = polar())
        paa->setPAHSlewDone();
}

void AlignBridge::startPolarRefresh()
{
    auto paa = polar();
    if (paa && paa->getPAHStage() == Ekos::PolarAlignmentAssistant::PAH_STAR_SELECT)
        paa->startPAHRefreshProcess();
}

void AlignBridge::setPolarSetting(const QString &key, const QVariant &value)
{
    auto paa = polar();
    // The measurement uses the settings as it goes: change them only before it starts or between refreshes.
    if (paa == nullptr || (paa->getPAHStage() != Ekos::PolarAlignmentAssistant::PAH_IDLE
                           && key != QLatin1String("exposure") && key != QLatin1String("refreshAlgorithm")))
        return;

    if (key == QLatin1String("direction"))
        paa->pAHDirection->setCurrentIndex(value.toString() == QLatin1String("east") ? 1 : 0);
    else if (key == QLatin1String("rotation"))
        paa->pAHRotation->setValue(value.toInt());
    else if (key == QLatin1String("manualSlew"))
        paa->pAHManualSlew->setChecked(value.toBool());
    else if (key == QLatin1String("exposure"))
        paa->setPAHRefreshDuration(value.toDouble());
    else if (key == QLatin1String("refreshAlgorithm"))
        paa->pAHRefreshAlgorithm->setCurrentIndex(qBound(0, value.toInt(), 2));
    else if (key == QLatin1String("speed"))
        paa->pAHMountSpeed->setCurrentIndex(value.toInt());
    Q_EMIT polarSettingsChanged();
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
    noteState(state, alignState == Ekos::ALIGN_FAILED, tr("Plate solving failed."));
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
    expectStop();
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

QVariantList GuideBridge::settings() const
{
    QVariantList fields;
    auto guide = guideModule();
    if (guide == nullptr)
        return fields;

    const QString frames = tr("Guide frames"), calibration = tr("Calibration"), dither = tr("Dithering"),
                  internal = tr("Internal guider");
    const QList<std::array<QString, 3>> layout =
    {
        {QStringLiteral("guideExposure"), tr("Exposure (s)"), frames},
        {QStringLiteral("guideBinning"), tr("Binning"), frames},
        {QStringLiteral("guideGain"), tr("Gain"), frames},
        {QStringLiteral("guideDelay"), tr("Delay between frames (s)"), frames},
        {QStringLiteral("guideSquareSize"), tr("Box size (px)"), frames},
        {QStringLiteral("guideAutoStar"), tr("Pick the guide star automatically"), frames},
        {QStringLiteral("guideSubframe"), tr("Subframe around the star"), frames},
        {QStringLiteral("guideDarkFrame"), tr("Subtract a dark frame"), frames},
        {QStringLiteral("kcfg_CalibrationPulseDuration"), tr("Pulse (ms)"), calibration},
        {QStringLiteral("kcfg_AutoModeIterations"), tr("Iterations"), calibration},
        {QStringLiteral("kcfg_CalibrationMaxMove"), tr("Maximum move (px)"), calibration},
        {QStringLiteral("kcfg_TwoAxisEnabled"), tr("Calibrate both axes"), calibration},
        {QStringLiteral("kcfg_GuideCalibrationBacklash"), tr("Remove DEC backlash"), calibration},
        {QStringLiteral("kcfg_ReuseGuideCalibration"), tr("Reuse the last calibration"), calibration},
        {QStringLiteral("kcfg_ReverseDecOnPierSideChange"), tr("Reverse DEC after a meridian flip"), calibration},
        {QStringLiteral("kcfg_DitherEnabled"), tr("Dither while capturing"), dither},
        {QStringLiteral("kcfg_DitherPixels"), tr("Distance (px)"), dither},
        {QStringLiteral("kcfg_DitherFrames"), tr("Every this many frames"), dither},
        {QStringLiteral("kcfg_DitherThreshold"), tr("Settled below (px)"), dither},
        {QStringLiteral("kcfg_DitherSettle"), tr("Then wait (s)"), dither},
        {QStringLiteral("kcfg_DitherTimeout"), tr("Give up after (s)"), dither},
        {QStringLiteral("kcfg_DitherMaxIterations"), tr("Attempts"), dither},
        {QStringLiteral("kcfg_DitherFailAbortsAutoGuide"), tr("Stop guiding when dithering fails"), dither},
        {QStringLiteral("kcfg_DitherNoGuiding"), tr("Dither without guiding"), dither},
        {QStringLiteral("kcfg_RAProportionalGain"), tr("RA aggressiveness"), internal},
        {QStringLiteral("kcfg_DECProportionalGain"), tr("DEC aggressiveness"), internal},
        {QStringLiteral("kcfg_RAMinimumPulseArcSec"), tr("RA minimum move (\")"), internal},
        {QStringLiteral("kcfg_DECMinimumPulseArcSec"), tr("DEC minimum move (\")"), internal},
        {QStringLiteral("kcfg_RAMaximumPulseArcSec"), tr("RA maximum move (\")"), internal},
        {QStringLiteral("kcfg_DECMaximumPulseArcSec"), tr("DEC maximum move (\")"), internal},
    };
    for (const auto &entry : layout)
    {
        QVariantMap field = describeWidget(guide, entry[0], entry[1], entry[2]);
        if (field.isEmpty())
            continue;
        if (entry[0].startsWith(QLatin1String("kcfg_")))
        {
            // The options dialog may show stale values: the options are what the guider uses.
            auto item = Options::self()->findItem(entry[0].mid(5));
            if (item == nullptr)
                continue;
            field[QStringLiteral("value")] = item->property();
            field[QStringLiteral("enabled")] = true;
        }
        else if (entry[0] == QLatin1String("guideGain") && !field.value(QStringLiteral("enabled")).toBool())
            continue;
        fields.append(field);
    }
    return fields;
}

QString GuideBridge::setSetting(const QString &key, const QVariant &value)
{
    auto guide = guideModule();
    if (guide == nullptr)
        return tr("Start Ekos first.");
    // The guider reads the options each time it uses them, so they can change while guiding, but not while
    // calibrating; the guide frames only when idle.
    if (busy())
        return tr("Wait until the calibration is over.");
    if (guiding() && !key.startsWith(QLatin1String("kcfg_")))
        return tr("Stop guiding before changing the guide frames.");

    QString error;
    const QVariant converted = widgetValue(guide, key, value, error);
    if (!converted.isValid())
        return error;

    if (key.startsWith(QLatin1String("kcfg_")))
    {
        auto item = Options::self()->findItem(key.mid(5));
        if (item == nullptr)
            return tr("Unknown setting: %1.").arg(key);
        item->setProperty(converted);
        Options::self()->save();
        // Keep the options dialog in step.
        if (auto spin = guide->findChild<QDoubleSpinBox *>(key))
            spin->setValue(converted.toDouble());
        else if (auto spin = guide->findChild<QSpinBox *>(key))
            spin->setValue(converted.toInt());
        else if (auto check = guide->findChild<QCheckBox *>(key))
            check->setChecked(converted.toBool());
    }
    else
        guide->setAllSettings({{key, converted}});

    Q_EMIT settingsChanged();
    return QString();
}

void GuideBridge::connectModule(QObject *module)
{
    auto guide = qobject_cast<Ekos::Guide *>(module);
    if (guide == nullptr)
        return;

    connect(guide, &Ekos::Guide::settingsUpdated, this, &GuideBridge::settingsChanged);
    connect(guide, &Ekos::Guide::newStatus, this, &GuideBridge::settingsChanged);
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
    // Not GUIDE_ABORTED: the scheduler stops guiding at the end of every job.
    noteState(state, guideState == Ekos::GUIDE_CALIBRATION_ERROR || guideState == Ekos::GUIDE_REACQUIRE,
              guideState == Ekos::GUIDE_CALIBRATION_ERROR ? tr("Guide calibration failed.")
              : tr("Guide star lost: reacquiring."));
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
    expectStop();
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

FocusBridge::FocusBridge(QObject *parent) : ModuleBridge(parent),
    m_Image(new ImageBridge(QStringLiteral("focus"), this))
{
}

Ekos::FocusModule *FocusBridge::focusModule() const
{
    return qobject_cast<Ekos::FocusModule *>(m_Module.data());
}

bool FocusBridge::follows(const QString &trainName)
{
    // A train the bridge has not seen yet means a focuser was added.
    if (!trainName.isEmpty() && !m_KnownTrains.contains(trainName))
    {
        m_KnownTrains.insert(trainName);
        connectFocusers();
        Q_EMIT trainsChanged();
    }
    // Until the bridge knows the main train, it follows the first train it hears about.
    if (m_Train.isEmpty() && !trainName.isEmpty())
    {
        m_Train = trainName;
        Q_EMIT stateChanged();
    }
    return trainName.isEmpty() || trainName == m_Train;
}

QStringList FocusBridge::trains() const
{
    QStringList list;
    auto focus = focusModule();
    if (focus == nullptr)
        return list;

    for (int i = 0; i < focus->focuserCount(); ++i)
    {
        const QString name = focus->focuser(i)->opticalTrain();
        if (!name.isEmpty() && !list.contains(name))
            list.append(name);
    }
    return list;
}

void FocusBridge::setTrain(const QString &train)
{
    if (train == m_Train || !trains().contains(train))
        return;

    m_Train = train;
    m_Image->setView(nullptr);
    m_HFR = 0;
    m_Position = 0;
    m_HasTemperature = false;
    m_Curve.clear();
    m_History.clear();
    m_LastResult.clear();
    m_AutofocusRunning = false;
    if (auto focus = focusModule())
        setState(focus->status(m_Train));
    Q_EMIT measurementChanged();
    Q_EMIT curveChanged();
    Q_EMIT stateChanged();
    Q_EMIT settingsChanged();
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
    connectFocusers();
    const QStringList known = trains();
    m_KnownTrains = QSet<QString>(known.begin(), known.end());
    Q_EMIT stateChanged();
    Q_EMIT trainsChanged();
}

void FocusBridge::clear()
{
    m_Train.clear();
    m_KnownTrains.clear();
    m_Busy = m_AutofocusRunning = m_Framing = false;
    m_Image->setView(nullptr);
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
    Q_EMIT trainsChanged();
}

void FocusBridge::setState(int state)
{
    const auto focusState = static_cast<Ekos::FocusState>(state);
    m_Busy = focusState == Ekos::FOCUS_PROGRESS || focusState == Ekos::FOCUS_FRAMING
             || focusState == Ekos::FOCUS_WAITING || focusState == Ekos::FOCUS_CHANGING_FILTER;
    // Each frame of the loop reports "in progress": the loop lasts until the focuser is idle again.
    m_Framing = focusState == Ekos::FOCUS_FRAMING || (m_Framing && m_Busy);
    if (!m_Busy)
        m_AutofocusRunning = false;
    setStatusText(Ekos::getFocusStatusString(focusState));
    noteState(state, focusState == Ekos::FOCUS_FAILED || focusState == Ekos::FOCUS_ABORTED,
              focusState == Ekos::FOCUS_FAILED ? tr("Autofocus failed.") : tr("Focusing was aborted."));
    Q_EMIT stateChanged();
}

bool FocusBridge::autoFocus()
{
    auto focus = focusModule();
    return focus && !m_Train.isEmpty() && focus->start(m_Train);
}

void FocusBridge::focusImageReceived(const QSharedPointer<FITSView> &view)
{
    // Only the frames of the train the page follows.
    if (sender() == currentFocuser())
        m_Image->setView(view.data());
}

bool FocusBridge::startFraming()
{
    auto focuser = currentFocuser();
    if (focuser == nullptr || m_Busy)
        return false;
    focuser->startFraming();
    m_Framing = true;
    Q_EMIT stateChanged();
    return true;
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
    expectStop();
    auto focus = focusModule();
    if (focus && !m_Train.isEmpty())
        focus->abort(m_Train);
}

void FocusBridge::connectFocusers()
{
    auto focus = focusModule();
    if (focus == nullptr)
        return;
    for (int i = 0; i < focus->focuserCount(); ++i)
    {
        if (focus->focuser(i).isNull())
            continue;
        auto focuser = focus->focuser(i).data();
        connect(focuser, &Ekos::Focus::settingsUpdated, this, &FocusBridge::settingsChanged, Qt::UniqueConnection);
        // Unique connections need a member function, not a lambda.
        connect(focuser, &Ekos::Focus::newImage, this, &FocusBridge::focusImageReceived, Qt::UniqueConnection);
    }
    Q_EMIT settingsChanged();
}

Ekos::Focus *FocusBridge::currentFocuser() const
{
    auto focus = focusModule();
    if (focus == nullptr || m_Train.isEmpty())
        return nullptr;
    for (int i = 0; i < focus->focuserCount(); ++i)
    {
        if (focus->focuser(i) && focus->focuser(i)->opticalTrain() == m_Train)
            return focus->focuser(i).data();
    }
    return nullptr;
}

QVariantList FocusBridge::settings() const
{
    QVariantList fields;
    auto focuser = currentFocuser();
    if (focuser == nullptr)
        return fields;

    const QString camera = tr("Frames"), process = tr("Autofocus"), mechanics = tr("Focuser"), options = tr("Options");
    const QList<std::array<QString, 3>> layout =
    {
        {QStringLiteral("focusExposure"), tr("Exposure (s)"), camera},
        {QStringLiteral("focusBinning"), tr("Binning"), camera},
        {QStringLiteral("focusISO"), tr("ISO"), camera},
        {QStringLiteral("focusGain"), tr("Gain"), camera},
        {QStringLiteral("focusFilter"), tr("Filter"), camera},
        {QStringLiteral("focusAlgorithm"), tr("Algorithm"), process},
        {QStringLiteral("focusStarMeasure"), tr("Star measure"), process},
        {QStringLiteral("focusDetection"), tr("Star detection"), process},
        {QStringLiteral("focusCurveFit"), tr("Curve fit"), process},
        {QStringLiteral("focusFramesCount"), tr("Frames per point"), process},
        {QStringLiteral("focusTolerance"), tr("Tolerance (%)"), process},
        {QStringLiteral("focusTicks"), tr("Step size"), mechanics},
        {QStringLiteral("focusNumSteps"), tr("Number of steps"), mechanics},
        {QStringLiteral("focusOutSteps"), tr("Initial steps out"), mechanics},
        {QStringLiteral("focusMaxTravel"), tr("Maximum travel"), mechanics},
        {QStringLiteral("focusBacklash"), tr("Backlash"), mechanics},
        {QStringLiteral("focusAFOverscan"), tr("Overscan"), mechanics},
        {QStringLiteral("focusSettleTime"), tr("Settle time (s)"), mechanics},
        {QStringLiteral("focusAutoStarEnabled"), tr("Pick the star automatically"), options},
        {QStringLiteral("focusSuspendGuiding"), tr("Suspend guiding while focusing"), options},
        {QStringLiteral("useFocusDarkFrame"), tr("Subtract a dark frame"), options},
    };
    for (const auto &entry : layout)
    {
        const QVariantMap field = describeWidget(focuser, entry[0], entry[1], entry[2]);
        // ISO and gain: only what the camera has.
        if (!field.isEmpty() && (field.value(QStringLiteral("enabled")).toBool()
                                 || (entry[0] != QLatin1String("focusISO") && entry[0] != QLatin1String("focusGain"))))
            fields.append(field);
    }
    return fields;
}

QString FocusBridge::setSetting(const QString &key, const QVariant &value)
{
    auto focuser = currentFocuser();
    if (focuser == nullptr)
        return tr("Connect a focuser first.");
    if (busy() || m_AutofocusRunning)
        return tr("Wait until the focuser is idle.");

    QString error;
    const QVariant converted = widgetValue(focuser, key, value, error);
    if (!converted.isValid())
        return error;

    QVariantMap settings {{key, converted}};
    focuser->setAllSettings(settings);
    Q_EMIT settingsChanged();
    return QString();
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
    noteState(state, m_State == Aborted, tr("The scheduler aborted."));
    Q_EMIT stateChanged();
}

void SchedulerBridge::setJobs(const QJsonArray &jobs)
{
    m_Jobs.clear();
    m_JobCoords.clear();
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
        m_JobCoords.append({job[QStringLiteral("targetRA")].toDouble(), job[QStringLiteral("targetDEC")].toDouble()});
    }
    Q_EMIT jobsChanged();
    updateAltitudes();
}

void SchedulerBridge::updateAltitudes()
{
    m_Altitudes.clear();
    m_Moon.clear();
    // The night shown: while it is in progress the next dusk is tomorrow's.
    const QDateTime start = nightInProgress() ? m_Dusk.addDays(-1) : m_Dusk;
    const QDateTime end = m_Dawn;
    m_AltitudeStart = start;
    if (!start.isValid() || !end.isValid() || end <= start || KStarsData::Instance() == nullptr)
    {
        Q_EMIT altitudesChanged();
        return;
    }

    QList<QDateTime> times;
    for (QDateTime t = start; t <= end; t = t.addSecs(AltitudeStepMinutes * 60))
        times.append(t);

    for (int i = 0; i < m_JobCoords.size(); ++i)
    {
        const SkyPoint target(m_JobCoords[i].first, m_JobCoords[i].second);
        QVariantList values;
        for (const auto &t : std::as_const(times))
            values.append(Ekos::SchedulerUtils::findAltitude(target, t));
        m_Altitudes.append(QVariantMap
        {
            {QStringLiteral("name"), m_Jobs.value(i).toMap().value(QStringLiteral("name"))},
            {QStringLiteral("values"), values},
        });
    }

    // A copy of the Moon of the sky map, so the map keeps showing the Moon of now.
    auto skyMoon = dynamic_cast<KSMoon *>(KStarsData::Instance()->skyComposite()->findByName(i18n("Moon")));
    if (skyMoon)
    {
        std::unique_ptr<KSMoon> moon(skyMoon->clone());
        auto geo = Ekos::SchedulerModuleState::getGeo();
        QVariantList values;
        for (const auto &t : std::as_const(times))
        {
            const KStarsDateTime lt(t);
            KSNumbers numbers(lt.djd());
            const CachingDms lst = geo->GSTtoLST(geo->LTtoUT(lt).gst());
            moon->updateCoords(&numbers, true, geo->lat(), &lst, true);
            moon->EquatorialToHorizontal(&lst, geo->lat());
            values.append(moon->alt().Degrees());
        }
        moon->findPhase(nullptr);
        m_Moon[QStringLiteral("values")] = values;
        m_Moon[QStringLiteral("illumination")] = moon->illum();
    }
    Q_EMIT altitudesChanged();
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
    updateAltitudes();
}

void SchedulerBridge::start()
{
    if (auto scheduler = this->scheduler())
        scheduler->process()->start();
}

void SchedulerBridge::stop()
{
    expectStop();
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

QVariantMap SchedulerBridge::jobSettings(int index) const
{
    QVariantMap settings
    {
        {QStringLiteral("name"), QString()},
        {QStringLiteral("ra"), QString()},
        {QStringLiteral("dec"), QString()},
        {QStringLiteral("sequence"), QString()},
        {QStringLiteral("minAltitude"), 30.0},
        {QStringLiteral("moonSeparation"), 0.0},
        {QStringLiteral("twilight"), true},
        {QStringLiteral("track"), true},
        {QStringLiteral("focus"), true},
        {QStringLiteral("align"), true},
        {QStringLiteral("guide"), true},
        {QStringLiteral("completion"), QStringLiteral("once")},
        {QStringLiteral("repeats"), 1},
        {QStringLiteral("startup"), QStringLiteral("asap")},
    };

    auto scheduler = this->scheduler();
    // Times of a new job: those of the Scheduler's editor.
    if (scheduler)
    {
        settings[QStringLiteral("startTime")] = scheduler->startupTimeEdit->dateTime().toString(JobTimeFormat);
        settings[QStringLiteral("finishTime")] = scheduler->schedulerUntilValue->dateTime().toString(JobTimeFormat);
    }
    if (scheduler == nullptr || index < 0 || index >= scheduler->moduleState()->jobs().count())
        return settings;

    const Ekos::SchedulerJob *job = scheduler->moduleState()->jobs().at(index);
    const auto steps = job->getStepPipeline();
    settings[QStringLiteral("name")] = job->getName();
    settings[QStringLiteral("ra")] = job->getTargetCoords().ra0().toHMSString();
    settings[QStringLiteral("dec")] = job->getTargetCoords().dec0().toDMSString();
    settings[QStringLiteral("sequence")] = job->getSequenceFile().toLocalFile();
    settings[QStringLiteral("minAltitude")] = qMax(0.0, job->getMinAltitude());
    settings[QStringLiteral("moonSeparation")] = qMax(0.0, job->getMinMoonSeparation());
    settings[QStringLiteral("twilight")] = job->getEnforceTwilight();
    settings[QStringLiteral("track")] = bool(steps & Ekos::SchedulerJob::USE_TRACK);
    settings[QStringLiteral("focus")] = bool(steps & Ekos::SchedulerJob::USE_FOCUS);
    settings[QStringLiteral("align")] = bool(steps & Ekos::SchedulerJob::USE_ALIGN);
    settings[QStringLiteral("guide")] = bool(steps & Ekos::SchedulerJob::USE_GUIDE);
    switch (job->getCompletionCondition())
    {
        case Ekos::FINISH_REPEAT:
            settings[QStringLiteral("completion")] = QStringLiteral("repeat");
            break;
        case Ekos::FINISH_LOOP:
            settings[QStringLiteral("completion")] = QStringLiteral("loop");
            break;
        case Ekos::FINISH_AT:
            settings[QStringLiteral("completion")] = QStringLiteral("until");
            settings[QStringLiteral("finishTime")] = job->getFinishAtTime().toString(JobTimeFormat);
            break;
        default:
            settings[QStringLiteral("completion")] = QStringLiteral("once");
            break;
    }
    settings[QStringLiteral("repeats")] = qMax<int>(1, job->getRepeatsRequired());
    if (job->getFileStartupCondition() == Ekos::START_AT)
    {
        settings[QStringLiteral("startup")] = QStringLiteral("at");
        settings[QStringLiteral("startTime")] = job->getStartAtTime().toString(JobTimeFormat);
    }
    return settings;
}

QString SchedulerBridge::saveJob(int index, const QVariantMap &settings)
{
    auto scheduler = this->scheduler();
    if (scheduler == nullptr)
        return tr("Start Ekos to edit the schedule.");
    if (running() || m_State == Paused)
        return tr("Stop the scheduler before changing its jobs.");

    const int jobCount = scheduler->moduleState()->jobs().count();
    if (index >= jobCount)
        return tr("This job does not exist any more.");

    const QString name = settings.value(QStringLiteral("name")).toString().trimmed();
    if (name.isEmpty())
        return tr("The job needs a target.");

    const QString sequence = settings.value(QStringLiteral("sequence")).toString();
    if (sequence.isEmpty() || !QFileInfo::exists(sequence))
        return tr("Choose a capture sequence (.esq) for the job.");

    // The target's J2000 coordinates: from the catalogs, or those of the job being edited.
    dms ra, dec;
    if (SkyObject *object = KStarsData::Instance()->objectNamed(name))
    {
        ra = object->ra0();
        dec = object->dec0();
    }
    else if (index >= 0)
    {
        const Ekos::SchedulerJob *job = scheduler->moduleState()->jobs().at(index);
        ra = job->getTargetCoords().ra0();
        dec = job->getTargetCoords().dec0();
    }
    else
        return tr("%1 is not in the KStars catalogs. Try a catalog name such as M 42 or NGC 2244.").arg(name);

    // Fill the Scheduler's job editor as a user would, then let it make the job.
    scheduler->nameEdit->setText(name);
    scheduler->epochCB->setCurrentText(QStringLiteral("J2000"));
    scheduler->raBox->show(ra);
    scheduler->decBox->show(dec);
    scheduler->setSequence(sequence);

    const double minAltitude = settings.value(QStringLiteral("minAltitude")).toDouble();
    scheduler->schedulerAltitude->setChecked(minAltitude > 0);
    if (minAltitude > 0)
        scheduler->schedulerAltitudeValue->setValue(minAltitude);
    const double moonSeparation = settings.value(QStringLiteral("moonSeparation")).toDouble();
    scheduler->schedulerMoonSeparation->setChecked(moonSeparation > 0);
    if (moonSeparation > 0)
        scheduler->schedulerMoonSeparationValue->setValue(moonSeparation);
    scheduler->schedulerTwilight->setChecked(settings.value(QStringLiteral("twilight")).toBool());

    scheduler->schedulerTrackStep->setChecked(settings.value(QStringLiteral("track")).toBool());
    scheduler->schedulerFocusStep->setChecked(settings.value(QStringLiteral("focus")).toBool());
    scheduler->schedulerAlignStep->setChecked(settings.value(QStringLiteral("align")).toBool());
    scheduler->schedulerGuideStep->setChecked(settings.value(QStringLiteral("guide")).toBool());

    // A time as the editor shows it, in the time representation the editor uses.
    auto parseTime = [](const QString & text, const QDateTimeEdit * edit)
    {
        QDateTime time = QDateTime::fromString(text.trimmed(), JobTimeFormat);
        if (time.isValid())
            time = QDateTime(time.date(), time.time(), edit->dateTime().timeRepresentation());
        return time;
    };

    if (settings.value(QStringLiteral("startup")).toString() == QLatin1String("at"))
    {
        const QDateTime start = parseTime(settings.value(QStringLiteral("startTime")).toString(), scheduler->startupTimeEdit);
        if (!start.isValid())
            return tr("Write the start time as %1, e.g. %2.").arg(QStringLiteral("YYYY-MM-DD HH:MM"),
                    scheduler->startupTimeEdit->dateTime().toString(JobTimeFormat));
        scheduler->startupTimeConditionR->setChecked(true);
        scheduler->startupTimeEdit->setDateTime(start);
    }
    else
        scheduler->asapConditionR->setChecked(true);

    const QString completion = settings.value(QStringLiteral("completion")).toString();
    if (completion == QLatin1String("until"))
    {
        const QDateTime finish = parseTime(settings.value(QStringLiteral("finishTime")).toString(),
                                           scheduler->schedulerUntilValue);
        if (!finish.isValid())
            return tr("Write the end time as %1, e.g. %2.").arg(QStringLiteral("YYYY-MM-DD HH:MM"),
                    scheduler->schedulerUntilValue->dateTime().toString(JobTimeFormat));
        scheduler->schedulerUntil->setChecked(true);
        scheduler->schedulerUntilValue->setDateTime(finish);
    }
    else if (completion == QLatin1String("repeat"))
    {
        scheduler->schedulerRepeatSequences->setChecked(true);
        scheduler->schedulerRepeatSequencesLimit->setValue(qMax(1, settings.value(QStringLiteral("repeats")).toInt()));
    }
    else if (completion == QLatin1String("loop"))
        scheduler->schedulerUntilTerminated->setChecked(true);
    else
        scheduler->schedulerCompleteSequences->setChecked(true);

    const int before = scheduler->moduleState()->jobs().count();
    if (index >= 0)
    {
        // Replace the job: remove it, then add the new one where it was. addJob() inserts after the
        // current position.
        scheduler->removeOneJob(index);
        if (scheduler->moduleState()->jobs().count() != before - 1)
            return tr("This job cannot be changed now.");
        scheduler->moduleState()->setCurrentPosition(index - 1);
    }
    else
        scheduler->moduleState()->setCurrentPosition(before - 1);

    scheduler->addJob();

    const int expected = index >= 0 ? before : before + 1;
    if (scheduler->moduleState()->jobs().count() != expected)
        return tr("The Scheduler did not accept the job: see the log.");

    setJobs(scheduler->moduleState()->getJSONJobs());
    return QString();
}

QString SchedulerBridge::removeJob(int index)
{
    auto scheduler = this->scheduler();
    if (scheduler == nullptr)
        return tr("Start Ekos to edit the schedule.");
    if (running() || m_State == Paused)
        return tr("Stop the scheduler before changing its jobs.");
    if (index < 0 || index >= scheduler->moduleState()->jobs().count())
        return tr("This job does not exist any more.");

    scheduler->removeOneJob(index);
    setJobs(scheduler->moduleState()->getJSONJobs());
    return QString();
}

QString SchedulerBridge::saveSchedule(const QUrl &fileUrl)
{
    auto scheduler = this->scheduler();
    if (scheduler == nullptr)
        return tr("Start Ekos to save the schedule.");
    if (!fileUrl.isLocalFile())
        return tr("Choose a file on this computer.");

    QString path = fileUrl.toLocalFile();
    if (QFileInfo(path).suffix().isEmpty())
        path += QStringLiteral(".esl");
    return scheduler->saveFile(QUrl::fromLocalFile(path)) ? QString() : tr("Could not save %1.").arg(path);
}

QVariantMap SchedulerBridge::nightSettings() const
{
    return
    {
        {QStringLiteral("duskOffset"), Options::duskOffset()},
        {QStringLiteral("dawnOffset"), Options::dawnOffset()},
        {QStringLiteral("preDawn"), Options::preDawnTime()},
        {QStringLiteral("startupProcedure"), Options::schedulerStartupEnabled()},
        {QStringLiteral("shutdownProcedure"), Options::schedulerShutdownEnabled()},
        {QStringLiteral("rememberProgress"), Options::rememberJobProgress()},
    };
}

void SchedulerBridge::setNightSetting(const QString &key, const QVariant &value)
{
    auto scheduler = this->scheduler();

    if (key == QLatin1String("duskOffset"))
        Options::setDuskOffset(qBound(-6.0, value.toDouble(), 6.0));
    else if (key == QLatin1String("dawnOffset"))
        Options::setDawnOffset(qBound(-6.0, value.toDouble(), 6.0));
    else if (key == QLatin1String("preDawn"))
        Options::setPreDawnTime(qBound(0.0, value.toDouble(), 240.0));
    else if (key == QLatin1String("rememberProgress"))
        Options::setRememberJobProgress(value.toBool());
    // The Scheduler's own check boxes keep these options and its state in step.
    else if (key == QLatin1String("startupProcedure"))
    {
        if (scheduler)
            scheduler->schedulerStartupEnabled->setChecked(value.toBool());
        else
            Options::setSchedulerStartupEnabled(value.toBool());
    }
    else if (key == QLatin1String("shutdownProcedure"))
    {
        if (scheduler)
            scheduler->schedulerShutdownEnabled->setChecked(value.toBool());
        else
            Options::setSchedulerShutdownEnabled(value.toBool());
    }
    else
        return;

    Options::self()->save();

    // Twilight offsets move dusk and dawn, and the job times with them.
    if (key.endsWith(QLatin1String("Offset")) || key == QLatin1String("preDawn"))
    {
        m_Dawn = m_Dusk = QDateTime();
        updateNight();
        if (scheduler && !running())
            scheduler->process()->startJobEvaluation();
    }
    Q_EMIT nightChanged();
}

}
