// SPDX-License-Identifier: GPL-3.0-only
#include "FriendlyStatus.h"

#include <QCoreApplication>
#include <QRegularExpression>
#include <QUrl>

namespace {

enum class Kind { Plain, GenericSeq, GenericConc, GenericWait, FileOf1 };

struct Entry {
    const char* source;               // texto original do motor (inglês)
    QStringList contexts;             // classes que usam esse texto (pra achar a tradução)
    QString friendly;                 // frase nova; %1.. = pedaços capturados
    Kind kind = Kind::Plain;
};

struct Compiled {
    QRegularExpression re;
    QList<int> argOrder;  // grupo i da regex = %argOrder[i]
    const Entry* entry;
};

QString fileOf(const QString& s)
{
    QString t = s.trimmed();
    if (t.startsWith("http")) {
        QUrl u(t);
        QString name = u.fileName(QUrl::FullyDecoded);
        if (!name.isEmpty())
            return name;
        return u.host();
    }
    return t;
}

const QList<Entry>& entries()
{
    static const QList<Entry> list = {
        // genéricas (contadores)
        { "Executing task %1 out of %2", { "SequentialTask" }, "etapa %1 de %2", Kind::GenericSeq },
        { "Attempting task %1 out of %2", { "MultipleOptionsTask" }, "tentativa %1 de %2", Kind::GenericSeq },
        { "Executing %1 task(s) (%2 out of %3 are done)", { "ConcurrentTask", "NetJob" }, "%2 de %3 prontos", Kind::GenericConc },
        { "Please wait...", { "ConcurrentTask" }, "", Kind::GenericWait },
        { "Waiting for a task to start...", { "ConcurrentTask" }, "", Kind::GenericWait },
        // modpacks
        { "Attempting to determine instance type", { "InstanceImportTask" }, "Lendo o modpack..." },
        { "Downloading modpack:\n%1", { "InstanceImportTask", "Technic::SingleZipPackInstallTask" }, "Baixando o modpack..." },
        { "Downloading modpack", { "Technic::SolderPackInstallTask" }, "Baixando o modpack..." },
        { "Extracting modpack",
          { "InstanceImportTask", "LegacyFTB::PackInstallTask", "Technic::SolderPackInstallTask", "Technic::SingleZipPackInstallTask" },
          "Abrindo o arquivo do modpack..." },
        { "Installing modpack", { "ATLauncher::PackInstallTask", "LegacyFTB::PackInstallTask" }, "Instalando o modpack..." },
        { "Downloading mods...", { "FlameCreationTask", "ModrinthCreationTask", "ATLauncher::PackInstallTask", "FTB::PackInstallTask" },
          "Baixando os mods do modpack..." },
        { "Removing old conflicting files...", { "InstanceCreationTask" }, "Limpando arquivos antigos..." },
        { "Resolving mod IDs...", { "Flame::FileResolvingTask" }, "Procurando os mods no CurseForge..." },
        { "Copying Blocked Mods...", { "FlameCreationTask" }, "Copiando mods bloqueados..." },
        { "Copying Blocked Mods (%1 out of %2 are done)", { "FlameCreationTask" }, "Copiando mods bloqueados (%1 de %2)..." },
        { "Creating the instance...", { "FTB::PackInstallTask" }, "Criando a instância..." },
        // mods: metadados e atualizações
        { "Checking if resources have metadata...", { "EnsureMetadataTask" }, "Vendo de onde veio cada mod..." },
        { "Requesting metadata information from %1 for '%2'...", { "EnsureMetadataTask" }, "Procurando %2 no %1..." },
        { "Requesting metadata information from %1...", { "EnsureMetadataTask" }, "Procurando os mods no %1..." },
        { "Parsing API response from CurseForge for '%1'...",
          { "EnsureMetadataTask", "Flame::FileResolvingTask", "FlameCheckUpdate", "FlamePackExportTask" }, "Lendo os dados do CurseForge (%1)..." },
        { "Parsing the API response from CurseForge for '%1'...", { "FlameCheckUpdate" }, "Lendo os dados do CurseForge (%1)..." },
        { "Parsing API response from Modrinth for '%1'...", { "EnsureMetadataTask" }, "Lendo os dados do Modrinth (%1)..." },
        { "Parsing the API response from Modrinth...", { "ModrinthCheckUpdate" }, "Lendo os dados do Modrinth..." },
        { "Waiting for the API response from Modrinth...", { "ModrinthCheckUpdate" }, "Esperando o Modrinth responder..." },
        { "Preparing resources for Modrinth...", { "ModrinthCheckUpdate" }, "Conferindo versões novas no Modrinth..." },
        { "Preparing resources for CurseForge...", { "FlameCheckUpdate" }, "Conferindo versões novas no CurseForge..." },
        { "Downloading resource:\n%1", { "ResourceDownloadTask" }, "Baixando %1", Kind::FileOf1 },
        { "Updating index for resource:\n%1", { "LocalResourceUpdateTask" }, "Registrando %1..." },
        { "Requesting %1", { "Net::NetRequest", "NetRequest" }, "Baixando %1", Kind::FileOf1 },
        // exportar pack
        { "Searching for files...", { "FlamePackExportTask", "ModrinthPackExportTask" }, "Procurando os arquivos..." },
        { "Finding file hashes...", { "FlamePackExportTask", "ModrinthPackExportTask" }, "Lendo os arquivos..." },
        { "Finding versions for hashes...", { "FlamePackExportTask", "ModrinthPackExportTask" }, "Identificando os mods..." },
        { "Finding project info from CurseForge...", { "FlamePackExportTask" }, "Buscando dados no CurseForge..." },
        { "Adding files...", { "FlamePackExportTask", "ModrinthPackExportTask" }, "Juntando os arquivos..." },
        // instância, jogo, Java
        { "Creating instance from version %1", { "VanillaCreationTask" }, "Criando a instância (Minecraft %1)..." },
        { "Copying instance %1", { "InstanceCopyTask" }, "Copiando %1..." },
        { "Loading components", { "ComponentUpdateTask" }, "Carregando versão e loader..." },
        { "Loading local file", { "BaseEntityLoadTask", "Meta::BaseEntityLoadTask" }, "Lendo a lista de versões..." },
        { "Updating assets index...", { "AssetUpdateTask" }, "Atualizando a lista de sons e texturas..." },
        { "Getting the asset files from %1...", { "AssetUpdateTask" }, "Baixando sons e texturas do jogo..." },
        { "Downloading required library files...", { "LibrariesTask" }, "Baixando as bibliotecas do jogo..." },
        { "Detecting Java installations...", { "JavaListLoadTask" }, "Procurando Java instalado..." },
        { "Downloading Java", { "Java::ArchiveDownloadTask", "Java::ManifestDownloadTask", "ArchiveDownloadTask", "ManifestDownloadTask" },
          "Baixando o Java..." },
        { "Extracting Java", { "Java::ArchiveDownloadTask", "ArchiveDownloadTask" }, "Extraindo o Java..." },
        // conta e skin
        { "Uploading skin", { "SkinUpload" }, "Enviando a skin..." },
        { "Equipping cape", { "CapeChange" }, "Vestindo a capa..." },
        { "Removing cape", { "CapeChange" }, "Tirando a capa..." },
        { "Deleting skin", { "SkinDelete" }, "Voltando pra skin padrão..." },
        { "Preparing to log in...", { "AuthFlow" }, "Preparando o login..." },
        { "Authentication task succeeded.", { "AuthFlow" }, "Conta verificada." },
    };
    return list;
}

Compiled compile(const QString& tmpl, const Entry* e)
{
    // "%1 de %2" -> ^(.*?) de (.*?)$ ; espaços/quebras viram \s+ (o texto chega "simplificado")
    static const QRegularExpression argRe("%(\\d)");
    Compiled c;
    c.entry = e;
    QString pattern = "^";
    int pos = 0;
    auto it = argRe.globalMatch(tmpl);
    auto lit = [](const QString& s) {
        QString out;
        for (const auto& part : s.simplified().split(' ', Qt::SkipEmptyParts)) {
            if (!out.isEmpty())
                out += "\\s+";
            out += QRegularExpression::escape(part);
        }
        return out;
    };
    while (it.hasNext()) {
        auto m = it.next();
        QString before = tmpl.mid(pos, m.capturedStart() - pos);
        pattern += lit(before);
        if (before.endsWith(' ') || before.endsWith('\n'))
            pattern += "\\s*";
        pattern += "(.*?)";
        c.argOrder << m.captured(1).toInt();
        pos = m.capturedEnd();
        if (pos < tmpl.size() && (tmpl.at(pos) == ' ' || tmpl.at(pos) == '\n'))
            pattern += "\\s*";
    }
    pattern += lit(tmpl.mid(pos)) + "$";
    c.re = QRegularExpression(pattern, QRegularExpression::DotMatchesEverythingOption);
    return c;
}

const QList<Compiled>& compiled()
{
    // montado na 1ª vez (depois que o idioma foi carregado): original + tradução de cada contexto
    static QList<Compiled> list;
    static bool built = false;
    if (!built) {
        built = true;
        for (const auto& e : entries()) {
            QStringList tmpls{ QString::fromUtf8(e.source) };
            for (const auto& ctx : e.contexts) {
                QString tr = QCoreApplication::translate(ctx.toUtf8().constData(), e.source);
                if (!tmpls.contains(tr))
                    tmpls << tr;
            }
            for (const auto& t : tmpls)
                list << compile(t, &e);
        }
    }
    return list;
}

}  // namespace

