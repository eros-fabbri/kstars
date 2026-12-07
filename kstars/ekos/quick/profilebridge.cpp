/*
    SPDX-FileCopyrightText: 2026 Eros Fabbri

    SPDX-License-Identifier: GPL-2.0-or-later
*/

#include "profilebridge.h"

#include "ekos/auxiliary/opticaltrainmanager.h"
#include "ekos/manager.h"
#include "indi/driverinfo.h"
#include "indi/drivermanager.h"
#include "indi/indicommon.h"

#include <QCollator>
#include <QJsonArray>
#include <QJsonObject>
#include <QMap>
#include <QSet>

namespace EkosQuick
{

ProfileBridge::ProfileBridge(QObject *parent) : QObject(parent)
{
    m_Manager = Ekos::Manager::Instance();
    if (m_Manager)
    {
        // Optical trains are loaded with the profile, when Ekos starts.
        connect(m_Manager, &Ekos::Manager::ekosStatusChanged, this, [this]()
        {
            watchOpticalTrains();
            Q_EMIT opticalTrainsChanged();
        });
    }
    watchOpticalTrains();
}

Ekos::Manager *ProfileBridge::manager() const
{
    return m_Manager.data();
}

bool ProfileBridge::ekosRunning() const
{
    auto ekos = manager();
    return ekos && ekos->ekosStatus() != Ekos::Idle;
}

void ProfileBridge::watchOpticalTrains()
{
    if (m_WatchingTrains || !ekosRunning())
        return;

    // Only touch the optical train manager once Ekos runs: it needs a profile.
    connect(Ekos::OpticalTrainManager::Instance(), &Ekos::OpticalTrainManager::updated, this,
            &ProfileBridge::opticalTrainsChanged);
    m_WatchingTrains = true;
}

QVariantList ProfileBridge::driverCatalog() const
{
    // The families a profile is usually made of come first, in this order.
    static const QList<DeviceFamily> mainFamilies =
    {
        KSTARS_TELESCOPE, KSTARS_CCD, KSTARS_FOCUSER, KSTARS_FILTER, KSTARS_ROTATOR, KSTARS_AUXILIARY,
        KSTARS_DOME, KSTARS_WEATHER, KSTARS_POWER, KSTARS_ADAPTIVE_OPTICS, KSTARS_DETECTORS, KSTARS_SPECTROGRAPHS
    };
    static const QMap<DeviceFamily, QString> familyNames =
    {
        {KSTARS_TELESCOPE, tr("Mounts")},
        {KSTARS_CCD, tr("Cameras")},
        {KSTARS_FOCUSER, tr("Focusers")},
        {KSTARS_FILTER, tr("Filter wheels")},
        {KSTARS_ROTATOR, tr("Rotators")},
        {KSTARS_AUXILIARY, tr("Auxiliary")},
        {KSTARS_DOME, tr("Domes")},
        {KSTARS_WEATHER, tr("Weather")},
        {KSTARS_POWER, tr("Power")},
        {KSTARS_ADAPTIVE_OPTICS, tr("Adaptive optics")},
        {KSTARS_DETECTORS, tr("Detectors")},
        {KSTARS_SPECTROGRAPHS, tr("Spectrographs")},
    };

    QMap<DeviceFamily, QSet<QString>> labels;
    for (const auto &driver : DriverManager::Instance()->getDrivers())
    {
        if (driver && !driver->getLabel().isEmpty())
            labels[driver->getType()].insert(driver->getLabel());
    }

    QCollator collator;
    collator.setNumericMode(true);
    collator.setCaseSensitivity(Qt::CaseInsensitive);

    QVariantList catalog;
    for (const auto family : mainFamilies)
    {
        if (!labels.contains(family))
            continue;
        QStringList drivers = labels.value(family).values();
        std::sort(drivers.begin(), drivers.end(), collator);
        catalog.append(QVariantMap{{QStringLiteral("family"), familyNames.value(family)},
            {QStringLiteral("drivers"), drivers}});
    }
    return catalog;
}

QVariantList ProfileBridge::opticalTrains() const
{
    QVariantList trains;
    if (!ekosRunning())
        return trains;

    for (const auto &train : Ekos::OpticalTrainManager::Instance()->getOpticalTrains())
        trains.append(train);
    return trains;
}

QVariantMap ProfileBridge::profile(const QString &name) const
{
    QVariantMap profile
    {
        {QStringLiteral("name"), QString()},
        {QStringLiteral("mode"), QStringLiteral("local")},
        {QStringLiteral("remote_host"), QStringLiteral("localhost")},
        {QStringLiteral("remote_port"), 7624},
        {QStringLiteral("auto_connect"), true},
        {QStringLiteral("port_selector"), false},
        {QStringLiteral("guiding"), InternalGuider},
        {QStringLiteral("remote_guiding_host"), QStringLiteral("localhost")},
        {QStringLiteral("remote_guiding_port"), 4400},
        {QStringLiteral("use_web_manager"), false},
        {QStringLiteral("drivers"), QStringList()},
        {QStringLiteral("remote"), QString()},
    };

    auto ekos = manager();
    if (ekos == nullptr || name.isEmpty())
        return profile;

    const QJsonObject json = ekos->getNamedProfile(name);
    if (json.isEmpty())
        return profile;

    for (auto it = json.constBegin(); it != json.constEnd(); ++it)
    {
        if (profile.contains(it.key()) && it.key() != QLatin1String("drivers"))
            profile[it.key()] = it.value().toVariant();
    }
    if (json[QStringLiteral("remote_host")].toString().isEmpty())
        profile[QStringLiteral("remote_host")] = QStringLiteral("localhost");
    if (json[QStringLiteral("remote_port")].toInt() <= 0)
        profile[QStringLiteral("remote_port")] = 7624;

    // The drivers are grouped by family: flatten them into one list.
    QStringList drivers;
    const QJsonObject families = json[QStringLiteral("drivers")].toObject();
    for (auto it = families.constBegin(); it != families.constEnd(); ++it)
    {
        for (const auto &label : it.value().toArray())
        {
            if (!drivers.contains(label.toString()))
                drivers.append(label.toString());
        }
    }
    drivers.sort(Qt::CaseInsensitive);
    profile[QStringLiteral("drivers")] = drivers;
    return profile;
}

QString ProfileBridge::saveProfile(const QVariantMap &profile, bool isNew)
{
    auto ekos = manager();
    if (ekos == nullptr)
        return tr("Ekos is not available.");

    const QString name = profile.value(QStringLiteral("name")).toString().trimmed();
    if (name.isEmpty())
        return tr("The profile needs a name.");

    const QStringList existing = ekos->getProfiles();
    if (isNew && existing.contains(name))
        return tr("A profile named %1 already exists.").arg(name);
    if (!isNew && !existing.contains(name))
        return tr("There is no profile named %1.").arg(name);
    if (!isNew && name == ekos->getCurrentProfile() && ekosRunning())
        return tr("Stop Ekos before changing the profile it runs.");

    const bool remote = profile.value(QStringLiteral("mode")).toString() == QLatin1String("remote");
    const QStringList drivers = profile.value(QStringLiteral("drivers")).toStringList();
    const QString remoteDrivers = profile.value(QStringLiteral("remote")).toString().trimmed();
    if (drivers.isEmpty() && remoteDrivers.isEmpty())
        return tr("Add at least one driver.");

    for (const auto &label : drivers)
    {
        if (!DriverManager::Instance()->findDriverByLabel(label))
            return tr("Unknown driver: %1.").arg(label);
    }

    QJsonObject json;
    json[QStringLiteral("name")] = name;
    json[QStringLiteral("mode")] = remote ? QStringLiteral("remote") : QStringLiteral("local");
    json[QStringLiteral("remote_host")] = profile.value(QStringLiteral("remote_host")).toString().trimmed();
    json[QStringLiteral("remote_port")] = profile.value(QStringLiteral("remote_port")).toString();
    json[QStringLiteral("auto_connect")] = profile.value(QStringLiteral("auto_connect")).toBool();
    json[QStringLiteral("port_selector")] = profile.value(QStringLiteral("port_selector")).toBool();
    json[QStringLiteral("guiding")] = profile.value(QStringLiteral("guiding")).toInt();
    json[QStringLiteral("remote_guiding_host")] = profile.value(QStringLiteral("remote_guiding_host")).toString().trimmed();
    json[QStringLiteral("remote_guiding_port")] = profile.value(QStringLiteral("remote_guiding_port")).toString();
    json[QStringLiteral("use_web_manager")] = remote && profile.value(QStringLiteral("use_web_manager")).toBool();
    json[QStringLiteral("drivers")] = QJsonArray::fromStringList(drivers);
    json[QStringLiteral("remote")] = remoteDrivers;

    if (isNew)
        ekos->addNamedProfile(json);
    else
        ekos->editNamedProfile(json);

    Q_EMIT profilesEdited();
    return QString();
}

QString ProfileBridge::deleteProfile(const QString &name)
{
    auto ekos = manager();
    if (ekos == nullptr)
        return tr("Ekos is not available.");
    if (name == QLatin1String("Simulators"))
        return tr("The Simulators profile cannot be deleted.");
    if (name == ekos->getCurrentProfile() && ekosRunning())
        return tr("Stop Ekos before deleting the profile it runs.");

    ekos->deleteNamedProfile(name);
    Q_EMIT profilesEdited();
    return QString();
}

void ProfileBridge::editOpticalTrain(const QString &name)
{
    if (!ekosRunning())
        return;
    Ekos::OpticalTrainManager::Instance()->openEditor(name);
}

}
