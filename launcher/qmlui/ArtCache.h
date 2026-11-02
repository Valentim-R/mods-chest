// SPDX-License-Identifier: GPL-3.0-only
// Interface nova: baixa e guarda em cache a arte de verdade dos modpacks (CurseForge/Modrinth).
// cover = logo do modpack (capa da prateleira), hero = imagem grande da galeria (fundo do destaque).
#pragma once

#include <QHash>
#include <QObject>
#include <QSet>
#include <QString>

class BaseInstance;
class QNetworkReply;

class ArtCache : public QObject {
    Q_OBJECT
   public:
    struct Art {
        QString cover;  // file:// local, vazio se não tiver
        QString hero;
    };
    explicit ArtCache(QObject* parent = nullptr);
    // devolve o que já está em cache; se ainda não buscou, começa a buscar e avisa com artReady()
    Art artFor(BaseInstance* inst);

   signals:
    void artReady(const QString& key);

   private:
    QString keyFor(BaseInstance* inst) const;
    void fetchMeta(const QString& key, const QString& type, const QString& id);
    void fetchImage(const QString& key, const QString& which, const QString& url);
    void fetchBestHero(const QString& key, const QStringList& urls);
    void storeImage(const QString& key, const QString& which, const QString& url, const QByteArray& data);
    void saveIndex();
    QString m_dir;
    QHash<QString, Art> m_art;  // chave "flame-1298402"
    QSet<QString> m_pending;
};
