// SPDX-License-Identifier: GPL-3.0-only
#include "SmoothGradient.h"

#include <QPainter>
#include <QPainterPath>
#include <QQuickWindow>
#include <algorithm>
#include <cmath>

namespace {
struct Stop {
    double pos;
    double r, g, b, a;  // 0..255, não pré-multiplicado
};
}  // namespace

SmoothGradient::SmoothGradient(QQuickItem* parent) : QQuickPaintedItem(parent)
{
    setAntialiasing(true);
}

void SmoothGradient::setStops(const QVariantList& s)
{
    m_stops = s;
    invalidate();
    emit stopsChanged();
}

void SmoothGradient::setHorizontal(bool h)
{
    if (h == m_horizontal)
        return;
    m_horizontal = h;
    invalidate();
    emit horizontalChanged();
}

void SmoothGradient::setRadius(qreal r)
{
    if (qFuzzyCompare(r, m_radius))
        return;
    m_radius = r;
    update();
    emit radiusChanged();
}

void SmoothGradient::geometryChange(const QRectF& n, const QRectF& o)
{
    QQuickPaintedItem::geometryChange(n, o);
    if (n.size() != o.size())
        invalidate();
}

void SmoothGradient::invalidate()
{
    m_cache = QImage();
    update();
}

void SmoothGradient::paint(QPainter* painter)
{
    const qreal dpr = window() ? window()->effectiveDevicePixelRatio() : 1.0;
    const int w = std::max(1, int(std::ceil(width() * dpr)));
    const int h = std::max(1, int(std::ceil(height() * dpr)));

    if (m_cache.size() != QSize(w, h)) {
        QList<Stop> stops;
        for (const auto& v : m_stops) {
            auto pair = v.toList();
            if (pair.size() < 2)
                continue;
            QColor c = pair.at(1).value<QColor>();
            if (!c.isValid())
                c = QColor(pair.at(1).toString());
            stops.append({ pair.at(0).toDouble(), c.redF() * 255, c.greenF() * 255, c.blueF() * 255, c.alphaF() * 255 });
        }
        std::sort(stops.begin(), stops.end(), [](const Stop& a, const Stop& b) { return a.pos < b.pos; });
        if (stops.isEmpty())
            stops.append({ 0, 0, 0, 0, 0 });

        // cor em cada posição ao longo do degradê (em ponto flutuante)
        const int len = m_horizontal ? w : h;
        QList<Stop> line(len);
        for (int i = 0; i < len; i++) {
            double t = len > 1 ? double(i) / (len - 1) : 0;
            const Stop* lo = &stops.first();
            const Stop* hi = &stops.last();
            for (int k = 0; k + 1 < stops.size(); k++) {
                if (t >= stops[k].pos && t <= stops[k + 1].pos) {
                    lo = &stops[k];
                    hi = &stops[k + 1];
                    break;
                }
            }
            if (t < stops.first().pos)
                hi = lo;
            if (t > stops.last().pos)
                lo = hi;
            double span = hi->pos - lo->pos;
            double f = span > 0 ? (t - lo->pos) / span : 0;
            f = f * f * (3 - 2 * f);  // suaviza as emendas
            line[i] = { t, lo->r + (hi->r - lo->r) * f, lo->g + (hi->g - lo->g) * f, lo->b + (hi->b - lo->b) * f,
                        lo->a + (hi->a - lo->a) * f };
        }

        m_cache = QImage(w, h, QImage::Format_ARGB32_Premultiplied);
        quint32 seed = 0x9E3779B9u;
        auto noise = [&seed]() {  // ruído triangular em [-1, 1) níveis de cor (dither)
            seed ^= seed << 13;
            seed ^= seed >> 17;
            seed ^= seed << 5;
            double a = (seed & 0xFFFF) / 65536.0;
            double b = (seed >> 16) / 65536.0;
            return a + b - 1.0;
        };
        auto q = [](double v) { return int(std::clamp(std::floor(v + 0.5), 0.0, 255.0)); };
        for (int y = 0; y < h; y++) {
            auto row = reinterpret_cast<QRgb*>(m_cache.scanLine(y));
            for (int x = 0; x < w; x++) {
                const Stop& s = line[m_horizontal ? x : y];
                double n = noise();
                int a = q(s.a + n * (s.a > 0 && s.a < 255 ? 1 : 0));
                double k = a / 255.0;
                row[x] = qRgba(std::min(q(s.r * k + n), a), std::min(q(s.g * k + n), a), std::min(q(s.b * k + n), a), a);
            }
        }
        m_cache.setDevicePixelRatio(dpr);
    }

    if (m_radius > 0) {
        painter->setRenderHint(QPainter::Antialiasing);
        QPainterPath path;
        path.addRoundedRect(QRectF(0, 0, width(), height()), m_radius, m_radius);
        painter->setClipPath(path);
    }
    painter->drawImage(QPointF(0, 0), m_cache);
}
