// SPDX-License-Identifier: GPL-3.0-only
#include "ModUpdates.h"

#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QQmlEngine>

#include "Application.h"
#include "Discover.h"
#include "FileSystem.h"
#include "InstanceList.h"
#include "ResourceDownloadTask.h"
#include "Version.h"
#include "minecraft/MinecraftInstance.h"
#include "minecraft/PackProfile.h"
#include "minecraft/mod/ModFolderModel.h"
#include "minecraft/mod/Resource.h"
#include "modplatform/EnsureMetadataTask.h"
#include "modplatform/flame/FlameCheckUpdate.h"
#include "modplatform/modrinth/ModrinthCheckUpdate.h"
#include "settings/SettingsObject.h"
#include "tasks/ConcurrentTask.h"
#include "tasks/SequentialTask.h"

namespace {

QString stripDisabled(QString f)
{
    if (f.endsWith(".disabled"))
        f.chop(9);
    return f;
}

// Faz a checagem inteira em etapas (cada uma é tarefa do motor):
// 1) mods sem origem: EnsureMetadataTask no Modrinth, e o que falhar no CurseForge (igual "Check for updates" faz, sem perguntar um a um)
// 2) ModrinthCheckUpdate + FlameCheckUpdate
class CheckAllTask : public Task {
   public:
    CheckAllTask(MinecraftInstance* inst) : m_inst(inst) { setAbortable(true); }

    std::vector<CheckUpdateTask::Update> updates;
    QHash<QString, QString> nameToFile;  // nome do mod -> arquivo
    int unknown = 0;

    bool abort() override
    {
        m_aborted = true;
        if (m_current && m_current->isRunning())
            m_current->abort();
        emitAborted();
        return true;
    }

   protected:
    void executeTask() override
    {
        m_model = m_inst->loaderModList();
        m_versions = { m_inst->getPackProfile()->getComponent("net.minecraft")->getVersion() };
        m_loaders = m_inst->getPackProfile()->getModLoadersList();
        for (auto* r : m_model->allResources()) {
            nameToFile.insert(r->name(), r->fileinfo().fileName());
            if (r->status() == ResourceStatus::NO_METADATA) {
                if (r->type() != ResourceType::FOLDER)
                    m_noMeta << r;
                continue;
            }
            if (!r->metadata())
                continue;
            if (r->metadata()->provider == ModPlatform::ResourceProvider::FLAME)
                m_flame << r;
            else
                m_modrinth << r;
        }
        ensure(ModPlatform::ResourceProvider::MODRINTH);
    }

   private:
    void runStep(Task::Ptr t, const QString& statusText, std::function<void()> next)
    {
        m_current = t;
        setStatus(statusText);
        connect(t.get(), &Task::progress, this, [this](qint64 c, qint64 tot) { setProgress(c, tot); });
        connect(t.get(), &Task::details, this, [this](QString d) { setDetails(d); });
        connect(t.get(), &Task::finished, this, [this, next] {
            if (m_aborted)
                return;
            next();
        });
        t->start();
    }

    void ensure(ModPlatform::ResourceProvider prov)
    {
        auto& list = prov == ModPlatform::ResourceProvider::MODRINTH ? m_noMeta : m_failedMeta;
        if (list.isEmpty()) {
            if (prov == ModPlatform::ResourceProvider::MODRINTH)
                ensure(ModPlatform::ResourceProvider::FLAME);
            else
                check();
            return;
        }
        auto ensureTask = makeShared<EnsureMetadataTask>(list, m_model->indexDir(), prov);
        connect(ensureTask.get(), &EnsureMetadataTask::metadataReady, this, [this](Resource* r) {
            if (!r->metadata())
                return;
            if (r->metadata()->provider == ModPlatform::ResourceProvider::FLAME)
                m_flame << r;
            else
                m_modrinth << r;
        });
        const bool second = prov == ModPlatform::ResourceProvider::FLAME;
        connect(ensureTask.get(), &EnsureMetadataTask::metadataFailed, this, [this, second](Resource* r) {
            if (second)
                unknown++;
            else
                m_failedNext << r;
        });
        auto seq = makeShared<SequentialTask>();
        if (ensureTask->getHashingTask())
            seq->addTask(ensureTask->getHashingTask());
        seq->addTask(ensureTask);
        m_keepAlive << ensureTask;
        runStep(seq,
            second ? QObject::tr("Identificando mods sem origem no CurseForge...") : QObject::tr("Identificando mods sem origem no Modrinth..."),
            [this, second] {
                if (!second) {
                    m_failedMeta = m_failedNext;
                    ensure(ModPlatform::ResourceProvider::FLAME);
                } else {
                    check();
                }
            });
    }

