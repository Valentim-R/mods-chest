// SPDX-License-Identifier: GPL-3.0-only
#include "Discover.h"
#include "FriendlyStatus.h"

#include <QTemporaryDir>
#include "archive/ArchiveReader.h"
#include "net/ChecksumValidator.h"
#include <QDateTime>
#include <QLocale>
#include <QDir>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QNetworkAccessManager>
#include <QNetworkDiskCache>
#include <QQmlEngine>
#include <QRegularExpression>
#include <QTimer>
#include <QUrl>

#include "Application.h"
#include "BuildConfig.h"
#include "FileSystem.h"
#include "BaseInstance.h"
#include "DesktopServices.h"
#include "InstanceImportTask.h"
#include "InstanceList.h"
#include "Markdown.h"
#include "ResourceDownloadTask.h"
#include "Version.h"
#include "icons/IconList.h"
#include "meta/Index.h"
#include "meta/Version.h"
#include "meta/VersionList.h"
#include "minecraft/MinecraftInstance.h"
#include "minecraft/PackProfile.h"
#include "minecraft/WorldList.h"
#include "minecraft/mod/DataPackFolderModel.h"
#include "minecraft/mod/ModFolderModel.h"
#include "minecraft/mod/ResourceFolderModel.h"
#include "minecraft/mod/ResourcePackFolderModel.h"
#include "minecraft/mod/ShaderPackFolderModel.h"
#include "minecraft/mod/tasks/GetModDependenciesTask.h"
#include "modplatform/flame/FlameAPI.h"
#include "modplatform/modrinth/ModrinthAPI.h"
#include "net/ApiDownload.h"
#include "net/NetJob.h"
#include "settings/SettingsObject.h"
#include "tasks/ConcurrentTask.h"

#include "ModUpdates.h"

// ---------------------------------------------------------------- utilidades

