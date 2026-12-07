/*
    SPDX-FileCopyrightText: 2026 Eros Fabbri

    SPDX-License-Identifier: GPL-2.0-or-later
*/

#pragma once

#include <QObject>
#include <QPointer>
#include <QVariantList>
#include <QVariantMap>

namespace Ekos
{
class Manager;
}

namespace EkosQuick
{

/**
 * @brief ProfileBridge exposes the equipment profiles and the optical trains to the QML user interface.
 *
 * Profiles are read and written as the JSON maps of Ekos::Manager (getNamedProfile, addNamedProfile,
 * editNamedProfile), so they are saved exactly as the classic profile editor saves them.
 */
class ProfileBridge : public QObject
{
        Q_OBJECT
        Q_PROPERTY(QVariantList driverCatalog READ driverCatalog CONSTANT)
        Q_PROPERTY(QVariantList opticalTrains READ opticalTrains NOTIFY opticalTrainsChanged)

    public:
        /** Same values as ProfileInfo guidertype. */
        enum GuiderType
        {
            InternalGuider,
            PHD2Guider,
            LinGuider
        };
        Q_ENUM(GuiderType)

        explicit ProfileBridge(QObject *parent = nullptr);

        /**
         * The INDI drivers that can be added to a profile, by device family: a list of maps with
         * family (a translated name) and drivers (sorted driver labels).
         */
        QVariantList driverCatalog() const;

        /**
         * The optical trains of the current profile, as maps with name, mount, camera, scope, reducer,
         * focuser, filterwheel, guider, rotator, dustcap and lightbox. Empty until Ekos loads a profile.
         */
        QVariantList opticalTrains() const;

        /**
         * A profile as a map: name, mode ("local" or "remote"), remote_host, remote_port, auto_connect,
         * port_selector, guiding (GuiderType), remote_guiding_host, remote_guiding_port, use_web_manager,
         * drivers (a list of driver labels) and remote (remote drivers, comma separated).
         * A new profile has an empty name.
         */
        Q_INVOKABLE QVariantMap profile(const QString &name) const;

        /**
         * Saves a profile given as profile() returns it, adding it if isNew is true.
         * Returns an empty string on success, or the reason it was not saved.
         */
        Q_INVOKABLE QString saveProfile(const QVariantMap &profile, bool isNew);

        /** Deletes a profile. The Simulators profile and the profile Ekos runs cannot be deleted. */
        Q_INVOKABLE QString deleteProfile(const QString &name);

        /** Opens the classic optical train editor on the given train. */
        Q_INVOKABLE void editOpticalTrain(const QString &name);

    Q_SIGNALS:
        /** Emitted after a profile is added, changed or deleted. */
        void profilesEdited();
        void opticalTrainsChanged();

    private:
        Ekos::Manager *manager() const;
        bool ekosRunning() const;
        void watchOpticalTrains();

        QPointer<Ekos::Manager> m_Manager;
        bool m_WatchingTrains {false};
};

}
