import QtQuick 2.15
import calamares.slideshow 1.0

Presentation {
    id: presentation
    width: 600
    height: 400

    function onActivate() {}
    function onLeave() {}

    Slide {
        Rectangle {
            anchors.fill: parent
            color: "#0d1117"

            Column {
                anchors.centerIn: parent
                spacing: 18

                Image {
                    source: "/usr/share/pixmaps/geniusros-logo.svg"
                    width: 112
                    height: 112
                    fillMode: Image.PreserveAspectFit
                    anchors.horizontalCenter: parent.horizontalCenter
                }

                Text {
                    text: qsTr("Installing GeniusROS")
                    color: "#e6edf3"
                    font.pixelSize: 24
                    font.bold: true
                    anchors.horizontalCenter: parent.horizontalCenter
                }

                Text {
                    text: qsTr("Ubuntu 26.04 LTS foundation with GNOME, ZRAM, AppArmor, and adaptive resource management.")
                    color: "#8b949e"
                    font.pixelSize: 14
                    width: 440
                    wrapMode: Text.WordWrap
                    horizontalAlignment: Text.AlignHCenter
                    anchors.horizontalCenter: parent.horizontalCenter
                }
            }
        }
    }
}
