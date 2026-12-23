// SPDX-License-Identifier: GPL-3.0-only
// Interface nova (QML): "Descobrir" (modpacks) e "Baixar mods" da instância.
// Tudo aqui só embrulha o motor do Prism: ModrinthAPI / FlameAPI (busca, versões), InstanceImportTask
// (instalar modpack), ResourceDownloadTask + GetModDependenciesTask (baixar mods com dependências).
#pragma once

#include <QAbstractListModel>
#include <QPointer>
#include <QQmlNetworkAccessManagerFactory>
#include <QSet>
#include <QVariantList>
#include <QVariantMap>
#include <array>
#include <memory>

#include "QObjectPtr.h"
#include "modplatform/ModIndex.h"
#include "modplatform/ResourceType.h"
#include "tasks/Task.h"

class BaseInstance;
class MinecraftInstance;
class ResourceAPI;
class ResourceFolderModel;
class ResourceDownloadTask;

namespace QmlDiscover {
// "modrinth" / "curseforge"
ModPlatform::ResourceProvider providerFrom(const QString& name);
QString providerName(ModPlatform::ResourceProvider p);
// "modpack", "mod", "shader", "resourcepack", "datapack"
ModPlatform::ResourceType typeFrom(const QString& kind);
ResourceAPI* api(ModPlatform::ResourceProvider p);
QString prettyCount(qint64 n);  // 4,2 mi / 830 mil
QString loaderLabel(const QString& id);
}  // namespace QmlDiscover

// Acompanha uma tarefa do motor (progresso, texto, erro) pra barra bonita no QML.
class TaskWatcher : public QObject {
    Q_OBJECT
    Q_PROPERTY(QString title READ title NOTIFY changed)
    Q_PROPERTY(QString icon READ icon NOTIFY changed)
    Q_PROPERTY(bool running READ running NOTIFY changed)
    Q_PROPERTY(bool done READ done NOTIFY changed)
    Q_PROPERTY(bool ok READ ok NOTIFY changed)
    Q_PROPERTY(double progress READ progress NOTIFY changed)  // 0..1, -1 = sem número
    Q_PROPERTY(QString status READ status NOTIFY changed)
    Q_PROPERTY(QString details READ details NOTIFY changed)
    Q_PROPERTY(QString error READ error NOTIFY changed)
    Q_PROPERTY(QString resultId READ resultId NOTIFY changed)  // ex.: id da instância criada
    Q_PROPERTY(bool canAbort READ canAbort NOTIFY changed)
   public:
    explicit TaskWatcher(QObject* parent = nullptr);
    void watch(Task::Ptr task, const QString& title, const QString& icon = {});
    QString title() const { return m_title; }
    QString icon() const { return m_icon; }
    bool running() const { return m_running; }
    bool done() const { return m_done; }
    bool ok() const { return m_ok; }
    double progress() const { return m_progress; }
    QString status() const { return m_status; }
    QString details() const { return m_details; }
    QString error() const { return m_error; }
    QString resultId() const { return m_resultId; }
    void setResultId(const QString& id);
    bool canAbort() const;
    Q_INVOKABLE void abort();
    Task* task() const { return m_task.get(); }

   signals:
    void changed();
    void finished(bool ok);

   private:
    Task::Ptr m_task;
    class FriendlyStatus* m_friendly = nullptr;
    QString m_title, m_icon, m_status, m_details, m_error, m_resultId;
    bool m_running = false, m_done = false, m_ok = false;
    double m_progress = -1;
};

