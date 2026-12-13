// Tela "Configurações" (Opção C v2): menu à esquerda, formulário à direita.
// Edita uma cópia (v) e só grava no "Salvar" (Prefs.save, mesma lógica das páginas antigas do Prism).
import QtQuick

FocusScope {
    id: page
    signal back()
    signal goTab(int index)
    signal toast(string msg)
    property string section: "look"
    property var orig: ({})
    property var v: ({})
    readonly property bool dirty: JSON.stringify(v) !== JSON.stringify(orig)
    readonly property var sections: [
        { id: "look", label: "Aparência" },
        { id: "java", label: "Java" },
        { id: "memory", label: "Memória" },
        { id: "folders", label: "Pastas" },
        { id: "network", label: "Rede e chaves" },
        { id: "language", label: "Idioma" },
        { id: "about", label: "Sobre" }
    ]

    function load() {
        var s = Prefs.values();
        orig = s;
        v = JSON.parse(JSON.stringify(s));
    }
    function setv(key, val) {
        var c = JSON.parse(JSON.stringify(v));
        c[key] = val;
        v = c;
    }
    function gb(mib) { return (mib / 1024).toFixed(mib % 1024 === 0 ? 0 : 1).replace(".", ",") + " GB"; }
    function save() {
        var err = Prefs.save(v);
        if (err) { toast(err); return; }
        load();
        toast("Configurações salvas.");
    }

    Keys.onEscapePressed: page.back()
    onVisibleChanged: if (visible) { forceActiveFocus(); if (!dirty) load(); }
    Component.onCompleted: load()
    onSectionChanged: if (section === "java") Prefs.loadJavas()

    TopNav { id: nav; anchors { left: parent.left; top: parent.top; leftMargin: 24; topMargin: 14 } current: 3; onLogoClicked: page.back(); onGoTab: (i) => page.goTab(i) }

    Item {
        id: body
        anchors { left: parent.left; right: parent.right; top: nav.bottom; bottom: parent.bottom; leftMargin: 24; rightMargin: 24; topMargin: 12; bottomMargin: 26 + 12 }

        // menu
        Column {
            id: menu
            width: 190
            spacing: 2
            Repeater {
                model: page.sections
                delegate: Rectangle {
                    required property var modelData
                    readonly property bool on: page.section === modelData.id
                    width: menu.width
                    height: 36
                    radius: 8
                    color: on ? Theme.c.surfaceContainerHighest : (mma.containsMouse ? Theme.c.surfaceContainer : "transparent")
                    T { anchors { left: parent.left; leftMargin: 12; verticalCenter: parent.verticalCenter } text: modelData.label; color: parent.on ? Theme.c.onSurface : Theme.c.onSurfaceVariant }
                    MouseArea { id: mma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: page.section = modelData.id }
                }
            }
        }

        Flickable {
            id: flick
            anchors { left: menu.right; leftMargin: 24; right: parent.right; top: parent.top; bottom: footer.top; bottomMargin: 8 }
            contentHeight: form.implicitHeight + 10
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            Column {
                id: form
                width: flick.width - 14

                // ================================================= aparência
                Column {
                    width: parent.width
                    visible: page.section === "look"
                    FormLine {
                        label: "Tema"
                        hint: "Segue as cores do sistema. No Linux com Caelestia, claro ou escuro, como o seu papel de parede."
                        T { text: Theme.fromCaelestia ? "Cores do Caelestia (claro ou escuro)" : "Cores padrão (escuro)"; color: Theme.c.onSurfaceVariant }
                    }
                    FormLine {
                        label: "Tamanho das capas"
                        hint: "Na prateleira da biblioteca."
                        Segmented {
                            options: ["Pequenas", "Médias", "Grandes"]
                            current: ["small", "medium", "large"].indexOf(page.v.QmlCoverSize || "medium")
                            onPicked: (i) => page.setv("QmlCoverSize", ["small", "medium", "large"][i])
                        }
                    }
                    FormLine {
                        label: "Mostrar novidades"
                        Segmented {
                            options: ["No canto", "Embaixo", "Nunca"]
                            current: ["corner", "bottom", "never"].indexOf(page.v.QmlNewsPosition || "bottom")
                            onPicked: (i) => page.setv("QmlNewsPosition", ["corner", "bottom", "never"][i])
                        }
                    }
                    FormLine {
                        label: "Fundo do destaque muda com a instância"
                        hint: "Quando a instância não tem arte de modpack."
                        Toggle { on: !!page.v.QmlHeroTint; onToggled: (x) => page.setv("QmlHeroTint", x) }
                    }
                    FormLine {
                        label: "Fechar o launcher ao jogar"
                        hint: "Volta quando o jogo fechar."
                        showDivider: false
                        Toggle { on: !!page.v.CloseAfterLaunch; onToggled: (x) => page.setv("CloseAfterLaunch", x) }
                    }
                }

                // ================================================= java
                Column {
                    width: parent.width
                    visible: page.section === "java"
                    FormLine {
                        label: "Java automático"
                        hint: "Cada versão do Minecraft pede um Java diferente (8, 17, 21...)."
                        Column {
                            spacing: 10
                            Row { spacing: 10; Toggle { anchors.verticalCenter: parent.verticalCenter; on: !!page.v.AutomaticJavaSwitch; onToggled: (x) => page.setv("AutomaticJavaSwitch", x) } T { text: "Escolher o Java certo sozinho pra cada instância"; font.pixelSize: 12 } }
                            Row {
                                spacing: 10
                                visible: Prefs.javaDownloader
                                Toggle { anchors.verticalCenter: parent.verticalCenter; on: !!page.v.AutomaticJavaDownload; onToggled: (x) => page.setv("AutomaticJavaDownload", x) }
                                T { text: "Baixar o Java que faltar na hora de jogar"; font.pixelSize: 12 }
                            }
                        }
                    }
                    FormLine {
                        label: "Java padrão"
                        hint: "Usado quando o automático está desligado ou não acha um melhor."
                        Column {
                            width: parent.width
                            spacing: 4
                            Repeater {
                                model: Prefs.javas
                                delegate: Rectangle {
                                    required property var modelData
                                    readonly property bool chosen: modelData.path === page.v.JavaPath
                                    width: Math.min(parent.width, 660)
                                    height: 34
                                    radius: 8
                                    color: chosen ? Theme.c.primaryContainer : (jma.containsMouse ? Theme.c.surfaceContainerHigh : Theme.c.surfaceContainer)
                                    T { id: jn; anchors { left: parent.left; leftMargin: 12; verticalCenter: parent.verticalCenter } text: modelData.name; font.bold: true; color: parent.chosen ? Theme.c.onPrimaryContainer : Theme.c.onSurface }
                                    Tag { id: jt; visible: modelData.managed; anchors { left: jn.right; leftMargin: 8; verticalCenter: parent.verticalCenter } text: "baixado aqui" }
                                    T {
                                        anchors { left: jt.visible ? jt.right : jn.right; leftMargin: 12; right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                                        text: modelData.path
                                        font.pixelSize: 11
                                        color: parent.chosen ? Theme.c.onPrimaryContainer : Theme.c.onSurfaceVariant
                                    }
                                    MouseArea { id: jma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: page.setv("JavaPath", modelData.path) }
                                }
                            }
                            T { visible: Prefs.javasLoading; text: "Procurando os Java instalados..."; color: Theme.c.onSurfaceVariant; font.pixelSize: 12 }
                            Row {
                                spacing: 8
                                topPadding: 4
                                Field { width: 460; placeholder: "caminho do java"; text: page.v.JavaPath || ""; onEdited: page.setv("JavaPath", text) }
                                Btn { text: "Procurar..."; onClicked: { var p = Prefs.browseJava(); if (p) page.setv("JavaPath", p); } }
                                Btn { text: "Atualizar lista"; onClicked: Prefs.loadJavas() }
                            }
                        }
                    }
                    FormLine {
                        label: "Baixar Java"
                        hint: "Da mesma fonte que o Prism usa (Mojang/Adoptium). Fica na pasta do launcher."
                        visible: Prefs.javaDownloader
                        Column {
                            spacing: 8
                            Row {
                                spacing: 8
                                Repeater {
                                    model: [8, 17, 21, 25]
                                    delegate: Btn {
                                        required property int modelData
                                        text: "Java " + modelData
                                        enabledLook: !Tasks.running
                                        onClicked: { var e = Prefs.downloadJava(modelData); if (e) page.toast(e); }
                                    }
                                }
                            }
                            T { text: "Java 8: Minecraft até 1.16 · 17: 1.17 a 1.20.4 · 21: 1.20.5+ · 25: snapshots novos"; font.pixelSize: 11; color: Theme.c.outline }
                            Repeater {
                                model: Prefs.managedJavas
                                delegate: Row {
                                    required property var modelData
                                    spacing: 8
                                    T { anchors.verticalCenter: parent.verticalCenter; text: modelData.name + "  ·  " + modelData.path; font.pixelSize: 11; color: Theme.c.onSurfaceVariant; width: Math.min(implicitWidth, 520) }
                                    Btn { text: "Remover"; onClicked: Prefs.removeManagedJava(modelData.path) }
                                }
                            }
                        }
                    }
                    FormLine {
                        label: "Argumentos do Java"
                        hint: "Valem pra todas as instâncias. Só mexa se souber o que está fazendo."
                        showDivider: false
                        Rectangle {
                            width: Math.min(parent.width, 660)
                            height: 70
                            radius: 8
                            color: Theme.c.surfaceContainer
                            border.width: 1
                            border.color: argsEdit.activeFocus ? Theme.c.primary : Theme.c.outlineVariant
                            TextEdit {
                                id: argsEdit
                                anchors { fill: parent; margins: 10 }
                                wrapMode: TextEdit.WrapAnywhere
                                color: Theme.c.onSurface
                                selectionColor: Theme.c.primaryContainer
                                font.family: Theme.font
                                font.pixelSize: 12
                                selectByMouse: true
                                clip: true
                                text: page.v.JvmArgs || ""
                                onTextChanged: if (activeFocus) page.setv("JvmArgs", text)
                            }
                            T { anchors { left: parent.left; top: parent.top; margins: 10 } visible: argsEdit.text === "" && argsEdit.preeditText === ""; text: "ex.: -XX:+UseG1GC"; color: Theme.c.outline; font.pixelSize: 12 }
                        }
                    }
                }

                // ================================================= memória
                Column {
                    width: parent.width
                    visible: page.section === "memory"
                    FormLine {
                        label: "Memória padrão"
                        hint: "Quanto cada instância pode usar (a não ser que ela tenha a própria). Modpack grande: 6 a 10 GB."
                        Column {
                            spacing: 12
                            Row {
                                spacing: 14
                                Slide {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 320
                                    from: 512
                                    to: Math.max(1024, Math.floor(Prefs.totalRamMiB / 512) * 512)
                                    step: 512
                                    value: page.v.MaxMemAlloc || 4096
                                    onMoved: (x) => page.setv("MaxMemAlloc", x)
                                }
                                T { anchors.verticalCenter: parent.verticalCenter; text: page.gb(page.v.MaxMemAlloc || 0); font.bold: true }
                                T {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "de " + page.gb(Prefs.totalRamMiB) + " do PC"
                                    color: (page.v.MaxMemAlloc || 0) > Prefs.totalRamMiB * 0.75 ? Theme.c.error : Theme.c.onSurfaceVariant
                                    font.pixelSize: 12
                                }
                            }
                            Row {
                                spacing: 10
                                T { anchors.verticalCenter: parent.verticalCenter; text: "Mínima"; color: Theme.c.onSurfaceVariant; font.pixelSize: 12 }
                                Field {
                                    width: 100
                                    text: String(page.v.MinMemAlloc || 512)
                                    validator: IntValidator { bottom: 128; top: 1048576 }
                                    onEdited: if (input.acceptableInput) page.setv("MinMemAlloc", parseInt(text))
                                }
                                T { anchors.verticalCenter: parent.verticalCenter; text: "MB"; color: Theme.c.onSurfaceVariant; font.pixelSize: 12 }
                            }
                        }
                    }
                    FormLine {
                        label: "Janela do jogo"
                        hint: "Tamanho padrão quando o Minecraft abre."
                        showDivider: false
                        Row {
                            spacing: 10
                            Field { width: 90; horizontalAlignment: TextInput.AlignHCenter; text: String(page.v.MinecraftWinWidth || 854); validator: IntValidator { bottom: 1; top: 65535 } onEdited: if (input.acceptableInput) page.setv("MinecraftWinWidth", parseInt(text)) }
                            T { anchors.verticalCenter: parent.verticalCenter; text: "x"; color: Theme.c.onSurfaceVariant }
                            Field { width: 90; horizontalAlignment: TextInput.AlignHCenter; text: String(page.v.MinecraftWinHeight || 480); validator: IntValidator { bottom: 1; top: 65535 } onEdited: if (input.acceptableInput) page.setv("MinecraftWinHeight", parseInt(text)) }
                            Item { width: 10; height: 1 }
                            Toggle { anchors.verticalCenter: parent.verticalCenter; on: !!page.v.LaunchMaximized; onToggled: (x) => page.setv("LaunchMaximized", x) }
                            T { anchors.verticalCenter: parent.verticalCenter; text: "Abrir maximizada"; font.pixelSize: 12 }
                        }
                    }
                }

                // ================================================= pastas
                Column {
                    width: parent.width
                    visible: page.section === "folders"
                    Repeater {
                        model: [
                            { k: "InstanceDir", l: "Instâncias", h: "Onde ficam os jogos/modpacks.", o: "instances" },
                            { k: "CentralModsDir", l: "Mods (cache)", h: "Cópia central dos mods baixados.", o: "mods" },
                            { k: "IconsDir", l: "Ícones", h: "", o: "icons" },
                            { k: "SkinsDir", l: "Skins", h: "", o: "skins" },
                            { k: "JavaDir", l: "Java baixado", h: "Onde o launcher guarda os Java que baixa.", o: "java" },
                            { k: "DownloadsDir", l: "Downloads", h: "Onde procurar mods bloqueados do CurseForge.", o: "" }
                        ]
                        delegate: FormLine {
                            required property var modelData
                            label: modelData.l
                            hint: modelData.h
                            Row {
                                spacing: 8
                                Field { width: Math.max(260, parent.parent.width - 230); text: page.v[modelData.k] || ""; onEdited: page.setv(modelData.k, text) }
                                Btn { text: "Escolher..."; onClicked: { var d = Prefs.browseDir(page.v[modelData.k] || ""); if (d) page.setv(modelData.k, d); } }
                                Btn { text: "Abrir"; onClicked: Prefs.openFolder(modelData.o || Prefs.absPath(page.v[modelData.k] || "")) }
                            }
                        }
                    }
                    T { width: parent.width; topPadding: 12; text: "Caminho relativo = dentro da pasta do launcher. Mudar a pasta de instâncias não move nada: copie antes."; font.pixelSize: 11; color: Theme.c.outline; wrapMode: Text.WordWrap; elide: Text.ElideNone }
                }

                // ================================================= rede
                Column {
                    width: parent.width
                    visible: page.section === "network"
                    FormLine {
                        label: "Proxy"
                        hint: "Quase ninguém precisa. \"Do sistema\" usa o do computador."
                        Column {
                            spacing: 10
                            Segmented {
                                readonly property var keys: ["None", "Default", "HTTP", "SOCKS5"]
                                options: ["Nenhum", "Do sistema", "HTTP", "SOCKS5"]
                                current: Math.max(0, keys.indexOf(page.v.ProxyType || "None"))
                                onPicked: (i) => page.setv("ProxyType", keys[i])
                            }
                            Column {
                                spacing: 8
                                visible: page.v.ProxyType === "HTTP" || page.v.ProxyType === "SOCKS5"
                                Row {
                                    spacing: 8
                                    Field { width: 300; placeholder: "endereço"; text: page.v.ProxyAddr || ""; onEdited: page.setv("ProxyAddr", text) }
                                    Field { width: 90; placeholder: "porta"; text: String(page.v.ProxyPort || ""); validator: IntValidator { bottom: 1; top: 65535 } onEdited: if (input.acceptableInput) page.setv("ProxyPort", parseInt(text)) }
                                }
                                Row {
                                    spacing: 8
                                    Field { width: 194; placeholder: "usuário (opcional)"; text: page.v.ProxyUser || ""; onEdited: page.setv("ProxyUser", text) }
                                    Field { width: 194; placeholder: "senha (opcional)"; text: page.v.ProxyPass || ""; input.echoMode: TextInput.Password; onEdited: page.setv("ProxyPass", text) }
                                }
                            }
                        }
                    }
                    FormLine {
                        label: "Downloads ao mesmo tempo"
                        hint: "Mais = mais rápido em internet boa."
                        Row {
                            spacing: 14
                            Slide { anchors.verticalCenter: parent.verticalCenter; width: 220; from: 1; to: 20; step: 1; value: page.v.NumberOfConcurrentDownloads || 6; onMoved: (x) => page.setv("NumberOfConcurrentDownloads", x) }
                            T { anchors.verticalCenter: parent.verticalCenter; text: String(page.v.NumberOfConcurrentDownloads || 6); font.bold: true }
                        }
                    }
                    FormLine {
                        label: "Chaves de API"
                        hint: "Vazio = usa as do Prism. Só troque se tiver as suas."
                        showDivider: false
                        Column {
                            spacing: 8
                            Repeater {
                                model: [
                                    { k: "MSAClientIDOverride", l: "ID do app Microsoft (login)" },
                                    { k: "FlameKeyOverride", l: "Chave do CurseForge" },
                                    { k: "ModrinthToken", l: "Token do Modrinth (opcional)" }
                                ]
                                delegate: Column {
                                    required property var modelData
                                    spacing: 4
                                    T { text: modelData.l; font.pixelSize: 12; color: Theme.c.onSurfaceVariant }
                                    Field { width: 460; text: page.v[modelData.k] || ""; input.echoMode: modelData.k === "MSAClientIDOverride" ? TextInput.Normal : TextInput.Password; onEdited: page.setv(modelData.k, text) }
                                }
                            }
                        }
                    }
                }

                // ================================================= idioma
                Column {
                    width: parent.width
                    visible: page.section === "language"
                    FormLine {
                        label: "Idioma"
                        hint: "Vale pras mensagens do motor e telas antigas do Prism. A interface nova é em português."
                        showDivider: false
                        Flow {
                            width: parent.width
                            spacing: 6
                            Repeater {
                                model: page.section === "language" ? Prefs.languages : []
                                delegate: Rectangle {
                                    required property var modelData
                                    readonly property bool chosen: modelData.key === page.v.Language
                                    width: ln.implicitWidth + 24; height: 32; radius: 8
                                    color: chosen ? Theme.c.primaryContainer : (lma.containsMouse ? Theme.c.surfaceContainerHigh : Theme.c.surfaceContainer)
                                    T { id: ln; anchors.centerIn: parent; text: modelData.name; font.pixelSize: 12; color: parent.chosen ? Theme.c.onPrimaryContainer : Theme.c.onSurface }
                                    MouseArea { id: lma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: page.setv("Language", modelData.key) }
                                }
                            }
                        }
                    }
                }

                // ================================================= sobre
                Column {
                    width: parent.width
                    visible: page.section === "about"
                    FormLine {
                        label: Launcher.appName
                        hint: "Launcher de Minecraft com interface nova. Software livre (GPL-3.0)."
                        Column {
                            spacing: 8
                            T { text: "Versão " + Prefs.version + " · baseado no Prism Launcher 11.1.1"; color: Theme.c.onSurfaceVariant }
                            T {
                                width: 620
                                wrapMode: Text.WordWrap
                                elide: Text.ElideNone
                                font.pixelSize: 11
                                color: Theme.c.outline
                                text: "Mod's Chest é um fork do Prism Launcher (prismlauncher.org), que veio do PolyMC e do MultiMC.\n"
                                    + "© 2022-2026 Prism Launcher Contributors · © 2021-2022 PolyMC Contributors · © 2012-2021 MultiMC Contributors.\n"
                                    + "Distribuído sob a licença GPL-3.0: você pode usar, estudar, mudar e repassar, mantendo a mesma licença e o código aberto.\n"
                                    + "Não é afiliado ao Prism Launcher, à Mojang ou à Microsoft."
                            }
                            Row {
                                spacing: 8
                                Btn { visible: Prefs.canUpdate; text: "Procurar atualização"; onClicked: Prefs.checkUpdate() }
                                Btn { text: "Abrir pasta do launcher"; onClicked: Prefs.openFolder("data") }
                                Btn { text: "Interface antiga"; onClicked: Launcher.openClassic() }
                                Btn { text: "Todas as opções (tela antiga)"; onClicked: Launcher.openSettings() }
                            }
                        }
                    }
                }
            }
        }
        Scroll { target: flick }

        Item {
            id: footer
            anchors { left: flick.left; right: parent.right; bottom: parent.bottom }
            height: 44
            Row {
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                spacing: 8
                visible: page.dirty
                T { anchors.verticalCenter: parent.verticalCenter; text: "Mudanças não salvas"; color: Theme.c.onSurfaceVariant; font.pixelSize: 12 }
                Btn { text: "Desfazer"; onClicked: page.load() }
                Btn { primary: true; text: "Salvar"; onClicked: page.save() }
            }
        }
    }
}
