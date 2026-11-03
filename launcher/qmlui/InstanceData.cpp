// SPDX-License-Identifier: GPL-3.0-only
#include "InstanceData.h"
#include "QmlServers.h"
#include "minecraft/mod/DataPackFolderModel.h"

#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QFileDialog>
#include <QFileInfo>
#include <QImageReader>
#include <QRegularExpression>
#include <QSettings>
#include <QUrl>

#include "Application.h"
#include "BaseInstance.h"
#include "DesktopServices.h"
#include "FileSystem.h"
#include "HardwareInfo.h"
#include "InstanceList.h"
#include "LibraryModel.h"
#include "archive/ArchiveReader.h"
#include "java/JavaInstall.h"
#include "java/JavaInstallList.h"
#include "minecraft/MinecraftInstance.h"
#include "minecraft/PackProfile.h"
#include "minecraft/World.h"
#include "minecraft/WorldList.h"
#include "minecraft/mod/DataPack.h"
#include "minecraft/mod/Mod.h"
#include "minecraft/mod/ModFolderModel.h"
#include "minecraft/mod/ResourceFolderModel.h"
#include "minecraft/mod/ResourcePackFolderModel.h"
#include "minecraft/mod/ShaderPackFolderModel.h"
#include "settings/SettingsObject.h"
#include "tasks/ConcurrentTask.h"
#include "ui/dialogs/CustomMessageBox.h"
#include "ui/dialogs/ProgressDialog.h"
#include "ui/dialogs/ResourceUpdateDialog.h"

#include "ModUpdates.h"
#include "Discover.h"

namespace {
// tira os códigos de cor do Minecraft (§a, §l...) das descrições
QString stripFormatting(QString s)
{
    static const QRegularExpression codes("§.");
    return s.remove(codes).simplified();
}

QString b64(const QString& s)
{
    return QString::fromLatin1(s.toUtf8().toBase64(QByteArray::Base64UrlEncoding | QByteArray::OmitTrailingEquals));
}
QString unb64(const QString& s)
{
    return QString::fromUtf8(QByteArray::fromBase64(s.toLatin1(), QByteArray::Base64UrlEncoding));
}
}  // namespace

// ---------------------------------------------------------------- ícones de mods/packs

PackIconProvider::PackIconProvider() : QQuickImageProvider(QQuickImageProvider::Image, QQmlImageProviderBase::ForceAsynchronousImageLoading) {}

QString PackIconProvider::urlFor(const QString& file, const QString& inner)
{
    return "image://packicon/" + b64(file) + "/" + b64(inner);
}

QImage PackIconProvider::requestImage(const QString& id, QSize* size, const QSize& requested)
{
    Q_UNUSED(requested);  // tamanho original sempre: o QML decide se reduz (suave) ou amplia (sem suavizar)
    auto parts = id.split('/');
    QImage img;
    if (parts.size() == 2) {
        const QString file = unb64(parts[0]);
        const QString inner = unb64(parts[1]);
        QFileInfo fi(file);
        if (fi.isDir()) {
            img.load(FS::PathCombine(file, inner));
        } else if (fi.isFile()) {
            MMCZip::ArchiveReader zip(file);
            if (auto f = zip.goToFile(inner))
                img.loadFromData(f->readAll());
        }
    }
    if (size)
        *size = img.size();
    return img;
}

// ---------------------------------------------------------------- mods / shaders / resource packs

ResourceListModel::ResourceListModel(const QString& kind, QObject* parent) : QSortFilterProxyModel(parent), m_kind(kind)
{
    setDynamicSortFilter(true);
    connect(this, &QAbstractItemModel::rowsInserted, this, &ResourceListModel::countChanged);
    connect(this, &QAbstractItemModel::rowsRemoved, this, &ResourceListModel::countChanged);
    connect(this, &QAbstractItemModel::modelReset, this, &ResourceListModel::countChanged);
    connect(this, &QAbstractItemModel::layoutChanged, this, &ResourceListModel::countChanged);
    connect(this, &QAbstractItemModel::dataChanged, this, &ResourceListModel::countChanged);
}

void ResourceListModel::setResources(ResourceFolderModel* model)
{
    if (m_model == model)
        return;
    m_model = model;
    setSourceModel(model);
    sort(0);
    emit countChanged();
}

void ResourceListModel::setActiveInGame(const QSet<QString>& fileNames)
{
    if (fileNames == m_active)
        return;
    m_active = fileNames;
    if (rowCount() > 0)
        emit dataChanged(index(0, 0), index(rowCount() - 1, 0), { ActiveInGameRole });
}

void ResourceListModel::setUpdates(const QHash<QString, QString>& fileToVersion)
{
    if (fileToVersion == m_updates)
        return;
    m_updates = fileToVersion;
    if (rowCount() > 0)
        emit dataChanged(index(0, 0), index(rowCount() - 1, 0), { UpdateRole });
}

