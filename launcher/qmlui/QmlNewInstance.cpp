// SPDX-License-Identifier: GPL-3.0-only
#include "QmlNewInstance.h"

#include <QDir>
#include <algorithm>
#include <QFileDialog>
#include <QFileInfo>
#include <QImage>
#include <QImageReader>
#include <QSaveFile>
#include <QMimeDatabase>
#include <QUrl>

#include "Application.h"
#include "BaseInstance.h"
#include "DesktopServices.h"
#include "FileSystem.h"
#include "InstanceCopyPrefs.h"
#include "InstanceCopyTask.h"
#include "InstanceImportTask.h"
#include "InstanceList.h"
#include "MMCZip.h"
#include "QmlTasks.h"
#include "Version.h"
#include "archive/ExportToZipTask.h"
#include "icons/IconList.h"
#include "meta/Index.h"
#include "meta/Version.h"
#include "minecraft/MinecraftInstance.h"
#include "minecraft/VanillaInstanceCreationTask.h"
#include "settings/SettingsObject.h"
#include "ui/dialogs/ExportPackDialog.h"

// ================================================================ nova instância

NewInstanceData::NewInstanceData(QObject* parent) : QObject(parent)
{
    connect(APPLICATION->instances(), &InstanceList::groupsChanged, this, &NewInstanceData::groupsChanged);
}

QStringList NewInstanceData::groups() const
{
    auto g = APPLICATION->instances()->getGroups();
    g.removeAll(QString());
    g.sort(Qt::CaseInsensitive);
    return g;
}

QString NewInstanceData::lastGroup() const
{
    return APPLICATION->settings()->get("LastUsedGroupForNewInstance").toString();
}

void NewInstanceData::loadMc(bool force)
{
    if (!m_mcList)
        m_mcList = APPLICATION->metadataIndex()->get("net.minecraft");
    if (!m_mcList)
        return;
    if (m_mcList->isLoaded() && !force) {
        refilter();
        return;
    }
    auto task = m_mcList->getLoadTask(force);
    if (!task)
        return;
    m_mcLoading = true;
    m_mcError.clear();
    emit mcChanged();
    connect(task.get(), &Task::finished, this, [this, task] {
        m_mcLoading = false;
        if (!task->wasSuccessful() && !m_mcList->isLoaded())
            m_mcError = tr("Não deu pra baixar a lista de versões: %1").arg(task->failReason());
        refilter();
    });
    if (!task->isRunning())
        task->start();
}

void NewInstanceData::refilter()
{
    m_mcAll.clear();
    m_mcFiltered.clear();
    m_latestRelease.clear();
    if (m_mcList && m_mcList->isLoaded()) {
        auto all = m_mcList->versions();
        std::stable_sort(all.begin(), all.end(), [](const Meta::Version::Ptr& a, const Meta::Version::Ptr& b) { return a->rawTime() > b->rawTime(); });
        for (const auto& v : all) {
            auto type = v->type();
            if (m_latestRelease.isEmpty() && type == "release")
                m_latestRelease = v->version();
            bool show = type == "release" || (m_snapshots && (type == "snapshot" || type == "experiment")) ||
                        (m_old && (type == "old_alpha" || type == "old_beta"));
            if (!show)
                continue;
            if (!m_search.isEmpty() && !v->version().contains(m_search, Qt::CaseInsensitive))
                continue;
            QString label = type == "release" ? tr("versão") : type == "snapshot" ? tr("snapshot") : type == "experiment" ? tr("experimento")
                                                                                                                        : tr("antiga");
            m_mcFiltered << QVariantMap{ { "id", v->version() },
                                         { "type", type },
                                         { "label", label },
                                         { "date", v->time().toLocalTime().toString("dd/MM/yyyy") },
                                         { "recommended", v->isRecommended() } };
        }
        if (m_mc.isEmpty() && !m_latestRelease.isEmpty())
            setMcVersion(m_latestRelease);
    }
    emit mcChanged();
}