// Resultado de busca (Modrinth ou CurseForge) de qualquer tipo: modpack, mod, shader, resource pack, data pack.
class SearchModel : public QAbstractListModel {
    Q_OBJECT
    Q_PROPERTY(QString provider READ provider WRITE setProvider NOTIFY filtersChanged)
    Q_PROPERTY(QString kind READ kind WRITE setKind NOTIFY filtersChanged)
    Q_PROPERTY(bool hideInstalled READ hideInstalled WRITE setHideInstalled NOTIFY hideInstalledChanged)
    Q_PROPERTY(QString query READ query WRITE setQuery NOTIFY filtersChanged)
    Q_PROPERTY(int sort READ sort WRITE setSort NOTIFY filtersChanged)
    Q_PROPERTY(QString mcVersion READ mcVersion WRITE setMcVersion NOTIFY filtersChanged)
    Q_PROPERTY(QString loader READ loader WRITE setLoader NOTIFY filtersChanged)
    Q_PROPERTY(QString category READ category WRITE setCategory NOTIFY filtersChanged)
    Q_PROPERTY(QString instanceId READ instanceId WRITE setInstanceId NOTIFY instanceChanged)
    Q_PROPERTY(QVariantList sortOptions READ sortOptions NOTIFY filtersChanged)
    Q_PROPERTY(QVariantList categories READ categories NOTIFY categoriesChanged)
    Q_PROPERTY(QStringList mcVersions READ mcVersions NOTIFY mcVersionsChanged)
    Q_PROPERTY(bool loading READ loading NOTIFY stateChanged)
    Q_PROPERTY(QString warning READ warning NOTIFY stateChanged)
    Q_PROPERTY(bool canLoadMore READ canLoadMore NOTIFY stateChanged)
    Q_PROPERTY(QString error READ error NOTIFY stateChanged)
    Q_PROPERTY(int count READ count NOTIFY stateChanged)
   public:
    enum Roles {
        ProjectIdRole = Qt::UserRole + 500,
        NameRole,
        SummaryRole,
        AuthorRole,
        IconRole,
        ArtRole,
        DownloadsRole,
        DownloadsTextRole,
        UpdatedRole,
        McVersionsRole,
        LoadersRole,
        CategoriesRole,
        InstalledRole,
        InstalledVersionRole,
        HasUpdateRole,
        QueuedRole,
        WebsiteRole,
        SourcesRole,
    };
    explicit SearchModel(QObject* parent = nullptr);
    ~SearchModel() override;

    int rowCount(const QModelIndex& parent = {}) const override { return parent.isValid() ? 0 : static_cast<int>(m_rows.size()); }
    QVariant data(const QModelIndex& index, int role) const override;
    QHash<int, QByteArray> roleNames() const override;

    QString provider() const { return m_provider; }
    void setProvider(const QString& p);
    QString kind() const { return m_kind; }
    void setKind(const QString& k);
    QString query() const { return m_query; }
    void setQuery(const QString& q);
    int sort() const { return m_sort; }
    void setSort(int s);
    QString mcVersion() const { return m_mcVersion; }
    void setMcVersion(const QString& v);
    QString loader() const { return m_loader; }
    void setLoader(const QString& l);
    QString category() const { return m_category; }
    void setCategory(const QString& c);
    QString instanceId() const { return m_instanceId; }
    void setInstanceId(const QString& id);
    QVariantList sortOptions() const;
    QVariantList categories() const { return m_categories; }
    QStringList mcVersions() const { return m_mcVersions; }
    bool loading() const { return m_loading; }
    bool hideInstalled() const { return m_hideInstalled; }
    void setHideInstalled(bool hide);
    QString warning() const { return m_warning; }
    bool canLoadMore() const { return m_canLoadMore && !m_loading; }
    QString error() const { return m_error; }
    int count() const { return static_cast<int>(m_rows.size()); }

    Q_INVOKABLE void search();    // começa do zero
    Q_INVOKABLE void retry();
    Q_INVOKABLE QObject* openSource(const QString& key, const QString& source);
    Q_INVOKABLE QStringList sourcesFor(const QString& key) const;
    Q_INVOKABLE void loadMore();  // próxima página
    Q_INVOKABLE QVariantMap get(int row) const;
    Q_INVOKABLE QObject* open(int row);  // ProjectInfo (dono: QML)
    Q_INVOKABLE void loadMcVersions();
    Q_INVOKABLE void refreshInstalled();  // relê o que a instância já tem
    Q_INVOKABLE void setQueued(const QStringList& keys);  // "provider:id" na fila de download

    // usado pelo ProjectInfo/DownloadQueue
    MinecraftInstance* instance() const;
    ResourceFolderModel* folderModel() const;
    QVariantMap installedInfo(const ModPlatform::IndexedPack& pack) const;

   signals:
    void hideInstalledChanged();
    void installedChanged();
    void filtersChanged();
    void instanceChanged();
    void categoriesChanged();
    void mcVersionsChanged();
    void stateChanged();

