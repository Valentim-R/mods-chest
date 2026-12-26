// Caixa do design system "Pixel Minecraft" (issue #2, inspirado na Ore UI): canto em degrau + bisel.
import QtQuick

Item {
    id: box
    property string tone: "card"
    property bool hot: false            // mouse em cima
    property bool down: false           // apertado: bisel invertido
    property int px: tone === "field" ? 3 : 4   // degrau (cartão grande de instância usa 5)
    // Ordem das quatro cores: contorno, superfície, luz e sombra.
    // Os botões do Figcraft têm a mesma proporção de luz e sombra em cada estado.
    function button(normal, hover, pressed) {
        const color = down ? pressed : hot ? hover : normal
        return [Theme.c.edge, color, Qt.tint(color, Qt.rgba(1, 1, 1, .21)),
                Qt.tint(color, Qt.rgba(8 / 255, 6 / 255, 25 / 255, .38))]
    }
    // Nas cores do sistema a luz e a sombra saem da própria superfície.
    function bevel(edge, color) {
        const dark = Theme.c.onSurface.hslLightness > .5
        return [edge, color, Qt.tint(color, Qt.rgba(1, 1, 1, dark ? .11 : .6)), Qt.tint(color, Qt.rgba(0, 0, 0, dark ? .34 : .13))]
    }
    function systemTone(c) {
        switch (tone) {
        case "disabled": return bevel(c.edge, c.disabled)
        case "field": { const b = bevel(c.fieldEdge, hot ? c.surfaceContainer : c.field); return [b[0], b[1], b[3], b[2]] }
        case "selected": return bevel(c.edge, hot ? c.controlHover : c.primaryContainer)
        case "skin": return bevel(c.selectionEdge, hot ? c.controlHover : c.primaryContainer)
        case "support": return bevel(c.edge, hot ? c.surfaceContainerHighest : c.surfaceContainerHigh)
        case "installed": return bevel(c.edge, c.secondaryContainer)
        case "warning": return bevel(c.edge, c.errorContainer)
        default: return bevel(c.edge, hot ? c.surfaceContainerHigh : c.surfaceContainer)
        }
    }
    readonly property var t: {
        const c = Theme.c
        if (Theme.fromSystem && !["primary", "control", "alternate", "danger"].includes(tone)) return systemTone(c)
        switch (tone) {
        case "primary": return button(c.action, c.actionHover, c.actionPressed)
        case "control": return button(c.primaryContainer, c.controlHover, c.controlPressed)
        case "alternate": return button(c.success, c.successHover, c.successPressed)
        case "danger": return button(c.error, c.errorHover, c.errorPressed)
        case "disabled": return [c.edge, c.disabled, "#3C354E", "#1B1929"]
        case "field": return [c.fieldEdge, hot ? c.surfaceContainer : c.field, "#090716", "#403652"]
        case "selected": return [c.edge, hot ? c.controlHover : c.primaryContainer, c.surfaceBright, "#261D42"]
        case "skin": return ["#7451C2", hot ? c.controlHover : c.primaryContainer, "#8C6CCF", "#2A204A"]
        case "support": return [c.edge, hot ? c.surfaceContainerHighest : c.surfaceContainerHigh, "#46415C", "#151222"]
        case "installed": return [c.edge, c.secondaryContainer, "#48405F", "#19152B"]
        case "warning": return [c.edge, c.errorContainer, "#67304B", "#261424"]
        default: return [c.edge, hot ? c.surfaceContainerHigh : c.surfaceContainer, "#332C46", "#110E1E"]
        }
    }
    readonly property color face: t[1]
    readonly property color hi: down ? t[3] : t[2]
    readonly property color lo: down ? t[2] : t[3]

    Rectangle { x: box.px; width: box.width - 2 * box.px; height: box.height; color: box.t[0] }
    Rectangle { y: box.px; width: box.width; height: box.height - 2 * box.px; color: box.t[0] }
    Rectangle { x: box.px; y: box.px; width: box.width - 2 * box.px; height: box.height - 2 * box.px; color: box.face }
    Rectangle { x: 2 * box.px; y: box.px; width: box.width - 4 * box.px; height: box.px; color: box.hi }
    Rectangle { x: box.px; y: 2 * box.px; width: box.px; height: box.height - 4 * box.px; color: box.hi }
    Rectangle { x: 2 * box.px; y: box.height - 2 * box.px; width: box.width - 4 * box.px; height: box.px; color: box.lo }
    Rectangle { x: box.width - 2 * box.px; y: 2 * box.px; width: box.px; height: box.height - 4 * box.px; color: box.lo }
}