void NewInstanceData::setShowSnapshots(bool b)
{
    if (b == m_snapshots)
        return;
    m_snapshots = b;
    refilter();
}

void NewInstanceData::setShowOld(bool b)
{
    if (b == m_old)
        return;
    m_old = b;
    refilter();
}

void NewInstanceData::setSearch(const QString& s)
{
    if (s == m_search)
        return;
    m_search = s;
    refilter();
}

void NewInstanceData::setMcVersion(const QString& v)
{
    if (v == m_mc)
        return;
    m_mc = v;
    emit selectionChanged();
    readLoader();
}

void NewInstanceData::setLoader(const QString& uid)
{
    if (uid == m_loader)
        return;
    m_loader = uid;
    m_loaderVersion.clear();
    m_loaderList.reset();
    emit selectionChanged();
    loadLoader();
}

void NewInstanceData::setLoaderVersion(const QString& v)
{
    if (v == m_loaderVersion)
        return;
    m_loaderVersion = v;
    emit selectionChanged();
}

void NewInstanceData::loadLoader(bool force)
{
    m_loaderVersions.clear();
    m_loaderError.clear();
    if (m_loader.isEmpty()) {
        m_loaderLoading = false;
        emit loaderChanged();
        return;
    }
    if (!m_loaderList)
        m_loaderList = APPLICATION->metadataIndex()->get(m_loader);
    if (!m_loaderList)
        return;
    if (m_loaderList->isLoaded() && !force) {
        readLoader();
        return;
    }
    auto task = m_loaderList->getLoadTask(force);
    if (!task)
        return;
    m_loaderLoading = true;
    emit loaderChanged();
    auto list = m_loaderList;
    connect(task.get(), &Task::finished, this, [this, task, list] {
        if (list != m_loaderList)
            return;  // trocou de loader no meio
        m_loaderLoading = false;
        if (!task->wasSuccessful() && !list->isLoaded())
            m_loaderError = tr("Não deu pra baixar as versões: %1").arg(task->failReason());
        readLoader();
    });
    if (!task->isRunning())
        task->start();
}

void NewInstanceData::readLoader()
{
    m_loaderVersions.clear();
    if (m_loader.isEmpty() || !m_loaderList || !m_loaderList->isLoaded() || m_mc.isEmpty()) {
        if (!m_loaderLoading)
            m_loaderVersion.clear();
        emit loaderChanged();
        emit selectionChanged();
        return;
    }
    // Fabric e Quilt não dependem da versão (funcionam do 1.14 em diante); Forge/NeoForge têm uma lista por versão
    bool anyMc = m_loader == "net.fabricmc.fabric-loader" || m_loader == "org.quiltmc.quilt-loader";
    bool supported = !anyMc || Version(m_mc) >= Version("1.14");
    QString recommended, first;
    if (supported) {
        auto all = m_loaderList->versions();
        std::stable_sort(all.begin(), all.end(), [](const Meta::Version::Ptr& a, const Meta::Version::Ptr& b) { return a->rawTime() > b->rawTime(); });
        for (const auto& v : all) {
            if (!anyMc) {
                bool match = false;
                for (const auto& req : v->requiredSet())
                    if (req.uid == "net.minecraft" && req.equalsVersion == m_mc)
                        match = true;
                if (!match)
                    continue;
            }
            if (first.isEmpty())
                first = v->version();
            if (recommended.isEmpty() && v->isRecommended())
                recommended = v->version();
            m_loaderVersions << QVariantMap{ { "id", v->version() },
                                             { "recommended", v->isRecommended() },
                                             { "type", v->type() },
                                             { "date", v->time().toLocalTime().toString("dd/MM/yyyy") } };
        }
    }
    if (m_loaderVersions.isEmpty())
        m_loaderError = supported ? tr("Esse loader não tem versão pro Minecraft %1.").arg(m_mc)
                                  : tr("Fabric e Quilt só existem do Minecraft 1.14 em diante.");
    else
        m_loaderError.clear();
    // mantém a escolha se ainda existir; senão a recomendada (ou a mais nova)
    bool keep = false;
    for (const auto& v : m_loaderVersions)
        if (v.toMap().value("id").toString() == m_loaderVersion)
            keep = true;
    if (!keep)
        m_loaderVersion = recommended.isEmpty() ? first : recommended;
    emit loaderChanged();
    emit selectionChanged();
}

