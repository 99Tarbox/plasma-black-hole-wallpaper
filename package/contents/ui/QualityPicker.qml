import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

// Asked once per monitor, before any heavy drawing. A window of its own, because desktop icons sit above the wallpaper and take its clicks.
Window {
    id: win
    property string monitor
    property int suggested: 0          // 1 high, 2 medium, 3 light
    signal chosen(int quality)
    signal dismissed()
    title: "Black Hole wallpaper"
    width: Math.ceil(box.implicitWidth + 4 * Kirigami.Units.gridUnit)
    height: Math.ceil(box.implicitHeight + 3 * Kirigami.Units.gridUnit)
    minimumWidth: width; minimumHeight: height
    color: Kirigami.Theme.backgroundColor
    onClosing: win.dismissed()

    ColumnLayout {
        id: box
        anchors.centerIn: parent
        spacing: Kirigami.Units.largeSpacing
        Kirigami.Heading { text: "Choose a quality for monitor " + win.monitor }
        QQC2.Label {
            Layout.preferredWidth: Kirigami.Units.gridUnit * 26
            wrapMode: Text.WordWrap
            text: "The black hole is drawn live on your graphics card, so pick what your computer can handle. You can change it later in the wallpaper settings."
        }
        Repeater {
            model: [ { name: "High", info: "Sharpest. For a strong graphics card." },
                     { name: "Medium", info: "A little softer, much less work. For mid-range cards." },
                     { name: "Light", info: "Softer, at 20 frames a second. For built-in or older graphics." } ]
            delegate: QQC2.Button {
                id: choice
                required property int index
                required property var modelData
                objectName: "choice" + (index + 1)
                readonly property bool best: win.suggested === index + 1
                Layout.fillWidth: true
                highlighted: best
                text: modelData.name + (best ? " (suggested for this computer)" : "") + "\n" + modelData.info
                Accessible.name: text
                onClicked: win.chosen(index + 1)
            }
        }
    }
}
