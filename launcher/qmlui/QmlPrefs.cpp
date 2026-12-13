// SPDX-License-Identifier: GPL-3.0-only
#include "QmlPrefs.h"

#include <QDir>
#include <QFileDialog>
#include <QFileInfo>

#include "Application.h"
#include "BuildConfig.h"
#include "DesktopServices.h"
#include "FileSystem.h"
#include "HardwareInfo.h"
#include "QmlTasks.h"
#include "SysInfo.h"
#include "java/JavaInstall.h"
#include "java/JavaInstallList.h"
#include "java/JavaMetadata.h"
#include "java/JavaUtils.h"
#include "java/download/ArchiveDownloadTask.h"
#include "java/download/ManifestDownloadTask.h"
#include "java/download/SymlinkTask.h"
#include "meta/Index.h"
#include "meta/Version.h"
#include "meta/VersionList.h"
#include "minecraft/VersionFile.h"
#include "settings/SettingsObject.h"
#include "tasks/SequentialTask.h"
#include "translations/TranslationsModel.h"

namespace {
// chaves que a tela pode ler/gravar direto (texto/número/booleano), na mesma forma do motor
const QStringList kPlain = {
    "MinMemAlloc",   "MaxMemAlloc",          "PermGen",      "JvmArgs",      "JavaPath",          "AutomaticJavaSwitch",
    "AutomaticJavaDownload", "IgnoreJavaCompatibility", "CloseAfterLaunch", "InstanceDir", "CentralModsDir", "IconsDir",
    "SkinsDir",      "JavaDir",              "DownloadsDir", "ProxyType",    "ProxyAddr",         "ProxyPort",
    "ProxyUser",     "ProxyPass",            "MSAClientIDOverride", "FlameKeyOverride", "ModrinthToken", "Language",
    "NumberOfConcurrentDownloads", "MinecraftWinWidth", "MinecraftWinHeight", "LaunchMaximized",
    "QmlCoverSize", "QmlNewsPosition", "QmlHeroTint",
};
}  // namespace

void QmlPrefs::registerUiSettings()
{
    auto s = APPLICATION->settings();
    if (!s->contains("QmlCoverSize"))
        s->registerSetting("QmlCoverSize", "medium");
    if (!s->contains("QmlNewsPosition"))
        s->registerSetting("QmlNewsPosition", "bottom");
    if (!s->contains("QmlHeroTint"))
        s->registerSetting("QmlHeroTint", true);
}

QmlPrefs::QmlPrefs(QObject* parent) : QObject(parent)
{
    registerUiSettings();
    connect(APPLICATION->javalist(), &QAbstractItemModel::modelReset, this, [this] {
        if (m_javasLoading)
            readJavas();
    });
    connect(APPLICATION->translations(), &QAbstractItemModel::modelReset, this, &QmlPrefs::languagesChanged);
    connect(APPLICATION->translations(), &QAbstractItemModel::rowsInserted, this, &QmlPrefs::languagesChanged);
}

QString QmlPrefs::coverSize() const
{
    return APPLICATION->settings()->get("QmlCoverSize").toString();
}

QString QmlPrefs::newsPosition() const
{
    return APPLICATION->settings()->get("QmlNewsPosition").toString();
}

bool QmlPrefs::heroTint() const
{
    return APPLICATION->settings()->get("QmlHeroTint").toBool();
}

bool QmlPrefs::javaDownloader() const
{
    return BuildConfig.JAVA_DOWNLOADER_ENABLED;
}

int QmlPrefs::totalRamMiB() const
{
    return static_cast<int>(HardwareInfo::totalRamMiB());
}

bool QmlPrefs::canUpdate() const
{
    return APPLICATION->updaterEnabled();
}

void QmlPrefs::checkUpdate()
{
    APPLICATION->triggerUpdateCheck();
}

QString QmlPrefs::version() const
{
    return BuildConfig.printableVersionString();
}

QVariantList QmlPrefs::languages() const
{
    QVariantList out;
    auto t = APPLICATION->translations();
    for (int i = 0; i < t->rowCount(); i++) {
        auto idx = t->index(i, 0);
        out << QVariantMap{ { "key", t->data(idx, Qt::UserRole) }, { "name", t->data(idx, Qt::DisplayRole) } };
    }
    return out;
}

QString QmlPrefs::absPath(const QString& path) const
{
    return QDir(path).absolutePath();
}

QVariantMap QmlPrefs::values() const
{
    auto s = APPLICATION->settings();
    QVariantMap out;
    for (const auto& k : kPlain)
        if (s->contains(k))
            out.insert(k, s->get(k));
    out.insert("Language", APPLICATION->translations()->selectedLanguage());
    return out;
}

