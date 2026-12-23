// SPDX-License-Identifier: GPL-3.0-only
#include "SkinView3D.h"
#include <QPainter>
#include <cmath>
#include "minecraft/skins/SkinModel.h"

namespace {
// Personagem local para contas sem textura.
QImage fallback()
{
    QImage img(64, 64, QImage::Format_ARGB32);
    img.fill(Qt::transparent);
    QPainter p(&img);
    auto rect = [&](int x, int y, int w, int h, int rgb) { p.fillRect(x, y, w, h, QColor::fromRgb(rgb)); };
    rect(0, 0, 32, 16, 0x362338);
    rect(8, 10, 8, 6, 0xe5a575);
    rect(8, 10, 1, 2, 0x543044);
    rect(15, 10, 1, 2, 0x543044);
    for (int x : { 9, 13 }) {
        rect(x, 12, 2, 1, 0xffffff);
        rect(x == 9 ? 10 : 13, 12, 1, 1, 0x312744);
    }
    rect(11, 13, 2, 1, 0xb66d51);
    rect(10, 14, 4, 1, 0x874947);
    rect(0, 16, 16, 16, 0x343452);
    rect(0, 30, 16, 2, 0x201e30);
    rect(16, 48, 16, 16, 0x343452);
    rect(16, 62, 16, 2, 0x201e30);
    rect(16, 16, 48, 16, 0x266c55);
    rect(32, 48, 16, 16, 0x266c55);
    rect(40, 29, 16, 3, 0xda905d);
    rect(32, 61, 16, 3, 0xda905d);
    rect(23, 20, 2, 12, 0xe6c582);
    rect(21, 20, 6, 2, 0xffdb98);
    rect(16, 36, 24, 2, 0x429462);
    rect(32, 0, 32, 10, 0x368a61);
    rect(32, 9, 32, 1, 0x67be7c);
    rect(46, 8, 2, 2, 0xffc264);
    return img;
}

struct Vertex {
    float x, y, q, u, v;
};

struct Raster {
    QImage image;
    QVector<float> depth;
    float scale, center, cy, sy, cp, sp;
    Raster(int w, int h, bool bust, double yaw, double pitch)
        : image(w, h, QImage::Format_ARGB32_Premultiplied)
        , depth(w * h)
        , scale(bust ? qMin(w / 15.f, h / 12.f) : qMin(w / 20.f, h / 42.f))
        , center(bust ? 5.4f : 16.f)
        , cy(std::cos(yaw))
        , sy(std::sin(yaw))
        , cp(std::cos(pitch))
        , sp(std::sin(pitch))
    {
        image.fill(Qt::transparent);
    }

    Vertex project(float x, float y, float z) const
    {
        y -= center;
        float rz = cy * z - sy * x;
        float q = 1 / (1 - (cp * rz - sp * y) / 230);
        return { image.width() * .5f + scale * q * (cy * x + sy * z), image.height() * .5f + scale * q * (cp * y + sp * rz), q, 0, 0 };
    }

    // Interpolação em perspectiva. q cresce em direção à câmera.
    void triangle(Vertex a, Vertex b, Vertex c, const QImage& texture, int light)
    {
        float bx = b.x - a.x, by = b.y - a.y, cx = c.x - a.x, cy2 = c.y - a.y;
        float area = bx * cy2 - by * cx;
        if (area <= 0.0001f)
            return;
        int left = qMax(0, int(std::min({ a.x, b.x, c.x })));
        int right = qMin(image.width(), int(std::max({ a.x, b.x, c.x })) + 1);
        int top = qMax(0, int(std::min({ a.y, b.y, c.y })));
        int bottom = qMin(image.height(), int(std::max({ a.y, b.y, c.y })) + 1);
        for (int y = top; y < bottom; ++y) {
            auto line = reinterpret_cast<QRgb*>(image.scanLine(y));
            auto z = depth.data() + y * image.width();
            for (int x = left; x < right; ++x) {
                float dx = x + .5f - a.x, dy = y + .5f - a.y;
                float s = (dx * cy2 - dy * cx) / area, t = (dy * bx - dx * by) / area, r = 1 - s - t;
                if (std::min({ s, t, r }) < -0.00001f)
                    continue;
                r *= a.q;
                s *= b.q;
                t *= c.q;
                float q = r + s + t;
                // As mangas e o casaco têm faces coplanares. Empates de profundidade
                // mantêm a primeira face, inclusive com o erro de interpolação dos floats.
                if (q <= z[x] + 1e-6f)
                    continue;
                int u = int((r * a.u + s * b.u + t * c.u) / q), v = int((r * a.v + s * b.v + t * c.v) / q);
                QRgb col = reinterpret_cast<const QRgb*>(texture.constScanLine(v))[u];
                int alpha = qAlpha(col);
                if (!alpha)
                    continue;
                z[x] = q;
                auto under = line[x];
                auto blend = [&](int src, int dst) { return (src * light / 256 * alpha + dst * (255 - alpha)) / 255; };
                line[x] = qRgba(blend(qRed(col), qRed(under)), blend(qGreen(col), qGreen(under)), blend(qBlue(col), qBlue(under)),
                                alpha + qAlpha(under) * (255 - alpha) / 255);
            }
        }
    }