int ResourceListModel::total() const
{
    return m_model ? static_cast<int>(m_model->size()) : 0;
}

int ResourceListModel::enabledCount() const
{
    if (!m_model)
        return 0;
    int n = 0;
    for (int i = 0; i < m_model->size(); i++)
        if (m_model->at(i).enabled())
            n++;
    return n;
}

void ResourceListModel::setFilter(const QString& f)
{
    if (f == m_filter)
        return;
    m_filter = f;
    invalidateFilter();
    emit filterChanged();
    emit countChanged();
}

bool ResourceListModel::filterAcceptsRow(int row, const QModelIndex& parent) const
{
    Q_UNUSED(parent);
    if (!m_model || m_filter.trimmed().isEmpty())
        return true;
    QRegularExpression re(QRegularExpression::escape(m_filter.trimmed()), QRegularExpression::CaseInsensitiveOption);
    return m_model->at(row).applyFilter(re);
}

bool ResourceListModel::lessThan(const QModelIndex& a, const QModelIndex& b) const
{
    if (!m_model)
        return false;
    return m_model->at(a.row()).name().compare(m_model->at(b.row()).name(), Qt::CaseInsensitive) < 0;
}

QVariant ResourceListModel::data(const QModelIndex& index, int role) const
{
    if (role < NameRole || !m_model)
        return QSortFilterProxyModel::data(index, role);
    auto src = mapToSource(index);
    if (!src.isValid() || src.row() >= m_model->size())
        return {};
    const Resource& r = m_model->at(src.row());
    auto mod = dynamic_cast<const Mod*>(&r);
    auto pack = dynamic_cast<const DataPack*>(&r);
    switch (role) {
        case NameRole: {
            auto n = r.name();
            // shader/pack sem nome interno: tira a extensão do arquivo
            if (!mod && (n.endsWith(".zip", Qt::CaseInsensitive)))
                n.chop(4);
            return n;
        }
        case VersionRole:
            return mod ? mod->version() : QString();
        case FileNameRole:
            return r.fileinfo().fileName();
        case EnabledRole:
            return r.enabled();
        case IconRole:
            if (mod && !mod->iconPath().isEmpty())
                return PackIconProvider::urlFor(r.fileinfo().absoluteFilePath(), mod->iconPath());
            if (pack)
                return PackIconProvider::urlFor(r.fileinfo().absoluteFilePath(), "pack.png");
            return QString();
        case ProviderRole:
            return r.metadata() ? r.provider() : QString();
        case IssuesRole:
            return r.issues().join("\n");
        case ActiveInGameRole: {
            auto fn = r.getOriginalFileName();
            return m_active.contains(fn) || m_active.contains(r.fileinfo().fileName());
        }
        case DescriptionRole:
            if (mod)
                return stripFormatting(mod->description());
            if (pack)
                return stripFormatting(pack->description());
            return QString();
        case AuthorsRole:
            return mod ? mod->authors().join(", ") : QString();
        case UpdateRole: {
            if (m_updates.isEmpty())
                return QString();
            auto fn = r.fileinfo().fileName();
            if (fn.endsWith(".disabled"))
                fn.chop(9);
            return m_updates.value(fn);
        }
        default:
            return {};
    }
}

QHash<int, QByteArray> ResourceListModel::roleNames() const
{
    return { { NameRole, "name" },       { VersionRole, "version" },         { FileNameRole, "fileName" },
             { EnabledRole, "isEnabled" }, { IconRole, "icon" },               { ProviderRole, "provider" },
             { IssuesRole, "issues" },   { ActiveInGameRole, "activeInGame" }, { DescriptionRole, "description" },
             { AuthorsRole, "authors" },  { UpdateRole, "updateTo" } };
}

bool ResourceListModel::setEnabled(int row, bool on)
{
    if (!m_model || row < 0 || row >= rowCount())
        return false;
    auto src = mapToSource(index(row, 0));
    // mesmo caminho da página antiga (renomeia pra .disabled; pergunta se o jogo estiver aberto)
    bool ok = m_model->setResourceEnabled({ src }, on ? EnableAction::ENABLE : EnableAction::DISABLE);
    emit countChanged();
    return ok;
}

bool ResourceListModel::remove(int row)
{
    if (!m_model || row < 0 || row >= rowCount())
        return false;
    auto src = mapToSource(index(row, 0));
    // o motor manda pra lixeira quando dá (FS::trash)
    return m_model->deleteResources({ src });
}

QString ResourceListModel::nameAt(int row) const
{
    return data(index(row, 0), NameRole).toString();
}

// ---------------------------------------------------------------- mundos

