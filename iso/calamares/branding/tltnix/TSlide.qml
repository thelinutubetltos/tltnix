// One slide of the TLTnix install slideshow (show.qml): an optional picture,
// a heading and a short text. `extra` holds any further items (key lists).
import QtQuick 2.0
import calamares.slideshow 1.0

Slide {
    id: slide
    property string heading: ""
    property string body: ""
    property string picture: ""
    property real pictureShare: 0.5   // part of the height the picture may use
    default property alias extra: extraArea.data

    Rectangle { anchors.fill: parent; color: "#181926" }

    Image {
        id: pic
        visible: slide.picture !== ""
        source: slide.picture
        anchors.top: parent.top
        anchors.topMargin: 14
        anchors.horizontalCenter: parent.horizontalCenter
        width: parent.width - 40
        height: visible ? parent.height * slide.pictureShare : 0
        fillMode: Image.PreserveAspectFit
        smooth: true
        asynchronous: true
    }

    Text {
        id: title
        anchors.top: pic.visible ? pic.bottom : parent.top
        anchors.topMargin: pic.visible ? 12 : 26
        anchors.horizontalCenter: parent.horizontalCenter
        width: parent.width - 50
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.WordWrap
        text: slide.heading
        color: "#c6a0f6"
        font.pixelSize: 24
        font.bold: true
    }

    Text {
        id: bodyText
        visible: slide.body !== ""
        anchors.top: title.bottom
        anchors.topMargin: 8
        anchors.horizontalCenter: parent.horizontalCenter
        width: parent.width - 60
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.WordWrap
        textFormat: Text.RichText
        text: slide.body
        color: "#cad3f5"
        font.pixelSize: 14
        lineHeight: 1.15
    }

    Item {
        id: extraArea
        anchors.top: bodyText.visible ? bodyText.bottom : title.bottom
        anchors.topMargin: 12
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: 18
    }
}