QString QmlPrefs::save(const QVariantMap& v)
{
    auto s = APPLICATION->settings();
    auto old = values();
    QStringList changedKeys;
    for (auto it = v.begin(); it != v.end(); ++it) {
        if (!kPlain.contains(it.key()) || old.value(it.key()) == it.value())
            continue;
        changedKeys << it.key();
    }
    if (changedKeys.isEmpty())
        return {};

    // memória: mínimo nunca maior que máximo
    int minMem = v.value("MinMemAlloc", old.value("MinMemAlloc")).toInt();
    int maxMem = v.value("MaxMemAlloc", old.value("MaxMemAlloc")).toInt();
    if (minMem > maxMem)
        return tr("A memória mínima está maior que a máxima.");

    for (const auto& k : changedKeys) {
        if (k == "Language")
            continue;
#ifdef Q_OS_MACOS
        if (k.endsWith("Dir")) {
            s->setPathWithBookmark(k, v.value(k).toString());  // macOS precisa do bookmark
            continue;
        }
#endif
        s->set(k, v.value(k));
    }
    if (changedKeys.contains("JavaPath")) {
        // trocar o Java na mão = desliga a troca automática (igual ao JavaSettingsWidget)
        auto path = v.value("JavaPath").toString();
        if (!path.isEmpty() && !changedKeys.contains("AutomaticJavaSwitch"))
            s->set("AutomaticJavaSwitch", false);
    }
    if (changedKeys.contains("Language")) {
        auto key = v.value("Language").toString();
        auto t = APPLICATION->translations();
        t->selectLanguage(key);
        t->updateLanguage(key);
        s->set("Language", key);
    }
    if (std::any_of(changedKeys.begin(), changedKeys.end(), [](const QString& k) { return k.startsWith("Proxy"); }))
        APPLICATION->updateProxySettings(s->get("ProxyType").toString(), s->get("ProxyAddr").toString(), s->get("ProxyPort").toInt(),
                                         s->get("ProxyUser").toString(), s->get("ProxyPass").toString());
    if (std::any_of(changedKeys.begin(), changedKeys.end(), [](const QString& k) { return k.startsWith("Qml"); }))
        emit uiChanged();
    emit saved();
    return {};
}

void QmlPrefs::loadJavas()
{
    if (m_javasLoading)
        return;
    auto list = APPLICATION->javalist();
    if (list->isLoaded())
        readJavas();
    m_javasLoading = true;
    emit javasChanged();
    list->getLoadTask();
}

void QmlPrefs::readJavas()
{
    m_javasLoading = false;
    m_javas.clear();
    m_managed.clear();
    auto list = APPLICATION->javalist();
    QString managedRoot = QDir(APPLICATION->javaPath()).absolutePath();
    for (int i = 0; i < list->count(); i++) {
        auto j = std::dynamic_pointer_cast<JavaInstall>(list->at(i));
        if (!j)
            continue;
        QVariantMap m{ { "name", "Java " + j->id.toString() }, { "major", j->id.major() }, { "path", j->path }, { "arch", j->arch } };
        bool managed = QFileInfo(j->path).isAbsolute() && QFileInfo(j->path).absoluteFilePath().startsWith(managedRoot);
        m.insert("managed", managed);
        m_javas << m;
        if (managed)
            m_managed << m;
    }
    emit javasChanged();
}

QString QmlPrefs::browseJava()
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

QString QmlPrefs::browseDir(const QString& current)
{
    auto start = current.isEmpty() ? QDir::homePath() : QDir(current).absolutePath();
    auto dir = QFileDialog::getExistingDirectory(nullptr, tr("Escolher pasta"), start);
    if (dir.isEmpty())
        return {};
    // dentro da pasta do launcher: guarda relativo (igual ao Prism; continua valendo se mudar a pasta de lugar)
    auto root = QDir(APPLICATION->dataRoot());
    auto rel = root.relativeFilePath(dir);
    if (!rel.startsWith(".."))
        return rel;
    return dir;
}

QString QmlPrefs::testJava(const QString& path)
{
    return QFileInfo(path).isExecutable() ? QString() : tr("Esse arquivo não é um programa executável.");
}