QString NewInstanceData::suggestedName() const
{
    if (m_mc.isEmpty())
        return {};
    static const QHash<QString, QString> names = { { "net.fabricmc.fabric-loader", "Fabric" },
                                                   { "org.quiltmc.quilt-loader", "Quilt" },
                                                   { "net.minecraftforge", "Forge" },
                                                   { "net.neoforged", "NeoForge" } };
    return m_loader.isEmpty() ? m_mc : names.value(m_loader, "Modded") + " " + m_mc;
}

QString NewInstanceData::create(const QString& name, const QString& group, const QString& iconKey)
{
    auto tasks = QmlTasks::instance();
    if (!tasks || tasks->running())
        return tr("Espere a tarefa atual terminar.");
    if (!m_mcList || !m_mcList->isLoaded() || m_mc.isEmpty())
        return tr("Escolha a versão do Minecraft.");
    auto mcv = m_mcList->getVersion(m_mc);
    if (!mcv)
        return tr("Versão %1 não encontrada.").arg(m_mc);
    InstanceTask* raw = nullptr;
    if (m_loader.isEmpty()) {
        raw = new VanillaCreationTask(mcv);
    } else {
        if (!m_loaderList || m_loaderVersion.isEmpty())
            return tr("Escolha a versão do loader.");
        auto lv = m_loaderList->getVersion(m_loaderVersion);
        if (!lv)
            return tr("Versão do loader não encontrada.");
        raw = new VanillaCreationTask(mcv, m_loader, lv);
    }
    auto finalName = name.trimmed().isEmpty() ? suggestedName() : name.trimmed();
    raw->setName(finalName);
    raw->setGroup(group.trimmed());
    raw->setIcon(iconKey.isEmpty() ? "default" : iconKey);
    APPLICATION->settings()->set("LastUsedGroupForNewInstance", group.trimmed());
    Task::Ptr task(APPLICATION->instances()->wrapInstanceTask(raw));
    tasks->run(task, tr("Criando \"%1\"").arg(finalName), [this, finalName](bool ok) {
        if (ok)
            emit created(finalName);
    }, tr("Pronto! A instância nova já está na biblioteca."));
    return {};
}

QString NewInstanceData::browsePack()
{
    auto path = QFileDialog::getOpenFileName(nullptr, tr("Escolher modpack"), QDir::homePath(),
                                             tr("Modpacks (*.zip *.mrpack);;Todos os arquivos (*)"));
    return path;
}

QString NewInstanceData::packName(const QString& source) const
{
    auto s = source.trimmed();
    if (s.isEmpty())
        return {};
    auto url = QUrl::fromUserInput(s);
    QFileInfo fi(url.isLocalFile() ? url.toLocalFile() : url.fileName());
    auto base = fi.completeBaseName();
    if (base == "file" || base.isEmpty())  // links do CurseForge terminam em /file
        base = QFileInfo(url.path().section('/', -3, -3)).fileName();
    return base;
}