    void check()
    {
        auto seq = makeShared<SequentialTask>(QObject::tr("Procurando atualizações"));
        if (!m_modrinth.isEmpty()) {
            m_mr.reset(new ModrinthCheckUpdate(m_modrinth, m_versions, m_loaders, m_model));
            seq->addTask(m_mr);
        }
        if (!m_flame.isEmpty()) {
            m_fl.reset(new FlameCheckUpdate(m_flame, m_versions, m_loaders, m_model));
            seq->addTask(m_fl);
        }
        for (auto* c : { m_mr.get(), m_fl.get() })
            if (c)
                connect(c, &CheckUpdateTask::checkFailed, this, [this](Resource*, QString, QUrl) { unknown++; });
        runStep(seq, QObject::tr("Procurando atualizações de %1 mods...").arg(m_modrinth.size() + m_flame.size()), [this, seq] {
            if (m_mr)
                for (auto& u : m_mr->getUpdates())
                    updates.push_back(std::move(u));
            if (m_fl)
                for (auto& u : m_fl->getUpdates())
                    updates.push_back(std::move(u));
            if (seq->wasSuccessful() || !updates.empty())
                emitSucceeded();
            else
                emitFailed(seq->failReason());
        });
    }

    MinecraftInstance* m_inst;
    ModFolderModel* m_model = nullptr;
    std::vector<Version> m_versions;
    QList<ModPlatform::ModLoaderType> m_loaders;
    QList<Resource*> m_noMeta, m_failedMeta, m_failedNext, m_modrinth, m_flame;
    shared_qobject_ptr<CheckUpdateTask> m_mr, m_fl;
    QList<Task::Ptr> m_keepAlive;
    Task::Ptr m_current;
    bool m_aborted = false;
};

QJsonObject packToJson(const ModPlatform::IndexedPack& p)
{
    return { { "addonId", p.addonId.toString() },
             { "provider", QmlDiscover::providerName(p.provider) },
             { "name", p.name },
             { "slug", p.slug } };
}

ModPlatform::IndexedPack packFromJson(const QJsonObject& o)
{
    ModPlatform::IndexedPack p;
    p.provider = QmlDiscover::providerFrom(o["provider"].toString());
    p.addonId = p.provider == ModPlatform::ResourceProvider::FLAME ? QVariant(o["addonId"].toString().toInt()) : QVariant(o["addonId"].toString());
    p.name = o["name"].toString();
    p.slug = o["slug"].toString();
    return p;
}

QJsonObject versionToJson(const ModPlatform::IndexedVersion& v)
{
    QJsonArray deps;
    for (const auto& d : v.dependencies)
        deps << QJsonObject{ { "addonId", d.addonId.toString() }, { "type", static_cast<int>(d.type) }, { "version", d.version } };
    return { { "addonId", v.addonId.toString() },
             { "fileId", v.fileId.toString() },
             { "version", v.version },
             { "version_number", v.version_number },
             { "version_type", static_cast<int>(v.version_type) },
             { "mcVersion", QJsonArray::fromStringList(v.mcVersion) },
             { "downloadUrl", v.downloadUrl },
             { "date", v.date },
             { "fileName", v.fileName },
             { "loaders", static_cast<int>(v.loaders.toInt()) },
             { "hash_type", v.hash_type },
             { "hash", v.hash },
             { "is_preferred", v.is_preferred },
             { "side", static_cast<int>(v.side) },
             { "dependencies", deps } };
}

ModPlatform::IndexedVersion versionFromJson(const QJsonObject& o, ModPlatform::ResourceProvider prov)
{
    ModPlatform::IndexedVersion v;
    bool flame = prov == ModPlatform::ResourceProvider::FLAME;
    v.addonId = flame ? QVariant(o["addonId"].toString().toInt()) : QVariant(o["addonId"].toString());
    v.fileId = flame ? QVariant(o["fileId"].toString().toInt()) : QVariant(o["fileId"].toString());
    v.version = o["version"].toString();
    v.version_number = o["version_number"].toString();
    v.version_type = ModPlatform::IndexedVersionType(static_cast<ModPlatform::IndexedVersionType::Enum>(o["version_type"].toInt()));
    for (auto m : o["mcVersion"].toArray())
        v.mcVersion << m.toString();
    v.downloadUrl = o["downloadUrl"].toString();
    v.date = o["date"].toString();
    v.fileName = o["fileName"].toString();
    v.loaders = ModPlatform::ModLoaderTypes::fromInt(static_cast<std::uint16_t>(o["loaders"].toInt()));
    v.hash_type = o["hash_type"].toString();
    v.hash = o["hash"].toString();
    v.is_preferred = o["is_preferred"].toBool(true);
    v.side = static_cast<ModPlatform::Side>(o["side"].toInt());
    for (auto d : o["dependencies"].toArray()) {
        auto dob = d.toObject();
        ModPlatform::Dependency dep;
        dep.addonId = flame ? QVariant(dob["addonId"].toString().toInt()) : QVariant(dob["addonId"].toString());
        dep.type = static_cast<ModPlatform::DependencyType>(dob["type"].toInt());
        dep.version = dob["version"].toString();
        v.dependencies << dep;
    }
    return v;
}

}  // namespace

