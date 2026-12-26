// SPDX-License-Identifier: GPL-3.0-only
// Interface nova (QML) - janela principal e ponte com o motor do Prism.
// Tudo que é novo mora em launcher/qmlui/; o motor só ganha poucas linhas no Application.
#pragma once

#include <QColor>
#include <QFileSystemWatcher>
#include <QObject>
#include <QPointer>
#include <QTimer>
#include <QVariantMap>

class QQmlApplicationEngine;
class QQuickWindow;
class LibraryModel;

// Cores: as do Orbis ou, se a pessoa escolher (QmlPalette = "system"), as do tema Qt do sistema (qtengine/KDE, no Linux).
class QmlTheme : public QObject {
    Q_OBJECT
    Q_PROPERTY(QVariantMap c READ colors NOTIFY changed)
    Q_PROPERTY(QString font READ font CONSTANT)
    Q_PROPERTY(QString pixelFont READ pixelFont CONSTANT)
    Q_PROPERTY(bool fromSystem READ fromSystem NOTIFY changed)  // usando as cores do sistema agora
    Q_PROPERTY(bool hasSystem READ hasSystem NOTIFY changed)    // o sistema tem um esquema que dá pra usar
   public:
    explicit QmlTheme(QObject* parent = nullptr);
    QVariantMap colors() const { return m_colors; }
    QString font() const { return m_font; }
    QString pixelFont() const { return m_pixelFont; }
    bool fromSystem() const { return m_fromSystem; }
    bool hasSystem() const { return m_hasSystem; }
    static QString schemePath();

   signals:
    void changed();

   public slots:
    void reload();

   private:
    void rewatch(const QString& scheme);
    QVariantMap m_colors;
    QString m_font;
    QString m_pixelFont;
    bool m_fromSystem = false;
    bool m_hasSystem = false;
    QTimer m_settle;
    QFileSystemWatcher m_watcher;
};

// O que a tela pode pedir pro motor.
class QmlBridge : public QObject {
    Q_OBJECT
    Q_PROPERTY(QString appName READ appName CONSTANT)
    Q_PROPERTY(QString accountName READ accountName NOTIFY accountChanged)
    Q_PROPERTY(QString accountKind READ accountKind NOTIFY accountChanged)
    Q_PROPERTY(QString totalPlayed READ totalPlayed NOTIFY totalPlayedChanged)
    Q_PROPERTY(QString selectedId READ selectedId WRITE setSelectedId NOTIFY selectedIdChanged)
   public:
    explicit QmlBridge(QObject* parent = nullptr);
    QString appName() const;
    QString accountName() const;
    QString accountKind() const;
    QString totalPlayed() const;
    QString selectedId() const;
    void setSelectedId(const QString& id);

    Q_INVOKABLE bool play(const QString& id);
    Q_INVOKABLE bool stop(const QString& id);
    Q_INVOKABLE void openInstance(const QString& id, const QString& page = QString());
    Q_INVOKABLE void openFolder(const QString& id);
    Q_INVOKABLE void openClassic();
    Q_INVOKABLE void openSettings(const QString& page = QString());
    Q_INVOKABLE void openAccounts();

   signals:
    void accountChanged();
    void totalPlayedChanged();
    void selectedIdChanged();
};

class QmlUi : public QObject {
    Q_OBJECT
   public:
    explicit QmlUi(QObject* parent = nullptr);
    ~QmlUi() override;
    // true quando a interface nova deve ser usada (dá pra forçar a antiga com PRISM_CLASSIC_UI=1)
    static bool enabled();
    bool show();  // false = QML não carregou (aí o Application abre a interface antiga)
    bool isVisible() const;

   signals:
    void opened();  // a janela apareceu (conta como janela aberta pro Application)
    void closed();  // a janela foi fechada

   private:
    QQmlApplicationEngine* m_engine = nullptr;
    QPointer<QQuickWindow> m_window;
};
