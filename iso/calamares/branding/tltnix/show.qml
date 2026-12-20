// TLTnix install slideshow. Shown while the system installs and repeats until
// it is done. The slides follow the choices made in the installer (desktop,
// color scheme, apps), read from Calamares' global storage.
import QtQuick 2.0
import calamares.slideshow 1.0
import io.calamares.core 1.0
import "schemes.js" as Schemes

Presentation {
    id: presentation
    loopSlides: true

    // Fill the whole slideshow area, not just the slide box.
    Rectangle { anchors.fill: parent; color: "#181926"; z: -1 }

    // The slideshow is loaded when the installer starts, before anything is
    // picked, and global storage doesn't notify changes: re-read the choices
    // when the install step shows the slides, and on every slide change.
    property int refresh: 0
    onActivatedInCalamaresChanged: refresh++

    Timer {
        interval: 14000
        running: presentation.activatedInCalamares
        repeat: true
        onTriggered: { presentation.refresh++; presentation.goToNextSlide() }
    }

    // ---- the installer's choices
    function choice(key, fallback) {
        var unused = presentation.refresh   // re-evaluate when refresh changes
        var v = Global.value(key)
        if (v === undefined || v === null)
            return fallback
        if (Array.isArray(v))
            v = v.length ? v[0] : fallback
        v = String(v)
        return v === "" ? fallback : v
    }
    readonly property string desktop: choice("packagechooser_desktop", "hyprland")
    readonly property string mode: choice("packagechooser_theme", "dark")
    readonly property string scheme: choice("packagechooser_colorscheme", "catppuccin-macchiato-mauve")
    readonly property string terminal: choice("packagechooser_terminal", "default")
    readonly property string editor: choice("packagechooser_editor", "default")
    readonly property string browser: choice("packagechooser_browser", "firefox")
    readonly property string fileManager: choice("packagechooser_filemanager", "default")
    readonly property string ai: choice("packagechooser_ai", "none")
    readonly property string hostName: choice("hostname", "your-computer")

    readonly property bool tiling: ["hyprland", "niri", "sway"].indexOf(desktop) >= 0

    readonly property var desktopNames: ({
        hyprland: "Hyprland + Noctalia", niri: "Niri + Noctalia", sway: "Sway + Noctalia",
        plasma: "KDE Plasma", cosmic: "COSMIC", xfce: "Xfce", cinnamon: "Cinnamon"
    })
    readonly property var appNames: ({
        kitty: "kitty", ghostty: "Ghostty", alacritty: "Alacritty", wezterm: "WezTerm", konsole: "Konsole",
        kate: "Kate", vscode: "VS Code", neovim: "Neovim",
        firefox: "Firefox", vivaldi: "Vivaldi", brave: "Brave", "google-chrome": "Google Chrome",
        chromium: "Chromium", zen: "Zen",
        thunar: "Thunar", dolphin: "Dolphin", nautilus: "Nautilus", nemo: "Nemo"
    })
    function app(id) { return appNames[id] || id }
    function desktopName() { return desktopNames[desktop] || desktop }
    function schemeName() { return Schemes.names[scheme] || scheme }
    function modeName() { return mode === "light" ? "Light" : "Dark" }
    function terminalName() {
        if (terminal !== "default")
            return app(terminal)
        return ({ plasma: "Konsole", cosmic: "COSMIC Terminal", xfce: "Xfce Terminal", cinnamon: "GNOME Terminal" })[desktop] || "kitty"
    }
    function editorName() {
        if (editor !== "default")
            return app(editor)
        return ({ plasma: "Kate", cosmic: "COSMIC Edit", xfce: "Mousepad", cinnamon: "Xed" })[desktop] || "Kate"
    }
    function fileManagerName() {
        if (fileManager !== "default")
            return app(fileManager)
        return ({ plasma: "Dolphin", cosmic: "COSMIC Files", cinnamon: "Nemo" })[desktop] || "Thunar"
    }

    // ---- "Getting around": keys for the tiling desktops, places for the others
    readonly property var keys: ({
        hyprland: [
            ["Super + Enter", "Terminal"],
            ["Super + Shift + Enter", "App launcher"],
            ["Super + W", "Web browser"],
            ["Super + T", "File manager"],
            ["Super + Alt + T", "TLTnix Theme (colors)"],
            ["Super + Q", "Close window"],
            ["Super + 1–9", "Workspaces (+Shift moves the window)"],
            ["Super + V", "Clipboard history"],
            ["Super + S", "Screenshot"],
            ["Super + Shift + K", "Search every shortcut"]
        ],
        niri: [
            ["Super + Enter", "Terminal"],
            ["Super + Shift + Enter", "App launcher"],
            ["Super + W", "Web browser"],
            ["Super + T", "File manager"],
            ["Super + Alt + T", "TLTnix Theme (colors)"],
            ["Super + Q", "Close window"],
            ["Super + O", "Overview of all windows"],
            ["Super + ← / →", "Scroll between windows"],
            ["Super + 1–9", "Workspaces (+Shift moves the window)"],
            ["Super + Shift + /", "Show every shortcut"]
        ],
        sway: [
            ["Super + Enter", "Terminal"],
            ["Super + Shift + Enter", "App launcher"],
            ["Super + W", "Web browser"],
            ["Super + T", "File manager"],
            ["Super + Alt + T", "TLTnix Theme (colors)"],
            ["Super + Q", "Close window"],
            ["Super + F", "Fullscreen"],
            ["Super + Shift + F", "Float / tile window"],
            ["Super + 1–9", "Workspaces (+Shift moves the window)"],
            ["Super + Shift + S", "Screenshot"]
        ]
    })
    readonly property var places: ({
        plasma: "The <b>start menu</b> is at the bottom left; <b>System Settings</b> is in it.<br/>" +
                "Your colors are the <b>" +
                (scheme === "catppuccin-macchiato-mauve"
                 ? (mode === "light" ? "Catppuccin Latte Mauve" : "Catppuccin Macchiato Mauve")
                 : "TLTnix " + schemeName()) +
                "</b> global theme (System Settings → Colors &amp; Themes),<br/>" +
                "and Konsole has matching TLTnix colors. Folders open in <b>" + fileManagerName() + "</b>.",
        cosmic: "Press <b>Super</b> for the launcher; the dock is at the bottom.<br/>" +
                "<b>Super + T</b> opens a terminal, <b>Super + F</b> your files.<br/>" +
                "<b>Settings → Desktop → Appearance</b> has COSMIC's own look options.<br/>" +
                "Folders open in <b>" + fileManagerName() + "</b>.",
        xfce: "The <b>Applications</b> menu is at the top left, app shortcuts are in the dock at the bottom.<br/>" +
              "<b>Settings Manager</b> (in the menu) has every Xfce setting.<br/>" +
              "The panels use your color scheme. Folders open in <b>" + fileManagerName() + "</b>.",
        cinnamon: "The <b>menu</b> is at the bottom left; <b>System Settings</b> is in it.<br/>" +
                  "Your apps use your color scheme; the panel keeps Cinnamon's own look.<br/>" +
                  "Folders open in <b>" + fileManagerName() + "</b>."
    })

    // 1. What is happening
    TSlide {
        picture: "images/" + presentation.desktop + ".jpg"
        pictureShare: 0.55
        heading: "Installing TLTnix"
        body: "Setting up <b>" + presentation.desktopName() + "</b> with <b>" + presentation.schemeName() +
              "</b> (" + presentation.modeName() + ").<br/>" +
              "TLTnix downloads and builds your whole system, so this takes a while.<br/>" +
              "These slides keep going until it is done.<br/><br/>" +
              "<i>TLTnix is offered, customized and created by <b>The Linux Tube</b>.</i>"
    }

    // 2. Getting around this desktop
    TSlide {
        heading: presentation.tiling ? "Getting around " + presentation.desktopName()
                                     : "Finding your way in " + presentation.desktopName()
        body: presentation.tiling
              ? "Everything is a keyboard shortcut away. <b>Super</b> is the Windows key."
              : (presentation.places[presentation.desktop] || "")

        Grid {
            visible: presentation.tiling
            anchors.horizontalCenter: parent.horizontalCenter
            columns: 2
            columnSpacing: 18
            rowSpacing: 3
            // two cells per row: the keys, then what they do
            Repeater {
                model: presentation.tiling ? presentation.keys[presentation.desktop].length * 2 : 0
                delegate: Text {
                    readonly property var row: presentation.keys[presentation.desktop][Math.floor(index / 2)]
                    text: index % 2 === 0 ? row[0] : row[1]
                    color: index % 2 === 0 ? "#c6a0f6" : "#cad3f5"
                    font.pixelSize: 13
                    font.bold: index % 2 === 0
                    horizontalAlignment: index % 2 === 0 ? Text.AlignRight : Text.AlignLeft
                    width: index % 2 === 0 ? 170 : 260
                }
            }
        }
    }

    // 3. Colors and the theme switcher
    TSlide {
        picture: "images/schemes/" + presentation.scheme + ".jpg"
        pictureShare: 0.5
        heading: "Change your colors any time"
        body: "Open <b>TLTnix Theme</b>" +
              (presentation.tiling ? " with <b>Super + Alt + T</b> or" : "") +
              " from your app menu.<br/>" +
              "Pick any of the 135 color schemes and Dark or Light, then press <b>Apply</b>.<br/>" +
              "It asks for your password, updates the whole system, and your " +
              (presentation.desktop === "cosmic"
               ? "apps switch<br/>to the new colors. COSMIC's own panel and dock keep COSMIC's look;<br/>" +
                 "change those in Settings → Desktop → Appearance."
               : "desktop<br/>and apps switch to the new colors.")
    }

    // 4. The apps that were picked
    TSlide {
        heading: "Your apps are ready"
        body: "Terminal: <b>" + presentation.terminalName() + "</b> &nbsp;·&nbsp; " +
              "Editor: <b>" + presentation.editorName() + "</b><br/>" +
              "Browser: <b>" + presentation.app(presentation.browser) + "</b> &nbsp;·&nbsp; " +
              "Files: <b>" + presentation.fileManagerName() + "</b><br/><br/>" +
              "They are set as your defaults and follow your color scheme." +
              (presentation.ai !== "none"
               ? "<br/><br/>Your <b>local AI</b> runs on this computer: open <b>http://localhost:8080</b><br/>" +
                 "in the browser to chat. It can search the web" +
                 (presentation.ai === "localai-images" ? " and make pictures" : "") +
                 ". The first start downloads the models."
               : "")
    }

    // 5. Changing the system
    TSlide {
        heading: "Change anything, safely"
        body: "Your whole system is described in <b>~/tltnix</b>.<br/>" +
              "Your own settings are in <b>~/tltnix/hosts/" + presentation.hostName + "/variables.nix</b>,<br/>" +
              "extra programs go in <b>host-packages.nix</b> next to it.<br/>" +
              "Edit, then run <b>rebuild</b> in a terminal to apply.<br/><br/>" +
              "Something went wrong? Pick an earlier version in the boot menu<br/>" +
              "and you are back exactly where you were."
    }

    // 6. Handy tools
    TSlide {
        heading: "Handy tools"
        body: "<b>tcli</b> in a terminal: system tools (update, clean up, rebuild and more).<br/>" +
              "<b>fastfetch</b>: a quick summary of your system.<br/>" +
              (presentation.desktop === "hyprland"
               ? "<b>Super + Ctrl + C</b>: cheatsheets &nbsp;·&nbsp; <b>Super + Shift + K</b>: search every shortcut.<br/>"
               : "") +
              (presentation.tiling
               ? "The bar at the top is <b>Noctalia</b>: click it for Wi-Fi, sound, notifications,<br/>" +
                 "the wallpaper picker and settings."
               : "")
    }

    // 7. Thanks
    TSlide {
        picture: "tltnix-logo.png"
        pictureShare: 0.38
        heading: "Thanks for choosing TLTnix!"
        body: "TLTnix comes straight from the mind of <b>The Linux Tube</b>:<br/>" +
              "offered, customized and created for you.<br/>" +
              "We hope you enjoy it as much as we enjoyed making it.<br/><br/>" +
              "News, help and the source code:<br/>" +
              "<b>github.com/thelinutubetltos/tltnix</b>"
    }
}
