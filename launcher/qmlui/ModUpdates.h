// SPDX-License-Identifier: GPL-3.0-only
// Interface nova (QML): "Procurar atualizações" dos mods de uma instância.
// Roda os mesmos checadores do motor (ModrinthCheckUpdate / FlameCheckUpdate, e EnsureMetadataTask pra mods
// sem origem conhecida), guarda o resultado (memória + arquivo no cache) e aplica com ResourceDownloadTask.
#pragma once

#include <QHash>
#include <QObject>
#include <QPointer>
#include <QSet>
#include <QVariantMap>

#include "modplatform/ModIndex.h"
#include "tasks/Task.h"

#include "Discover.h"

class ModUpdateStore : public QObject {
    Q_OBJECT
   public:
    struct Entry {
        QString fileName;  // arquivo atual na pasta mods
        QString name;
        QString projectKey;  // provider:id
        QString oldVersion;
        QString newVersion;
        ModPlatform::IndexedPack pack;
        ModPlatform::IndexedVersion version;
    };
    static ModUpdateStore* instance();

    QList<Entry> entries(const QString& instanceId);
    QSet<QString> projectKeys(const QString& instanceId);
    QHash<QString, QString> fileToVersion(const QString& instanceId);  // arquivo -> nova versão
    qint64 checkedAt(const QString& instanceId);
    int unknownCount(const QString& instanceId);  // mods sem origem (não deu pra checar)

    TaskWatcher* checking(const QString& instanceId) const;  // checagem em andamento (ou nulo)
    TaskWatcher* applying(const QString& instanceId) const;
    TaskWatcher* check(const QString& instanceId);
    TaskWatcher* apply(const QString& instanceId, const QStringList& fileNames);  // vazio = todos

   signals:
    void changed(const QString& instanceId);
    void message(const QString& instanceId, const QString& text);

   private:
    explicit ModUpdateStore(QObject* parent = nullptr);
    struct Data {
        bool loaded = false;
        qint64 checkedAt = 0;
        int unknown = 0;
        QList<Entry> entries;
    };
    Data& data(const QString& instanceId);
    void save(const QString& instanceId);
    QString filePath(const QString& instanceId) const;
    QHash<QString, Data> m_data;
    QHash<QString, QPointer<TaskWatcher>> m_checking;
    QHash<QString, QPointer<TaskWatcher>> m_applying;
};
