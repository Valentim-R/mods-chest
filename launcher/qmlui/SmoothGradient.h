// SPDX-License-Identifier: GPL-3.0-only
// Degradê calculado pixel a pixel na resolução real da tela, com dither (ruído de ±½ nível de cor)
// pra não aparecer faixa. Usado no fundo e nas capas da interface nova.
#pragma once

#include <QImage>
#include <QQuickPaintedItem>
#include <QVariantList>

class SmoothGradient : public QQuickPaintedItem {
    Q_OBJECT
    // stops: [[posição 0..1, cor], ...]  (a cor pode ter transparência)
    Q_PROPERTY(QVariantList stops READ stops WRITE setStops NOTIFY stopsChanged)
    Q_PROPERTY(bool horizontal READ horizontal WRITE setHorizontal NOTIFY horizontalChanged)
    Q_PROPERTY(qreal radius READ radius WRITE setRadius NOTIFY radiusChanged)
   public:
    explicit SmoothGradient(QQuickItem* parent = nullptr);
    void paint(QPainter* painter) override;

    QVariantList stops() const { return m_stops; }
    void setStops(const QVariantList& s);
    bool horizontal() const { return m_horizontal; }
    void setHorizontal(bool h);
    qreal radius() const { return m_radius; }
    void setRadius(qreal r);

   signals:
    void stopsChanged();
    void horizontalChanged();
    void radiusChanged();

   protected:
    void geometryChange(const QRectF& newGeometry, const QRectF& oldGeometry) override;

   private:
    void invalidate();
    QVariantList m_stops;
    bool m_horizontal = false;
    qreal m_radius = 0;
    QImage m_cache;
};