namespace QmlDiscover {

ModPlatform::ResourceProvider providerFrom(const QString& name)
{
    return name == "curseforge" || name == "flame" ? ModPlatform::ResourceProvider::FLAME : ModPlatform::ResourceProvider::MODRINTH;
}

QString providerName(ModPlatform::ResourceProvider p)
{
    return p == ModPlatform::ResourceProvider::FLAME ? "curseforge" : "modrinth";
}

ModPlatform::ResourceType typeFrom(const QString& kind)
{
    if (kind == "mod")
        return ModPlatform::ResourceType::Mod;
    if (kind == "shader")
        return ModPlatform::ResourceType::ShaderPack;
    if (kind == "resourcepack")
        return ModPlatform::ResourceType::ResourcePack;
    if (kind == "datapack")
        return ModPlatform::ResourceType::DataPack;
    return ModPlatform::ResourceType::Modpack;
}

ResourceAPI* api(ModPlatform::ResourceProvider p)
{
    static ModrinthAPI s_modrinth;
    static FlameAPI s_flame;
    if (p == ModPlatform::ResourceProvider::FLAME)
        return &s_flame;
    return &s_modrinth;
}

QString prettyCount(qint64 n)
{
    auto oneDecimal = [](double v) {
        auto s = QString::number(v, 'f', v < 10 ? 1 : 0);
        if (s.endsWith(".0"))
            s.chop(2);
        return s.replace('.', ',');
    };
    if (n >= 1000000000)
        return oneDecimal(n / 1e9) + " bi";
    if (n >= 1000000)
        return oneDecimal(n / 1e6) + " mi";
    if (n >= 1000)
        return oneDecimal(n / 1e3) + " mil";
    return QString::number(n);
}

QString loaderLabel(const QString& id)
{
    static const QHash<QString, QString> names = {
        { "fabric", "Fabric" },     { "forge", "Forge" },   { "neoforge", "NeoForge" }, { "quilt", "Quilt" },
        { "liteloader", "LiteLoader" }, { "iris", "Iris" }, { "optifine", "OptiFine" }, { "canvas", "Canvas" },
        { "vanilla", "Vanilla" },   { "datapack", "Data pack" },
    };
    return names.value(id.toLower(), id);
}

static QDateTime parseDate(const QString& iso)
{
    auto dt = QDateTime::fromString(iso, Qt::ISODateWithMs);
    if (!dt.isValid())
        dt = QDateTime::fromString(iso, Qt::ISODate);
    return dt;
}

static QString updatedDate(const QString& iso)
{
    const auto date = parseDate(iso).toLocalTime().date();
    if (!date.isValid())
        return {};
    static const QLocale pt(QLocale::Portuguese, QLocale::Brazil);
    return pt.toString(date, "d MMM yyyy").remove('.');
}

static QString relativeDate(const QString& iso)
{
    auto dt = parseDate(iso);
    if (!dt.isValid())
        return {};
    auto days = dt.daysTo(QDateTime::currentDateTimeUtc());
    if (days < 1)
        return QObject::tr("hoje");
    if (days < 2)
        return QObject::tr("ontem");
    if (days < 30)
        return QObject::tr("há %1 dias").arg(days);
    if (days < 365) {
        auto m = days / 30;
        return m == 1 ? QObject::tr("há 1 mês") : QObject::tr("há %1 meses").arg(m);
    }
    auto y = days / 365;
    return y == 1 ? QObject::tr("há 1 ano") : QObject::tr("há %1 anos").arg(y);
}

static QString categoryKey(const QString& name)
{
    static const QHash<QString, QString> aliases = {
        { "adventure and rpg", "adventure" }, { "adventure & rpg", "adventure" },
        { "tech", "technology" }, { "small / light", "lightweight" }, { "small/light", "lightweight" },
        { "combat / pvp", "combat" }, { "combat/pvp", "combat" }, { "mini game", "minigame" },
        { "kitchen sink", "kitchen-sink" }, { "vanilla+", "vanilla-like" }, { "vanilla +", "vanilla-like" },
        { "extra large", "extra-large" }, { "map based", "map-based" }, { "sci-fi", "science-fiction" }
    };
    const auto key = name.simplified().toLower();
    return aliases.value(key, key);
}

static QString categoryLabel(QString id)
{
    static const QHash<QString, QString> pt = {
        { "adventure", "Aventura" },        { "technology", "Tecnologia" },   { "magic", "Magia" },
        { "optimization", "Otimização" },   { "challenging", "Desafio" },     { "combat", "Combate" },
        { "kitchen-sink", "De tudo um pouco" }, { "lightweight", "Leve" },     { "multiplayer", "Multiplayer" },
        { "quests", "Missões" },            { "decoration", "Decoração" },    { "economy", "Economia" },
        { "equipment", "Equipamento" },     { "food", "Comida" },             { "game-mechanics", "Mecânicas" },
        { "library", "Biblioteca" },        { "management", "Gerenciamento" }, { "minigame", "Minigame" },
        { "mobs", "Criaturas" },            { "social", "Social" },           { "storage", "Armazenamento" },
        { "transportation", "Transporte" }, { "utility", "Utilidades" },      { "worldgen", "Geração de mundo" },
        { "cursed", "Esquisito" },          { "vanilla-like", "Estilo vanilla" }, { "realistic", "Realista" },
        { "simplistic", "Simples" },        { "themed", "Temático" },         { "tweaks", "Ajustes" },
        { "audio", "Áudio" },               { "blocks", "Blocos" },           { "entities", "Entidades" },
        { "environment", "Ambiente" },      { "fonts", "Fontes" },            { "gui", "Interface" },
        { "items", "Itens" },               { "locale", "Idioma" },           { "models", "Modelos" },
        { "atmosphere", "Atmosfera" },      { "bloom", "Bloom" },             { "colored-lighting", "Luz colorida" },
        { "foliage", "Folhagem" },          { "path-tracing", "Path tracing" }, { "pbr", "PBR" },
        { "reflections", "Reflexos" },      { "shadows", "Sombras" },         { "fantasy", "Fantasia" },
        { "semi-realistic", "Semi-realista" }, { "screenshot", "Pra prints" }, { "potato", "PC fraco" },
        { "low", "Leve" },                  { "medium", "Médio" },            { "high", "Pesado" },
        { "extra-large", "Muito grande" }, { "map-based", "Baseado em mapa" }, { "science-fiction", "Ficção científica" },
        { "skyblock", "Skyblock" }, { "hardcore", "Extremo" }, { "exploration", "Exploração" },
        { "horror", "Terror" }, { "survival", "Sobrevivência" }, { "pvp", "PvP" }, { "rpg", "RPG" },
        { "performance", "Desempenho" }, { "official", "Oficial" }, { "ftb official pack", "Pacote oficial FTB" },
        { "relaxing", "Relaxante" }, { "education", "Educação" }, { "adventure maps", "Mapas de aventura" },
        { "core-shaders", "Core shaders" }, { "modded", "Com mods" },
    };
    auto key = id.toLower();
    if (pt.contains(key))
        return pt.value(key);
    if (!id.isEmpty())
        id[0] = id[0].toUpper();
    return id.replace('-', ' ');
}

// HTML/Markdown da descrição → subconjunto que o Text (RichText) do QML desenha bem.
// Imagens saem (são banners largos que não cabem e ficariam borrados); a galeria mostra as imagens de verdade.
static QString cleanDescription(QString html)
{
    static const QRegularExpression img(R"(<img[^>]*>)", QRegularExpression::CaseInsensitiveOption);
    static const QRegularExpression blocks(R"(<(script|style|iframe|video|object)[^>]*>.*?</\1>)",
                                           QRegularExpression::CaseInsensitiveOption | QRegularExpression::DotMatchesEverythingOption);
    static const QRegularExpression emptyLinks(R"(<a[^>]*>\s*</a>)", QRegularExpression::CaseInsensitiveOption);
    static const QRegularExpression emptyP(R"(<(p|center|div)[^>]*>\s*(<br\s*/?>\s*)*</\1>)", QRegularExpression::CaseInsensitiveOption);
    static const QRegularExpression styles(R"(\s(style|width|height|align)="[^"]*")", QRegularExpression::CaseInsensitiveOption);
    static const QRegularExpression manyBr(R"((<br\s*/?>\s*){3,})", QRegularExpression::CaseInsensitiveOption);
    html.remove(blocks);
    html.remove(img);
    for (int i = 0; i < 3; i++) {
        html.remove(emptyLinks);
        html.remove(emptyP);
    }
    html.remove(styles);
    html.replace(manyBr, "<br><br>");
    return html.trimmed();
}

}  // namespace QmlDiscover

using namespace QmlDiscover;

// ---------------------------------------------------------------- TaskWatcher

TaskWatcher::TaskWatcher(QObject* parent) : QObject(parent) {}

void TaskWatcher::watch(Task::Ptr task, const QString& title, const QString& icon)
{
    m_task = task;
    m_title = title;
    m_icon = icon;
    m_running = true;
    m_done = false;
    m_ok = false;
    m_error.clear();
    m_progress = -1;
    auto* t = task.get();
    // [prism-fork] frase clara em vez de "Executando tarefa 5 de 5"
    if (!m_friendly) {
        m_friendly = new FriendlyStatus(this);
        connect(m_friendly, &FriendlyStatus::changed, this, [this](const QString& s) {
            m_status = s;
            emit changed();
        });
    }
    m_friendly->watch(t);
    connect(t, &Task::details, this, [this](QString d) {
        m_details = d.simplified();
        emit changed();
    });
    connect(t, &Task::progress, this, [this](qint64 cur, qint64 total) {
        m_progress = total > 0 ? qBound(0.0, double(cur) / double(total), 1.0) : -1;
        emit changed();
    });
    connect(t, &Task::abortStatusChanged, this, &TaskWatcher::changed);
    connect(t, &Task::succeeded, this, [this] {
        m_ok = true;
        m_progress = 1;
    });
    connect(t, &Task::failed, this, [this](QString reason) {
        m_ok = false;
        m_error = reason.trimmed();
    });
    connect(t, &Task::aborted, this, [this] {
        m_ok = false;
        m_error = tr("Cancelado.");
    });
    connect(t, &Task::finished, this, [this] {
        m_running = false;
        m_done = true;
        emit changed();
        emit finished(m_ok);
    });
    emit changed();
}

void TaskWatcher::setResultId(const QString& id)
{
    m_resultId = id;
    emit changed();
}

bool TaskWatcher::canAbort() const
{
    return m_task && m_running && m_task->canAbort();
}

void TaskWatcher::abort()
{
    if (m_task && m_running)
        m_task->abort();
}

// ---------------------------------------------------------------- SearchModel

SearchModel::SearchModel(QObject* parent) : QAbstractListModel(parent)
{
    connect(this, &SearchModel::filtersChanged, this, &SearchModel::invalidate);
    connect(ModUpdateStore::instance(), &ModUpdateStore::changed, this, [this](const QString& id) {
        if (id == m_instanceId)
            refreshInstalled();
    });
}

SearchModel::~SearchModel()
{
    invalidate();
}

void SearchModel::invalidate()
{
    ++m_generation;  // inclusive durante a espera da digitação
    m_canLoadMore = false;
    for (auto& feed : m_feeds) {
        if (feed.job && feed.job->isRunning())
            feed.job->abort();
        feed = Feed();
    }
}

QString SearchModel::Row::key() const
{
    return providerName(pack->provider) + ":" + pack->addonId.toString();
}

QStringList SearchModel::Row::sources() const
{
    if (other)
        return { "modrinth", "curseforge" };
    return { providerName(pack->provider) };
}

QVariantMap SearchModel::rowInstallation(const Row& row) const
{
    auto info = installedInfo(*row.pack);
    return info.isEmpty() && row.other ? installedInfo(*row.other->pack) : info;
}

QHash<int, QByteArray> SearchModel::roleNames() const
{
    return {
        { ProjectIdRole, "projectId" },
        { NameRole, "name" },
        { SummaryRole, "summary" },
        { AuthorRole, "author" },
        { IconRole, "icon" },
        { ArtRole, "art" },
        { DownloadsRole, "downloads" },
        { DownloadsTextRole, "downloadsText" },
        { UpdatedRole, "updated" },
        { McVersionsRole, "mcVersions" },
        { LoadersRole, "loaders" },
        { CategoriesRole, "categories" },
        { InstalledRole, "installed" },
        { InstalledVersionRole, "installedVersion" },
        { HasUpdateRole, "hasUpdate" },
        { QueuedRole, "queued" },
        { WebsiteRole, "website" },
        { SourcesRole, "sources" },
    };
}

QVariant SearchModel::data(const QModelIndex& index, int role) const
{
    if (!index.isValid() || index.row() < 0 || index.row() >= m_rows.size())
        return {};
    return roleDataFor(m_rows.at(index.row()), role);
}

QVariant SearchModel::roleDataFor(const Row& r, int role) const
{
    const auto& p = *r.pack;
    const QString key = providerName(p.provider) + ":" + p.addonId.toString();
    switch (role) {
        case ProjectIdRole:
            return p.addonId.toString();
        case NameRole:
            return p.name;
        case SummaryRole:
            return p.description;
        case AuthorRole:
            return p.authors.isEmpty() ? QString() : p.authors.first().name;
        case IconRole:
            return p.logoUrl;
        case ArtRole:
            return r.extra.value("art");
        case DownloadsRole:
            return r.extra.value("downloads");
        case DownloadsTextRole:
            return prettyCount(r.extra.value("downloads").toLongLong());
        case UpdatedRole:
            return r.extra.value("updated");
        case McVersionsRole:
            return r.extra.value("mcVersions");
        case LoadersRole:
            return r.extra.value("loaders");
        case CategoriesRole:
            return r.extra.value("categories");
        case InstalledRole:
            return !rowInstallation(r).isEmpty();
        case InstalledVersionRole:
            return rowInstallation(r).value("version");
        case HasUpdateRole:
            return m_installed.value(key).value("update").toBool();
        case QueuedRole:
            return m_queued.contains(key);
        case SourcesRole:
            return r.sources();
        case WebsiteRole:
            return p.websiteUrl;
    }
    return {};
}

QVariantMap SearchModel::get(int row) const
{
    return row < 0 || row >= m_rows.size() ? QVariantMap{} : basicFor(m_rows.at(row));
}

QVariantMap SearchModel::basicFor(const Row& row) const
{
    QVariantMap m;
    const auto roles = roleNames();
    for (auto it = roles.begin(); it != roles.end(); ++it)
        m.insert(QString::fromUtf8(it.value()), roleDataFor(row, it.key()));
    m.insert("provider", providerName(row.pack->provider));
    m.insert("key", row.key());
    return m;
}

#define SETTER(fn, member, type)        \
    void SearchModel::fn(type v)        \
    {                                   \
        if (member == v)                \
            return;                     \
        member = v;                     \
        emit filtersChanged();          \
    }
SETTER(setQuery, m_query, const QString&)
SETTER(setMcVersion, m_mcVersion, const QString&)
SETTER(setLoader, m_loader, const QString&)
#undef SETTER

void SearchModel::setCategory(const QString& category)
{
    if (m_category == category || (m_categoriesStale && !category.isEmpty()))
        return;  // os ids da lista antiga não valem no site novo
    m_category = category;
    emit filtersChanged();
}

void SearchModel::setSort(int s)
{
    if (m_sort == s)
        return;
    m_sort = s;
    emit filtersChanged();
}

void SearchModel::setProvider(const QString& p)
{
    auto v = p == "curseforge" || (p == "all" && m_kind == "modpack") ? p : QString("modrinth");
    if (m_provider == v)
        return;
    m_provider = v;
    m_category.clear();
    m_sort = 0;
    emit filtersChanged();
    loadCategories();
}

void SearchModel::setKind(const QString& k)
{
    if (m_kind == k)
        return;
    m_kind = k;
    if (k != "modpack" && m_provider == "all")
        m_provider = "modrinth";
    m_category.clear();
    emit filtersChanged();
    loadCategories();
    refreshInstalled();
}

void SearchModel::setInstanceId(const QString& id)
{
    if (m_instanceId == id)
        return;
    m_instanceId = id;
    emit instanceChanged();
    refreshInstalled();
}

QVariantList SearchModel::sortOptions() const
{
    // rótulos curtos em português; o índice é o da lista do motor
    QVariantList out;
    if (m_provider == "all") {
        // CurseForge não oferece relevância textual. Usamos Popularity (2), não Featured (1).
        out << QVariantMap{ { "label", tr("Relevância") }, { "modrinth", 1 }, { "curseforge", 2 } }
            << QVariantMap{ { "label", tr("Downloads") }, { "modrinth", 2 }, { "curseforge", 6 } }
            << QVariantMap{ { "label", tr("Atualizados recentemente") }, { "modrinth", 5 }, { "curseforge", 3 } };
    } else if (providerFrom(m_provider) == ModPlatform::ResourceProvider::FLAME) {
        out << QVariantMap{ { "label", tr("Populares") }, { "index", 2 } } << QVariantMap{ { "label", tr("Destaques") }, { "index", 1 } }
            << QVariantMap{ { "label", tr("Mais baixados") }, { "index", 6 } }
            << QVariantMap{ { "label", tr("Atualizados") }, { "index", 3 } } << QVariantMap{ { "label", tr("Nome") }, { "index", 4 } };
    } else {
        out << QVariantMap{ { "label", tr("Relevância") }, { "index", 1 } } << QVariantMap{ { "label", tr("Mais baixados") }, { "index", 2 } }
            << QVariantMap{ { "label", tr("Seguidores") }, { "index", 3 } } << QVariantMap{ { "label", tr("Novos") }, { "index", 4 } }
            << QVariantMap{ { "label", tr("Atualizados") }, { "index", 5 } };
    }
    return out;
}

MinecraftInstance* SearchModel::instance() const
{
    if (m_instanceId.isEmpty())
        return nullptr;
    auto inst = APPLICATION->instances()->getInstanceById(m_instanceId);
    return dynamic_cast<MinecraftInstance*>(inst);
}

ResourceFolderModel* SearchModel::folderModel() const
{
    auto* m = instance();
    if (!m)
        return nullptr;
    if (m_kind == "mod")
        return m->loaderModList();
    if (m_kind == "shader")
        return m->shaderPackList();
    if (m_kind == "resourcepack")
        return m->resourcePackList();
    return nullptr;
}

void SearchModel::setHideInstalled(bool hide)
{
    if (m_hideInstalled == hide)
        return;
    m_hideInstalled = hide;
    if (m_kind == "modpack")
        rebuildVisibleRows();
    emit hideInstalledChanged();
}

void SearchModel::rebuildVisibleRows()
{
    beginResetModel();
    m_rows = m_allPacks;
    if (m_hideInstalled)
        m_rows.removeIf([this](const Row& row) { return !rowInstallation(row).isEmpty(); });
    endResetModel();
    emit stateChanged();
}

void SearchModel::refreshInstalled()
{
    const auto previous = m_installed;
    m_installed.clear();
    if (m_kind == "modpack") {
        auto* list = APPLICATION->instances();
        for (int i = 0; i < list->count(); i++) {
            auto inst = list->at(i);
            if (!inst || !inst->isManagedPack())
                continue;
            auto type = inst->getManagedPackType();
            QString prov = type == "flame" ? "curseforge" : (type == "modrinth" ? "modrinth" : QString());
            if (prov.isEmpty())
                continue;
            m_installed.insert(prov + ":" + inst->getManagedPackID(),
                               { { "version", inst->getManagedPackVersionName() }, { "instanceId", inst->id() } });
        }
        if (m_hideInstalled && previous != m_installed) {
            rebuildVisibleRows();
            return;
        }
    } else if (auto* model = folderModel()) {
        if (m_watchedModel != model) {
            if (m_watchedModel)
                disconnect(m_watchedModel, nullptr, this, nullptr);
            m_watchedModel = model;
            // a lista de arquivos carrega em segundo plano: quando chegar/mudar, recalcula "instalado"
            auto later = [this] {
                if (m_refreshPending)
                    return;
                m_refreshPending = true;
                QTimer::singleShot(100, this, [this] {
                    m_refreshPending = false;
                    refreshInstalled();
                });
            };
            connect(model, &QAbstractItemModel::modelReset, this, later);
            connect(model, &QAbstractItemModel::rowsInserted, this, later);
            connect(model, &QAbstractItemModel::rowsRemoved, this, later);
            connect(model, &QAbstractItemModel::dataChanged, this, later);
            if (model->size() == 0)
                model->update();
        }
        auto updates = ModUpdateStore::instance()->projectKeys(m_instanceId);
        for (auto* res : model->allResources()) {
            auto meta = res->metadata();
            if (!meta)
                continue;
            auto key = providerName(meta->provider) + ":" + meta->project_id.toString();
            QString ver = meta->version_number;
            m_installed.insert(key, { { "version", ver }, { "fileName", res->fileinfo().fileName() }, { "update", updates.contains(key) } });
        }
    }
    if (previous != m_installed)
        emit installedChanged();
    if (!m_rows.isEmpty())
        emit dataChanged(index(0), index(static_cast<int>(m_rows.size()) - 1), { InstalledRole, InstalledVersionRole, HasUpdateRole });
}

QVariantMap SearchModel::installedInfo(const ModPlatform::IndexedPack& pack) const
{
    return m_installed.value(providerName(pack.provider) + ":" + pack.addonId.toString());
}

void SearchModel::setQueued(const QStringList& keys)
{
    QSet<QString> s(keys.begin(), keys.end());
    if (s == m_queued)
        return;
    m_queued = s;
    if (!m_rows.isEmpty())
        emit dataChanged(index(0), index(static_cast<int>(m_rows.size()) - 1), { QueuedRole });
}

void SearchModel::setLoading(bool on)
{
    m_loading = on;
    emit stateChanged();
}

static ModPlatform::ResourceProvider siteProvider(int site)
{
    return site == 0 ? ModPlatform::ResourceProvider::MODRINTH : ModPlatform::ResourceProvider::FLAME;
}

void SearchModel::search()
{
    invalidate();
    beginResetModel();
    m_rows.clear();
    m_allPacks.clear();
    m_matches.clear();
    m_packIndex.clear();
    m_next = 0;
    endResetModel();
    if (m_categoriesFor != m_provider + "/" + m_kind) {
        loadCategories();
    } else if (!m_error.isEmpty()) {
        for (int site : { 0, 1 })
            if (m_categoryIds[site].isEmpty() && m_catJobs[site] && !m_catJobs[site]->isRunning() &&
                (m_provider == "all" || providerFrom(m_provider) == siteProvider(site)))
                fetchCategories(site, m_categoryGeneration);
    }
    m_error.clear();
    m_warning.clear();
    for (int site : { 0, 1 }) {
        m_feeds[site].more = m_provider == "all" ? (m_category.isEmpty() || m_categoryIds[site].contains(m_category))
                                                : providerFrom(m_provider) == siteProvider(site);
    }
    m_canLoadMore = true;
    m_loading = false;
    loadMore();
}

void SearchModel::loadMore()
{
    if (!canLoadMore())
        return;
    m_canLoadMore = false;
    setLoading(true);
    for (int site : { 0, 1 }) {
        const auto& feed = m_feeds[site];
        if (feed.more && feed.buffer.isEmpty() && !feed.pending && !feed.unavailable())
            request(site);
    }
    merge();
}

void SearchModel::retry()
{
    for (int site : { 0, 1 }) {
        auto& feed = m_feeds[site];
        if (!feed.unavailable())
            continue;
        if (m_categoryIds[site].isEmpty() && (!m_catJobs[site] || !m_catJobs[site]->isRunning()))
            fetchCategories(site, m_categoryGeneration);
        ++feed.serial;
        if (feed.job && feed.job->isRunning())
            feed.job->abort();
        request(site);
    }
    merge();
}

void SearchModel::request(int site)
{
    auto& feed = m_feeds[site];
    feed.pending = true;
    feed.slow = false;
    feed.error.clear();
    const int gen = m_generation;
    const int serial = ++feed.serial;
    auto prov = siteProvider(site);
    auto* a = api(prov);
    ResourceAPI::SearchArgs args;
    args.type = typeFrom(m_kind);
    args.offset = feed.offset;
    if (!m_query.trimmed().isEmpty())
        args.search = QString::fromUtf8(QUrl::toPercentEncoding(m_query.trimmed()));
    auto sorts = a->getSortingMethods();
    auto opts = sortOptions();
    const auto option = opts.value(qBound(0, m_sort, static_cast<int>(opts.size()) - 1)).toMap();
    const int wantIndex = option.value(m_provider == "all" ? providerName(prov) : QString("index")).toInt();
    for (const auto& s : sorts)
        if (static_cast<int>(s.index) == wantIndex)
            args.sorting = s;
    if (!m_mcVersion.isEmpty())
        args.versions = std::vector<Version>{ Version(m_mcVersion) };
    if (m_kind == "datapack") {
        args.loaders = ModPlatform::ModLoaderTypes(ModPlatform::DataPack);
    } else if ((m_kind == "mod" || m_kind == "modpack") && !m_loader.isEmpty()) {
        ModPlatform::ModLoaderTypes l;
        for (const auto& s : m_loader.split(','))
            l |= ModPlatform::getModLoaderFromString(s.trimmed());
        if (l)
            args.loaders = l;
    }
    if (!m_category.isEmpty())
        args.categoryIds = QStringList{ m_provider == "all" ? m_categoryIds[site].value(m_category) : m_category };

    auto url = a->getSearchURL(args);
    if (!url.has_value()) {
        fail(site, tr("Busca não suportada aqui."));
        return;
    }
    auto job = makeShared<NetJob>("QmlUi::Search", APPLICATION->network());
    job->setAskRetry(false);
    auto [action, response] = Net::ApiDownload::makeByteArray(QUrl(url.value()));
    job->addNetAction(action);
    auto current = [this, gen, site, serial] {
        const auto& f = m_feeds[site];
        return gen == m_generation && serial == f.serial && f.pending;
    };
    connect(job.get(), &Task::succeeded, this, [this, response, current, site] {
        if (current())
            parseHits(*response, site);
    });
    connect(job.get(), &Task::failed, this, [this, current, site](QString reason) {
        if (current())
            fail(site, tr("Sem resposta do site (%1). Confira a internet e tente de novo.").arg(reason.left(120)));
    });
    connect(job.get(), &Task::aborted, this, [this, current, site] {
        if (current())
            fail(site, tr("Busca interrompida."));
    });
    if (m_provider == "all") {
        QTimer::singleShot(5000, Qt::PreciseTimer, this, [this, current, site] {
            if (current()) {
                m_feeds[site].slow = true;
                merge();  // deixa o pedido vivo para receber a resposta atrasada
            }
        });
    }
    feed.job = job;
    job->start();
}

void SearchModel::fail(int site, const QString& reason)
{
    auto& feed = m_feeds[site];
    feed.pending = false;
    feed.slow = false;
    feed.error = reason;
    merge();
}

void SearchModel::parseHits(const QByteArray& data, int site)
{
    const auto prov = siteProvider(site);
    QJsonParseError err{};
    auto doc = QJsonDocument::fromJson(data, &err);
    if (err.error != QJsonParseError::NoError || !doc.object()[site ? "data" : "hits"].isArray()) {
        fail(site, tr("Resposta estranha do site."));
        return;
    }
    auto* a = api(prov);
    auto arr = a->documentToArray(doc);
    QList<Row> fresh;
    for (auto v : arr) {
        auto obj = v.toObject();
        Row row;
        row.pack = std::make_shared<ModPlatform::IndexedPack>();
        try {
            a->loadIndexedPack(*row.pack, obj);
        } catch (...) {
            continue;
        }
        QVariantMap extra;
        const auto iso = obj[prov == ModPlatform::ResourceProvider::FLAME ? "dateModified" : "date_modified"].toString();
        extra["timestamp"] = parseDate(iso);
        extra["updated"] = m_kind == "modpack" ? updatedDate(iso) : relativeDate(iso);
        QStringList loaders, versions, cats;
        if (prov == ModPlatform::ResourceProvider::FLAME) {
            extra["downloads"] = obj["downloadCount"].toDouble();
            // maior captura: a 1ª costuma ser a principal
            auto shots = obj["screenshots"].toArray();
            if (!shots.isEmpty())
                extra["art"] = shots.first().toObject()["url"].toString();
            for (auto c : obj["categories"].toArray())
                cats << (m_kind == "modpack" ? categoryLabel(categoryKey(c.toObject()["name"].toString()))
                                              : c.toObject()["name"].toString());
            QSet<QString> seenL, seenV;
            for (auto f : obj["latestFilesIndexes"].toArray()) {
                auto fo = f.toObject();
                auto gv = fo["gameVersion"].toString();
                if (!gv.isEmpty() && !seenV.contains(gv)) {
                    seenV.insert(gv);
                    versions << gv;
                }
                int ml = fo["modLoader"].toInt();
                QString l = ml == 1 ? "forge" : ml == 4 ? "fabric" : ml == 5 ? "quilt" : ml == 6 ? "neoforge" : QString();
                if (!l.isEmpty() && !seenL.contains(l)) {
                    seenL.insert(l);
                    loaders << loaderLabel(l);
                }
            }
            // mais nova primeiro
            std::sort(versions.begin(), versions.end(), [](const QString& x, const QString& y) { return Version(x) > Version(y); });
            // a logo grande (thumbnail do CurseForge é 256 px, suficiente pra ícone)
        } else {
            extra["downloads"] = obj["downloads"].toDouble();
            auto featured = obj["featured_gallery"].toString();
            if (featured.isEmpty()) {
                auto gal = obj["gallery"].toArray();
                if (!gal.isEmpty())
                    featured = gal.first().toString();
            }
            extra["art"] = featured;
            static const QSet<QString> loaderIds = { "fabric", "forge", "neoforge", "quilt", "liteloader", "iris", "optifine", "canvas" };
            static const QSet<QString> hiddenIds = { "babric", "bta-babric", "legacy-fabric", "ornithe", "rift", "modloader", "java",
                                                     "minecraft", "datapack", "vanilla", "bukkit", "spigot", "paper", "purpur",
                                                     "folia", "sponge", "velocity", "waterfall", "bungeecord", "nilloader" };
            for (auto c : obj["categories"].toArray()) {
                auto id = c.toString();
                if (loaderIds.contains(id))
                    loaders << loaderLabel(id);
            }
            for (auto c : obj["display_categories"].toArray()) {
                auto id = c.toString();
                if (!loaderIds.contains(id) && !hiddenIds.contains(id))
                    cats << categoryLabel(id);
            }
            auto vs = obj["versions"].toArray();
            for (int i = vs.size() - 1; i >= 0; i--) {
                auto s = vs.at(i).toString();
                // só versões "normais" (sem snapshots tipo 24w14a)
                static const QRegularExpression rel(R"(^\d+\.\d+(\.\d+)?$)");
                if (rel.match(s).hasMatch())
                    versions << s;
            }
        }
        extra["loaders"] = loaders;
        extra["mcVersions"] = versions;
        extra["categories"] = cats.mid(0, 3);
        row.extra = extra;
        fresh << row;
    }
    auto& feed = m_feeds[site];
    feed.pending = false;
    feed.slow = false;
    feed.offset += static_cast<int>(arr.size());
    const int total = site ? doc.object()["pagination"].toObject()["totalCount"].toInt(-1) : doc.object()["total_hits"].toInt(-1);
    feed.more = !arr.isEmpty() && (total < 0 ? arr.size() >= 25 : feed.offset < total);
    feed.buffer.append(fresh);
    merge();
}

void SearchModel::merge()
{
    auto& left = m_feeds[0];
    auto& right = m_feeds[1];
    const bool sorted = m_provider == "all" && m_sort != 0;
    // Uma cabeça ausente pode vencer a comparação na próxima página.
    // Só ignoramos essa barreira se a fonte acabou, falhou ou ultrapassou os 5 s.
    while (!left.buffer.isEmpty() || !right.buffer.isEmpty()) {
        int pick = m_next;
        if (left.buffer.isEmpty() || right.buffer.isEmpty()) {
            const int empty = left.buffer.isEmpty() ? 0 : 1;
            const auto& missing = m_feeds[empty];
            if (missing.more && !missing.unavailable() && (sorted || pick == empty))
                break;
            pick = 1 - empty;
        } else if (sorted) {
            const auto& a = left.buffer.first().extra;
            const auto& b = right.buffer.first().extra;
            pick = m_sort == 1 ? a.value("downloads").toDouble() < b.value("downloads").toDouble()
                               : a.value("timestamp").toDateTime() < b.value("timestamp").toDateTime();
        } else if (const auto wanted = m_query.simplified(); !wanted.isEmpty()) {
            // buscando por nome: quem tem o nome procurado passa na frente do outro site
            const bool a = left.buffer.first().pack->name.contains(wanted, Qt::CaseInsensitive);
            const bool b = right.buffer.first().pack->name.contains(wanted, Qt::CaseInsensitive);
            if (a != b)
                pick = b;
        }
        publish(m_feeds[pick].buffer.takeFirst());
        m_next = 1 - pick;
    }

    QStringList issues;
    bool waiting = false;
    m_canLoadMore = false;
    for (int site : { 0, 1 }) {
        const auto& feed = m_feeds[site];
        if (feed.unavailable())
            issues << (site ? tr("CurseForge não respondeu") : tr("Modrinth não respondeu"));
        else if (feed.pending)
            waiting = true;
        else if (feed.more && feed.buffer.isEmpty())
            m_canLoadMore = true;
    }
    m_warning.clear();
    m_error.clear();
    if (m_provider != "all")
        m_error = m_feeds[m_provider == "curseforge" ? 1 : 0].error;
    else if (issues.size() == 2 && m_rows.isEmpty())
        m_error = tr("Modrinth e CurseForge não responderam.");
    else if (!issues.isEmpty())
        m_warning = issues.size() == 2 ? tr("As duas fontes não responderam") : issues.first();
    setLoading(waiting);
}

static QString matchKey(const ModPlatform::IndexedPack& pack)
{
    if (pack.authors.isEmpty())
        return {};
    auto normalize = [](QString text) {
        static const QRegularExpression separators(R"([^\p{L}\p{N}])");
        return text.toCaseFolded().normalized(QString::NormalizationForm_D).remove(separators);
    };
    const QString name = normalize(pack.name);
    const QString author = normalize(pack.authors.first().name);
    if (name.isEmpty() || author.isEmpty() || author == "unknown" || author == "anonymous")
        return {};
    return name + ":" + author;
}

void SearchModel::publish(Row row)
{
    if (m_kind == "modpack") {
        const auto key = row.key();
        if (m_packIndex.contains(key))
            return;
        const QString match = m_provider == "all" ? matchKey(*row.pack) : QString();
        const int pos = m_matches.value(match, -1);
        if (pos >= 0 && m_allPacks.at(pos).pack->provider != row.pack->provider) {
            auto& original = m_allPacks[pos];
            const auto previous = original.pack;
            if (row.pack->provider == ModPlatform::ResourceProvider::MODRINTH)
                std::swap(row, original);
            original.other = std::make_shared<Row>(std::move(row));
            m_packIndex.insert(key, pos);
            m_matches.remove(match);
            for (int i = 0; i < m_rows.size(); ++i) {
                if (m_rows.at(i).pack != previous)
                    continue;
                if (m_hideInstalled && !rowInstallation(original).isEmpty()) {
                    beginRemoveRows({}, i, i);
                    m_rows.removeAt(i);
                    endRemoveRows();
                } else {
                    m_rows[i] = original;
                    emit dataChanged(index(i), index(i));
                }
                break;
            }
            return;
        }
        if (!match.isEmpty())
            m_matches.insert(match, m_matches.contains(match) ? -1 : static_cast<int>(m_allPacks.size()));
        m_packIndex.insert(key, static_cast<int>(m_allPacks.size()));
        m_allPacks << row;
        if (m_hideInstalled && !rowInstallation(row).isEmpty())
            return;
    }
    const int i = count();
    beginInsertRows({}, i, i);
    m_rows.append(std::move(row));
    endInsertRows();
}

void SearchModel::loadCategories()
{
    auto want = m_provider + "/" + m_kind;
    if (m_categoriesFor == want)
        return;
    // trocou só o site: mantém a lista na tela até a nova chegar (senão o painel encolhe e a rolagem pula)
    m_categoriesStale = !m_categories.isEmpty() && m_categoriesFor.endsWith("/" + m_kind);
    m_categoriesFor = want;
    if (!m_categoriesStale) {
        m_categories.clear();
        emit categoriesChanged();
    }
    m_categoryIds = {};
    ++m_categoryGeneration;
    for (int site : { 0, 1 })
        if (m_provider == "all" || providerFrom(m_provider) == siteProvider(site))
            fetchCategories(site, m_categoryGeneration);
}

void SearchModel::fetchCategories(int site, int generation)
{
    const auto prov = siteProvider(site);
    auto type = typeFrom(m_kind);
    std::pair<Task::Ptr, QByteArray*> req;
    if (prov == ModPlatform::ResourceProvider::FLAME)
        req = FlameAPI::getCategories(type);
    else
        req = ModrinthAPI::getModCategories();  // /tag/category (todas; filtramos pelo tipo)
    auto [job, response] = req;
    connect(job.get(), &Task::succeeded, this, [this, response, site, generation] {
        if (generation == m_categoryGeneration)
            parseCategories(*response, site);
    });
    connect(job.get(), &Task::failed, this, [this, site, generation] {
        const auto& other = m_catJobs[1 - site];
        if (generation != m_categoryGeneration || !m_categoriesStale || (m_provider == "all" && other && other->isRunning()))
            return;
        m_categoriesStale = false;
        m_categories.clear();
        emit categoriesChanged();
    });
    m_catJobs[site] = job;
    job->start();
}

void SearchModel::parseCategories(const QByteArray& data, int site)
{
    QList<ModPlatform::Category> cats;
    if (siteProvider(site) == ModPlatform::ResourceProvider::FLAME) {
        cats = FlameAPI::loadModCategories(data);
    } else {
        static const QHash<QString, QString> mrType = {
            { "modpack", "modpack" }, { "mod", "mod" }, { "shader", "shader" }, { "resourcepack", "resourcepack" }, { "datapack", "mod" }
        };
        cats = ModrinthAPI::loadCategories(data, mrType.value(m_kind, "mod"));
    }
    QVariantList out = m_categoriesStale ? QVariantList{} : m_categories;
    m_categoriesStale = false;
    bool resume = false;
    for (const auto& c : cats) {
        if (c.id.isEmpty() || c.name.isEmpty())
            continue;
        const auto key = m_kind == "modpack" ? categoryKey(c.name) : c.name;
        const auto id = m_provider == "all" ? key : c.id;
        if (m_categoryIds[site].contains(id))
            continue;
        m_categoryIds[site].insert(id, c.id);
        if (m_categoryIds[1 - site].contains(id)) {
            resume |= m_category == id;
            continue;
        }
        const auto label = m_kind != "modpack" && site ? c.name : categoryLabel(key);
        out << QVariantMap{ { "id", id }, { "label", label } };
    }
    std::sort(out.begin(), out.end(), [](const QVariant& a, const QVariant& b) {
        return QString::localeAwareCompare(a.toMap().value("label").toString(), b.toMap().value("label").toString()) < 0;
    });
    m_categories = out;
    emit categoriesChanged();
    if (resume && m_feeds[site].offset == 0 && !m_feeds[site].more) {
        m_feeds[site].more = true;
        request(site);
        merge();
    }
}

void SearchModel::loadMcVersions()
{
    if (!m_mcVersions.isEmpty())
        return;
    auto list = APPLICATION->metadataIndex()->get("net.minecraft");
    auto fill = [this, list] {
        QStringList out;
        for (const auto& v : list->versions()) {
            if (v->type() == "release")
                out << v->descriptor();
        }
        // mais novas primeiro
        std::sort(out.begin(), out.end(), [](const QString& x, const QString& y) { return Version(x) > Version(y); });
        m_mcVersions = out;
        emit mcVersionsChanged();
    };
    if (list->isLoaded()) {
        fill();
        return;
    }
    auto task = list->getLoadTask();
    m_versionsTask = task;
    connect(task.get(), &Task::finished, this, fill);
    if (!task->isRunning())
        task->start();
}

QObject* SearchModel::open(int row)
{
    if (row < 0 || row >= m_rows.size())
        return nullptr;
    return makeProject(m_rows.at(row));
}

const SearchModel::Row* SearchModel::findPack(const QString& key) const
{
    const int pos = m_packIndex.value(key, -1);
    return pos < 0 ? nullptr : &m_allPacks.at(pos);
}

QStringList SearchModel::sourcesFor(const QString& key) const
{
    const auto* row = findPack(key);
    return row ? row->sources() : QStringList{};
}

QObject* SearchModel::openSource(const QString& key, const QString& source)
{
    const auto* row = findPack(key);
    if (!row || !row->sources().contains(source))
        return nullptr;
    if (providerName(row->pack->provider) == source)
        return makeProject(*row);
    Row alternate = *row->other;
    alternate.other = std::make_shared<Row>(*row);
    return makeProject(alternate);
}

QObject* SearchModel::makeProject(const Row& row)
{
    auto* p = new ProjectInfo(row.pack, basicFor(row), m_kind, this);
    QQmlEngine::setObjectOwnership(p, QQmlEngine::JavaScriptOwnership);
    return p;
}

// ---------------------------------------------------------------- ProjectInfo

static bool isInstalledVersion(const QVariantMap& installed, const ModPlatform::IndexedVersion& version)
{
    const auto number = installed.value("version").toString();
    const auto file = installed.value("fileName").toString();
    return (!number.isEmpty() && (number == version.version_number || number == version.fileId.toString())) ||
           (!file.isEmpty() && file == version.fileName);
}

ProjectInfo::ProjectInfo(ModPlatform::IndexedPack::Ptr pack, const QVariantMap& basic, const QString& kind, SearchModel* search)
    : m_pack(std::move(pack)), m_basic(basic), m_kind(kind), m_search(search)
{
    // Folder metadata can arrive after the provider's version list.
    if (m_search && m_kind == "mod") {
        connect(m_search, &SearchModel::installedChanged, this, [this] {
            auto installed = m_search->installedInfo(*m_pack);
            bool changed = false;
            for (qsizetype i = 0; i < m_versionsUi.size(); ++i) {
                auto row = m_versionsUi.at(i).toMap();
                const bool present = isInstalledVersion(installed, m_versions.at(i));
                if (row.value("installed").toBool() != present) {
                    row.insert("installed", present);
                    m_versionsUi[i] = row;
                    changed = true;
                }
            }
            emit installationChanged();
            if (changed)
                emit versionsChanged();
        });
    }
    loadInfo();
}

bool ProjectInfo::alreadyInstalled() const
{
    return m_search && !m_search->installedInfo(*m_pack).isEmpty();
}

ProjectInfo::~ProjectInfo()
{
    m_versionsGen++;
    for (auto& j : { m_infoJob, m_bodyJob, m_versionsJob })
        if (j && j->isRunning())
            j->abort();
}

bool ProjectInfo::favorite() const
{
    return APPLICATION->settings()->get("OrbisFavorites").toString().split(',').contains(m_basic.value("key").toString());
}

void ProjectInfo::setFavorite(bool on)
{
    auto settings = APPLICATION->settings();
    auto keys = settings->get("OrbisFavorites").toString().split(',', Qt::SkipEmptyParts);
    auto key = m_basic.value("key").toString();
    if (key.isEmpty() || keys.contains(key) == on)
        return;
    if (on)
        keys.append(key);
    else
        keys.removeAll(key);
    settings->set("OrbisFavorites", keys.join(','));
    emit favoriteChanged();
}

void ProjectInfo::openUrl(const QString& url)
{
    const QUrl link(url);
    if (link.isValid() && !link.host().isEmpty() && (link.scheme() == "https" || link.scheme() == "http"))
        DesktopServices::openUrl(link);
}

void ProjectInfo::loadInfo()
{
    m_infoLoading = true;
    auto prov = m_pack->provider;
    auto id = m_pack->addonId.toString();
    QPointer<ProjectInfo> self(this);
    if (prov == ModPlatform::ResourceProvider::MODRINTH) {
        auto job = makeShared<NetJob>("QmlUi::Project", APPLICATION->network());
        job->setAskRetry(false);
        auto [action, response] = Net::ApiDownload::makeByteArray(QUrl(BuildConfig.MODRINTH_PROD_URL + "/project/" + id));
        job->addNetAction(action);
        connect(job.get(), &Task::finished, this, [this, response, job = job.get()] {
            m_infoLoading = false;
            if (!job->wasSuccessful()) {
                m_error = tr("Não deu pra carregar os detalhes.");
                emit infoChanged();
                return;
            }
            auto obj = QJsonDocument::fromJson(*response).object();
            try {
                Modrinth::loadExtraPackData(*m_pack, obj);
            } catch (...) {
            }
            m_body = cleanDescription(markdownToHTML(obj["body"].toString()));
            QVariantList gal;
            auto arr = obj["gallery"].toArray();
            QList<QJsonObject> items;
            for (auto g : arr)
                items << g.toObject();
            std::stable_sort(items.begin(), items.end(), [](const QJsonObject& a, const QJsonObject& b) {
                if (a["featured"].toBool() != b["featured"].toBool())
                    return a["featured"].toBool();
                return a["ordering"].toInt() < b["ordering"].toInt();
            });
            for (const auto& g : items)
                gal << QVariantMap{ { "url", g["url"].toString() },
                                    { "full", g["raw_url"].toString(g["url"].toString()) },
                                    { "title", g["title"].toString() },
                                    { "description", g["description"].toString() } };
            m_gallery = gal;
            QVariantList links;
            auto addLink = [&links](const QString& label, const QString& url) {
                if (!url.isEmpty())
                    links << QVariantMap{ { "label", label }, { "url", url } };
            };
            addLink(tr("Modrinth"), "https://modrinth.com/" + obj["project_type"].toString("mod") + "/" + obj["slug"].toString());
            addLink(tr("Wiki"), m_pack->extraData.wikiUrl);
            addLink(tr("Código"), m_pack->extraData.sourceUrl);
            addLink(tr("Problemas"), m_pack->extraData.issuesUrl);
            addLink(tr("Discord"), m_pack->extraData.discordUrl);
            m_links = links;
            m_basic["followers"] = prettyCount(static_cast<qint64>(obj["followers"].toDouble()));
            m_basic["license"] = obj["license"].toObject()["id"].toString(obj["license"].toObject()["name"].toString());
            emit infoChanged();
        });
        m_infoJob = job;
        job->start();
    } else {
        auto job = makeShared<NetJob>("QmlUi::Project", APPLICATION->network());
        job->setAskRetry(false);
        auto [a1, r1] = Net::ApiDownload::makeByteArray(QUrl(BuildConfig.FLAME_BASE_URL + "/mods/" + id));
        auto [a2, r2] = Net::ApiDownload::makeByteArray(QUrl(BuildConfig.FLAME_BASE_URL + "/mods/" + id + "/description"));
        job->addNetAction(a1);
        job->addNetAction(a2);
        connect(job.get(), &Task::finished, this, [this, r1, r2, job = job.get()] {
            m_infoLoading = false;
            auto obj = QJsonDocument::fromJson(*r1).object()["data"].toObject();
            auto desc = QJsonDocument::fromJson(*r2).object()["data"].toString();
            if (obj.isEmpty() && desc.isEmpty() && !job->wasSuccessful()) {
                m_error = tr("Não deu pra carregar os detalhes.");
                emit infoChanged();
                return;
            }
            m_body = cleanDescription(desc);
            QVariantList gal;
            for (auto s : obj["screenshots"].toArray()) {
                auto so = s.toObject();
                gal << QVariantMap{ { "url", so["url"].toString() },
                                    { "full", so["url"].toString() },
                                    { "title", so["title"].toString() },
                                    { "description", so["description"].toString() } };
            }
            m_gallery = gal;
            QVariantList links;
            auto lk = obj["links"].toObject();
            auto addLink = [&links](const QString& label, const QString& url) {
                if (!url.isEmpty())
                    links << QVariantMap{ { "label", label }, { "url", url } };
            };
            addLink(tr("CurseForge"), lk["websiteUrl"].toString());
            addLink(tr("Wiki"), lk["wikiUrl"].toString());
            addLink(tr("Código"), lk["sourceUrl"].toString());
            addLink(tr("Problemas"), lk["issuesUrl"].toString());
            m_links = links;
            emit infoChanged();
        });
        m_infoJob = job;
        job->start();
    }
}

static bool versionFits(const ModPlatform::IndexedVersion& v, const QString& mc, std::optional<ModPlatform::ModLoaderTypes> loaders)
{
    if (!mc.isEmpty() && !v.mcVersion.isEmpty() && !v.mcVersion.contains(mc))
        return false;
    if (loaders.has_value() && *loaders && v.loaders && !(*loaders & v.loaders))
        return false;
    return true;
}

void ProjectInfo::loadForInstance(const QString& id)
{
    if (!m_search || m_kind != "mod")
        return;
    m_targetId = id;
    m_search->setInstanceId(id);
    m_search->refreshInstalled();
    loadVersions(!id.isEmpty());
}

// Recheck the live profile both before resolving dependencies and before writing files.
bool ProjectInfo::targetMatches(MinecraftInstance* inst, const ModPlatform::IndexedVersion& ver) const
{
    if (!inst || inst->id() != m_targetId || inst->isRunning() || !m_search || m_search->instance() != inst)
        return false;
    auto profile = inst->getPackProfile();
    auto mc = profile->getComponentVersion("net.minecraft");
    auto loaders = profile->getSupportedModLoaders();
    return !mc.isEmpty() && loaders && *loaders && versionFits(ver, mc, loaders) && m_search->installedInfo(*m_pack).isEmpty();
}

void ProjectInfo::loadVersions(bool onlyCompatible)
{
    const int gen = ++m_versionsGen;
    if (m_versionsJob && m_versionsJob->isRunning())
        m_versionsJob->abort();
    m_versions.clear();
    m_versionsUi.clear();
    m_best = -1;
    m_versionError.clear();
    m_versionsLoading = true;
    emit versionsChanged();

    auto* a = api(m_pack->provider);
    ResourceAPI::VersionSearchArgs args;
    args.pack = m_pack;
    args.resourceType = typeFrom(m_kind);
    QString mc;
    std::optional<ModPlatform::ModLoaderTypes> loaders;
    MinecraftInstance* inst = m_search ? m_search->instance() : nullptr;
    if (!m_targetId.isEmpty() && (!inst || inst->id() != m_targetId ||
        inst->getPackProfile()->getComponentVersion("net.minecraft").isEmpty() ||
        !inst->getPackProfile()->getSupportedModLoaders().has_value())) {
        m_versionsLoading = false;
        m_versionError = tr("Selecione uma instância com carregador de mods.");
        emit versionsChanged();
        return;
    }
    if (inst && m_kind != "modpack") {
        mc = inst->getPackProfile()->getComponentVersion("net.minecraft");
        if (m_kind == "mod")
            loaders = inst->getPackProfile()->getSupportedModLoaders();
        else if (m_kind == "datapack")
            loaders = ModPlatform::ModLoaderTypes(ModPlatform::DataPack);
        if (onlyCompatible) {
            if (!mc.isEmpty())
                args.mcVersions = std::vector<Version>{ Version(mc) };
            if (loaders.has_value() && m_kind == "mod")
                args.loaders = loaders;
        }
    }

    ResourceAPI::Callback<QVector<ModPlatform::IndexedVersion>> cb;
    QPointer<ProjectInfo> self(this);
    cb.on_succeed = [self, gen, mc, loaders, onlyCompatible](QVector<ModPlatform::IndexedVersion>& list) {
        if (!self || gen != self->m_versionsGen)
            return;
        self->m_versions.clear();
        QVariantList ui;
        int best = -1, firstFit = -1;
        auto installed = self->m_search ? self->m_search->installedInfo(*self->m_pack) : QVariantMap();
        for (const auto& v : list) {
            bool fits = versionFits(v, mc, loaders);
            if (onlyCompatible && !fits)
                continue;
            int idx = static_cast<int>(self->m_versions.size());
            self->m_versions << v;
            QStringList ls;
            for (auto l : ModPlatform::modLoaderTypesToList(v.loaders))
                if (l != ModPlatform::DataPack)
                    ls << loaderLabel(ModPlatform::getModLoaderAsString(l));
            QStringList mcs;
            for (const auto& m : v.mcVersion)
                if (!m.isEmpty() && m.at(0).isDigit() && !mcs.contains(m))
                    mcs << m;
            std::sort(mcs.begin(), mcs.end(), [](const QString& x, const QString& y) { return Version(x) > Version(y); });
            // a versão da instância aparece primeiro (é a que importa pra quem está baixando)
            if (!mc.isEmpty() && mcs.contains(mc)) {
                mcs.removeAll(mc);
                mcs.prepend(mc);
            }
            QString type = v.version_type == ModPlatform::IndexedVersionType::Beta    ? "beta"
                           : v.version_type == ModPlatform::IndexedVersionType::Alpha ? "alpha"
                                                                                       : "release";
            // Alguns projetos publicam uma prévia como release. Prefira a estável para a recomendação.
            if (!self->m_targetId.isEmpty() && type == "release") {
                static const QRegularExpression preview(R"((?:^|[-+._ ])(alpha|beta|rc)[-.0-9 ]*(?:$|[+_-]))",
                                                        QRegularExpression::CaseInsensitiveOption);
                const auto match = preview.match(v.version_number);
                if (match.hasMatch())
                    type = match.captured(1).toLower();
            }
            const bool isInstalled = isInstalledVersion(installed, v);
            ui << QVariantMap{ { "name", v.version },
                               { "number", v.version_number },
                               { "type", type },
                               { "date", relativeDate(v.date) },
                               { "mcVersions", mcs },
                               { "loaders", ls },
                               { "fileName", v.fileName },
                               { "fits", fits },
                               { "installed", isInstalled } };
            if (fits && firstFit < 0)
                firstFit = idx;
            if (fits && best < 0 && type == "release")
                best = idx;
        }
        self->m_versionsUi = ui;
        self->m_best = best >= 0 ? best : firstFit;
        self->m_versionsLoading = false;
        emit self->versionsChanged();
    };
    cb.on_fail = [self, gen](const QString&, int) {
        if (!self || gen != self->m_versionsGen)
            return;
        self->m_versionsLoading = false;
        self->m_versionError = tr("Não foi possível carregar as versões.");
        emit self->versionsChanged();
        emit self->infoChanged();
    };
    auto fail = cb.on_fail;
    cb.on_abort = [fail] { fail({}, 0); };
    m_versionsJob = a->getProjectVersions(std::move(args), std::move(cb));
    if (m_versionsJob)
        m_versionsJob->start();
    else
        fail({}, 0);
}

bool ProjectInfo::versionAt(int index, ModPlatform::IndexedVersion& out) const
{
    if (index < 0 || index >= m_versions.size())
        return false;
    out = m_versions.at(index);
    return true;
}

QObject* ProjectInfo::installModpack(int versionIndex, const QString& name)
{
    ModPlatform::IndexedVersion ver;
    if (m_kind != "modpack" || !versionAt(versionIndex, ver))
        return nullptr;
    if (ver.downloadUrl.isEmpty())
        return nullptr;

    QMap<QString, QString> extra;
    extra.insert("pack_id", m_pack->addonId.toString());
    extra.insert("pack_version_id", ver.fileId.toString());
    // mesmo caminho da tela antiga (ModrinthPage/FlamePage → NewInstanceDialog → InstanceImportTask)
    auto* importTask = new InstanceImportTask(QUrl(ver.downloadUrl), true, nullptr, std::move(extra));
    InstanceName instName(m_pack->name, ver.version);
    if (!name.trimmed().isEmpty() && name.trimmed() != m_pack->name)
        instName.setName(name.trimmed());
    importTask->setName(instName);
    importTask->setGroup(APPLICATION->settings()->get("LastUsedGroupForNewInstance").toString());

    auto* watcher = new TaskWatcher(InstallCenter::instance());
    Task::Ptr staged(APPLICATION->instances()->wrapInstanceTask(importTask));

    // ícone da instância = logo do projeto (igual a tela antiga faz), baixado antes de começar
    const QString prefix = m_pack->provider == ModPlatform::ResourceProvider::FLAME ? "curseforge_" : "modrinth_";
    auto suffix = QFileInfo(QUrl(m_pack->logoUrl).fileName()).suffix();
    if (suffix.isEmpty())
        suffix = "png";
    const QString iconFile = prefix + m_pack->addonId.toString() + "." + suffix;
    const QString iconKey = prefix + m_pack->addonId.toString();
    const QString logoUrl = m_pack->logoUrl;
    const QString title = instName.name();

    QPointer<TaskWatcher> w(watcher);
    auto catchId = connect(APPLICATION->instances(), &InstanceList::instanceSelectRequest, watcher,
                           [w](QString id) {
                               if (w && w->running())
                                   w->setResultId(id);
                           });
    Q_UNUSED(catchId);
    auto start = [w, staged, importTask, iconKey, iconFile, title](const QString& logoPath) {
        if (!logoPath.isEmpty() && QFileInfo::exists(logoPath)) {
            APPLICATION->icons()->installIcon(logoPath, iconFile);
            importTask->setIcon(iconKey);
        }
        if (w) {
            w->watch(staged, title, logoPath.isEmpty() ? QString() : QUrl::fromLocalFile(logoPath).toString());
            staged->start();
        }
    };
    InstallCenter::instance()->add(watcher);
    if (APPLICATION->icons()->iconFileExists(iconKey) || logoUrl.isEmpty()) {
        importTask->setIcon(APPLICATION->icons()->iconFileExists(iconKey) ? iconKey : QString("default"));
        start({});
    } else {
        auto entry = APPLICATION->metacache()->resolveEntry("qmlui", "logos/" + iconFile);
        auto job = makeShared<NetJob>("QmlUi::Logo", APPLICATION->network());
        job->setAskRetry(false);
        job->addNetAction(Net::ApiDownload::makeCached(QUrl(logoUrl), entry));
        const QString path = entry->getFullPath();
        connect(job.get(), &Task::finished, watcher, [start, path, job]() mutable {
            start(job->wasSuccessful() ? path : QString());
            job.reset();
        });
        job->start();
    }
    return watcher;
}

// ---------------------------------------------------------------- InstallCenter

InstallCenter::InstallCenter(QObject* parent) : QAbstractListModel(parent) {}

InstallCenter* InstallCenter::instance()
{
    static QPointer<InstallCenter> s;
    if (!s) {
        s = new InstallCenter(qApp);
        QQmlEngine::setObjectOwnership(s, QQmlEngine::CppOwnership);
    }
    return s;
}

QHash<int, QByteArray> InstallCenter::roleNames() const
{
    return { { Qt::UserRole + 1, "watcher" } };
}

QVariant InstallCenter::data(const QModelIndex& index, int role) const
{
    if (!index.isValid() || index.row() >= m_items.size() || role != Qt::UserRole + 1)
        return {};
    return QVariant::fromValue<QObject*>(m_items.at(index.row()).data());
}

int InstallCenter::active() const
{
    int n = 0;
    for (const auto& w : m_items)
        if (w && !w->done())
            n++;
    return n;
}

void InstallCenter::add(TaskWatcher* w)
{
    QQmlEngine::setObjectOwnership(w, QQmlEngine::CppOwnership);
    beginInsertRows({}, 0, 0);
    m_items.prepend(w);
    endInsertRows();
    connect(w, &TaskWatcher::finished, this, [this, w](bool ok) {
        emit countChanged();
        if (ok) {
            if (!w->resultId().isEmpty())
                APPLICATION->settings()->set("SelectedInstance", w->resultId());
            emit installed(w->resultId(), w->title());
        }
    });
    emit countChanged();
}

void InstallCenter::dismiss(int row)
{
    if (row < 0 || row >= m_items.size())
        return;
    auto w = m_items.at(row);
    if (w && w->running())
        return;
    beginRemoveRows({}, row, row);
    m_items.removeAt(row);
    endRemoveRows();
    if (w)
        w->deleteLater();
    emit countChanged();
}

QObject* InstallCenter::at(int row) const
{
    if (row < 0 || row >= m_items.size())
        return nullptr;
    return m_items.at(row).data();
}

// ---------------------------------------------------------------- DownloadQueue

DownloadQueue::DownloadQueue(QObject* parent) : QObject(parent) {}

DownloadQueue::~DownloadQueue()
{
    if (m_depTask && m_depTask->isRunning())
        m_depTask->abort();
}

void DownloadQueue::setInstanceId(const QString& id)
{
    if (id == m_instanceId)
        return;
    m_instanceId = id;
    m_items.clear();
    m_stage.clear();
    m_world = 0;
    m_dataPackModel.reset();
    emit changed();
}

MinecraftInstance* DownloadQueue::instance() const
{
    auto inst = APPLICATION->instances()->getInstanceById(m_instanceId);
    return dynamic_cast<MinecraftInstance*>(inst);
}

QVariantList DownloadQueue::items() const
{
    QVariantList out;
    for (const auto& it : m_items) {
        out << QVariantMap{ { "key", it.key },
                            { "kind", it.kind },
                            { "name", it.pack->name },
                            { "version", it.version.version },
                            { "fileName", it.version.fileName },
                            { "icon", it.icon },
                            { "provider", providerName(it.pack->provider) },
                            { "dependency", it.dependency },
                            { "enabled", it.enabled },
                            { "requiredBy", it.requiredBy.join(", ") },
                            { "maybeInstalled", it.maybeInstalled } };
    }
    return out;
}

QStringList DownloadQueue::keys() const
{
    QStringList out;
    for (const auto& it : m_items)
        if (!it.dependency)
            out << it.key;
    return out;
}

QVariantList DownloadQueue::worlds() const
{
    QVariantList out;
    auto* m = instance();
    if (!m)
        return out;
    if (m->settings()->get("GlobalDataPacksEnabled").toBool())
        out << QVariantMap{ { "label", tr("Pasta global de data packs") }, { "dir", m->dataPacksDir() } };
    auto* wl = m->worldList();
    if (!wl->isValid())
        wl->update();
    for (const auto& w : wl->allWorlds()) {
        if (!w.container().isDir())
            continue;
        out << QVariantMap{ { "label", w.name() }, { "dir", FS::PathCombine(w.container().absoluteFilePath(), "datapacks") } };
    }
    return out;
}

void DownloadQueue::setWorld(int w)
{
    if (w == m_world)
        return;
    m_world = w;
    emit changed();
}

void DownloadQueue::setStage(const QString& s)
{
    m_stage = s;
    emit changed();
}

bool DownloadQueue::add(QObject* project, int versionIndex)
{
    auto* p = qobject_cast<ProjectInfo*>(project);
    ModPlatform::IndexedVersion ver;
    if (!p || !p->versionAt(versionIndex, ver))
        return false;
    if (ver.downloadUrl.isEmpty()) {
        emit message(tr("Esse arquivo só pode ser baixado pelo site do CurseForge."));
        return false;
    }
    if (!p->targetId().isEmpty() && !p->targetMatches(instance(), ver)) {
        emit message(tr("Confira se o jogo está fechado e se o mod já está instalado nesta instância."));
        return false;
    }
    m_targetProject = p->targetId().isEmpty() ? nullptr : p;
    auto pack = p->pack();
    Item it;
    it.key = providerName(pack->provider) + ":" + pack->addonId.toString();
    it.kind = p->kind();
    it.pack = pack;
    it.version = ver;
    it.icon = pack->logoUrl;
    // troca a versão se já estava na fila
    for (int i = 0; i < m_items.size(); i++) {
        if (m_items.at(i).key == it.key) {
            m_items[i] = it;
            emit changed();
            return true;
        }
    }
    m_items << it;
    emit changed();
    return true;
}

bool DownloadQueue::addLatest(QObject* project)
{
    auto* p = qobject_cast<ProjectInfo*>(project);
    if (!p)
        return false;
    return add(project, p->bestVersion());
}

void DownloadQueue::remove(const QString& key)
{
    for (int i = 0; i < m_items.size(); i++) {
        if (m_items.at(i).key == key) {
            m_items.removeAt(i);
            emit changed();
            return;
        }
    }
}

void DownloadQueue::setItemEnabled(int index, bool on)
{
    if (index < 0 || index >= m_items.size())
        return;
    m_items[index].enabled = on;
    emit changed();
}

void DownloadQueue::clear()
{
    m_items.clear();
    m_stage.clear();
    emit changed();
}

void DownloadQueue::back()
{
    // tira as dependências que foram achadas (serão procuradas de novo)
    for (int i = static_cast<int>(m_items.size()) - 1; i >= 0; i--)
        if (m_items.at(i).dependency)
            m_items.removeAt(i);
    setStage("");
}

ResourceFolderModel* DownloadQueue::folderFor(const QString& kind)
{
    auto* m = instance();
    if (!m)
        return nullptr;
    if (kind == "mod")
        return m->loaderModList();
    if (kind == "shader")
        return m->shaderPackList();
    if (kind == "resourcepack")
        return m->resourcePackList();
    if (kind == "datapack") {
        auto ws = worlds();
        if (ws.isEmpty())
            return nullptr;
        auto dir = ws.value(qBound(0, m_world, static_cast<int>(ws.size()) - 1)).toMap().value("dir").toString();
        if (!m_dataPackModel || m_dataPackDir != dir) {
            QDir().mkpath(dir);
            bool indexed = !APPLICATION->settings()->get("ModMetadataDisabled").toBool();
            m_dataPackModel.reset(new DataPackFolderModel(dir, m, indexed, true));
            m_dataPackDir = dir;
        }
        return m_dataPackModel.get();
    }
    return nullptr;
}

void DownloadQueue::review()
{
    auto* m = instance();
    if (!m || m_items.isEmpty())
        return;
    QList<std::shared_ptr<GetModDependenciesTask::PackDependency>> selected;
    for (const auto& it : m_items)
        if (it.kind == "mod" && !it.dependency)
            selected << std::make_shared<GetModDependenciesTask::PackDependency>(it.pack, it.version);
    if (selected.isEmpty() || APPLICATION->settings()->get("ModDependenciesDisabled").toBool()) {
        setStage("review");
        return;
    }
    // mesmo passo do "Review and confirm" da tela antiga (GetModDependenciesTask)
    auto task = makeShared<GetModDependenciesTask>(m, m->loaderModList(), selected);
    m_depTask = task;
    if (m_watcher)
        m_watcher->deleteLater();
    m_watcher = new TaskWatcher(this);
    m_watcher->watch(task, tr("Procurando dependências"));
    connect(task.get(), &Task::finished, this, [this, task] {
        if (m_stage != "resolving")
            return;
        if (!task->wasSuccessful()) {
            emit message(tr("Não deu pra checar as dependências: %1").arg(task->failReason()));
            setStage("");
            return;
        }
        auto extra = task->getExtraInfo();
        for (const auto& dep : task->getDependecies()) {
            Item it;
            it.key = providerName(dep->pack->provider) + ":" + dep->pack->addonId.toString();
            bool already = false;
            for (const auto& e : m_items)
                if (e.key == it.key)
                    already = true;
            if (already)
                continue;
            it.kind = "mod";
            it.pack = dep->pack;
            it.version = dep->version;
            it.icon = dep->pack->logoUrl;
            it.dependency = true;
            auto info = extra.value(dep->version.addonId.toString());
            it.requiredBy = info.required_by;
            it.maybeInstalled = info.maybe_installed;
            it.enabled = !info.maybe_installed;
            m_items << it;
        }
        auto warns = task->warnings();
        if (!warns.isEmpty())
            emit message(warns.join(" "));
        checkFabricManifest();
    });
    setStage("resolving");
    task->start();
}

void DownloadQueue::reviewFailed(const QString& reason)
{
    back();
    emit message(reason);
}

// Modrinth may name a required project without pinning a file. The latest release for
// the game is not necessarily in the series requested by an older Fabric mod.
void DownloadQueue::checkFabricManifest()
{
    if (!m_targetProject || m_items.size() < 2 || !(m_items.first().version.loaders & ModPlatform::Fabric)) {
        setStage("review");
        return;
    }
    const auto& ver = m_items.first().version;
    const auto hashType = ver.hash_type.toLower();
    if (ver.hash.isEmpty() || (hashType != "sha512" && hashType != "sha1")) {
        setStage("review");
        return;
    }
    auto temp = std::make_shared<QTemporaryDir>();
    if (!temp->isValid()) {
        reviewFailed(tr("Não foi possível criar a pasta temporária."));
        return;
    }
    auto job = makeShared<NetJob>("Orbis::FabricManifest", APPLICATION->network());
    job->setAskRetry(false);
    auto action = Net::ApiDownload::makeFile(QUrl(ver.downloadUrl), temp->filePath("manifest.jar"));
    action->addValidator(new Net::ChecksumValidator(hashType == "sha512" ? QCryptographicHash::Sha512 : QCryptographicHash::Sha1, ver.hash));
    job->addNetAction(action);
    m_depTask = job;
    m_watcher->watch(job, tr("Verificando compatibilidade"));
    connect(job.get(), &Task::finished, this, [this, temp, raw = job.get()]() mutable {
        if (m_stage != "resolving" || m_depTask.get() != raw)
            return;
        if (!raw->wasSuccessful()) {
            reviewFailed(tr("Não foi possível verificar o arquivo do mod."));
            return;
        }
        QVariantMap requirements;
        {
            MMCZip::ArchiveReader zip(temp->filePath("manifest.jar"));
            if (auto file = zip.goToFile("fabric.mod.json"))
                requirements = QJsonDocument::fromJson(file->readAll()).object()["depends"].toObject().toVariantMap();
        }
        temp.reset();
        resolveFabricRange(1, requirements);
    });
    job->start();
}

void DownloadQueue::resolveFabricRange(int index, const QVariantMap& requirements)
{
    static const QRegularExpression wildcard(R"(^([0-9]+(?:\.[0-9]+)*)\.[xX*]$)");
    for (; index < m_items.size(); ++index) {
        const auto& item = m_items.at(index);
        if (!item.dependency || !item.enabled)
            continue;
        const auto rule = requirements.value(item.pack->slug);
        const auto alternatives = rule.typeId() == QMetaType::QVariantList ? rule.toStringList() : QStringList{ rule.toString() };
        QStringList prefixes;
        for (const auto& alternative : alternatives) {
            const auto match = wildcard.match(alternative.trimmed());
            if (match.hasMatch())
                prefixes << QRegularExpression::escape(match.captured(1));
        }
        if (prefixes.isEmpty() || prefixes.size() != alternatives.size())
            continue;
        const QRegularExpression series("(^|[-_])(?:" + prefixes.join('|') + R"()\.[0-9]+)");
        if (series.match(item.version.version_number).hasMatch())
            continue;
        auto* inst = instance();
        if (!inst) {
            reviewFailed(tr("Instância indisponível."));
            return;
        }
        const auto mc = inst->getPackProfile()->getComponentVersion("net.minecraft");
        const auto loaders = inst->getPackProfile()->getSupportedModLoaders();
        ResourceAPI::VersionSearchArgs args;
        args.pack = item.pack;
        args.resourceType = ModPlatform::ResourceType::Mod;
        args.mcVersions = std::vector<Version>{ Version(mc) };
        args.loaders = loaders;
        ResourceAPI::Callback<QVector<ModPlatform::IndexedVersion>> cb;
        QPointer<DownloadQueue> self(this);
        const auto error = tr("Não foi possível obter %1 %2. Escolha outra versão do mod.").arg(item.pack->name, alternatives.join(" / "));
        cb.on_succeed = [self, index, series, requirements, mc, loaders, error](QVector<ModPlatform::IndexedVersion>& list) {
            if (!self || self->m_stage != "resolving" || index >= self->m_items.size())
                return;
            for (const auto& candidate : list) {
                if (!series.match(candidate.version_number).hasMatch() || candidate.downloadUrl.isEmpty() ||
                    !versionFits(candidate, mc, loaders) || candidate.version_type != ModPlatform::IndexedVersionType::Release)
                    continue;
                self->m_items[index].version = candidate;
                self->resolveFabricRange(index + 1, requirements);
                return;
            }
            self->reviewFailed(error);
        };
        cb.on_fail = [self, error](const QString&, int) {
            if (self && self->m_stage == "resolving")
                self->reviewFailed(error);
        };
        cb.on_abort = [self] { if (self && self->m_stage == "resolving") self->back(); };
        m_depTask = api(item.pack->provider)->getProjectVersions(std::move(args), std::move(cb));
        if (!m_depTask) {
            reviewFailed(error);
            return;
        }
        m_watcher->watch(m_depTask, tr("Conferindo dependências"));
        m_depTask->start();
        return;
    }
    setStage("review");
}

void DownloadQueue::confirm()
{
    if (m_stage != "review" || m_items.isEmpty())
        return;
    auto* m = instance();
    if (!m || (m_targetProject && !m_targetProject->targetMatches(m, m_items.first().version))) {
        emit message(tr("A instância mudou, está em uso ou o mod já foi instalado. Confira o destino."));
        back();
        return;
    }
    bool indexed = !APPLICATION->settings()->get("ModMetadataDisabled").toBool();
    auto tasks = makeShared<ConcurrentTask>(tr("Baixando"), APPLICATION->settings()->get("NumberOfConcurrentDownloads").toInt());
    QSet<QString> kinds;
    int n = 0;
    QList<ResourceFolderModel*> touched;
    for (const auto& it : m_items) {
        if (!it.enabled)
            continue;
        auto* folder = folderFor(it.kind);
        if (!folder) {
            if (it.kind == "datapack")
                emit message(tr("Data packs vão dentro de um mundo: crie um mundo nesta instância primeiro."));
            continue;
        }
        auto ver = it.version;
        auto dl = makeShared<ResourceDownloadTask>(it.pack, ver, folder, indexed, it.dependency ? "dependency" : "standalone");
        tasks->addTask(dl);
        kinds.insert(it.kind);
        if (!touched.contains(folder))
            touched << folder;
        n++;
    }
    if (n == 0) {
        setStage("");
        return;
    }
    if (m_watcher)
        m_watcher->deleteLater();
    m_watcher = new TaskWatcher(this);
    m_watcher->watch(tasks, n == 1 ? tr("Baixando 1 arquivo") : tr("Baixando %1 arquivos").arg(n));
    connect(tasks.get(), &Task::finished, this, [this, tasks, kinds, touched, n] {
        for (auto* f : touched)
            f->update();
        if (tasks->wasSuccessful()) {
            emit message(n == 1 ? tr("Pronto: 1 arquivo instalado.") : tr("Pronto: %1 arquivos instalados.").arg(n));
            m_items.clear();
        } else {
            emit message(tr("Alguns downloads falharam: %1").arg(tasks->failReason().left(200)));
            // deixa na fila só o que não entrou
            m_items.clear();
        }
        for (const auto& k : kinds)
            emit installedSomething(k);
        emit completed(tasks->wasSuccessful());
        setStage("");
    });
    setStage("downloading");
    tasks->start();
}

// ---------------------------------------------------------------- rede com cache (imagens do QML)

QNetworkAccessManager* CachedNetworkFactory::create(QObject* parent)
{
    auto* nam = new QNetworkAccessManager(parent);
    auto* cache = new QNetworkDiskCache(nam);
    cache->setCacheDirectory(m_dir.isEmpty() ? QDir::tempPath() + "/modschest-qmlui-net" : m_dir);
    cache->setMaximumCacheSize(400LL * 1024 * 1024);
    nam->setCache(cache);
    return nam;
}