WorldsModel::WorldsModel(QObject* parent) : QIdentityProxyModel(parent)
{
    connect(this, &QAbstractItemModel::rowsInserted, this, &WorldsModel::countChanged);
    connect(this, &QAbstractItemModel::rowsRemoved, this, &WorldsModel::countChanged);
    connect(this, &QAbstractItemModel::modelReset, this, &WorldsModel::countChanged);
}

void WorldsModel::setWorlds(WorldList* list)
{
    if (m_list == list)
        return;
    m_list = list;
    setSourceModel(list);
    emit countChanged();
}

QVariant WorldsModel::data(const QModelIndex& index, int role) const
{
    if (role < NameRole || !m_list)
        return QIdentityProxyModel::data(index, role);
    auto src = mapToSource(index);
    if (!src.isValid() || src.row() >= static_cast<int>(m_list->size()))
        return {};
    const World& w = m_list->allWorlds().at(src.row());
    switch (role) {
        case NameRole:
            return w.name();
        case FolderRole:
            return w.folderName();
        case ModeRole:
            switch (w.gameType().type) {
                case GameType::Survival:
                    return tr("Sobrevivência");
                case GameType::Creative:
                    return tr("Criativo");
                case GameType::Adventure:
                    return tr("Aventura");
                case GameType::Spectator:
                    return tr("Espectador");
                default:
                    return QString();
            }
        case LastPlayedRole:
            return w.lastPlayed().isValid() ? LibraryModel::relativeTime(w.lastPlayed().toMSecsSinceEpoch()) : QString();
        case LastPlayedSecsRole:
            return w.lastPlayed().isValid() ? w.lastPlayed().toSecsSinceEpoch() : 0;
        case SizeRole: {
            auto b = w.bytes();
            if (b <= 0)
                return QString();
            if (b < 1024 * 1024)
                return QString("%1 KB").arg(b / 1024);
            if (b < 1024LL * 1024 * 1024)
                return QString("%1 MB").arg(b / (1024 * 1024));
            return QString("%1 GB").arg(double(b) / (1024.0 * 1024 * 1024), 0, 'f', 1).replace('.', ',');
        }
        case IconRole: {
            if (!w.isOnFS())
                return QString();
            QFileInfo icon(FS::PathCombine(w.container().absoluteFilePath(), "icon.png"));
            return icon.exists() ? QUrl::fromLocalFile(icon.absoluteFilePath()).toString() : QString();
        }
        default:
            return {};
    }
}

QHash<int, QByteArray> WorldsModel::roleNames() const
{
    return { { NameRole, "name" },         { FolderRole, "folder" }, { ModeRole, "mode" }, { LastPlayedRole, "lastPlayed" },
             { LastPlayedSecsRole, "lastPlayedSecs" }, { SizeRole, "size" },     { IconRole, "icon" } };
}

// ---------------------------------------------------------------- prints

ScreenshotsModel::ScreenshotsModel(QObject* parent) : QAbstractListModel(parent)
{
    connect(&m_watcher, &QFileSystemWatcher::directoryChanged, this, [this] { reload(); });
}

void ScreenshotsModel::setFolder(const QString& dir)
{
    if (dir == m_dir)
        return;
    setWatching(false);
    m_dir = dir;
    reload();
}

void ScreenshotsModel::setWatching(bool on)
{
    if (on == m_watching)
        return;
    m_watching = on;
    if (!m_watcher.directories().isEmpty())
        m_watcher.removePaths(m_watcher.directories());
    if (on) {
        if (QDir(m_dir).exists())
            m_watcher.addPath(m_dir);
        reload();
    }
}

void ScreenshotsModel::reload()
{
    QStringList files;
    if (!m_dir.isEmpty()) {
        QDir d(m_dir);
        const auto list = d.entryInfoList({ "*.png", "*.jpg", "*.jpeg" }, QDir::Files, QDir::Time);
        for (const auto& fi : list)
            files << fi.absoluteFilePath();
    }
    if (files == m_files)
        return;
    beginResetModel();
    m_files = files;
    endResetModel();
    emit countChanged();
}

QVariant ScreenshotsModel::data(const QModelIndex& index, int role) const
{
    if (!index.isValid() || index.row() >= m_files.size())
        return {};
    const auto& path = m_files.at(index.row());
    switch (role) {
        case UrlRole:
            return QUrl::fromLocalFile(path).toString();
        case PathRole:
            return path;
        case NameRole:
            return QFileInfo(path).fileName();
        case DateRole:
            return QFileInfo(path).lastModified().toString("dd/MM/yyyy HH:mm");
        default:
            return {};
    }
}

QVariantMap ScreenshotsModel::get(int row) const
{
    QVariantMap out;
    if (row < 0 || row >= m_files.size())
        return out;
    auto idx = index(row, 0);
    const auto names = roleNames();
    for (auto it = names.begin(); it != names.end(); ++it)
        out.insert(QString::fromUtf8(it.value()), data(idx, it.key()));
    return out;
}