QString NewInstanceData::importPack(const QString& source, const QString& name, const QString& group, const QString& iconKey)
{
    auto tasks = QmlTasks::instance();
    if (!tasks || tasks->running())
        return tr("Espere a tarefa atual terminar.");
    auto input = source.trimmed();
    if (input.isEmpty())
        return tr("Escolha um arquivo ou cole um link.");
    // mesmo tratamento do ImportPage do Prism
    auto url = QUrl::fromUserInput(input);
    if (url.isLocalFile()) {
        QFileInfo fi(url.toLocalFile());
        bool isZip = QMimeDatabase().mimeTypeForUrl(url).suffixes().contains("zip");
        if (!fi.exists())
            return tr("Arquivo não encontrado.");
        if (!isZip && fi.suffix() != "mrpack")
            return tr("Use um .zip ou .mrpack.");
    } else if (url.scheme() == "curseforge") {
        return tr("Links curseforge:// ainda não; use o link https do arquivo.");
    } else if (url.scheme() != "http" && url.scheme() != "https") {
        return tr("Link inválido.");
    } else if (input.endsWith("?client=y")) {
        input.chop(9);
        input.append("/file");
        url = QUrl::fromUserInput(input);
    }
    auto raw = new InstanceImportTask(url, false, nullptr, {});
    auto suggested = packName(input);
    InstanceName n(suggested, QString());
    if (!name.trimmed().isEmpty())
        n.setName(name.trimmed());
    raw->setName(n);
    raw->setGroup(group.trimmed());
    raw->setIcon(iconKey.isEmpty() ? "default" : iconKey);
    APPLICATION->settings()->set("LastUsedGroupForNewInstance", group.trimmed());
    auto shown = n.name().isEmpty() ? suggested : n.name();
    Task::Ptr task(APPLICATION->instances()->wrapInstanceTask(raw));
    tasks->run(task, tr("Importando \"%1\"").arg(shown), [this, shown](bool ok) {
        if (ok)
            emit created(shown);
    }, tr("Modpack importado."));
    return {};
}

// ================================================================ ações da instância

QmlActions::QmlActions(QObject* parent) : QObject(parent)
{
    connect(APPLICATION->instances(), &InstanceList::groupsChanged, this, &QmlActions::groupsChanged);
    connect(APPLICATION->instances(), &QAbstractItemModel::dataChanged, this, &QmlActions::groupsChanged);
    auto icons = APPLICATION->icons();
    connect(icons, &QAbstractItemModel::rowsInserted, this, &QmlActions::iconsChanged);
    connect(icons, &QAbstractItemModel::rowsRemoved, this, &QmlActions::iconsChanged);
    connect(icons, &QAbstractItemModel::modelReset, this, &QmlActions::iconsChanged);
}

QStringList QmlActions::groups() const
{
    auto g = APPLICATION->instances()->getGroups();
    g.removeAll(QString());
    g.sort(Qt::CaseInsensitive);
    return g;
}

QVariantList QmlActions::icons() const
{
    QVariantList out;
    auto icons = APPLICATION->icons();
    for (int i = 0; i < icons->rowCount(); i++) {
        auto idx = icons->index(i);
        out << QVariantMap{ { "key", icons->data(idx, Qt::UserRole) }, { "name", icons->data(idx, Qt::DisplayRole) } };
    }
    return out;
}

bool QmlActions::canUndoDelete() const
{
    return APPLICATION->instances()->trashedSomething();
}

QVariantMap QmlActions::info(const QString& id) const
{
    auto inst = APPLICATION->instances()->getInstanceById(id);
    if (!inst)
        return {};
    return { { "name", inst->name() },
             { "group", APPLICATION->instances()->getInstanceGroup(id) },
             { "iconKey", inst->iconKey() },
             { "root", inst->instanceRoot() },
             { "running", inst->isRunning() },
             { "biome", QImageReader(coverPath(inst->instanceRoot())).text(QStringLiteral("OrbisBiome")) },
             { "customCover", hasCustomCover(id) } };
}

QString QmlActions::rename(const QString& id, const QString& rawName)
{
    auto name = rawName.simplified();
    name.truncate(128);
    if (name.isEmpty())
        return tr("O nome não pode ficar vazio.");
    auto list = APPLICATION->instances();
    auto idx = list->getInstanceIndexById(id);
    if (!idx.isValid())
        return tr("Instância não encontrada.");
    list->setData(idx, name, Qt::EditRole);
    return {};
}

void QmlActions::setIcon(const QString& id, const QString& key)
{
    if (auto inst = APPLICATION->instances()->getInstanceById(id))
        inst->setIconKey(key);
}