    // Bits do vértice: direita, baixo, frente. A capa é uma caixa virada para trás.
    void box(const QImage& tex, float x, float y, int w, int h, int d, int u, int v, float extra = 0, bool cape = false)
    {
        Vertex points[8];
        for (int i = 0; i < 8; ++i) {
            float px = x + ((i & 1) ? 1 : -1) * (w * .5f + extra);
            float py = ((i & 2) ? h + extra : -extra);
            float pz = ((i & 4) ? 1 : -1) * (d * .5f + extra);
            points[i] = cape ? project(-px, y + py * .982f - pz * .188f, -2.85f - pz * .982f - py * .188f) : project(px, y + py, pz);
        }
        auto face = [&](int a, int b, int c, int e, int tx, int ty, int tw, int th, int light, bool bottom = false) {
            auto uv = [&](int i, float s, float t) {
                Vertex p = points[i];
                p.u = (u + tx + s) * tex.width() / 64;
                p.v = (v + ty + (bottom ? th - t : t)) * tex.width() / 64;
                return p;
            };
            auto tl = uv(a, .001f, .001f), tr = uv(b, tw - .001f, .001f);
            auto bl = uv(c, .001f, th - .001f), br = uv(e, tw - .001f, th - .001f);
            triangle(tl, tr, br, tex, light);
            triangle(tl, br, bl, tex, light);
        };
        face(4, 5, 6, 7, d, d, w, h, 256);
        face(1, 0, 3, 2, 2 * d + w, d, w, h, 237);
        face(0, 4, 2, 6, 0, d, d, h, 198);
        face(5, 1, 7, 3, d + w, d, d, h, 216);
        face(0, 1, 4, 5, d, 0, w, d, 256);
        face(6, 7, 2, 3, d + w, 0, w, d, 160, true);
    }
};
}  // namespace

SkinView3D::SkinView3D()
{
    auto refresh = [this] {
        if (isVisible())
            update();
    };
    connect(this, &QQuickItem::visibleChanged, this, refresh);
    connect(this, &SkinView3D::poseChanged, this, refresh);
    connect(this, &SkinView3D::textureChanged, this, [this, refresh] {
        m_source = {};
        m_skin = {};
        m_cape = {};
        refresh();
    });
}

void SkinView3D::paint(QPainter* painter)
{
    if (!isVisible() || width() < 1 || height() < 1)
        return;
    if (m_source.isNull()) {
        if (!m_skinPath.isEmpty())
            m_source = QImage(m_skinPath);
        if (m_source.width() != 64 || (m_source.height() != 64 && m_source.height() != 32))
            m_source = fallback();
        if (!m_capePath.isEmpty()) {
            QImage cape(m_capePath);
            if (cape.width() >= 64 && cape.height() >= cape.width() / 2)
                m_cape = cape.convertToFormat(QImage::Format_ARGB32);
        }
    }
    if (m_skin.isNull() || m_renderedModel != m_model) {
        m_skin = SkinModel::textureForModel(m_source, m_model == "slim" ? SkinModel::SLIM : SkinModel::CLASSIC);
        m_renderedModel = m_model;
    }
    if (m_faceOnly) {
        // Rosto e camada do chapéu na mesma textura usada pela prévia.
        const int size = m_skin.width() / 8;
        painter->setRenderHint(QPainter::SmoothPixmapTransform, false);
        for (int x : { 1, 5 })
            painter->drawImage(boundingRect(), m_skin, QRect(x * size, size, size, size));
        return;
    }
    Raster r(qRound(width()), qRound(height()), m_bust, m_yaw, m_pitch);
    int arm = m_model == "slim" ? 3 : 4;
    for (bool outer : { false, true }) {
        float pad = outer ? .25f : 0;
        r.box(m_skin, 0, 8, 8, 12, 4, 16, outer ? 32 : 16, pad);
        r.box(m_skin, -4 - arm * .5f, 8, arm, 12, 4, 40, outer ? 32 : 16, pad);
        r.box(m_skin, 4 + arm * .5f, 8, arm, 12, 4, outer ? 48 : 32, 48, pad);
        if (!m_bust) {
            r.box(m_skin, -2, 20, 4, 12, 4, 0, outer ? 32 : 16, pad);
            r.box(m_skin, 2, 20, 4, 12, 4, outer ? 0 : 16, 48, pad);
        }
        r.box(m_skin, 0, 0, 8, 8, 8, outer ? 32 : 0, 0, 2 * pad);
    }
    if (!m_cape.isNull())
        r.box(m_cape, 0, 8, 10, 16, 1, 0, 0, 0, true);
    painter->drawImage(QPoint(), r.image);
}
