// SPDX-License-Identifier: GPL-3.0-only
// Interface nova (QML): dados da página da instância.
// Só embrulha os modelos que o motor do Prism já tem (ModFolderModel, ResourcePackFolderModel,
// ShaderPackFolderModel, WorldList, settings da instância) com papéis prontos pro QML.
#pragma once

#include <QAbstractListModel>
#include <QFileSystemWatcher>
#include <QIdentityProxyModel>
#include <QPointer>
#include <QQuickImageProvider>
#include <QSet>
#include <QSortFilterProxyModel>
#include <QVariantList>
#include <memory>

class BaseInstance;
class MinecraftInstance;
#include "minecraft/WorldList.h"
#include "minecraft/mod/ResourceFolderModel.h"

// Lista de mods / shaders / resource packs, com busca. Fonte = modelo do motor.
class ResourceListModel : public QSortFilterProxyModel {
    Q_OBJECT
    Q_PROPERTY(QString filter READ filter WRITE setFilter NOTIFY filterChanged)
    Q_PROPERTY(int count READ count NOTIFY countChanged)
    Q_PROPERTY(int total READ total NOTIFY countChanged)
    Q_PROPERTY(int enabledCount READ enabledCount NOTIFY countChanged)
   public:
    enum Roles {
        NameRole = Qt::UserRole + 200,
        VersionRole,
        FileNameRole,
        EnabledRole,
        IconRole,
        ProviderRole,
        IssuesRole,
        ActiveInGameRole,
        DescriptionRole,
        AuthorsRole,
        UpdateRole,  // [descobrir] nova versão achada por "Procurar atualizações" (vazio = nenhuma)
    };
    explicit ResourceListModel(const QString& kind, QObject* parent = nullptr);

    void setResources(ResourceFolderModel* model);
    ResourceFolderModel* resources() const { return m_model; }
    void setActiveInGame(const QSet<QString>& fileNames);
    void setUpdates(const QHash<QString, QString>& fileToVersion);

    QVariant data(const QModelIndex& index, int role) const override;
    QHash<int, QByteArray> roleNames() const override;

    QString filter() const { return m_filter; }
    void setFilter(const QString& f);
    int count() const { return rowCount(); }
    int total() const;
    int enabledCount() const;

    Q_INVOKABLE bool setEnabled(int row, bool on);
    Q_INVOKABLE bool remove(int row);
    Q_INVOKABLE QString nameAt(int row) const;

   signals:
    void filterChanged();
    void countChanged();

   protected:
    bool filterAcceptsRow(int row, const QModelIndex& parent) const override;
    bool lessThan(const QModelIndex& a, const QModelIndex& b) const override;

   private:
    QString m_kind;  // "mods", "shaders", "resourcepacks"
    QString m_filter;
    QPointer<ResourceFolderModel> m_model;
    QSet<QString> m_active;
    QHash<QString, QString> m_updates;
};

// Mundos (saves) com nome, modo, última vez jogado e ícone.
class WorldsModel : public QIdentityProxyModel {
    Q_OBJECT
    Q_PROPERTY(int count READ count NOTIFY countChanged)
   public:
    enum Roles { NameRole = Qt::UserRole + 300, FolderRole, ModeRole, LastPlayedRole, LastPlayedSecsRole, SizeRole, IconRole };
    explicit WorldsModel(QObject* parent = nullptr);
    void setWorlds(WorldList* list);
    QVariant data(const QModelIndex& index, int role) const override;
    QHash<int, QByteArray> roleNames() const override;
    int count() const { return rowCount(); }

   signals:
    void countChanged();

   private:
    QPointer<WorldList> m_list;
};