QHash<int, QByteArray> ScreenshotsModel::roleNames() const
{
    return { { UrlRole, "url" }, { PathRole, "path" }, { NameRole, "name" }, { DateRole, "date" } };
}

// ---------------------------------------------------------------- instância

InstanceData::InstanceData(QObject* parent)
    : QObject(parent)
    , m_mods(new ResourceListModel("mods", this))
    , m_shaders(new ResourceListModel("shaders", this))
    , m_packs(new ResourceListModel("resourcepacks", this))
    , m_worlds(new WorldsModel(this))
    , m_shots(new ScreenshotsModel(this))
    , m_dataPacks(new ResourceListModel("datapacks", this))
    , m_servers(new QmlServersModel(this))
{
    connect(m_servers, &QmlServersModel::message, this, &InstanceData::message);
    connect(APPLICATION->javalist(), &QAbstractItemModel::modelReset, this, [this] {
        if (m_javasLoading)
            readJavas();
    });
    auto* store = ModUpdateStore::instance();
    connect(store, &ModUpdateStore::changed, this, [this](const QString& id) {
        if (id == m_id)
            syncUpdates();
    });
    connect(store, &ModUpdateStore::message, this, [this](const QString& id, const QString& text) {
        if (id == m_id)
            emit message(text);
    });
    // a lista de mods recarrega (arquivo trocado/apagado): a etiqueta "atualização" acompanha
    connect(m_mods, &QAbstractItemModel::modelReset, this, [this] { syncUpdates(); });
}

void InstanceData::readJavas()
{
    m_javasLoading = false;
    m_javas.clear();
    auto list = APPLICATION->javalist();
    for (int i = 0; i < list->count(); i++) {
        auto j = std::dynamic_pointer_cast<JavaInstall>(list->at(i));
        if (!j)
            continue;
        m_javas.append(QVariantMap{ { "name", "Java " + j->id.toString() }, { "path", j->path }, { "arch", j->arch } });
    }
    emit javasChanged();
}

InstanceData::~InstanceData()
{
    watch(false);
}

MinecraftInstance* InstanceData::mc() const
{
    return dynamic_cast<MinecraftInstance*>(m_inst.data());
}

bool InstanceData::valid() const
{
    return !m_inst.isNull();
}

void InstanceData::setInstanceId(const QString& id)
{
    if (id == m_id)
        return;
    watch(false);
    m_id = id;
    m_inst = APPLICATION->instances()->getInstanceById(id);
    attach();
    if (m_active)
        watch(true);
    emit instanceChanged();
}

void InstanceData::attach()
{
    auto m = mc();
    m_mods->setResources(m ? m->loaderModList() : nullptr);
    m_shaders->setResources(m ? m->shaderPackList() : nullptr);
    m_packs->setResources(m ? m->resourcePackList() : nullptr);
    m_worlds->setWorlds(m ? m->worldList() : nullptr);
    m_servers->setInstance(m_inst);
    m_dpTarget = -1;
    readDataPackTargets();
    m_shots->setFolder(m_inst ? FS::PathCombine(m_inst->gameRoot(), "screenshots") : QString());
    refreshGameState();
    syncUpdates();
    // versão/loader podem chegar depois (perfil resolvido em segundo plano)
    if (m) {
        auto* prof = m->getPackProfile();
        disconnect(prof, nullptr, this, nullptr);
        connect(prof, &QAbstractItemModel::modelReset, this, &InstanceData::profileChanged);
    }
    emit profileChanged();
}

void InstanceData::syncUpdates()
{
    m_mods->setUpdates(m_id.isEmpty() ? QHash<QString, QString>() : ModUpdateStore::instance()->fileToVersion(m_id));
    emit updatesChanged();
}

int InstanceData::updateCount() const
{
    return m_id.isEmpty() ? 0 : static_cast<int>(ModUpdateStore::instance()->entries(m_id).size());
}

int InstanceData::unknownCount() const
{
    return m_id.isEmpty() ? 0 : ModUpdateStore::instance()->unknownCount(m_id);
}

QString InstanceData::updatesCheckedText() const
{
    if (m_id.isEmpty())
        return {};
    auto at = ModUpdateStore::instance()->checkedAt(m_id);
    if (at <= 0)
        return {};
    auto secs = QDateTime::currentSecsSinceEpoch() - at;
    if (secs < 90)
        return tr("verificado agora");
    if (secs < 3600)
        return tr("verificado há %1 min").arg(secs / 60);
    if (secs < 86400)
        return tr("verificado há %1 h").arg(secs / 3600);
    auto days = secs / 86400;
    return days == 1 ? tr("verificado ontem") : tr("verificado há %1 dias").arg(days);
}

