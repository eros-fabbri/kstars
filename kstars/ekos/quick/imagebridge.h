/*
    SPDX-FileCopyrightText: 2026 Eros Fabbri

    SPDX-License-Identifier: GPL-2.0-or-later
*/

#pragma once

#include <QFutureWatcher>
#include <QImage>
#include <QObject>
#include <QPointer>
#include <QVariantList>
#include <QVariantMap>

class FITSView;

namespace EkosQuick
{

/**
 * @brief ImageBridge shows the frames of one Ekos FITS view to QML.
 *
 * QML loads the frame from "image://ekos/<name>/<revision>[/night]" and reads its statistics, its
 * histogram and the stars Ekos found in it, with their HFR, in the coordinates of the displayed image.
 * The view stays owned by Ekos: the bridge only watches it.
 */
class ImageBridge : public QObject
{
        Q_OBJECT
        Q_PROPERTY(QString name READ name CONSTANT)
        Q_PROPERTY(int revision READ revision NOTIFY imageChanged)
        Q_PROPERTY(int imageWidth READ imageWidth NOTIFY imageChanged)
        Q_PROPERTY(int imageHeight READ imageHeight NOTIFY imageChanged)
        Q_PROPERTY(bool stretched READ stretched WRITE setStretched NOTIFY imageChanged)
        Q_PROPERTY(QVariantMap statistics READ statistics NOTIFY imageChanged)
        Q_PROPERTY(QVariantList histogram READ histogram NOTIFY imageChanged)
        Q_PROPERTY(QVariantList stars READ stars NOTIFY starsChanged)
        Q_PROPERTY(bool findingStars READ findingStars NOTIFY starsChanged)

    public:
        explicit ImageBridge(const QString &name, QObject *parent = nullptr);

        /** Watches this view from now on; nullptr shows nothing. */
        void setView(FITSView *view);

        QString name() const
        {
            return m_Name;
        }
        /** 0 until the first frame. */
        int revision() const
        {
            return m_Revision;
        }
        int imageWidth() const;
        int imageHeight() const;
        bool stretched() const;
        void setStretched(bool stretched);
        /** width, height, mean, median, stdDev, min, max, stars (-1 if not searched) and hfr (-1 if none). */
        QVariantMap statistics() const;
        /** 64 bins of the first channel, each 0 to 1 on a square root scale. */
        QVariantList histogram() const;
        /** x, y and hfr of each star found, in display image pixels, brightest first, at most 400. */
        QVariantList stars() const
        {
            return m_Stars;
        }
        bool findingStars() const
        {
            return m_Finding.isRunning();
        }

        /** The frame as displayed (stretched or not). Null before the first frame. */
        QImage image() const;

        /** Detects the stars and measures their HFR, like the star button of the FITS viewer. */
        Q_INVOKABLE void findStars();

    Q_SIGNALS:
        void imageChanged();
        void starsChanged();

    private:
        void frameChanged();
        void readStars();

        QString m_Name;
        QPointer<FITSView> m_View;
        QList<QMetaObject::Connection> m_Connections;
        int m_Revision {0};
        QVariantList m_Stars;
        QFutureWatcher<bool> m_Finding;
};

}
