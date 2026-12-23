// Caixa do design system "Pixel Minecraft" (issue #2, inspirado na Ore UI): canto em degrau + bisel.
// tone: "card" | "control" | "primary" | "danger" | "field"
import QtQuick

Item {
    id: box
    property string tone: "card"
    property bool hot: false            // mouse em cima
    property bool down: false           // apertado: bisel invertido
    property int px: tone === "field" ? 3 : 4   // degrau (cartão grande de instância usa 5)
    // contorno, fundo, bisel claro (cima/esquerda), bisel escuro (baixo/direita)
    readonly property var tones: ({
        card:    ["#121212", "#1D1D1D", "#2B2B2B", "#161616"],
        control: ["#101010", "#272727", "#3A3A3A", "#1C1C1D"],
        primary: ["#080619", "#32275C", "#554292", "#20183C"],
        danger:  ["#1F0B0B", "#51232B", "#853C41", "#30151C"],
        field:   ["#262626", "#101010", "#080808", "#343434"]
    })
    readonly property var t: tones[tone] || tones.card
    readonly property color face: hot ? Qt.lighter(t[1], 1.18) : t[1]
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