QString QmlPrefs::downloadJava(int major)
{
    if (!BuildConfig.JAVA_DOWNLOADER_ENABLED)
        return tr("Este build não baixa Java.");
    auto tasks = QmlTasks::instance();
    if (!tasks || tasks->running())
        return tr("Espere a tarefa atual terminar.");
    auto versionList = APPLICATION->metadataIndex()->get("net.minecraft.java");
    if (!versionList)
        return tr("Lista de Java indisponível.");

    // 1) garante a lista; 2) carrega "java<N>"; 3) baixa o runtime certo pro sistema (mesma lógica do AutoInstallJava)
    auto seq = makeShared<SequentialTask>(tr("Baixar Java %1").arg(major));
    auto uid = QString("java%1").arg(major);
    auto loadAll = versionList->getLoadTask();
    if (loadAll)
        seq->addTask(loadAll);
    // o passo de baixar depende do que a lista trouxer, então é montado quando chegar a vez
    class DownloadStep : public Task {
       public:
        DownloadStep(QString uid) : m_uid(std::move(uid)) {}
        bool canAbort() const override { return true; }
        bool abort() override
        {
            if (m_sub && m_sub->canAbort())
                m_sub->abort();
            emitAborted();
            return true;
        }

       protected:
        void executeTask() override
        {
            auto list = APPLICATION->metadataIndex()->get("net.minecraft.java");
            auto ver = list ? list->getVersion(m_uid) : nullptr;
            if (!ver) {
                emitFailed(tr("Essa versão do Java não existe na lista do Prism."));
                return;
            }
            setStatus(tr("Lendo a ficha do Java..."));
            m_sub = APPLICATION->metadataIndex()->loadVersion("net.minecraft.java", ver->version(), Net::Mode::Online);
            connect(m_sub.get(), &Task::failed, this, [this](QString r) { emitFailed(r); });
            connect(m_sub.get(), &Task::succeeded, this, [this, ver] { download(ver); });
            if (!m_sub->isRunning())
                m_sub->start();
        }
        void download(Meta::Version::Ptr ver)
        {
            auto arch = SysInfo::getSupportedJavaArchitecture();
            Java::MetadataPtr pick;
            for (auto java : ver->data()->runtimes)
                if (java->runtimeOS == arch) {
                    pick = java;
                    break;
                }
            if (!pick) {
                emitFailed(tr("Não tem esse Java pro seu sistema (%1).").arg(arch));
                return;
            }
            auto finalPath = QDir(APPLICATION->javaPath()).absoluteFilePath(pick->m_name);
            switch (pick->downloadType) {
                case Java::DownloadType::Manifest:
                    m_sub = makeShared<Java::ManifestDownloadTask>(pick->url, finalPath, pick->checksumType, pick->checksumHash);
                    break;
                case Java::DownloadType::Archive:
                    m_sub = makeShared<Java::ArchiveDownloadTask>(pick->url, finalPath, pick->checksumType, pick->checksumHash);
                    break;
                default:
                    emitFailed(tr("Tipo de download do Java desconhecido."));
                    return;
            }
#if defined(Q_OS_MACOS)
            auto seq = makeShared<SequentialTask>(tr("Instalar Java"));
            seq->addTask(m_sub);
            seq->addTask(makeShared<Java::SymlinkTask>(finalPath));
            m_sub = seq;
#endif
            connect(m_sub.get(), &Task::progress, this, &Task::setProgress);
            connect(m_sub.get(), &Task::status, this, &Task::setStatus);
            connect(m_sub.get(), &Task::details, this, &Task::setDetails);
            connect(m_sub.get(), &Task::failed, this, [this, finalPath](QString r) {
                FS::deletePath(finalPath);
                emitFailed(r);
            });
            connect(m_sub.get(), &Task::aborted, this, [finalPath] { FS::deletePath(finalPath); });
            connect(m_sub.get(), &Task::succeeded, this, [this] { emitSucceeded(); });
            setStatus(tr("Baixando %1...").arg(pick->m_name));
            m_sub->start();
        }

       private:
        QString m_uid;
        Task::Ptr m_sub;
    };
    seq->addTask(makeShared<DownloadStep>(uid));
    tasks->run(seq, tr("Baixando o Java %1").arg(major), [this](bool ok) {
        if (ok) {
            m_javasLoading = false;
            loadJavas();
        }
    }, tr("Java %1 instalado. O launcher já pode usar.").arg(major));
    return {};
}

void QmlPrefs::removeManagedJava(const QString& path)
{
    QDir dir(APPLICATION->javaPath());
    for (const auto& entry : dir.entryInfoList(QDir::Dirs | QDir::NoDotAndDotDot)) {
        if (path.startsWith(entry.canonicalFilePath()) || path.startsWith(entry.absoluteFilePath())) {
            FS::deletePath(entry.canonicalFilePath());
            m_javasLoading = false;
            loadJavas();
            emit message(tr("Java removido."));
            return;
        }
    }
}

void QmlPrefs::openFolder(const QString& which)
{
    auto s = APPLICATION->settings();
    QString path;
    if (which == "data")
        path = APPLICATION->dataRoot();
    else if (which == "instances")
        path = s->get("InstanceDir").toString();
    else if (which == "java")
        path = APPLICATION->javaPath();
    else if (which == "skins")
        path = s->get("SkinsDir").toString();
    else if (which == "icons")
        path = s->get("IconsDir").toString();
    else if (which == "mods")
        path = s->get("CentralModsDir").toString();
    else
        path = which;
    if (!path.isEmpty())
        DesktopServices::openPath(QDir(path).absolutePath(), true);
}
