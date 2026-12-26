// SPDX-License-Identifier: GPL-3.0-only
#include "LibraryModel.h"

#include <QDateTime>
#include <QDir>
#include <QImageReader>
#include <QPointer>
#include <QRegularExpression>
#include <QSet>
#include <QTimer>

#include "ArtCache.h"
#include "QmlNewInstance.h"

#include <QFileInfo>
#include <QUrl>

#include "Application.h"
#include "BaseInstance.h"
#include "InstanceList.h"
#include "MMCTime.h"
#include "minecraft/MinecraftInstance.h"
#include "minecraft/PackProfile.h"

namespace {
struct LoaderInfo {
    const char* uid;
    const char* name;
};
// ordem importa: o primeiro encontrado vira "o loader" da instância
const LoaderInfo kLoaders[] = {
    { "net.neoforged", "NeoForge" },        { "net.minecraftforge", "Forge" },      { "net.fabricmc.fabric-loader", "Fabric" },
    { "org.quiltmc.quilt-loader", "Quilt" }, { "com.mumfrey.liteloader", "LiteLoader" },
};
}  // namespace

LibraryModel::LibraryModel(QObject* parent) : QSortFilterProxyModel(parent)
{
    auto list = APPLICATION->instances();
    setSourceModel(list);
    setDynamicSortFilter(true);
    sort(0, Qt::DescendingOrder);
    connect(this, &QAbstractItemModel::rowsInserted, this, &LibraryModel::countChanged);
    connect(this, &QAbstractItemModel::rowsRemoved, this, &LibraryModel::countChanged);
    connect(this, &QAbstractItemModel::modelReset, this, &LibraryModel::countChanged);
    connect(list, &QAbstractItemModel::rowsInserted, this, &LibraryModel::hookInstances);
    connect(list, &QAbstractItemModel::modelReset, this, &LibraryModel::hookInstances);
    connect(this, &LibraryModel::countChanged, this, &LibraryModel::runningChanged);
    hookInstances();

    m_art = new ArtCache(this);
    connect(m_art, &ArtCache::artReady, this, [this](const QString&) {
        if (rowCount() > 0)
            emit dataChanged(index(0, 0), index(rowCount() - 1, 0), { CoverArtRole, HeroArtRole });
    });
}

QString LibraryModel::cleanName(const QString& name)
{
    // "All the Mods 10: To the Sky   ATM10SKY" -> "All the Mods 10: To the Sky"
    static const QRegularExpression bigGap("\\s{2,}");
    auto parts = name.trimmed().split(bigGap, Qt::SkipEmptyParts);
    if (parts.size() > 1 && !parts.last().contains(' '))
        parts.removeLast();
    return parts.join(' ').simplified();
}

bool LibraryModel::anyRunning() const
{
    const auto list = APPLICATION->instances();
    for (int i = 0; i < list->count(); ++i) {
        if (list->at(i)->isRunning())
            return true;
    }
    return false;
}

void LibraryModel::hookInstances()
{
    // o motor não avisa o modelo quando uma instância começa/para de rodar,
    // então escutamos cada instância diretamente
    auto list = APPLICATION->instances();
    for (int i = 0; i < list->count(); i++) {
        BaseInstance* inst = list->at(i);
        if (m_hooked.contains(inst))
            continue;
        m_hooked.insert(inst, true);
        connect(inst, &BaseInstance::runningStatusChanged, this, [this, inst](bool) {
            emit runningChanged();
            auto l = APPLICATION->instances();
            for (int r = 0; r < l->count(); r++) {
                if (l->at(r) == inst) {
                    auto idx = mapFromSource(l->index(r));
                    emit dataChanged(idx, idx);
                }
            }
        });
        connect(inst, &QObject::destroyed, this, [this, inst] { m_hooked.remove(inst); });
    }
}