QString FriendlyStatus::translate(const QString& raw, bool* generic, QString* counter)
{
    if (generic)
        *generic = false;
    QString s = raw.simplified();
    if (s.isEmpty())
        return {};
    for (const auto& c : compiled()) {
        auto m = c.re.match(s);
        if (!m.hasMatch())
            continue;
        QString out = c.entry->friendly;
        QStringList args(10);
        for (int i = 0; i < c.argOrder.size(); i++)
            args[c.argOrder[i]] = m.captured(i + 1).trimmed();
        if (c.entry->kind == Kind::FileOf1) {
            // arquivos de sons/texturas do jogo têm nome de código (hash): frase genérica
            if (args[1].contains("resources.download.minecraft.net"))
                return QObject::tr("Baixando sons e texturas do jogo...");
            args[1] = fileOf(args[1]);
        }
        for (int n = 9; n >= 1; n--)
            out.replace(QString("%%1").arg(n), args[n]);
        if (c.entry->kind == Kind::GenericSeq || c.entry->kind == Kind::GenericConc || c.entry->kind == Kind::GenericWait) {
            if (generic)
                *generic = true;
            if (counter)
                *counter = out;
            return {};
        }
        return out;
    }
    return s;  // sem tradução conhecida: mostra como veio
}

void FriendlyStatus::watch(Task* task)
{
    if (m_task)
        m_task->disconnect(this);
    m_task = task;
    m_text.clear();
    m_lastStep.clear();
    m_counter.clear();
    m_generic = false;
    if (!task)
        return;
    connect(task, &Task::status, this, &FriendlyStatus::onStatus);
    connect(task, &Task::stepProgress, this, &FriendlyStatus::onStep);
    if (!task->getStatus().isEmpty())
        onStatus(task->getStatus());
}

void FriendlyStatus::onStatus(const QString& raw)
{
    bool generic = false;
    QString counter;
    QString t = translate(raw, &generic, &counter);
    m_generic = generic;
    m_counterIsCount = counter.contains(QStringLiteral("prontos"));
    if (generic) {
        m_counter = counter;
    } else {
        m_counter.clear();
        m_lastStep = t;
    }
    publish();
}

void FriendlyStatus::onStep(const TaskStepProgress& step)
{
    if (step.status.isEmpty() || step.isDone())
        return;
    bool generic = false;
    QString t = translate(step.status, &generic, nullptr);
    if (generic || t.isEmpty())
        return;
    m_lastStep = t;
    if (m_generic)
        publish();
}

void FriendlyStatus::publish()
{
    QString t;
    if (!m_generic)
        t = m_lastStep;
    else if (!m_lastStep.isEmpty())
        t = (m_counter.isEmpty() || !m_counterIsCount) ? m_lastStep : m_counter + "  ·  " + m_lastStep;
    else
        t = m_counter.isEmpty() ? tr("Preparando...") : QString(m_counter).replace(0, 1, m_counter.at(0).toUpper());
    if (t == m_text)
        return;
    m_text = t;
    emit changed(t);
}