QObject* InstanceData::updateWatcher() const
{
    return m_id.isEmpty() ? nullptr : ModUpdateStore::instance()->checking(m_id);
}

QObject* InstanceData::applyWatcher() const
{
    return m_id.isEmpty() ? nullptr : ModUpdateStore::instance()->applying(m_id);
}

QString InstanceData::mcVersion() const
{
    auto m = mc();
    return m ? m->getPackProfile()->getComponentVersion("net.minecraft") : QString();
}

QString InstanceData::loaderName() const
{
    auto m = mc();
    if (!m)
        return {};
    auto list = m->getPackProfile()->getModLoadersList();
    return list.isEmpty() ? QString() : QmlDiscover::loaderLabel(ModPlatform::getModLoaderAsString(list.first()));
}

bool InstanceData::hasModLoader() const
{
    auto m = mc();
    return m && m->getPackProfile()->getModLoaders().has_value();
}

QString InstanceData::loaderFilter() const
{
    auto m = mc();
    if (!m)
        return {};
    auto l = m->getPackProfile()->getSupportedModLoaders();
    QStringList out;
    if (l.has_value())
        for (auto t : ModPlatform::modLoaderTypesToList(*l))
            out << ModPlatform::getModLoaderAsString(t);
    return out.join(',');
}

void InstanceData::updateAll()
{
    if (!m_id.isEmpty() && ModUpdateStore::instance()->apply(m_id, {}))
        emit updatesChanged();
}

void InstanceData::updateMod(int row)
{
    auto fn = m_mods->data(m_mods->index(row, 0), ResourceListModel::FileNameRole).toString();
    if (!m_id.isEmpty() && !fn.isEmpty() && ModUpdateStore::instance()->apply(m_id, { fn }))
        emit updatesChanged();
}

void InstanceData::setActive(bool on)
{
    if (on == m_active)
        return;
    m_active = on;
    watch(on);
    emit activeChanged();
}

void InstanceData::watch(bool on)
{
    // igual às páginas antigas: só vigia as pastas enquanto a página está aberta
    if (on == m_watching)
        return;
    auto m = mc();
    if (!m) {
        m_watching = false;
        return;
    }
    m_watching = on;
    for (auto* model : { static_cast<ResourceFolderModel*>(m->loaderModList()), static_cast<ResourceFolderModel*>(m->shaderPackList()),
                         static_cast<ResourceFolderModel*>(m->resourcePackList()) }) {
        if (on)
            model->startWatching();
        else
            model->stopWatching();
    }
    if (on) {
        m->worldList()->startWatching();
        refreshGameState();
        readDataPackTargets();
    } else {
        m->worldList()->stopWatching();
    }
    if (m_dpModel) {
        if (on)
            m_dpModel->startWatching();
        else
            m_dpModel->stopWatching();
    }
    m_servers->setActive(on);
    m_shots->setWatching(on);
}

void InstanceData::refreshGameState()
{
    QString shader;
    bool on = false;
    QSet<QString> packs;
    if (m_inst) {
        // shader ativo no jogo (Iris no Fabric/NeoForge, Oculus no Forge)
        for (const auto* name : { "iris.properties", "oculus.properties" }) {
            QFile f(FS::PathCombine(m_inst->gameRoot(), "config", name));
            if (!f.open(QIODevice::ReadOnly))
                continue;
            while (!f.atEnd()) {
                auto line = QString::fromUtf8(f.readLine()).trimmed();
                if (line.startsWith("shaderPack="))
                    shader = line.mid(11).replace("\\:", ":").replace("\\ ", " ");
                else if (line.startsWith("enableShaders="))
                    on = line.mid(14) == "true";
            }
            break;
        }
        // resource packs ligados dentro do jogo (options.txt: resourcePacks:["vanilla","file/x.zip"])
        QFile opts(FS::PathCombine(m_inst->gameRoot(), "options.txt"));
        if (opts.open(QIODevice::ReadOnly)) {
            while (!opts.atEnd()) {
                auto line = QString::fromUtf8(opts.readLine()).trimmed();
                if (!line.startsWith("resourcePacks:"))
                    continue;
                static const QRegularExpression item("\"file/((?:[^\"\\\\]|\\\\.)*)\"");
                auto it = item.globalMatch(line);
                while (it.hasNext())
                    packs.insert(it.next().captured(1).replace("\\\"", "\""));
            }
        }
    }
    m_packs->setActiveInGame(packs);
    m_shaders->setActiveInGame(on && !shader.isEmpty() ? QSet<QString>{ shader } : QSet<QString>{});
    if (shader != m_activeShader || on != m_shadersOn) {
        m_activeShader = shader;
        m_shadersOn = on;
        emit gameStateChanged();
    }
}

int InstanceData::totalRamMiB() const
{
    return static_cast<int>(HardwareInfo::totalRamMiB());
}