// Capturas de tela (pasta screenshots), mais novas primeiro.
class ScreenshotsModel : public QAbstractListModel {
    Q_OBJECT
    Q_PROPERTY(int count READ count NOTIFY countChanged)
   public:
    enum Roles { UrlRole = Qt::UserRole + 400, PathRole, NameRole, DateRole };
    explicit ScreenshotsModel(QObject* parent = nullptr);
    void setFolder(const QString& dir);
    int rowCount(const QModelIndex& parent = {}) const override { return parent.isValid() ? 0 : m_files.size(); }
    QVariant data(const QModelIndex& index, int role) const override;
    QHash<int, QByteArray> roleNames() const override;
    int count() const { return m_files.size(); }
    void setWatching(bool on);
    Q_INVOKABLE QVariantMap get(int row) const;

   signals:
    void countChanged();

   private:
    void reload();
    QString m_dir;
    QStringList m_files;
    QFileSystemWatcher m_watcher;
    bool m_watching = false;
};

// Objeto que a página da instância cria (InstanceData { instanceId: ... }).
class InstanceData : public QObject {
    Q_OBJECT
    Q_PROPERTY(QString instanceId READ instanceId WRITE setInstanceId NOTIFY instanceChanged)
    Q_PROPERTY(bool valid READ valid NOTIFY instanceChanged)
    Q_PROPERTY(bool active READ active WRITE setActive NOTIFY activeChanged)
    Q_PROPERTY(QObject* mods READ mods CONSTANT)
    Q_PROPERTY(QObject* shaders READ shaders CONSTANT)
    Q_PROPERTY(QObject* resourcePacks READ resourcePacks CONSTANT)
    Q_PROPERTY(QObject* worlds READ worlds CONSTANT)
    // data packs: ficam dentro de cada mundo (ou na pasta global, se ligada); escolhe-se o mundo
    Q_PROPERTY(QObject* dataPacks READ dataPacks CONSTANT)
    Q_PROPERTY(QVariantList dataPackTargets READ dataPackTargets NOTIFY dataPackTargetsChanged)
    Q_PROPERTY(int dataPackTarget READ dataPackTarget WRITE setDataPackTarget NOTIFY dataPackTargetsChanged)
    // servidores (servers.dat)
    Q_PROPERTY(QObject* servers READ servers CONSTANT)
    Q_PROPERTY(QObject* screenshots READ screenshots CONSTANT)
    Q_PROPERTY(QString activeShader READ activeShader NOTIFY gameStateChanged)
    Q_PROPERTY(bool shadersOn READ shadersOn NOTIFY gameStateChanged)
    Q_PROPERTY(QVariantList javas READ javas NOTIFY javasChanged)
    Q_PROPERTY(bool javasLoading READ javasLoading NOTIFY javasChanged)
    Q_PROPERTY(int totalRamMiB READ totalRamMiB CONSTANT)
    // [descobrir] atualizações de mods (resultado guardado do "Procurar atualizações")
    Q_PROPERTY(int updateCount READ updateCount NOTIFY updatesChanged)
    Q_PROPERTY(int unknownCount READ unknownCount NOTIFY updatesChanged)
    Q_PROPERTY(QString updatesCheckedText READ updatesCheckedText NOTIFY updatesChanged)
    Q_PROPERTY(QObject* updateWatcher READ updateWatcher NOTIFY updatesChanged)  // checando (ou nulo)
    Q_PROPERTY(QObject* applyWatcher READ applyWatcher NOTIFY updatesChanged)    // atualizando (ou nulo)
    Q_PROPERTY(QString mcVersion READ mcVersion NOTIFY profileChanged)
    Q_PROPERTY(QString loaderName READ loaderName NOTIFY profileChanged)
    Q_PROPERTY(bool hasModLoader READ hasModLoader NOTIFY profileChanged)
    Q_PROPERTY(QString loaderFilter READ loaderFilter NOTIFY profileChanged)  // "neoforge,forge" (loaders aceitos)
   public:
    explicit InstanceData(QObject* parent = nullptr);
    ~InstanceData() override;

