// SPDX-License-Identifier: GPL-3.0-only
// Interface nova (QML): modelo da biblioteca de instâncias.
// Envolve o InstanceList do motor e acrescenta papéis prontos para a tela
// (versão do Minecraft, loader, tempo jogado, último acesso...).
#pragma once

#include <QHash>
#include <QSortFilterProxyModel>

class BaseInstance;
class ArtCache;

class LibraryModel : public QSortFilterProxyModel {
    Q_OBJECT
    Q_PROPERTY(int count READ rowCount NOTIFY countChanged)
    Q_PROPERTY(bool anyRunning READ anyRunning NOTIFY runningChanged)
   public:
    enum Roles {
        IdRole = Qt::UserRole + 100,
        NameRole,
        IconRole,
        McVersionRole,
        LoaderRole,
        LoaderVersionRole,
        ModsRole,
        PlayedRole,
        PlayedSecsRole,
        LastPlayedRole,
        LastLaunchRole,
        RunningRole,
        CrashedRole,
        GroupRole,
        DisplayNameRole,
        CoverArtRole,
        HeroArtRole,
    };

    explicit LibraryModel(QObject* parent = nullptr);
    bool anyRunning() const;

    QVariant data(const QModelIndex& index, int role) const override;
    QHash<int, QByteArray> roleNames() const override;
    int rowCount(const QModelIndex& parent = QModelIndex()) const override { return QSortFilterProxyModel::rowCount(parent); }

    Q_INVOKABLE QVariantMap get(int row) const;
    Q_INVOKABLE int indexOfId(const QString& id) const;
    Q_INVOKABLE void refreshArt();  // capa trocada pelo usuário

    static QString relativeTime(qint64 msecs);
    static QString cleanName(const QString& name);

   signals:
    void countChanged();
    void runningChanged();

   protected:
    bool lessThan(const QModelIndex& left, const QModelIndex& right) const override;

   private:
    void hookInstances();
    BaseInstance* instanceAt(const QModelIndex& sourceIndex) const;
    QHash<BaseInstance*, bool> m_hooked;
    struct CoverEntry {
        qint64 modified;
        QString url;
    };
    mutable QHash<QString, CoverEntry> m_covers;
    ArtCache* m_art = nullptr;
};