void InstanceData::openFolder(const QString& kind)
{
    if (!m_inst)
        return;
    QString path = m_inst->gameRoot();
    auto m = mc();
    if (kind == "root")
        path = m_inst->instanceRoot();
    else if (m && kind == "mods")
        path = m->loaderModList()->dir().absolutePath();
    else if (m && kind == "shaders")
        path = m->shaderPackList()->dir().absolutePath();
    else if (m && kind == "resourcepacks")
        path = m->resourcePackList()->dir().absolutePath();
    else if (m && kind == "saves")
        path = m->worldList()->dir().absolutePath();
    else if (kind == "screenshots")
        path = FS::PathCombine(m_inst->gameRoot(), "screenshots");
    else if (kind == "datapacks") {
        if (m_dpTarget < 0)
            return;
        path = m_dpTargets.value(m_dpTarget).toMap().value("dir").toString();
    }
    FS::ensureFolderPathExists(path);
    DesktopServices::openPath(path, true);
}

void InstanceData::openFile(const QString& path)
{
    DesktopServices::openPath(path);
}

void InstanceData::openOldPage(const QString& page)
{
    if (m_inst)
        APPLICATION->showInstanceWindow(m_inst, page);
}

void InstanceData::checkModUpdates()
{
    // [descobrir] checagem sem diálogos: tarefas do motor rodando por baixo, progresso na própria página
    auto m = mc();
    if (!m)
        return;
    if (!m->getPackProfile()->getModLoaders().has_value()) {
        emit message(tr("Esta instância não tem loader de mods."));
        return;
    }
    if (APPLICATION->settings()->get("ModMetadataDisabled").toBool()) {
        emit message(tr("Atualizar mods não funciona com os metadados desligados nas configurações."));
        return;
    }
    if (m->loaderModList()->allResources().isEmpty()) {
        emit message(tr("Nenhum mod instalado."));
        return;
    }
    ModUpdateStore::instance()->check(m_id);
    emit updatesChanged();
}

void InstanceData::openUpdateDialog()
{
    // mesmo fluxo do botão "Check for updates" da página de mods antiga (diálogos do motor)
    auto m = mc();
    if (!m)
        return;
    auto profile = m->getPackProfile();
    if (!profile->getModLoaders().has_value()) {
        emit message(tr("Esta instância não tem loader de mods."));
        return;
    }
    if (APPLICATION->settings()->get("ModMetadataDisabled").toBool()) {
        emit message(tr("Atualizar mods não funciona com os metadados desligados nas configurações."));
        return;
    }
    if (m->isRunning()) {
        auto response = CustomMessageBox::selectable(nullptr, tr("Jogo aberto"),
                                                     tr("Atualizar mods com o jogo aberto pode duplicar mods ou travar o jogo.\n"
                                                        "Quer continuar mesmo assim?"),
                                                     QMessageBox::Warning, QMessageBox::Yes | QMessageBox::No, QMessageBox::No)
                            ->exec();
        if (response != QMessageBox::Yes)
            return;
    }
    auto model = m->loaderModList();
    auto modsList = model->allResources();
    if (modsList.isEmpty()) {
        emit message(tr("Nenhum mod instalado."));
        return;
    }
    ResourceUpdateDialog updateDialog(nullptr, m, model, modsList, false, profile->getModLoadersList());
    updateDialog.checkCandidates();
    if (updateDialog.aborted()) {
        emit message(tr("Procura de atualizações cancelada."));
        return;
    }
    if (updateDialog.noUpdates()) {
        emit message(tr("Todos os mods estão atualizados."));
        return;
    }
    if (updateDialog.exec() == 0)
        return;
    auto* tasks = new ConcurrentTask(tr("Atualizar mods"), APPLICATION->settings()->get("NumberOfConcurrentDownloads").toInt());
    connect(tasks, &Task::failed, this, [this, tasks](const QString& reason) {
        emit message(tr("Falhou: %1").arg(reason));
        tasks->deleteLater();
    });
    connect(tasks, &Task::aborted, this, [this, tasks] {
        emit message(tr("Atualização cancelada."));
        tasks->deleteLater();
    });
    connect(tasks, &Task::succeeded, this, [this, tasks] {
        auto warnings = tasks->warnings();
        emit message(warnings.isEmpty() ? tr("Mods atualizados.") : warnings.join("  "));
        tasks->deleteLater();
    });
    for (const auto& task : updateDialog.getTasks())
        tasks->addTask(task);
    ProgressDialog loadDialog(nullptr);
    loadDialog.setSkipButton(true, tr("Cancelar"));
    loadDialog.execWithTask(tasks);
    model->update();
}