   private:
    struct Row {
        ModPlatform::IndexedPack::Ptr pack;
        QVariantMap extra;
        std::shared_ptr<Row> other;
        QString key() const;
        QStringList sources() const;
    };
    struct Feed {
        int offset = 0;
        int serial = 0;
        bool more = false;
        bool pending = false;
        bool slow = false;
        QString error;
        QList<Row> buffer;
        Task::Ptr job;
        bool unavailable() const { return slow || !error.isEmpty(); }
    };
    void invalidate();
    void request(int site);
    void fail(int site, const QString& reason);
    void merge();
    void publish(Row row);
    void loadCategories();
    void fetchCategories(int site, int generation);
    void parseCategories(const QByteArray& data, int site);
    void parseHits(const QByteArray& data, int site);
    QVariant roleDataFor(const Row& row, int role) const;
    QVariantMap basicFor(const Row& row) const;
    QVariantMap rowInstallation(const Row& row) const;
    const Row* findPack(const QString& key) const;
    QObject* makeProject(const Row& row);
    void setLoading(bool on);
    QString m_provider = "modrinth", m_kind = "modpack", m_query, m_mcVersion, m_loader, m_category, m_instanceId, m_error;
    int m_sort = 0;
    std::array<Feed, 2> m_feeds;
    int m_next = 0;
    QString m_warning;
    QHash<QString, int> m_matches;
    QHash<QString, int> m_packIndex;
    std::array<QHash<QString, QString>, 2> m_categoryIds;
    int m_categoryGeneration = 0;
    bool m_categoriesStale = false;  // lista do site anterior, à mostra só até a nova chegar
    int m_generation = 0;
    bool m_loading = false;
    bool m_canLoadMore = false;
    bool m_hideInstalled = false;
    void rebuildVisibleRows();
    QList<Row> m_allPacks;
    QList<Row> m_rows;
    QVariantList m_categories;
    QString m_categoriesFor;
    QStringList m_mcVersions;
    std::array<Task::Ptr, 2> m_catJobs;
    Task::Ptr m_versionsTask;
    // instalado: chave "provider:projectId" -> {version, fileName, update}
    QHash<QString, QVariantMap> m_installed;
    QSet<QString> m_queued;
    QPointer<ResourceFolderModel> m_watchedModel;
    bool m_refreshPending = false;
};

// Página de um projeto: descrição, galeria, versões; instalar modpack.
class ProjectInfo : public QObject {
    Q_OBJECT
    Q_PROPERTY(QVariantMap basic READ basic NOTIFY infoChanged)
    Q_PROPERTY(bool favorite READ favorite WRITE setFavorite NOTIFY favoriteChanged)
    Q_PROPERTY(bool alreadyInstalled READ alreadyInstalled NOTIFY installationChanged)
    Q_PROPERTY(QString versionError READ versionError NOTIFY versionsChanged)
    Q_PROPERTY(QString kind READ kind CONSTANT)
    Q_PROPERTY(QString body READ body NOTIFY infoChanged)
    Q_PROPERTY(QVariantList gallery READ gallery NOTIFY infoChanged)
    Q_PROPERTY(QVariantList links READ links NOTIFY infoChanged)
    Q_PROPERTY(bool infoLoading READ infoLoading NOTIFY infoChanged)
    Q_PROPERTY(QVariantList versions READ versions NOTIFY versionsChanged)
    Q_PROPERTY(bool versionsLoading READ versionsLoading NOTIFY versionsChanged)
    Q_PROPERTY(int bestVersion READ bestVersion NOTIFY versionsChanged)  // melhor versão compatível (-1 = nenhuma)
    Q_PROPERTY(QString error READ error NOTIFY infoChanged)
   public:
    ProjectInfo(ModPlatform::IndexedPack::Ptr pack, const QVariantMap& basic, const QString& kind, SearchModel* search);
    ~ProjectInfo() override;
    QVariantMap basic() const { return m_basic; }
    QString kind() const { return m_kind; }
    QString body() const { return m_body; }
    QVariantList gallery() const { return m_gallery; }
    QVariantList links() const { return m_links; }
    bool infoLoading() const { return m_infoLoading; }
    QVariantList versions() const { return m_versionsUi; }
    bool versionsLoading() const { return m_versionsLoading; }
    int bestVersion() const { return m_best; }
    QString error() const { return m_error; }

    bool favorite() const;
    bool alreadyInstalled() const;
    void setFavorite(bool on);
    QString versionError() const { return m_versionError; }
    Q_INVOKABLE void loadForInstance(const QString& id);
    Q_INVOKABLE void loadVersions(bool onlyCompatible);
    QString targetId() const { return m_targetId; }
    bool targetMatches(MinecraftInstance* instance, const ModPlatform::IndexedVersion& version) const;
    Q_INVOKABLE QObject* installModpack(int versionIndex, const QString& name);  // TaskWatcher
    Q_INVOKABLE void openUrl(const QString& url);

    ModPlatform::IndexedPack::Ptr pack() const { return m_pack; }
    bool versionAt(int index, ModPlatform::IndexedVersion& out) const;
    QPointer<SearchModel> search() const { return m_search; }

   signals:
    void infoChanged();
    void favoriteChanged();
    void installationChanged();
    void versionsChanged();

   private:
    void loadInfo();
    ModPlatform::IndexedPack::Ptr m_pack;
    QVariantMap m_basic;
    QString m_kind;
    QPointer<SearchModel> m_search;
    QString m_body, m_error, m_versionError, m_targetId;
    QVariantList m_gallery, m_links, m_versionsUi;
    QList<ModPlatform::IndexedVersion> m_versions;
    bool m_infoLoading = false, m_versionsLoading = false;
    int m_best = -1;
    int m_versionsGen = 0;
    Task::Ptr m_infoJob, m_bodyJob, m_versionsJob;
};

