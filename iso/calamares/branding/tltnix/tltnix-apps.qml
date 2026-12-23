// TLTnix installer "Apps" page (notesqml@apps). On the full desktops
// (Plasma, COSMIC, Xfce, Cinnamon) it shows the terminal, text editor and
// file manager that come with that desktop: nothing to pick, they're made to
// work together. On the tiling desktops (Hyprland, Niri, Sway), which come
// with none, it offers a choice for each. The choices go into global storage
// under the same keys the old packagechooser pages used, which the install
// module and the slideshow read.
import QtQuick
import io.calamares.core 1.0

Item {
    id: page
    width: 800
    height: 520

    property string desktop: "hyprland"
    readonly property bool tiling: ["hyprland", "niri", "sway"].indexOf(desktop) >= 0

    // Choices on the tiling desktops (kept when going Back and Next).
    property string terminal: "kitty"
    property string editor: "kate"
    property string fileManager: "default"

    readonly property var desktopNames: ({
        hyprland: "Hyprland", niri: "Niri", sway: "Sway",
        plasma: "KDE Plasma", cosmic: "COSMIC", xfce: "Xfce", cinnamon: "Cinnamon"
    })
    // [card image, name] for each desktop's own apps.
    readonly property var ownApps: ({
        plasma:   [["terminal-konsole", "Konsole"], ["editor-kate", "Kate"], ["filemanager-dolphin", "Dolphin"]],
        cosmic:   [["terminal-cosmic-term", "COSMIC Terminal"], ["editor-cosmic-edit", "COSMIC Edit"], ["filemanager-cosmic-files", "COSMIC Files"]],
        xfce:     [["terminal-xfce4-terminal", "Xfce Terminal"], ["editor-mousepad", "Mousepad"], ["filemanager-thunar", "Thunar"]],
        cinnamon: [["terminal-gnome-terminal", "GNOME Terminal"], ["editor-xed", "Xed"], ["filemanager-nemo", "Nemo"]]
    })
    readonly property var terminals: [["kitty", "Kitty"], ["ghostty", "Ghostty"], ["alacritty", "Alacritty"], ["wezterm", "WezTerm"], ["konsole", "Konsole"]]
    readonly property var editors: [["kate", "Kate"], ["vscode", "VS Code"], ["neovim", "Neovim"]]
    readonly property var fileManagers: [["default", "Thunar"], ["dolphin", "Dolphin"], ["nautilus", "Nautilus"], ["nemo", "Nemo"], ["luciole", "Luciole"]]

    function first(v, fallback) {
        if (v === undefined || v === null) return fallback
        if (Array.isArray(v)) v = v.length ? v[0] : fallback
        v = String(v)
        return v === "" ? fallback : v
    }
    function save() {
        if (tiling) {
            Global.insert("packagechooser_terminal", terminal)
            Global.insert("packagechooser_editor", editor)
            Global.insert("packagechooser_filemanager", fileManager)
        } else {
            Global.insert("packagechooser_terminal", "default")
            Global.insert("packagechooser_editor", "default")
            Global.insert("packagechooser_filemanager", "default")
        }
    }
    function onActivate() {
        desktop = first(Global.value("packagechooser_desktop"), "hyprland")
        save()
    }
    function onLeave() { save() }

    Rectangle { anchors.fill: parent; color: "#ffffff" }

    Column {
        anchors.fill: parent
        anchors.margins: 24
        spacing: 14

        Text {
            width: parent.width
            text: page.tiling ? "Pick your apps" : "Your apps come with " + (page.desktopNames[page.desktop] || page.desktop)
            font.pixelSize: 24; font.bold: true; color: "#24273a"
            wrapMode: Text.WordWrap
        }
        Text {
            width: parent.width
            text: page.tiling
                  ? (page.desktopNames[page.desktop] || page.desktop) + " doesn't come with these, so pick the ones you like. " +
                    "The browser is next."
                  : (page.desktopNames[page.desktop] || page.desktop) + " has its own terminal, text editor and file manager, " +
                    "made to look and work together, so there's nothing to choose here. " +
                    "You pick your browser next, and you can add any other app later from the app store."
            font.pixelSize: 15; color: "#494d64"
            wrapMode: Text.WordWrap
        }

        // ---- full desktops: their own apps, nothing to pick
        Row {
            visible: !page.tiling
            spacing: 18
            topPadding: 10
            Repeater {
                model: page.tiling ? [] : (page.ownApps[page.desktop] || [])
                delegate: Column {
                    spacing: 6
                    Rectangle {
                        width: 232; height: 131; radius: 10; clip: true
                        color: "#24273a"; border.color: "#c6a0f6"; border.width: 2
                        Image {
                            anchors.fill: parent; anchors.margins: 2
                            source: "images/apps/" + modelData[0] + ".jpg"
                            fillMode: Image.PreserveAspectCrop
                        }
                    }
                    Text {
                        width: 232; horizontalAlignment: Text.AlignHCenter
                        text: ["Terminal", "Text editor", "File manager"][index]
                        font.pixelSize: 13; color: "#6e738d"
                    }
                }
            }
        }

        // ---- tiling desktops: one row of choices per kind of app
        Repeater {
            model: page.tiling ? [["Terminal", "terminal", "terminal", page.terminals],
                                  ["Text editor", "editor", "editor", page.editors],
                                  ["File manager", "fileManager", "filemanager", page.fileManagers]] : []
            delegate: Column {
                id: group
                property string key: modelData[1]      // page property it sets
                property string prefix: modelData[2]   // card image prefix
                property var items: modelData[3]
                spacing: 6
                Text { text: modelData[0]; font.pixelSize: 15; font.bold: true; color: "#24273a" }
                Row {
                    spacing: 10
                    Repeater {
                        model: group.items
                        delegate: Rectangle {
                            id: card
                            property bool chosen: page[group.key] === modelData[0]
                            width: 136; height: 77; radius: 8; clip: true
                            color: "#24273a"
                            border.width: chosen ? 3 : 1
                            border.color: chosen ? "#8839ef" : "#cad3f5"
                            Image {
                                anchors.fill: parent; anchors.margins: card.chosen ? 3 : 1
                                source: "images/apps/" + group.prefix + "-" + (modelData[0] === "default" ? "thunar" : modelData[0]) + ".jpg"
                                fillMode: Image.PreserveAspectCrop
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: { page[group.key] = modelData[0]; page.save() }
                            }
                        }
                    }
                }
            }
        }
    }
}