QString InstanceData::copyWorld(int row)
{
    auto m = mc();
    if (!m || row < 0 || row >= m_worlds->rowCount())
        return {};
    auto list = m->worldList();
    auto src = m_worlds->mapToSource(m_worlds->index(row, 0));
    if (src.row() >= static_cast<int>(list->size()))
        return {};
    World& w = (*list)[src.row()];
    if (m->isRunning()) {
        auto response = CustomMessageBox::selectable(nullptr, tr("Jogo aberto"),
                                                     tr("Copiar um mundo com o jogo aberto pode gerar uma cópia incompleta.\n"
                                                        "Quer continuar mesmo assim?"),
                                                     QMessageBox::Warning, QMessageBox::Yes | QMessageBox::No, QMessageBox::No)
                            ->exec();
        if (response != QMessageBox::Yes)
            return {};
    }
    const QString name = tr("%1 (cópia %2)").arg(w.name(), QDateTime::currentDateTime().toString("dd-MM-yyyy HH.mm"));
    // World::install copia a pasta inteira (nome de pasta novo e livre) e troca o nome dentro do level.dat
    if (!w.install(list->dir().absolutePath(), name))
        return {};
    list->update();
    return name;
}

QVariantMap InstanceData::settings() const
{
    QVariantMap out;
    if (!m_inst)
        return out;
    auto s = m_inst->settings();
    auto g = APPLICATION->settings();
    out["memOverride"] = s->get("OverrideMemory").toBool();
    out["minMem"] = s->get("MinMemAlloc").toInt();
    out["maxMem"] = s->get("MaxMemAlloc").toInt();
    out["defMinMem"] = g->get("MinMemAlloc").toInt();
    out["defMaxMem"] = g->get("MaxMemAlloc").toInt();
    out["javaOverride"] = s->get("OverrideJavaLocation").toBool();
    out["javaPath"] = s->get("JavaPath").toString();
    out["defJavaPath"] = g->get("JavaPath").toString();
    out["argsOverride"] = s->get("OverrideJavaArgs").toBool();
    out["jvmArgs"] = s->get("JvmArgs").toString();
    out["defJvmArgs"] = g->get("JvmArgs").toString();
    out["winOverride"] = s->get("OverrideWindow").toBool();
    out["maximized"] = s->get("LaunchMaximized").toBool();
    out["winWidth"] = s->get("MinecraftWinWidth").toInt();
    out["winHeight"] = s->get("MinecraftWinHeight").toInt();
    out["defMaximized"] = g->get("LaunchMaximized").toBool();
    out["defWinWidth"] = g->get("MinecraftWinWidth").toInt();
    out["defWinHeight"] = g->get("MinecraftWinHeight").toInt();
    return out;
}

bool InstanceData::saveSettings(const QVariantMap& v)
{
    // mesma lógica do JavaSettingsWidget/MinecraftSettingsWidget: liga o "override" e grava, ou volta pro padrão
    if (!m_inst)
        return false;
    auto s = m_inst->settings();

    const bool mem = v.value("memOverride").toBool();
    s->set("OverrideMemory", mem);
    if (mem) {
        int lo = v.value("minMem").toInt();
        int hi = v.value("maxMem").toInt();
        if (lo > hi)
            std::swap(lo, hi);
        s->set("MinMemAlloc", lo);
        s->set("MaxMemAlloc", hi);
    } else {
        s->reset("MinMemAlloc");
        s->reset("MaxMemAlloc");
    }

    const bool java = v.value("javaOverride").toBool();
    const QString oldPath = s->get("JavaPath").toString();
    s->set("OverrideJavaLocation", java);
    if (java) {
        const QString path = v.value("javaPath").toString().trimmed();
        if (path != oldPath)
            s->set("AutomaticJava", false);  // escolheu na mão: o Prism não troca sozinho
        s->set("JavaPath", path);
    } else {
        s->reset("JavaPath");
    }

    const bool args = v.value("argsOverride").toBool();
    s->set("OverrideJavaArgs", args);
    if (args)
        s->set("JvmArgs", v.value("jvmArgs").toString().replace("\n", " ").trimmed());
    else
        s->reset("JvmArgs");

    const bool win = v.value("winOverride").toBool();
    s->set("OverrideWindow", win);
    if (win) {
        s->set("LaunchMaximized", v.value("maximized").toBool());
        s->set("MinecraftWinWidth", qBound(1, v.value("winWidth").toInt(), 65535));
        s->set("MinecraftWinHeight", qBound(1, v.value("winHeight").toInt(), 65535));
    } else {
        s->reset("LaunchMaximized");
        s->reset("MinecraftWinWidth");
        s->reset("MinecraftWinHeight");
    }
    return true;
}

void InstanceData::loadJavas()
{
    if (m_javasLoading)
        return;
    auto list = APPLICATION->javalist();
    if (list->isLoaded())
        readJavas();  // mostra o que já tinha enquanto procura de novo
    m_javasLoading = true;
    emit javasChanged();
    list->getLoadTask();  // procura os Java instalados (o resultado chega pelo modelReset)
}

