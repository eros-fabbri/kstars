/*
    SPDX-FileCopyrightText: 2026 Eros Fabbri

    SPDX-License-Identifier: GPL-2.0-or-later
*/

#include "ekosbridge.h"

#include "ekos/align/align.h"
#include "ekos/capture/capture.h"
#include "ekos/focus/focusmodule.h"
#include "ekos/guide/guide.h"
#include "ekos/manager.h"
#include "ekos/mount/mount.h"
#include "ekos/scheduler/scheduler.h"
#include "ekosquickwindow.h"
#include "fitsviewer/fitsview.h"
#include "kstars.h"

#include <QDateTime>
#include <QTime>

namespace EkosQuick
{

EkosBridge::EkosBridge(QObject *parent)
    : QObject(parent), m_Mount(new MountBridge(this)), m_Capture(new CaptureBridge(this)),
      m_Align(new AlignBridge(this)), m_Guide(new GuideBridge(this)), m_Focus(new FocusBridge(this)),
      m_Scheduler(new SchedulerBridge(this)), m_Profiles(new ProfileBridge(this)),
      m_Preview(new ImageBridge(QStringLiteral("preview"), this)), m_Live(new LiveBridge(this))
{
    connect(m_Profiles, &ProfileBridge::profilesEdited, this, &EkosBridge::profilesChanged);

    m_Manager = Ekos::Manager::Instance();
    if (m_Manager.isNull())
        return;

    connect(m_Manager, &Ekos::Manager::ekosStatusChanged, this, &EkosBridge::statusChanged);
    connect(m_Manager, &Ekos::Manager::indiStatusChanged, this, &EkosBridge::statusChanged);
    // The capture camera appears when the devices connect.
    connect(this, &EkosBridge::statusChanged, m_Live, &LiveBridge::refresh);
    connect(this, &EkosBridge::statusChanged, this, [this]()
    {
        const Status indi = indiStatus(), devices = ekosStatus();
        if (indi == Error && m_LastIndiStatus != Error)
            addAlert(QStringLiteral("equipment"), tr("INDI could not start the drivers of the profile."));
        if (devices == Error && m_LastEkosStatus != Error)
            addAlert(QStringLiteral("equipment"), tr("Some devices did not connect."));
        m_LastIndiStatus = indi;
        m_LastEkosStatus = devices;
    });
    const QList<QPair<ModuleBridge *, QString>> sources =
    {
        {m_Mount, QStringLiteral("mount")}, {m_Capture, QStringLiteral("capture")}, {m_Align, QStringLiteral("align")},
        {m_Guide, QStringLiteral("guide")}, {m_Focus, QStringLiteral("focus")}, {m_Scheduler, QStringLiteral("scheduler")}
    };
    for (const auto &source : sources)
    {
        const QString name = source.second;
        connect(source.first, &ModuleBridge::alert, this, [this, name](const QString & text)
        {
            addAlert(name, text);
        });
    }
    connect(m_Manager, &Ekos::Manager::newLog, this, &EkosBridge::logChanged);
    connect(m_Manager, &Ekos::Manager::newModule, this, &EkosBridge::attachModules);

    // The summary view shows every image Ekos receives (captures, align and focus frames).
    m_Preview->setView(m_Manager->getSummaryPreview());

    // Ekos may already be running when this interface opens.
    attachModules();
}

Ekos::Manager *EkosBridge::manager() const
{
    return m_Manager.data();
}

void EkosBridge::attachModules()
{
    auto ekos = manager();
    if (ekos == nullptr)
        return;

    m_Mount->attach(ekos->mountModule());
    m_Capture->attach(ekos->captureModule());
    m_Align->attach(ekos->alignModule());
    m_Guide->attach(ekos->guideModule());
    m_Focus->attach(ekos->focusModule());
    m_Scheduler->attach(ekos->schedulerModule());
}

QStringList EkosBridge::profiles() const
{
    auto ekos = manager();
    return ekos ? ekos->getProfiles() : QStringList();
}

QString EkosBridge::currentProfile() const
{
    auto ekos = manager();
    return ekos ? ekos->getCurrentProfile() : QString();
}

void EkosBridge::setCurrentProfile(const QString &profile)
{
    auto ekos = manager();
    if (ekos == nullptr || profile == ekos->getCurrentProfile())
        return;

    // The profile cannot change while Ekos runs with the current one.
    if (running())
        return;

    if (ekos->setProfile(profile))
        Q_EMIT profilesChanged();
}

EkosBridge::Status EkosBridge::indiStatus() const
{
    auto ekos = manager();
    return ekos ? static_cast<Status>(ekos->indiStatus()) : Idle;
}

EkosBridge::Status EkosBridge::ekosStatus() const
{
    auto ekos = manager();
    return ekos ? static_cast<Status>(ekos->ekosStatus()) : Idle;
}

QStringList EkosBridge::log() const
{
    auto ekos = manager();
    return ekos ? ekos->logText() : QStringList();
}

ImageBridge *EkosBridge::imageSource(const QString &name) const
{
    if (name == m_Preview->name())
        return m_Preview;
    if (name == m_Focus->image()->name())
        return m_Focus->image();
    return nullptr;
}

void EkosBridge::addAlert(const QString &source, const QString &text)
{
    if (QDateTime::currentMSecsSinceEpoch() < m_QuietUntil)
        return;
    // The same news twice in a row is one alert.
    if (!m_Alerts.isEmpty())
    {
        const auto last = m_Alerts.constLast().toMap();
        if (last.value(QStringLiteral("source")) == source && last.value(QStringLiteral("text")) == text)
            return;
    }
    m_Alerts.append(QVariantMap
    {
        {QStringLiteral("id"), m_NextAlertId++},
        {QStringLiteral("time"), QTime::currentTime().toString(QStringLiteral("HH:mm"))},
        {QStringLiteral("source"), source},
        {QStringLiteral("text"), text},
    });
    // Keep the latest ones.
    while (m_Alerts.size() > 20)
        m_Alerts.removeFirst();
    Q_EMIT alertsChanged();
}

void EkosBridge::dismissAlert(int id)
{
    for (int i = 0; i < m_Alerts.size(); ++i)
    {
        if (m_Alerts.at(i).toMap().value(QStringLiteral("id")).toInt() == id)
        {
            m_Alerts.removeAt(i);
            Q_EMIT alertsChanged();
            return;
        }
    }
}

void EkosBridge::dismissAllAlerts()
{
    if (m_Alerts.isEmpty())
        return;
    m_Alerts.clear();
    Q_EMIT alertsChanged();
}

void EkosBridge::expectStop()
{
    m_QuietUntil = QDateTime::currentMSecsSinceEpoch() + 20000;
}

void EkosBridge::start()
{
    if (auto ekos = manager())
        ekos->start();
}

void EkosBridge::stop()
{
    expectStop();
    if (auto ekos = manager())
        ekos->stop();
}

void EkosBridge::connectDevices()
{
    if (auto ekos = manager())
        ekos->connectDevices();
}

void EkosBridge::disconnectDevices()
{
    expectStop();
    if (auto ekos = manager())
        ekos->disconnectDevices();
}

void EkosBridge::showClassicEkos()
{
    auto ekos = manager();
    if (ekos == nullptr)
        return;

    ekos->show();
    ekos->raise();
    ekos->activateWindow();
}

void EkosBridge::showSkyMap()
{
    auto kstars = KStars::Instance();
    if (kstars == nullptr)
        return;

    kstars->show();
    kstars->raise();
    kstars->activateWindow();
}

bool EkosBridge::standalone() const
{
    return Window::standalone();
}

PreviewImageProvider::PreviewImageProvider(EkosBridge *bridge)
    : QQuickImageProvider(QQuickImageProvider::Image), m_Bridge(bridge)
{
}

namespace
{
// Renders an image in shades of red only, to keep dark adaptation at night.
QImage toNightImage(const QImage &image)
{
    QImage night = image.convertToFormat(QImage::Format_RGB32);
    for (int y = 0; y < night.height(); ++y)
    {
        auto line = reinterpret_cast<QRgb *>(night.scanLine(y));
        for (int x = 0; x < night.width(); ++x)
            line[x] = qRgb(qGray(line[x]), 0, 0);
    }
    return night;
}
}

QImage PreviewImageProvider::requestImage(const QString &id, QSize *size, const QSize &requestedSize)
{
    // id is "<source>/<revision>" or "<source>/<revision>/night".
    const bool night = id.endsWith(QLatin1String("/night"));
    const QString name = id.section(QLatin1Char('/'), 0, 0);
    const auto source = m_Bridge ? m_Bridge->imageSource(name) : nullptr;

    QImage image = source ? source->image() : QImage();
    if (m_Bridge && name == m_Bridge->live()->name())
        image = m_Bridge->live()->image();
    if (image.isNull())
    {
        // QML shows an empty image instead of an error before the first frame.
        image = QImage(1, 1, QImage::Format_ARGB32);
        image.fill(Qt::transparent);
    }
    else
    {
        // Only scale down: full frames are much larger than the screen.
        if (requestedSize.width() > 0 && requestedSize.height() > 0
                && (image.width() > requestedSize.width() || image.height() > requestedSize.height()))
            image = image.scaled(requestedSize, Qt::KeepAspectRatio, Qt::SmoothTransformation);
        if (night)
            image = toNightImage(image);
    }

    if (size)
        *size = image.size();

    return image;
}

}