ModUpdateStore::ModUpdateStore(QObject* parent) : QObject(parent) {}

ModUpdateStore* ModUpdateStore::instance()
{
    static QPointer<ModUpdateStore> s;
    if (!s)
        s = new ModUpdateStore(qApp);
    return s;
}

QString ModUpdateStore::filePath(const QString& instanceId) const
{
    return FS::PathCombine(APPLICATION->dataRoot(), "cache", "qmlui-updates", FS::RemoveInvalidFilenameChars(instanceId) + ".json");
}

ModUpdateStore::Data& ModUpdateStore::data(const QString& instanceId)
{
    auto& d = m_data[instanceId];
    if (d.loaded)
        return d;
    d.loaded = true;
    QFile f(filePath(instanceId));
    if (!f.open(QIODevice::ReadOnly))
        return d;
    auto root = QJsonDocument::fromJson(f.readAll()).object();
    d.checkedAt = static_cast<qint64>(root["checkedAt"].toDouble());
    d.unknown = root["unknown"].toInt();
    for (auto e : root["updates"].toArray()) {
        auto o = e.toObject();
        Entry en;
        en.fileName = o["fileName"].toString();
        en.name = o["name"].toString();
        en.oldVersion = o["oldVersion"].toString();
        en.newVersion = o["newVersion"].toString();
        en.pack = packFromJson(o["pack"].toObject());
        en.version = versionFromJson(o["file"].toObject(), en.pack.provider);
        en.projectKey = QmlDiscover::providerName(en.pack.provider) + ":" + en.pack.addonId.toString();
        d.entries << en;
    }
    return d;
}

void ModUpdateStore::save(const QString& instanceId)
{
    auto& d = data(instanceId);
    QJsonArray arr;
    for (const auto& e : d.entries)
        arr << QJsonObject{ { "fileName", e.fileName },
                            { "name", e.name },
                            { "oldVersion", e.oldVersion },
                            { "newVersion", e.newVersion },
                            { "pack", packToJson(e.pack) },
                            { "file", versionToJson(e.version) } };
    QJsonObject root{ { "checkedAt", static_cast<double>(d.checkedAt) }, { "unknown", d.unknown }, { "updates", arr } };
    auto path = filePath(instanceId);
    QDir().mkpath(QFileInfo(path).absolutePath());
    QFile f(path);
    if (f.open(QIODevice::WriteOnly | QIODevice::Truncate))
        f.write(QJsonDocument(root).toJson(QJsonDocument::Compact));
}

QList<ModUpdateStore::Entry> ModUpdateStore::entries(const QString& instanceId)
{
    // só vale pra arquivos que ainda existem (o mod pode ter sido trocado na mão)
    QList<Entry> out;
    auto inst = dynamic_cast<MinecraftInstance*>(APPLICATION->instances()->getInstanceById(instanceId));
    if (!inst)
        return out;
    QDir dir(inst->loaderModList()->dir());
    for (const auto& e : data(instanceId).entries)
        if (dir.exists(e.fileName) || dir.exists(e.fileName + ".disabled") || dir.exists(stripDisabled(e.fileName)))
            out << e;
    return out;
}

QSet<QString> ModUpdateStore::projectKeys(const QString& instanceId)
{
    QSet<QString> s;
    for (const auto& e : entries(instanceId))
        s.insert(e.projectKey);
    return s;
}

QHash<QString, QString> ModUpdateStore::fileToVersion(const QString& instanceId)
{
    QHash<QString, QString> h;
    for (const auto& e : entries(instanceId))
        h.insert(stripDisabled(e.fileName), e.newVersion);
    return h;
}

qint64 ModUpdateStore::checkedAt(const QString& instanceId)
{
    return data(instanceId).checkedAt;
}

int ModUpdateStore::unknownCount(const QString& instanceId)
{
    return data(instanceId).unknown;
}

