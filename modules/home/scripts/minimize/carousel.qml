// Minimized-window carousel. hypr-minimize fills in __CAROUSEL_DATA__.
// Left/Right or mouse wheel rotate, Enter or click restores, Esc closes.
import QtQuick
import Quickshell
import Quickshell.Wayland

ShellRoot {
  id: root

  readonly property var data: __CAROUSEL_DATA__
  readonly property color green: "#60a054"
  readonly property color gold: "#FFD700"
  readonly property int cardW: 460
  readonly property int cardH: 300
  property bool done: false

  function restore(addr) {
    if (done) return
    done = true
    Quickshell.execDetached(["hypr-minimize", "restore", addr])
    Qt.quit()
  }

  function close() {
    if (done) return
    done = true
    Qt.quit()
  }

  // Returns "" when the theme has no icon; callers show a letter instead
  function iconFor(cls) {
    const entry = DesktopEntries.heuristicLookup(cls)
    const name = entry && entry.icon ? entry.icon : cls.toLowerCase()
    return Quickshell.iconPath(name, true)
  }

  PanelWindow {
    id: win
    screen: {
      const s = Quickshell.screens.find(sc => sc.name === root.data.monitor)
      return s || Quickshell.screens[0]
    }
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    WlrLayershell.namespace: "hypr-minimize-carousel"
    color: "transparent"

    // Dim backdrop; clicking it closes the carousel
    Rectangle {
      id: backdrop
      anchors.fill: parent
      color: "#f00b0e0b"
      opacity: 0
      Component.onCompleted: opacity = 1
      Behavior on opacity { NumberAnimation { duration: 140 } }

      MouseArea {
        anchors.fill: parent
        onClicked: root.close()
      }
    }

    Text {
      anchors.horizontalCenter: parent.horizontalCenter
      y: parent.height / 2 - root.cardH / 2 - 90
      text: "Minimized windows"
      color: root.gold
      font.pixelSize: 30
      font.bold: true
    }

    PathView {
      id: view
      focus: true
      model: root.data.items
      readonly property int visibleCount: Math.min(count, 5)
      pathItemCount: visibleCount
      width: Math.min(parent.width - 40, visibleCount * 360 + 200)
      height: root.cardH + 120
      anchors.centerIn: parent
      preferredHighlightBegin: 0.5
      preferredHighlightEnd: 0.5
      highlightRangeMode: PathView.StrictlyEnforceRange
      highlightMoveDuration: 220
      snapMode: PathView.SnapToItem
      interactive: true

      path: Path {
        startX: 0; startY: view.height / 2
        PathAttribute { name: "itemScale"; value: 0.55 }
        PathAttribute { name: "itemZ"; value: 0 }
        PathAttribute { name: "itemOpacity"; value: 0.8 }
        PathLine { x: view.width / 2; y: view.height / 2 }
        PathAttribute { name: "itemScale"; value: 1.0 }
        PathAttribute { name: "itemZ"; value: 10 }
        PathAttribute { name: "itemOpacity"; value: 1.0 }
        PathLine { x: view.width; y: view.height / 2 }
        PathAttribute { name: "itemScale"; value: 0.55 }
        PathAttribute { name: "itemZ"; value: 0 }
        PathAttribute { name: "itemOpacity"; value: 0.8 }
      }

      Component.onCompleted: forceActiveFocus()
      Keys.onLeftPressed: decrementCurrentIndex()
      Keys.onRightPressed: incrementCurrentIndex()
      Keys.onReturnPressed: root.restore(model[currentIndex].address)
      Keys.onEnterPressed: root.restore(model[currentIndex].address)
      Keys.onSpacePressed: root.restore(model[currentIndex].address)
      Keys.onEscapePressed: root.close()

      delegate: Item {
        id: card
        required property var modelData
        required property int index
        readonly property bool isCurrent: PathView.isCurrentItem
        width: root.cardW
        height: root.cardH + 70
        scale: PathView.itemScale
        z: PathView.itemZ
        opacity: PathView.itemOpacity

        Rectangle {
          id: frame
          width: root.cardW
          height: root.cardH
          radius: 14
          color: "#1a1f1a"
          border.width: card.isCurrent ? 4 : 2
          border.color: card.isCurrent ? root.green : "#3a443a"
          clip: true

          Image {
            id: thumb
            anchors.fill: parent
            anchors.margins: 6
            source: card.modelData.thumb ? "file://" + card.modelData.thumb : ""
            fillMode: Image.PreserveAspectFit
            asynchronous: true
            smooth: true
            mipmap: true
            visible: status === Image.Ready
          }

          // Fallback when there is no snapshot: big app icon
          Image {
            id: bigIcon
            anchors.centerIn: parent
            width: 128; height: 128
            sourceSize: Qt.size(128, 128)
            source: root.iconFor(card.modelData.cls)
            visible: !thumb.visible && status === Image.Ready
          }
          Text {
            anchors.centerIn: parent
            visible: !thumb.visible && !bigIcon.visible
            text: (card.modelData.cls || "?").charAt(0).toUpperCase()
            color: root.green
            font.pixelSize: 110
            font.bold: true
          }

          // Small app icon badge in the corner
          Rectangle {
            visible: thumb.visible
            anchors { left: parent.left; bottom: parent.bottom; margins: 12 }
            width: 56; height: 56; radius: 12
            color: "#dd1a1f1a"
            border.color: root.green
            border.width: 2
            Image {
              id: badgeIcon
              anchors.centerIn: parent
              width: 40; height: 40
              sourceSize: Qt.size(40, 40)
              source: root.iconFor(card.modelData.cls)
              visible: status === Image.Ready
            }
            Text {
              anchors.centerIn: parent
              visible: !badgeIcon.visible
              text: (card.modelData.cls || "?").charAt(0).toUpperCase()
              color: root.green
              font.pixelSize: 30
              font.bold: true
            }
          }
        }

        Text {
          anchors.top: frame.bottom
          anchors.topMargin: 12
          width: root.cardW
          horizontalAlignment: Text.AlignHCenter
          text: card.modelData.title || card.modelData.cls
          color: card.isCurrent ? root.gold : "#d8d8d8"
          font.pixelSize: 22
          font.bold: card.isCurrent
          elide: Text.ElideRight
        }

        MouseArea {
          anchors.fill: frame
          cursorShape: Qt.PointingHandCursor
          onClicked: root.restore(card.modelData.address)
        }
      }

      // Mouse wheel rotates the carousel one card per notch
      WheelHandler {
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        property real acc: 0
        onWheel: event => {
          acc += event.angleDelta.y !== 0 ? event.angleDelta.y : -event.angleDelta.x
          while (acc >= 120) { view.decrementCurrentIndex(); acc -= 120 }
          while (acc <= -120) { view.incrementCurrentIndex(); acc += 120 }
        }
      }
    }

    Text {
      anchors.horizontalCenter: parent.horizontalCenter
      anchors.top: view.bottom
      anchors.topMargin: 20
      text: (view.currentIndex + 1) + " of " + view.count
            + "   ·   ← → or scroll to rotate   ·   Enter or click to restore   ·   Esc to close"
      color: "#b8b8b8"
      font.pixelSize: 18
    }
  }
}