QString QmlActions::importIcon()
{
    auto path = QFileDialog::getOpenFileName(nullptr, tr("Escolher ícone"), QDir::homePath(),
                                             tr("Imagens (*.png *.jpg *.jpeg *.svg *.gif *.ico)"));
    if (path.isEmpty())
        return {};
    QFileInfo fi(path);
    auto name = fi.fileName();
    APPLICATION->icons()->installIcon(path, name);
    return fi.completeBaseName();
}

void QmlActions::setGroup(const QString& id, const QString& group)
{
    APPLICATION->instances()->setInstanceGroup(id, group.simplified());
}

QString QmlActions::copy(const QString& id, const QString& name, const QString& group, bool worlds, bool keepPlaytime)
{
    auto inst = APPLICATION->instances()->getInstanceById(id);
    auto tasks = QmlTasks::instance();
    if (!inst)
        return tr("Instância não encontrada.");
    if (!tasks || tasks->running())
        return tr("Espere a tarefa atual terminar.");
    InstanceCopyPrefs prefs;
    prefs.enableCopySaves(worlds);
    prefs.enableKeepPlaytime(keepPlaytime);
    // btrfs/xfs/apfs: cópia "reflink" (instantânea, não ocupa espaço até mudar algo)
    prefs.enableUseClone(FS::canCloneOnFS(inst->instanceRoot()));
    auto raw = new InstanceCopyTask(inst, prefs);
    auto finalName = name.trimmed().isEmpty() ? tr("%1 (cópia)").arg(inst->name()) : name.trimmed();
    raw->setName(finalName);
    raw->setGroup(group.simplified());
    raw->setIcon(inst->iconKey());
    Task::Ptr task(APPLICATION->instances()->wrapInstanceTask(raw));
    tasks->run(task, tr("Copiando \"%1\"").arg(inst->name()), {}, tr("Cópia criada: %1").arg(finalName));
    return {};
}

QString QmlActions::remove(const QString& id)
{
    auto list = APPLICATION->instances();
    auto inst = list->getInstanceById(id);
    if (!inst)
        return tr("Instância não encontrada.");
    if (inst->isRunning())
        return tr("Feche o jogo antes de apagar.");
    if (list->trashInstance(id)) {
        emit undoChanged();
        emit message(tr("Instância foi pra lixeira."));
    } else {
        list->deleteInstance(id);
        emit message(tr("Instância apagada."));
    }
    if (APPLICATION->settings()->get("SelectedInstance").toString() == id)
        APPLICATION->settings()->set("SelectedInstance", QString());
    return {};
}

void QmlActions::undoDelete()
{
    if (APPLICATION->instances()->undoTrashInstance())
        emit message(tr("Instância de volta."));
    emit undoChanged();
}

void QmlActions::openFolder(const QString& id)
{
    if (auto inst = APPLICATION->instances()->getInstanceById(id))
        DesktopServices::openPath(inst->instanceRoot(), true);
}

