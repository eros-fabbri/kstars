/*
    SPDX-FileCopyrightText: 2026 Eros Fabbri

    SPDX-License-Identifier: GPL-2.0-or-later
*/

#pragma once

#include <QObject>
#include <QPointer>

class QQmlApplicationEngine;
class QQuickWindow;

namespace EkosQuick
{

class EkosBridge;

/**
 * @brief Window is the experimental QML user interface of Ekos.
 *
 * It runs next to the classic Ekos window and drives the same Ekos::Manager. It is opened from the
 * Tools menu or with the --ekos-quick command line option, and lives until KStars closes. With
 * --ekos-only, it is the only window KStars shows.
 */
class Window : public QObject
{
        Q_OBJECT

    public:
        /** Opens the window, creating it the first time. */
        static void show();
        /** Deletes the window, if it was created. */
        static void release();

        /**
         * Runs KStars with this interface only: the sky map window stays hidden until it is asked for,
         * and closing this window quits KStars. Set before KStars creates its main window.
         */
        static void setStandalone(bool standalone);
        static bool standalone()
        {
            return s_Standalone;
        }

    protected:
        bool eventFilter(QObject *watched, QEvent *event) override;

    private:
        explicit Window(QObject *parent);
        ~Window() override;

        void raise();

        static Window *s_Instance;
        static bool s_Standalone;

        QQmlApplicationEngine *m_Engine {nullptr};
        EkosBridge *m_Bridge {nullptr};
        QPointer<QQuickWindow> m_Window;
};

}