TaskWatcher* ModUpdateStore::checking(const QString& instanceId) const
{
    auto w = m_checking.value(instanceId);
    return w && w->running() ? w.data() : nullptr;
}

TaskWatcher* ModUpdateStore::applying(const QString& instanceId) const
{
    auto w = m_applying.value(instanceId);
    return w && w->running() ? w.data() : nullptr;
}

TaskWatcher* ModUpdateStore::check(const QString& instanceId)
{
    if (auto* w = checking(instanceId))
        return w;
    auto inst = dynamic_cast<MinecraftInstance*>(APPLICATION->instances()->getInstanceById(instanceId));
    if (!inst)
        return nullptr;
    auto task = makeShared<CheckAllTask>(inst);
    auto* w = new TaskWatcher(this);
    QQmlEngine::setObjectOwnership(w, QQmlEngine::CppOwnership);
    w->watch(task, tr("Procurando atualizações"));
    m_checking[instanceId] = w;
    connect(task.get(), &Task::finished, this, [this, instanceId, task, w] {
        if (task->wasSuccessful()) {
            auto& d = data(instanceId);
            d.entries.clear();
            d.checkedAt = QDateTime::currentSecsSinceEpoch();
            d.unknown = task->unknown;
            for (auto& u : task->updates) {
                if (!u.download)
                    continue;
                Entry e;
                e.name = u.name;
                e.fileName = task->nameToFile.value(u.name);
                e.oldVersion = u.oldVersion;
                e.newVersion = u.newVersion;
                e.pack = *u.download->getPack();
                e.version = u.download->getVersion();
                e.projectKey = QmlDiscover::providerName(e.pack.provider) + ":" + e.pack.addonId.toString();
                if (!e.fileName.isEmpty())
                    d.entries << e;
            }
            save(instanceId);
            int n = static_cast<int>(d.entries.size());
            emit message(instanceId, n == 0 ? tr("Todos os mods estão atualizados.")
                                            : (n == 1 ? tr("1 mod tem atualização.") : tr("%1 mods têm atualização.").arg(n)));
        } else if (!w->error().isEmpty() && w->error() != tr("Cancelado.")) {
            emit message(instanceId, tr("Não deu pra procurar atualizações: %1").arg(w->error().left(160)));
        }
        emit changed(instanceId);
        w->deleteLater();
    });
    emit changed(instanceId);
    task->start();
    return w;
}

TaskWatcher* ModUpdateStore::apply(const QString& instanceId, const QStringList& fileNames)
{
    if (auto* w = applying(instanceId))
        return w;
    auto inst = dynamic_cast<MinecraftInstance*>(APPLICATION->instances()->getInstanceById(instanceId));
    if (!inst)
        return nullptr;
    auto* model = inst->loaderModList();
    QSet<QString> want;
    for (const auto& f : fileNames)
        want.insert(stripDisabled(f));
    auto tasks = makeShared<ConcurrentTask>(tr("Atualizando mods"), APPLICATION->settings()->get("NumberOfConcurrentDownloads").toInt());
    QStringList done;
    for (const auto& e : entries(instanceId)) {
        if (!want.isEmpty() && !want.contains(stripDisabled(e.fileName)))
            continue;
        auto pack = std::make_shared<ModPlatform::IndexedPack>(e.pack);
        // mesmo download do diálogo de atualização antigo (apaga o arquivo velho quando o novo chega)
        tasks->addTask(makeShared<ResourceDownloadTask>(pack, e.version, model, true, "update"));
        done << e.fileName;
    }
    if (done.isEmpty())
        return nullptr;
    auto* w = new TaskWatcher(this);
    QQmlEngine::setObjectOwnership(w, QQmlEngine::CppOwnership);
    w->watch(tasks, done.size() == 1 ? tr("Atualizando 1 mod") : tr("Atualizando %1 mods").arg(done.size()));
    m_applying[instanceId] = w;
    connect(tasks.get(), &Task::finished, this, [this, instanceId, tasks, done, model, w] {
        auto& d = data(instanceId);
        if (tasks->wasSuccessful()) {
            for (int i = static_cast<int>(d.entries.size()) - 1; i >= 0; i--)
                if (done.contains(d.entries.at(i).fileName))
                    d.entries.removeAt(i);
            save(instanceId);
            emit message(instanceId, done.size() == 1 ? tr("Mod atualizado.") : tr("%1 mods atualizados.").arg(done.size()));
        } else {
            emit message(instanceId, tr("Alguma atualização falhou: %1").arg(tasks->failReason().left(160)));
        }
        model->update();
        emit changed(instanceId);
        w->deleteLater();
    });
    emit changed(instanceId);
    tasks->start();
    return w;
}
