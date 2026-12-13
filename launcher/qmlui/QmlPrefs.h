// SPDX-License-Identifier: GPL-3.0-only
// Interface nova (QML): configurações gerais do launcher (objeto "Prefs").
// A tela edita uma cópia (values()) e só grava no "Salvar" (save(map)), com a mesma lógica das páginas antigas
// (JavaPage, LauncherPage, LanguagePage, ProxyPage, APIPage) e o motor do Prism por baixo.
// Também guarda as opções só da interface nova: tamanho das capas e posição das novidades.
#pragma once

#include <QObject>
#include <QVariantList>
#include <QVariantMap>

class QmlPrefs : public QObject {
    Q_OBJECT
    Q_PROPERTY(QString coverSize READ coverSize NOTIFY uiChanged)        // "small" | "medium" | "large"
    Q_PROPERTY(QString newsPosition READ newsPosition NOTIFY uiChanged)  // "corner" | "bottom" | "never"
    Q_PROPERTY(bool heroTint READ heroTint NOTIFY uiChanged)             // fundo do destaque muda com a instância
    Q_PROPERTY(QVariantList javas READ javas NOTIFY javasChanged)
    Q_PROPERTY(bool javasLoading READ javasLoading NOTIFY javasChanged)
    Q_PROPERTY(QVariantList managedJavas READ managedJavas NOTIFY javasChanged)  // baixados pelo launcher
    Q_PROPERTY(bool javaDownloader READ javaDownloader CONSTANT)
    Q_PROPERTY(QVariantList languages READ languages NOTIFY languagesChanged)
    Q_PROPERTY(int totalRamMiB READ totalRamMiB CONSTANT)
    Q_PROPERTY(QString version READ version CONSTANT)
    Q_PROPERTY(bool canUpdate READ canUpdate CONSTANT)  // só nos pacotes publicados (CI)
   public:
    explicit QmlPrefs(QObject* parent = nullptr);
    static void registerUiSettings();  // chama antes de carregar o QML

    QString coverSize() const;
    QString newsPosition() const;
    bool heroTint() const;
    QVariantList javas() const { return m_javas; }
    bool javasLoading() const { return m_javasLoading; }
    QVariantList managedJavas() const { return m_managed; }
    bool javaDownloader() const;
    QVariantList languages() const;
    int totalRamMiB() const;
    QString version() const;
    bool canUpdate() const;
    Q_INVOKABLE void checkUpdate();

    Q_INVOKABLE QVariantMap values() const;
    Q_INVOKABLE QString save(const QVariantMap& v);  // "" = salvou; senão o problema
    Q_INVOKABLE void loadJavas();
    Q_INVOKABLE QString browseJava();
    Q_INVOKABLE QString browseDir(const QString& current);
    Q_INVOKABLE QString testJava(const QString& path);  // roda o java e devolve a versão (ou o erro)
    Q_INVOKABLE QString downloadJava(int major);        // baixa Java <major> do meta do Prism (mesma fonte do automático)
    Q_INVOKABLE void removeManagedJava(const QString& path);
    Q_INVOKABLE void openFolder(const QString& which);  // "data", "instances", "java", "skins", "icons", "mods"
    Q_INVOKABLE QString absPath(const QString& path) const;

   signals:
    void uiChanged();
    void javasChanged();
    void languagesChanged();
    void saved();
    void message(const QString& text);

   private:
    void readJavas();
    QVariantList m_javas, m_managed;
    bool m_javasLoading = false;
};