QString InstanceData::browseJava()
{
    auto path = QFileDialog::getOpenFileName(nullptr, tr("Escolher o Java"));
    if (path.isEmpty())
        return {};
    path = FS::NormalizePath(path);
    QFileInfo fi(path);
    if (!fi.exists() || !fi.isExecutable())
        return {};
    return path;
}

// ---------------------------------------------------------------- data packs e servidores

QObject* InstanceData::servers() const
{
    return m_servers;
}

void InstanceData::readDataPackTargets()
{
    // mesmos destinos da tela de baixar: pasta global (se ligada) + cada mundo/datapacks
    QVariantList out;
    auto* m = mc();
    if (m) {
        if (m->settings()->get("GlobalDataPacksEnabled").toBool())
            out << QVariantMap{ { "label", tr("Pasta global de data packs") }, { "dir", m->dataPacksDir() } };
        auto* wl = m->worldList();
        if (!wl->isValid())
            wl->update();
        // mundo jogado por último primeiro
        auto worlds = wl->allWorlds();
        std::sort(worlds.begin(), worlds.end(), [](const World& a, const World& b) { return a.lastPlayed() > b.lastPlayed(); });
        for (const auto& w : worlds) {
            if (!w.container().isDir())
                continue;
            out << QVariantMap{ { "label", w.name() }, { "dir", FS::PathCombine(w.container().absoluteFilePath(), "datapacks") } };
        }
    }
    QString curDir = m_dpTarget >= 0 ? m_dpTargets.value(m_dpTarget).toMap().value("dir").toString() : QString();
    m_dpTargets = out;
    int keep = -1;
    for (int i = 0; i < out.size(); i++)
        if (out[i].toMap().value("dir").toString() == curDir)
            keep = i;
    if (keep < 0 && !out.isEmpty())
        keep = 0;
    m_dpTarget = -2;  // força recarregar
    setDataPackTarget(keep);
}

void InstanceData::setDataPackTarget(int i)
{
    if (i == m_dpTarget)
        return;
    m_dpTarget = i;
    auto* m = mc();
    QString dir = (m && i >= 0) ? m_dpTargets.value(i).toMap().value("dir").toString() : QString();
    QString curDir = m_dpModel ? m_dpModel->dir().absolutePath() : QString();
    if (dir.isEmpty()) {
        m_dataPacks->setResources(nullptr);
        m_dpModel.reset();
    } else if (!m_dpModel || QDir(dir).absolutePath() != curDir) {
        bool indexed = !APPLICATION->settings()->get("ModMetadataDisabled").toBool();
        m_dataPacks->setResources(nullptr);
        m_dpModel.reset(new DataPackFolderModel(dir, m, indexed, false));
        m_dataPacks->setResources(m_dpModel.get());
        if (m_watching)
            m_dpModel->startWatching();
        else
            m_dpModel->update();
    }
    emit dataPackTargetsChanged();
}

// ---------------------------------------------------------------- mundos: renomear e apagar

QString InstanceData::renameWorld(int row, const QString& name)
{
    auto m = mc();
    if (!m || row < 0 || row >= m_worlds->rowCount())
        return tr("Mundo não encontrado.");
    if (m->isRunning())
        return tr("Feche o jogo antes de renomear o mundo.");
    if (name.trimmed().isEmpty())
        return tr("O nome não pode ficar vazio.");
    auto list = m->worldList();
    auto src = m_worlds->mapToSource(m_worlds->index(row, 0));
    if (src.row() >= static_cast<int>(list->size()))
        return tr("Mundo não encontrado.");
    World& w = (*list)[src.row()];
    // muda só o nome que aparece no jogo (level.dat), a pasta continua a mesma
    if (!w.rename(name.trimmed()))
        return tr("Não deu pra renomear (mundo compactado ou level.dat ilegível).");
    list->update();
    return {};
}

QString InstanceData::trashWorld(int row)
{
    auto m = mc();
    if (!m || row < 0 || row >= m_worlds->rowCount())
        return tr("Mundo não encontrado.");
    if (m->isRunning())
        return tr("Feche o jogo antes de apagar o mundo.");
    auto list = m->worldList();
    auto src = m_worlds->mapToSource(m_worlds->index(row, 0));
    if (src.row() >= static_cast<int>(list->size()))
        return tr("Mundo não encontrado.");
    World& w = (*list)[src.row()];
    // lixeira do sistema (dá pra recuperar); se não houver lixeira, recusa em vez de apagar de vez
    if (!FS::trash(w.container().absoluteFilePath()))
        return tr("Não deu pra mandar pra lixeira. Apague pela pasta dos mundos se quiser.");
    list->update();
    return {};
}