BaseInstance* LibraryModel::instanceAt(const QModelIndex& sourceIndex) const
{
    return static_cast<BaseInstance*>(sourceModel()->data(sourceIndex, InstanceList::InstancePointerRole).value<void*>());
}

bool LibraryModel::lessThan(const QModelIndex& left, const QModelIndex& right) const
{
    // mais recente primeiro (sort Descending), depois por nome
    auto a = instanceAt(left);
    auto b = instanceAt(right);
    if (!a || !b)
        return false;
    if (a->lastLaunch() != b->lastLaunch())
        return a->lastLaunch() < b->lastLaunch();
    return a->name().compare(b->name(), Qt::CaseInsensitive) > 0;
}

QString LibraryModel::relativeTime(qint64 msecs)
{
    if (msecs <= 0)
        return tr("nunca jogada");
    qint64 secs = QDateTime::fromMSecsSinceEpoch(msecs).secsTo(QDateTime::currentDateTime());
    if (secs < 60)
        return tr("agora há pouco");
    if (secs < 3600)
        return tr("há %1 min").arg(secs / 60);
    if (secs < 86400)
        return secs / 3600 == 1 ? tr("há 1 hora") : tr("há %1 horas").arg(secs / 3600);
    qint64 days = secs / 86400;
    if (days == 1)
        return tr("ontem");
    if (days < 7)
        return tr("há %1 dias").arg(days);
    if (days < 30)
        return days / 7 == 1 ? tr("há 1 semana") : tr("há %1 semanas").arg(days / 7);
    if (days < 365)
        return days / 30 == 1 ? tr("há 1 mês") : tr("há %1 meses").arg(days / 30);
    return days / 365 == 1 ? tr("há 1 ano") : tr("há %1 anos").arg(days / 365);
}

