/*
    SPDX-FileCopyrightText: 2026 Eros Fabbri

    SPDX-License-Identifier: GPL-2.0-or-later
*/

pragma Singleton

import QtQuick

// Requests from one page to another: open a page, or plan a target in the scheduler.
QtObject {
    signal openPage(int page)
    // Opens the Scheduler page with a new job for this target in the job editor.
    signal planTarget(string name)
}
