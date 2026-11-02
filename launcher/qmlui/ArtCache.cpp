// SPDX-License-Identifier: GPL-3.0-only
#include "ArtCache.h"

#include <QCryptographicHash>
#include <QDir>
#include <QFile>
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
    QFile f(QDir(m_dir).filePath("index.json"));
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
        QString cover, hero;
        if (type == "flame") {
            auto d = root.value("data").toObject();
            cover = d.value("logo").toObject().value("url").toString();
            auto shots = d.value("screenshots").toArray();
            if (!shots.isEmpty())
                hero = shots.first().toObject().value("url").toString();
        } else {
            cover = root.value("icon_url").toString();
            auto gallery = root.value("gallery").toArray();
            for (const auto& g : gallery) {  // a imagem "featured" primeiro
                auto o = g.toObject();
                auto url = o.value("raw_url").toString(o.value("url").toString());
                if (hero.isEmpty() || o.value("featured").toBool())
                    hero = url;
                if (o.value("featured").toBool())
                    break;
            }
        }
        if (!cover.isEmpty())
            fetchImage(key, "cover", cover);
        if (!hero.isEmpty())
            fetchImage(key, "hero", hero);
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
        auto ext = QFileInfo(QUrl(url).path()).suffix().toLower();
        if (ext.isEmpty() || ext.size() > 5)
            ext = "img";
        auto name = key + "-" + which + "-" + QCryptographicHash::hash(url.toUtf8(), QCryptographicHash::Sha1).toHex().left(10) + "." + ext;
        auto path = QDir(m_dir).filePath(name);
        QFile f(path);
        if (!f.open(QIODevice::WriteOnly))
            return;
        f.write(reply->readAll());
        f.close();
        auto& a = m_art[key];
        (which == "cover" ? a.cover : a.hero) = QUrl::fromLocalFile(path).toString();
        saveIndex();
        emit artReady(key);
    });
}

void ArtCache::saveIndex()
{
    QJsonObject obj;
    for (auto it = m_art.begin(); it != m_art.end(); ++it) {
        if (it->cover.isEmpty() && it->hero.isEmpty())
            continue;
        obj.insert(it.key(), QJsonObject{ { "cover", it->cover }, { "hero", it->hero } });
    }
    QFile f(QDir(m_dir).filePath("index.json"));
    if (f.open(QIODevice::WriteOnly))
        f.write(QJsonDocument(obj).toJson());
}
