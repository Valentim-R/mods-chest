// SPDX-License-Identifier: GPL-3.0-only
#include "ArtCache.h"

#include <QCryptographicHash>
#include <QDir>
#include <QFile>
#include <QImageReader>
#include <QBuffer>
#include <memory>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QNetworkAccessManager>
#include <QNetworkReply>
#include <QNetworkRequest>
#include <QUrl>

#include "Application.h"
#include "BaseInstance.h"

ArtCache::ArtCache(QObject* parent) : QObject(parent)
{
    m_dir = QDir(APPLICATION->dataRoot()).filePath("cache/qmlui-art");
    QDir().mkpath(m_dir);
    // índice salvo: o que já foi baixado em outras aberturas
    QFile f(QDir(m_dir).filePath("index-v2.json"));
    if (f.open(QIODevice::ReadOnly)) {
        auto obj = QJsonDocument::fromJson(f.readAll()).object();
        for (auto it = obj.begin(); it != obj.end(); ++it) {
            auto o = it.value().toObject();
            Art a{ o.value("cover").toString(), o.value("hero").toString() };
            // só aceita se os arquivos ainda existem
            if (!a.cover.isEmpty() && !QFile::exists(QUrl(a.cover).toLocalFile()))
                a.cover.clear();
            if (!a.hero.isEmpty() && !QFile::exists(QUrl(a.hero).toLocalFile()))
                a.hero.clear();
            m_art.insert(it.key(), a);
        }
    }
}

QString ArtCache::keyFor(BaseInstance* inst) const
{
    if (!inst || !inst->isManagedPack())
        return {};
    auto type = inst->getManagedPackType();
    auto id = inst->getManagedPackID();
    if (id.isEmpty() || (type != "flame" && type != "modrinth"))
        return {};
    return type + "-" + id;
}

ArtCache::Art ArtCache::artFor(BaseInstance* inst)
{
    auto key = keyFor(inst);
    if (key.isEmpty())
        return {};
    if (m_art.contains(key))
        return m_art.value(key);
    if (!m_pending.contains(key)) {
        m_pending.insert(key);
        m_art.insert(key, {});  // evita repetir a busca nesta sessão se falhar
        fetchMeta(key, inst->getManagedPackType(), inst->getManagedPackID());
    }
    return {};
}

void ArtCache::fetchMeta(const QString& key, const QString& type, const QString& id)
{
    QNetworkRequest req;
    if (type == "flame") {
        auto apiKey = APPLICATION->getFlameAPIKey();
        if (apiKey.isEmpty())
            return;
        req.setUrl(QUrl("https://api.curseforge.com/v1/mods/" + id));
        req.setRawHeader("x-api-key", apiKey.toUtf8());
    } else {
        req.setUrl(QUrl("https://api.modrinth.com/v2/project/" + id));
    }
    req.setRawHeader("User-Agent", APPLICATION->getUserAgent().toUtf8());
    auto reply = APPLICATION->network()->get(req);
    connect(reply, &QNetworkReply::finished, this, [this, reply, key, type] {
        reply->deleteLater();
        if (reply->error() != QNetworkReply::NoError) {
            qWarning() << "QML UI: arte do modpack falhou" << key << reply->errorString();
            return;
        }
        auto root = QJsonDocument::fromJson(reply->readAll()).object();
        QString cover;
        QStringList heroes;  // todas as imagens da galeria; fica a de maior resolução
        if (type == "flame") {
            auto d = root.value("data").toObject();
            cover = d.value("logo").toObject().value("url").toString();
            for (const auto& sh : d.value("screenshots").toArray())
                heroes << sh.toObject().value("url").toString();
        } else {
            cover = root.value("icon_url").toString();
            for (const auto& g : root.value("gallery").toArray()) {
                auto o = g.toObject();
                heroes << o.value("raw_url").toString(o.value("url").toString());
            }
        }
        heroes.removeAll(QString());
        if (!cover.isEmpty())
            fetchImage(key, "cover", cover);
        if (!heroes.isEmpty())
            fetchBestHero(key, heroes.mid(0, 8));
    });
}

void ArtCache::fetchImage(const QString& key, const QString& which, const QString& url)
{
    QNetworkRequest req{ QUrl(url) };
    req.setRawHeader("User-Agent", APPLICATION->getUserAgent().toUtf8());
    auto reply = APPLICATION->network()->get(req);
    connect(reply, &QNetworkReply::finished, this, [this, reply, key, which, url] {
        reply->deleteLater();
        if (reply->error() != QNetworkReply::NoError)
            return;
        storeImage(key, which, url, reply->readAll());
    });
}

void ArtCache::storeImage(const QString& key, const QString& which, const QString& url, const QByteArray& data)
{
    {
        auto ext = QFileInfo(QUrl(url).path()).suffix().toLower();
        if (ext.isEmpty() || ext.size() > 5)
            ext = "img";
        auto name = key + "-" + which + "-" + QCryptographicHash::hash(url.toUtf8(), QCryptographicHash::Sha1).toHex().left(10) + "." + ext;
        auto path = QDir(m_dir).filePath(name);
        QFile f(path);
        if (!f.open(QIODevice::WriteOnly))
            return;
        f.write(data);
        f.close();
        auto& a = m_art[key];
        (which == "cover" ? a.cover : a.hero) = QUrl::fromLocalFile(path).toString();
        saveIndex();
        emit artReady(key);
    }
}

void ArtCache::fetchBestHero(const QString& key, const QStringList& urls)
{
    // baixa as candidatas e guarda a maior (em pixels), ignorando faixas muito compridas (banners)
    struct Pick {
        int pending = 0;
        qint64 bestArea = -1;
        QString bestUrl;
        QByteArray bestData;
    };
    auto pick = std::make_shared<Pick>();
    pick->pending = int(urls.size());
    for (const auto& url : urls) {
        QNetworkRequest req{ QUrl(url) };
        req.setRawHeader("User-Agent", APPLICATION->getUserAgent().toUtf8());
        auto reply = APPLICATION->network()->get(req);
        connect(reply, &QNetworkReply::finished, this, [this, reply, key, url, pick] {
            reply->deleteLater();
            if (reply->error() == QNetworkReply::NoError) {
                auto data = reply->readAll();
                QBuffer buf(&data);
                QImageReader reader(&buf);
                auto sz = reader.size();
                double aspect = sz.height() > 0 ? double(sz.width()) / sz.height() : 0;
                qint64 area = qint64(sz.width()) * sz.height();
                if (aspect > 0.9 && aspect < 2.6 && area > pick->bestArea) {
                    pick->bestArea = area;
                    pick->bestUrl = url;
                    pick->bestData = data;
                }
            }
            if (--pick->pending == 0 && !pick->bestData.isEmpty())
                storeImage(key, "hero", pick->bestUrl, pick->bestData);
        });
    }
}

void ArtCache::saveIndex()
{
    QJsonObject obj;
    for (auto it = m_art.begin(); it != m_art.end(); ++it) {
        if (it->cover.isEmpty() && it->hero.isEmpty())
            continue;
        obj.insert(it.key(), QJsonObject{ { "cover", it->cover }, { "hero", it->hero } });
    }
    QFile f(QDir(m_dir).filePath("index-v2.json"));
    if (f.open(QIODevice::WriteOnly))
        f.write(QJsonDocument(obj).toJson());
}