    QString instanceId() const { return m_id; }
    void setInstanceId(const QString& id);
    bool valid() const;
    bool active() const { return m_active; }
    void setActive(bool on);
    QObject* mods() const { return m_mods; }
    QObject* shaders() const { return m_shaders; }
    QObject* resourcePacks() const { return m_packs; }
    QObject* worlds() const { return m_worlds; }
    QObject* dataPacks() const { return m_dataPacks; }
    QVariantList dataPackTargets() const { return m_dpTargets; }
    int dataPackTarget() const { return m_dpTarget; }
    void setDataPackTarget(int i);
    QObject* servers() const;
    QObject* screenshots() const { return m_shots; }
    QString activeShader() const { return m_activeShader; }
    bool shadersOn() const { return m_shadersOn; }
    QVariantList javas() const { return m_javas; }
    bool javasLoading() const { return m_javasLoading; }
    int totalRamMiB() const;

    // pastas: "root", "mods", "shaders", "resourcepacks", "saves", "screenshots"
    Q_INVOKABLE void openFolder(const QString& kind);
    Q_INVOKABLE void openFile(const QString& path);
    Q_INVOKABLE void openOldPage(const QString& page);  // janela antiga do Prism numa página
    Q_INVOKABLE void checkModUpdates();                  // procura atualizações (tarefas do motor, sem diálogo)
    Q_INVOKABLE void updateAll();
    Q_INVOKABLE void updateMod(int row);
    Q_INVOKABLE void openUpdateDialog();                 // fluxo antigo com diálogos (reserva)
    int updateCount() const;
    int unknownCount() const;
    QString updatesCheckedText() const;
    QObject* updateWatcher() const;
    QObject* applyWatcher() const;
    QString mcVersion() const;
    QString loaderName() const;
    bool hasModLoader() const;
    QString loaderFilter() const;
    Q_INVOKABLE QString copyWorld(int row);              // devolve o nome da cópia (vazio = falhou)
    Q_INVOKABLE QString renameWorld(int row, const QString& name);  // vazio = deu certo; senão o motivo
    Q_INVOKABLE QString trashWorld(int row);                        // manda pra lixeira; vazio = deu certo
    Q_INVOKABLE void refreshGameState();

    Q_INVOKABLE QVariantMap settings() const;
    Q_INVOKABLE bool saveSettings(const QVariantMap& values);
    Q_INVOKABLE void loadJavas();
    Q_INVOKABLE QString browseJava();

   signals:
    void instanceChanged();
    void activeChanged();
    void gameStateChanged();
    void javasChanged();
    void updatesChanged();
    void profileChanged();
    void dataPackTargetsChanged();
    void message(const QString& text);

   private:
    MinecraftInstance* mc() const;
    void readJavas();
    void attach();
    void syncUpdates();
    void watch(bool on);
    QString m_id;
    QPointer<BaseInstance> m_inst;
    bool m_active = false;
    bool m_watching = false;
    ResourceListModel* m_mods;
    ResourceListModel* m_shaders;
    ResourceListModel* m_packs;
    WorldsModel* m_worlds;
    ScreenshotsModel* m_shots;
    ResourceListModel* m_dataPacks;
    std::unique_ptr<ResourceFolderModel> m_dpModel;  // DataPackFolderModel do mundo escolhido
    QVariantList m_dpTargets;
    int m_dpTarget = -1;
    void readDataPackTargets();
    class QmlServersModel* m_servers;
    QString m_activeShader;
    bool m_shadersOn = false;
    QVariantList m_javas;
    bool m_javasLoading = false;
};

// Ícone de mod/pack lido direto do arquivo (tamanho original; quem amplia/reduz é o QML).
// id = <arquivo em base64url>/<caminho interno em base64url>
class PackIconProvider : public QQuickImageProvider {
   public:
    PackIconProvider();
    QImage requestImage(const QString& id, QSize* size, const QSize& requested) override;
    static QString urlFor(const QString& file, const QString& inner);
};
