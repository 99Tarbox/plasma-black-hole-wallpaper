import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

Kirigami.FormLayout {
    id: root
    twinFormLayouts: parentLayout
    property alias formLayout: root

    property alias cfg_Spin: spin.value
    property alias cfg_Inclination: incl.value
    property alias cfg_Roll: roll.value
    property alias cfg_Temperature: temp.value
    property alias cfg_Speed: speed.value
    property alias cfg_Exposure: expo.value
    property alias cfg_OledMode: oled.checked
    property alias cfg_StarVisit: star.checked
    property alias cfg_OledSoft: oledSoft.checked
    property alias cfg_LowMemory: lowMemory.checked
    property alias cfg_ShiftX: sx.value
    property alias cfg_ShiftY: sy.value
    property alias cfg_Fps: fps.value
    property alias cfg_Quality: quality.currentIndex
    property alias cfg_PauseWhenCovered: pause.checked
    property alias cfg_PauseMode: mode.currentIndex

    component Slide: RowLayout {
        property alias value: s.value
        property alias from: s.from
        property alias to: s.to
        property int digits: 0
        property string unit: ""
        QQC2.Slider { id: s; Layout.preferredWidth: Kirigami.Units.gridUnit * 14 }
        QQC2.Label { text: s.value.toFixed(parent.digits) + parent.unit; Layout.preferredWidth: Kirigami.Units.gridUnit * 4 }
    }
    Slide { id: spin; Kirigami.FormData.label: "Spin (1 = maximum):"; from: 0.01; to: 0.998; digits: 2 }
    Slide { id: incl; Kirigami.FormData.label: "View angle (90 = edge-on):"; from: 5; to: 89; unit: "°" }
    Slide { id: roll; Kirigami.FormData.label: "Tilt:"; from: -90; to: 90; unit: "°" }
    Slide { id: temp; Kirigami.FormData.label: "Peak gas temperature:"; from: 3000; to: 20000; unit: " K" }
    Slide { id: expo; Kirigami.FormData.label: "Brightness:"; from: 0.1; to: 4; digits: 1 }
    QQC2.CheckBox { id: oled; text: "OLED mode (true black background)" }
    QQC2.CheckBox { id: oledSoft; enabled: oled.checked; text: "Softer: keep the glow and brighter clouds" }
    QQC2.CheckBox { id: lowMemory; text: "Low-memory mode (much less video memory on large screens)" }
    Slide { id: speed; Kirigami.FormData.label: "Speed:"; from: 0; to: 10; digits: 1 }
    QQC2.CheckBox { id: star; enabled: !lowMemory.checked; text: "Visiting star: now and then one spirals in and is torn apart" }
    Slide { id: sx; Kirigami.FormData.label: "Move left / right:"; from: -0.8; to: 0.8; digits: 2 }
    Slide { id: sy; Kirigami.FormData.label: "Move down / up:"; from: -0.5; to: 0.5; digits: 2 }
    QQC2.ComboBox {
        id: quality
        Kirigami.FormData.label: "Quality:"
        Layout.preferredWidth: Kirigami.Units.gridUnit * 20
        // the order is the saved Quality value
        model: ["Ask me on the desktop", "High (strong graphics card)", "Medium", "Light (built-in or older graphics)"]
    }
    QQC2.SpinBox { id: fps; Kirigami.FormData.label: "Frames per second:"; from: 5; to: 120 }
    QQC2.CheckBox { id: pause; Kirigami.FormData.label: "Save power:"; text: "Pause the animation when:" }
    QQC2.ComboBox {
        id: mode
        enabled: pause.checked
        Layout.preferredWidth: Kirigami.Units.gridUnit * 20
        // the order is the saved PauseMode value
        model: ["A full-screen window is on this monitor", "A maximized or full-screen window is on this monitor", "The desktop is not in focus (any window size)"]
    }
}
