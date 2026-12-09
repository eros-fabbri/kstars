/*
    SPDX-FileCopyrightText: 2026 Eros Fabbri

    SPDX-License-Identifier: GPL-2.0-or-later
*/

#include "imagebridge.h"

#include "Options.h"
#include "config-kstars.h"
#include "ekos/auxiliary/stellarsolverprofile.h"
#include "fitsviewer/fitsdata.h"
#include "fitsviewer/fitsstardetector.h"
#include "fitsviewer/fitsview.h"

#include <algorithm>
#include <cmath>

namespace EkosQuick
{

namespace
{
constexpr int HistogramBins = 64;
constexpr int MaxStars = 400;
}

ImageBridge::ImageBridge(const QString &name, QObject *parent) : QObject(parent), m_Name(name)
{
    connect(&m_Finding, &QFutureWatcher<bool>::finished, this, [this]()
    {
        readStars();
        // The search also gives the HFR of the frame.
        Q_EMIT imageChanged();
    });
}

void ImageBridge::setView(FITSView *view)
{
    if (view == m_View.data())
        return;

    for (const auto &connection : std::as_const(m_Connections))
        disconnect(connection);
    m_Connections.clear();

    m_View = view;
    if (view)
    {
        m_Connections << connect(view, &FITSView::loaded, this, &ImageBridge::frameChanged);
        m_Connections << connect(view, &FITSView::updated, this, &ImageBridge::frameChanged);
        // A view that already shows a frame.
        if (!view->getDisplayImage().isNull())
            frameChanged();
    }
}

void ImageBridge::frameChanged()
{
    ++m_Revision;
    readStars();
    Q_EMIT imageChanged();
}

QImage ImageBridge::image() const
{
    return m_View && m_Revision > 0 ? m_View->getDisplayImage() : QImage();
}

int ImageBridge::imageWidth() const
{
    return m_View ? m_View->getDisplayImage().width() : 0;
}

int ImageBridge::imageHeight() const
{
    return m_View ? m_View->getDisplayImage().height() : 0;
}

bool ImageBridge::stretched() const
{
    return m_View && m_View->isImageStretched();
}

void ImageBridge::setStretched(bool stretched)
{
    if (m_View.isNull() || stretched == m_View->isImageStretched())
        return;
    if (stretched)
        m_View->setAutoStretchParams();
    else
        m_View->setStretch(false);
    // The view redraws its display image at once.
    frameChanged();
}

QVariantMap ImageBridge::statistics() const
{
    QVariantMap result;
    if (m_View.isNull() || m_View->imageData().isNull() || m_Revision == 0)
        return result;

    const auto &data = m_View->imageData();
    const auto &stats = data->getStatistics();
    result[QStringLiteral("width")] = stats.width;
    result[QStringLiteral("height")] = stats.height;
    result[QStringLiteral("mean")] = stats.mean[0];
    result[QStringLiteral("median")] = stats.median[0];
    result[QStringLiteral("stdDev")] = stats.stddev[0];
    result[QStringLiteral("min")] = stats.min[0];
    result[QStringLiteral("max")] = stats.max[0];
    const bool searched = data->areStarsSearched();
    result[QStringLiteral("stars")] = searched ? data->getDetectedStars() : -1;
    const double hfr = searched && data->getDetectedStars() > 0 ? data->getHFR() : -1;
    result[QStringLiteral("hfr")] = std::isfinite(hfr) ? hfr : -1;
    return result;
}

QVariantList ImageBridge::histogram() const
{
    QVariantList bins;
    if (m_View.isNull() || m_View->imageData().isNull() || m_Revision == 0)
        return bins;

    const auto &data = m_View->imageData();
    if (!data->isHistogramConstructed())
        data->constructHistogram();
    const auto &frequency = data->getHistogramFrequency(0);
    if (frequency.isEmpty())
        return bins;

    // Fold the histogram into a few bins, then scale them so the faint tail stays visible.
    QVector<double> folded(HistogramBins, 0.0);
    for (int i = 0; i < frequency.size(); ++i)
        folded[std::min<int>(HistogramBins - 1, i * HistogramBins / frequency.size())] += frequency[i];
    const double peak = *std::max_element(folded.cbegin(), folded.cend());
    for (double value : std::as_const(folded))
        bins.append(peak > 0 ? std::sqrt(value / peak) : 0.0);
    return bins;
}

void ImageBridge::readStars()
{
    m_Stars.clear();
    if (m_View && !m_View->imageData().isNull() && m_View->imageData()->areStarsSearched())
    {
        const auto &data = m_View->imageData();
        // Stars are in data pixels; the display image can be smaller (preview sampling).
        const double scale = data->width() > 0 ? double(m_View->getDisplayImage().width()) / data->width() : 1.0;
        QList<Edge *> centers = data->getStarCenters();
        std::sort(centers.begin(), centers.end(), [](const Edge * a, const Edge * b)
        {
            return a->sum > b->sum;
        });
        for (const Edge *star : std::as_const(centers))
        {
            if (m_Stars.size() >= MaxStars)
                break;
            m_Stars.append(QVariantMap
            {
                {QStringLiteral("x"), star->x * scale},
                {QStringLiteral("y"), star->y * scale},
                {QStringLiteral("hfr"), star->HFR},
            });
        }
    }
    Q_EMIT starsChanged();
}

void ImageBridge::findStars()
{
    if (m_View.isNull() || m_View->imageData().isNull() || m_Finding.isRunning())
        return;

    if (m_View->imageData()->areStarsSearched())
    {
        readStars();
        return;
    }

#ifdef HAVE_STELLARSOLVER
    // The same detection as the star button of the FITS viewer.
    QVariantMap extractionSettings;
    extractionSettings[QStringLiteral("optionsProfileIndex")] = Options::hFROptionsProfile();
    extractionSettings[QStringLiteral("optionsProfileGroup")] = static_cast<int>(Ekos::HFRProfiles);
    m_View->imageData()->setSourceExtractorSettings(extractionSettings);
#endif
    m_Finding.setFuture(m_View->findStars(ALGORITHM_SEP));
    Q_EMIT starsChanged();
}

}