// Instalações de modpack em andamento (continuam mesmo saindo da tela Descobrir).
class InstallCenter : public QAbstractListModel {
    Q_OBJECT
    Q_PROPERTY(int count READ count NOTIFY countChanged)
    Q_PROPERTY(int active READ active NOTIFY countChanged)
   public:
    static InstallCenter* instance();
    int rowCount(const QModelIndex& parent = {}) const override { return parent.isValid() ? 0 : static_cast<int>(m_items.size()); }
    QVariant data(const QModelIndex& index, int role) const override;
    QHash<int, QByteArray> roleNames() const override;
    int count() const { return static_cast<int>(m_items.size()); }
    int active() const;
    void add(TaskWatcher* w);
    Q_INVOKABLE void dismiss(int row);
    Q_INVOKABLE QObject* at(int row) const;

   signals:
    void countChanged();
    void installed(const QString& instanceId, const QString& name);

   private:
    explicit InstallCenter(QObject* parent = nullptr);
    QList<QPointer<TaskWatcher>> m_items;
};

// Fila de downloads de mods/shaders/packs pra uma instância, com dependências e revisão antes de baixar.
class DownloadQueue : public QObject {
    Q_OBJECT
    Q_PROPERTY(QString instanceId READ instanceId WRITE setInstanceId NOTIFY changed)
    Q_PROPERTY(QVariantList items READ items NOTIFY changed)
    Q_PROPERTY(int count READ count NOTIFY changed)
    Q_PROPERTY(QStringList keys READ keys NOTIFY changed)
    Q_PROPERTY(QString stage READ stage NOTIFY changed)  // "" | resolving | review | downloading
    Q_PROPERTY(QObject* watcher READ watcher NOTIFY changed)
    Q_PROPERTY(QVariantList worlds READ worlds NOTIFY changed)  // destino dos data packs
    Q_PROPERTY(int world READ world WRITE setWorld NOTIFY changed)
   public:
    explicit DownloadQueue(QObject* parent = nullptr);
    ~DownloadQueue() override;
    QString instanceId() const { return m_instanceId; }
    void setInstanceId(const QString& id);
    QVariantList items() const;
    int count() const { return static_cast<int>(m_items.size()); }
    QStringList keys() const;
    QString stage() const { return m_stage; }
    QObject* watcher() const { return m_watcher; }
    QVariantList worlds() const;
    int world() const { return m_world; }
    void setWorld(int w);

    Q_INVOKABLE bool add(QObject* project, int versionIndex);
    Q_INVOKABLE bool addLatest(QObject* project);  // atalho do botão "+" (melhor versão compatível)
    Q_INVOKABLE void remove(const QString& key);
    Q_INVOKABLE void setItemEnabled(int index, bool on);
    Q_INVOKABLE void review();   // procura dependências (mods) e mostra a lista
    Q_INVOKABLE void confirm();  // baixa
    Q_INVOKABLE void back();     // volta da revisão
    Q_INVOKABLE void clear();

   signals:
    void changed();
    void message(const QString& text);
    void installedSomething(const QString& kind);
    void completed(bool success);

   private:
    struct Item {
        QString key;  // provider:id
        QString kind;
        ModPlatform::IndexedPack::Ptr pack;
        ModPlatform::IndexedVersion version;
        QString icon;
        bool dependency = false;
        bool enabled = true;
        QStringList requiredBy;
        bool maybeInstalled = false;
    };
    MinecraftInstance* instance() const;
    ResourceFolderModel* folderFor(const QString& kind);
    void setStage(const QString& s);
    void checkFabricManifest();
    void resolveFabricRange(int index, const QVariantMap& requirements);
    void reviewFailed(const QString& reason);
    QString m_instanceId;
    QList<Item> m_items;
    QString m_stage;
    QPointer<ProjectInfo> m_targetProject;
    QPointer<TaskWatcher> m_watcher;
    Task::Ptr m_depTask;
    int m_world = 0;
    std::unique_ptr<ResourceFolderModel> m_dataPackModel;
    QString m_dataPackDir;
};

// Ícones/artes da internet com cache em disco (dentro da pasta de dados do launcher).
class CachedNetworkFactory : public QQmlNetworkAccessManagerFactory {
   public:
    explicit CachedNetworkFactory(QString dir) : m_dir(std::move(dir)) {}
    QNetworkAccessManager* create(QObject* parent) override;

   private:
    QString m_dir;
};