QVariant LibraryModel::data(const QModelIndex& index, int role) const
{
    if (role < IdRole)
        return QSortFilterProxyModel::data(index, role);
    auto inst = instanceAt(mapToSource(index));
    if (!inst)
        return {};
    switch (role) {
        case IdRole:
            return inst->id();
        case NameRole:
            return inst->name();
        case IconRole:
            return inst->iconKey();
        case PlayedSecsRole:
            return QVariant::fromValue<qint64>(inst->totalTimePlayed());
        case PlayedRole:
            return inst->totalTimePlayed() > 0 ? Time::prettifyDuration(inst->totalTimePlayed(), true) : QString();
        case LastLaunchRole:
            return inst->lastLaunch();
        case LastPlayedRole:
            return relativeTime(inst->lastLaunch());
        case RunningRole:
            return inst->isRunning();
        case CrashedRole:
            return inst->hasCrashed();
        case DisplayNameRole:
            return cleanName(inst->name());
        case CoverArtRole:
        case HeroArtRole: {
            const auto path = QmlActions::coverPath(inst->instanceRoot());
            const QFileInfo custom(path);
            if (custom.exists()) {
                const auto modified = custom.lastModified().toMSecsSinceEpoch();
                auto entry = m_covers.constFind(path);
                if (entry == m_covers.cend() || entry->modified != modified) {
                    // Capas de bioma acompanham a galeria atual, mesmo nas instâncias antigas.
                    // Se o bioma saiu, volta à arte padrão sem apagar o PNG da instância.
                    const auto biome = QImageReader(path).text(QStringLiteral("OrbisBiome"));
                    QString url;
                    if (biome.isEmpty()) {
                        url = QUrl::fromLocalFile(custom.absoluteFilePath()).toString() + "?v=" + QString::number(modified);
                    } else if (QFileInfo(biome).fileName() == biome) {
                        const auto resource = QStringLiteral(":/qmlui/pixel/biomas/%1.png").arg(biome);
                        if (QFile::exists(resource))
                            url = QStringLiteral("qrc") + resource;
                    }
                    entry = m_covers.insert(path, CoverEntry{ modified, url });
                }
                if (!entry->url.isEmpty())
                    return entry->url;
            }
            const auto art = m_art->artFor(inst);
            return role == CoverArtRole ? art.cover : art.hero;
        }
        case GroupRole:
            return sourceModel()->data(mapToSource(index), InstanceList::GroupRole);
        case ModsRole: {
            QDir mods(inst->modsRoot());
            if (!mods.exists())
                return 0;
            return mods.entryList({ "*.jar" }, QDir::Files).size();
        }
        default:
            break;
    }
    auto mc = dynamic_cast<MinecraftInstance*>(inst);
    if (!mc)
        return {};
    auto profile = mc->getPackProfile();
    if (profile->getComponentVersion("net.minecraft").isEmpty()) {
        // mesmo truque do getStatusbarDescription() do motor (uma vez por instância, senão vira laço com o dataChanged)
        static QSet<QString> s_offline;
        static QSet<QString> s_online;
        const QString id = inst->id();
        if (!s_offline.contains(id)) {
            s_offline.insert(id);
            profile->reload(Net::Mode::Offline);
        }
        // [descobrir] modpack recém-instalado (ex.: CurseForge) chega sem os dados em cache no mmc-pack.json:
        // resolve uma vez pela internet (igual ao 1º Jogar) e atualiza a lista depois
        if (profile->getComponentVersion("net.minecraft").isEmpty() && !s_online.contains(id)) {
            s_online.insert(id);
            QPointer<LibraryModel> self(const_cast<LibraryModel*>(this));
            QPointer<PackProfile> prof(profile);
            QTimer::singleShot(0, self, [self, prof] {
                if (!self || !prof)
                    return;
                prof->reload(Net::Mode::Online);
                for (int ms : { 3000, 8000 })
                    QTimer::singleShot(ms, self, [self] {
                        if (self && self->rowCount() > 0)
                            emit self->dataChanged(self->index(0, 0), self->index(self->rowCount() - 1, 0));
                    });
            });
        }
    }
    switch (role) {
        case McVersionRole:
            return profile->getComponentVersion("net.minecraft");
        case LoaderRole:
        case LoaderVersionRole:
            for (const auto& l : kLoaders) {
                auto v = profile->getComponentVersion(l.uid);
                if (!v.isEmpty())
                    return role == LoaderRole ? QString(l.name) : v;
            }
            return role == LoaderRole ? tr("Vanilla") : QString();
        default:
            return {};
    }
}

QHash<int, QByteArray> LibraryModel::roleNames() const
{
    return {
        { IdRole, "instanceId" },     { NameRole, "name" },         { IconRole, "iconKey" },         { McVersionRole, "mcVersion" },
        { LoaderRole, "loader" },     { LoaderVersionRole, "loaderVersion" }, { ModsRole, "mods" }, { PlayedRole, "played" },
        { PlayedSecsRole, "playedSecs" }, { LastPlayedRole, "lastPlayed" }, { LastLaunchRole, "lastLaunch" }, { RunningRole, "running" },
        { CrashedRole, "crashed" },   { DisplayNameRole, "displayName" }, { CoverArtRole, "coverArt" }, { HeroArtRole, "heroArt" },   { GroupRole, "group" },
    };
}

void LibraryModel::refreshArt()
{
    m_covers.clear();
    if (rowCount() > 0)
        emit dataChanged(index(0, 0), index(rowCount() - 1, 0), { CoverArtRole, HeroArtRole });
}

QVariantMap LibraryModel::get(int row) const
{
    QVariantMap out;
    if (row < 0 || row >= rowCount())
        return out;
    auto idx = index(row, 0);
    const auto names = roleNames();
    for (auto it = names.begin(); it != names.end(); ++it)
        out.insert(QString::fromUtf8(it.value()), data(idx, it.key()));
    return out;
}

int LibraryModel::indexOfId(const QString& id) const
{
    for (int r = 0; r < rowCount(); r++)
        if (data(index(r, 0), IdRole).toString() == id)
            return r;
    return -1;
}