QString QmlActions::exportZip(const QString& id)
{
    auto inst = APPLICATION->instances()->getInstanceById(id);
    auto tasks = QmlTasks::instance();
    if (!inst)
        return tr("Instância não encontrada.");
    if (!tasks || tasks->running())
        return tr("Espere a tarefa atual terminar.");
    auto name = FS::RemoveInvalidFilenameChars(inst->name());
    auto output = QFileDialog::getSaveFileName(nullptr, tr("Exportar %1").arg(inst->name()), FS::PathCombine(QDir::homePath(), name + ".zip"),
                                               "Zip (*.zip)");
    if (output.isEmpty())
        return QStringLiteral("-");  // cancelou
    if (!output.endsWith(".zip", Qt::CaseInsensitive))
        output += ".zip";
    // mesmos filtros padrão do ExportInstanceDialog: sem logs, crash-reports, caches
    auto root = inst->instanceRoot();
    auto prefix = QDir(root).relativeFilePath(inst->gameRoot());
    QStringList skipPaths;
    for (auto p : { "logs", "crash-reports", ".cache", ".fabric", ".quilt" })
        skipPaths << QDir::cleanPath(FS::PathCombine(prefix, p));
    skipPaths << ".prismfork";
    const QStringList skipNames = { ".DS_Store", "thumbs.db", "Thumbs.db" };
    QDir rootDir(root);
    QFileInfoList files;
    auto filter = [&rootDir, skipPaths, skipNames](const QFileInfo& fi) {
        if (skipNames.contains(fi.fileName()))
            return true;
        auto rel = QDir::cleanPath(rootDir.relativeFilePath(fi.absoluteFilePath()));
        for (const auto& p : skipPaths)
            if (rel == p || rel.startsWith(p + "/"))
                return true;
        return false;
    };
    if (!MMCZip::collectFileListRecursively(root, nullptr, &files, filter))
        return tr("Não deu pra ler os arquivos da instância.");
    auto task = makeShared<MMCZip::ExportToZipTask>(output, root, files, "", true);
    tasks->run(task, tr("Exportando \"%1\"").arg(inst->name()), {}, tr("Salvo em %1").arg(output));
    return {};
}

void QmlActions::exportPack(const QString& id, const QString& kind)
{
    auto inst = dynamic_cast<MinecraftInstance*>(APPLICATION->instances()->getInstanceById(id));
    if (!inst)
        return;
    // pacote Modrinth/CurseForge tem muitas escolhas (versão, arquivos opcionais): usa o diálogo do Prism
    ExportPackDialog dlg(inst, nullptr, kind == "curseforge" ? ModPlatform::ResourceProvider::FLAME : ModPlatform::ResourceProvider::MODRINTH);
    dlg.exec();
}

QString QmlActions::coverPath(const QString& instanceRoot)
{
    return FS::PathCombine(instanceRoot, ".prismfork", "cover.png");
}

bool QmlActions::hasCustomCover(const QString& id) const
{
    auto inst = APPLICATION->instances()->getInstanceById(id);
    return inst && QFileInfo::exists(coverPath(inst->instanceRoot()));
}

QString QmlActions::setCover(const QString& id, const QString& biome)
{
    auto inst = APPLICATION->instances()->getInstanceById(id);
    if (!inst)
        return tr("Instância não encontrada.");
    QString path;
    if (biome.isEmpty()) {
        path = QFileDialog::getOpenFileName(nullptr, tr("Escolher imagem da capa"), QDir::homePath(),
                                            tr("Imagens (*.png *.jpg *.jpeg *.webp *.bmp)"));
        if (path.isEmpty())
            return QStringLiteral("-");
    } else {
        if (QFileInfo(biome).fileName() != biome)
            return tr("Bioma inválido.");
        path = QStringLiteral(":/qmlui/pixel/biomas/%1.png").arg(biome);
    }
    QImageReader reader(path);
    reader.setAutoTransform(true);
    QImage img = reader.read();
    if (img.isNull())
        return tr("Não deu pra abrir essa imagem.");
    // guarda no máximo 1024 px no lado maior (capa é pequena; destaque usa a arte do modpack)
    if (img.width() > 1024 || img.height() > 1024)
        img = img.scaled(1024, 1024, Qt::KeepAspectRatio, Qt::SmoothTransformation);
    auto dst = coverPath(inst->instanceRoot());
    FS::ensureFilePathExists(dst);
    img.setText(QStringLiteral("OrbisBiome"), biome);
    QSaveFile out(dst);
    if (!out.open(QIODevice::WriteOnly) || !img.save(&out, "PNG") || !out.commit())
        return tr("Não deu pra salvar a capa.");
    emit coverChanged(id);
    return {};
}

void QmlActions::clearCover(const QString& id)
{
    auto inst = APPLICATION->instances()->getInstanceById(id);
    if (!inst)
        return;
    QFile::remove(coverPath(inst->instanceRoot()));
    emit coverChanged(id);
}
