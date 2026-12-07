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
#include <QComboBox>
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

namespace
{
// The fields of an optical train that name a device or a scope.
const QStringList TrainDeviceFields =
{
    QStringLiteral("mount"), QStringLiteral("camera"), QStringLiteral("scope"), QStringLiteral("focuser"),
    QStringLiteral("filterwheel"), QStringLiteral("guider"), QStringLiteral("rotator"), QStringLiteral("dustcap"),
    QStringLiteral("lightbox")
};
}

QVariantMap ProfileBridge::trainOptions() const
{
    QVariantMap options;
    if (!ekosRunning())
        return options;

    // The classic editor keeps its choices, refreshed with the devices, in its combo boxes.
    auto manager = Ekos::OpticalTrainManager::Instance();
    const QMap<QString, QComboBox *> boxes =
    {
        {QStringLiteral("mount"), manager->mountComboBox},
        {QStringLiteral("camera"), manager->cameraComboBox},
        {QStringLiteral("scope"), manager->scopeComboBox},
        {QStringLiteral("focuser"), manager->focusComboBox},
        {QStringLiteral("filterwheel"), manager->filterComboBox},
        {QStringLiteral("guider"), manager->guiderComboBox},
        {QStringLiteral("rotator"), manager->rotatorComboBox},
        {QStringLiteral("dustcap"), manager->dustCapComboBox},
        {QStringLiteral("lightbox"), manager->lightBoxComboBox},
    };
    for (auto it = boxes.constBegin(); it != boxes.constEnd(); ++it)
    {
        QStringList items;
        for (int i = 0; i < it.value()->count(); ++i)
            items.append(it.value()->itemText(i));
        options.insert(it.key(), items);
    }
    return options;
}

QString ProfileBridge::setTrainValue(const QString &train, const QString &field, const QVariant &value)
{
    if (!ekosRunning())
        return tr("Start Ekos to edit optical trains.");

    auto manager = Ekos::OpticalTrainManager::Instance();
    if (!manager->getTrainNames().contains(train))
        return tr("There is no optical train named %1.").arg(train);

    if (field == QLatin1String("reducer"))
    {
        bool ok = false;
        const double reducer = value.toDouble(&ok);
        if (!ok || reducer <= 0 || reducer > 5)
            return tr("The reducer or barlow factor must be between 0 and 5.");
        manager->setOpticalTrainValue(train, field, reducer);
    }
    else if (TrainDeviceFields.contains(field))
    {
        const QString choice = value.toString();
        if (!trainOptions().value(field).toStringList().contains(choice))
            return tr("%1 is not available for this optical train.").arg(choice);
        manager->setOpticalTrainValue(train, field, choice);
    }
    else
        return tr("Unknown optical train field: %1.").arg(field);

    return QString();
}

QString ProfileBridge::addTrain(const QString &name)
{
    if (!ekosRunning())
        return tr("Start Ekos to edit optical trains.");

    const QString trainName = name.trimmed();
    if (trainName.isEmpty())
        return tr("The optical train needs a name.");

    auto manager = Ekos::OpticalTrainManager::Instance();
    if (manager->getTrainNames().contains(trainName))
        return tr("An optical train named %1 already exists.").arg(trainName);

    QJsonObject train
    {
        {QStringLiteral("name"), trainName},
        {QStringLiteral("reducer"), 1.0},
    };
    for (const auto &field : TrainDeviceFields)
        train.insert(field, QStringLiteral("--"));
    manager->addOpticalTrain(train);
    Q_EMIT opticalTrainsChanged();
    return QString();
}

QString ProfileBridge::renameTrain(const QString &train, const QString &newName)
{
    if (!ekosRunning())
        return tr("Start Ekos to edit optical trains.");

    const QString trainName = newName.trimmed();
    auto manager = Ekos::OpticalTrainManager::Instance();
    if (trainName.isEmpty())
        return tr("The optical train needs a name.");
    if (trainName == train)
        return QString();
    if (manager->getTrainNames().contains(trainName))
        return tr("An optical train named %1 already exists.").arg(trainName);
    if (!manager->setOpticalTrainValue(train, QStringLiteral("name"), trainName))
        return tr("There is no optical train named %1.").arg(train);

    manager->refreshTrains();
    Q_EMIT opticalTrainsChanged();
    return QString();
}

QString ProfileBridge::removeTrain(const QString &train)
{
    if (!ekosRunning())
        return tr("Start Ekos to edit optical trains.");

    auto manager = Ekos::OpticalTrainManager::Instance();
    if (manager->getTrainNames().size() <= 1)
        return tr("A profile needs at least one optical train.");
    if (!manager->removeOpticalTrain(train))
        return tr("There is no optical train named %1.").arg(train);

    Q_EMIT opticalTrainsChanged();
    return QString();
}

void ProfileBridge::editOpticalTrain(const QString &name)
{
    if (!ekosRunning())
        return;
    Ekos::OpticalTrainManager::Instance()->openEditor(name);
}

}
