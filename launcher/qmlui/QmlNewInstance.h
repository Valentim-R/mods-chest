// SPDX-License-Identifier: GPL-3.0-only
// Interface nova (QML): tela "Nova instância" (tipo QML PrismFork.NewInstanceData).
// Usa o meta do Prism (versões do Minecraft e dos loaders) e as tarefas do motor
// (VanillaCreationTask / InstanceImportTask), que rodam no cartão de progresso (QmlTasks).
#pragma once

#include <QObject>
#include <QStringList>
#include <QVariantList>

#include "meta/VersionList.h"

class NewInstanceData : public QObject {
    Q_OBJECT
    Q_PROPERTY(QVariantList mcVersions READ mcVersions NOTIFY mcChanged)
    Q_PROPERTY(bool mcLoading READ mcLoading NOTIFY mcChanged)
    Q_PROPERTY(QString mcError READ mcError NOTIFY mcChanged)
    Q_PROPERTY(bool showSnapshots READ showSnapshots WRITE setShowSnapshots NOTIFY mcChanged)
    Q_PROPERTY(bool showOld READ showOld WRITE setShowOld NOTIFY mcChanged)
    Q_PROPERTY(QString search READ search WRITE setSearch NOTIFY mcChanged)
    Q_PROPERTY(QString latestRelease READ latestRelease NOTIFY mcChanged)

    Q_PROPERTY(QString mcVersion READ mcVersion WRITE setMcVersion NOTIFY selectionChanged)
    Q_PROPERTY(QString loader READ loader WRITE setLoader NOTIFY selectionChanged)  // "" (Vanilla) ou uid do meta
    Q_PROPERTY(QVariantList loaderVersions READ loaderVersions NOTIFY loaderChanged)
    Q_PROPERTY(bool loaderLoading READ loaderLoading NOTIFY loaderChanged)
    Q_PROPERTY(QString loaderError READ loaderError NOTIFY loaderChanged)
    Q_PROPERTY(QString loaderVersion READ loaderVersion WRITE setLoaderVersion NOTIFY selectionChanged)

    Q_PROPERTY(QStringList groups READ groups NOTIFY groupsChanged)
    Q_PROPERTY(QString lastGroup READ lastGroup CONSTANT)
   public:
    explicit NewInstanceData(QObject* parent = nullptr);

    QVariantList mcVersions() const { return m_mcFiltered; }
    bool mcLoading() const { return m_mcLoading; }
    QString mcError() const { return m_mcError; }
    bool showSnapshots() const { return m_snapshots; }
    void setShowSnapshots(bool b);
    bool showOld() const { return m_old; }
    void setShowOld(bool b);
    QString search() const { return m_search; }
    void setSearch(const QString& s);
    QString latestRelease() const { return m_latestRelease; }

    QString mcVersion() const { return m_mc; }
    void setMcVersion(const QString& v);
    QString loader() const { return m_loader; }
    void setLoader(const QString& uid);
    QVariantList loaderVersions() const { return m_loaderVersions; }
    bool loaderLoading() const { return m_loaderLoading; }
    QString loaderError() const { return m_loaderError; }
    QString loaderVersion() const { return m_loaderVersion; }
    void setLoaderVersion(const QString& v);

    QStringList groups() const;
    QString lastGroup() const;

    Q_INVOKABLE void loadMc(bool force = false);
    Q_INVOKABLE void loadLoader(bool force = false);
    // Cria Minecraft (+ loader). Devolve "" se começou, senão o motivo.
    Q_INVOKABLE QString create(const QString& name, const QString& group, const QString& iconKey);
    // Importa .zip/.mrpack (arquivo) ou link (Modrinth/CurseForge/zip na internet).
    Q_INVOKABLE QString importPack(const QString& source, const QString& name, const QString& group, const QString& iconKey);
    Q_INVOKABLE QString browsePack();
    Q_INVOKABLE QString packName(const QString& source) const;  // nome sugerido a partir do arquivo/link
    Q_INVOKABLE QString suggestedName() const;

   signals:
    void mcChanged();
    void loaderChanged();
    void selectionChanged();
    void groupsChanged();
    void created(const QString& name);

   private:
    void refilter();
    void readLoader();
    Meta::VersionList::Ptr m_mcList;
    Meta::VersionList::Ptr m_loaderList;
    QVariantList m_mcAll, m_mcFiltered, m_loaderVersions;
    bool m_mcLoading = false, m_loaderLoading = false;
    QString m_mcError, m_loaderError, m_latestRelease;
    bool m_snapshots = false, m_old = false;
    QString m_search;
    QString m_mc, m_loader, m_loaderVersion;
};

// Ações da instância (menu "⋯"), objeto "Actions" no QML.
class QmlActions : public QObject {
    Q_OBJECT
    Q_PROPERTY(QStringList groups READ groups NOTIFY groupsChanged)
    Q_PROPERTY(QVariantList icons READ icons NOTIFY iconsChanged)
    Q_PROPERTY(bool canUndoDelete READ canUndoDelete NOTIFY undoChanged)
   public:
    explicit QmlActions(QObject* parent = nullptr);
    QStringList groups() const;
    QVariantList icons() const;
    bool canUndoDelete() const;

    Q_INVOKABLE QVariantMap info(const QString& id) const;   // nome, grupo, ícone, pasta, rodando
    Q_INVOKABLE QString rename(const QString& id, const QString& name);
    Q_INVOKABLE void setIcon(const QString& id, const QString& key);
    Q_INVOKABLE QString importIcon();                          // escolhe imagem e instala como ícone; devolve a chave
    Q_INVOKABLE void setGroup(const QString& id, const QString& group);
    Q_INVOKABLE QString copy(const QString& id, const QString& name, const QString& group, bool worlds, bool keepPlaytime);
    Q_INVOKABLE QString remove(const QString& id);             // pra lixeira se der; senão apaga
    Q_INVOKABLE void undoDelete();
    Q_INVOKABLE void openFolder(const QString& id);
    Q_INVOKABLE QString exportZip(const QString& id);           // .zip do Prism (tudo menos logs/cache)
    Q_INVOKABLE void exportPack(const QString& id, const QString& kind);  // "modrinth"/"curseforge": diálogo antigo
    Q_INVOKABLE QString setCover(const QString& id);            // escolhe imagem pra capa
    Q_INVOKABLE void clearCover(const QString& id);
    Q_INVOKABLE bool hasCustomCover(const QString& id) const;

    static QString coverPath(const QString& instanceRoot);  // <instância>/.prismfork/cover.png

   signals:
    void groupsChanged();
    void iconsChanged();
    void undoChanged();
    void coverChanged(const QString& id);
    void message(const QString& text);
};
