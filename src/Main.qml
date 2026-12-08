import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts
import QtQuick.Shapes
import QtMultimedia

ApplicationWindow {
    id: win
    width: 1120
    height: 780
    minimumWidth: 720
    minimumHeight: 520
    visible: true
    title: "Shutter"
    // The chrome is the theme's; the picture well stays dark, as a photo app's should.
    color: theme.background

    Material.theme: theme.light ? Material.Light : Material.Dark
    Material.accent: theme.accent
    Material.background: theme.background
    Material.foreground: theme.foreground

    readonly property bool light: theme.light
    readonly property bool rightToLeft: Qt.application.layoutDirection === Qt.RightToLeft
    readonly property int radius: theme.radius
    readonly property color accent: theme.accent
    readonly property color accentForeground: theme.accentForeground
    readonly property color surface: light ? Qt.darker(theme.background, 1.04) : Qt.lighter(theme.background, 1.7)
    readonly property color border: light ? Qt.darker(theme.background, 1.16) : Qt.lighter(theme.background, 2.1)
    readonly property color control: light ? Qt.darker(theme.background, 1.08) : Qt.lighter(theme.background, 2.3)
    readonly property color controlHover: light ? Qt.darker(theme.background, 1.15) : Qt.lighter(theme.background, 2.9)
    readonly property color dim: light ? "#5d5d66" : "#9d9da6"
    readonly property color record: theme.colors.red !== undefined ? theme.colors.red : "#e5484d"
    readonly property color canvas: light ? "#0d0d0f" : "#000000"
    readonly property color canvasText: "#eeeef0"
    readonly property color canvasDim: "#a3a3ad"
    readonly property bool overlayOpen: helpDialog.opened || quitDialog.opened
    readonly property bool busy: backend.countdown > 0 || backend.state === "starting"

    readonly property var icons: ({
        camera: "M4.5 6h9a2 2 0 0 1 2 2v8a2 2 0 0 1-2 2h-9a2 2 0 0 1-2-2V8a2 2 0 0 1 2-2z M15.5 10.5l6-3.5v10l-6-3.5z",
        chevron: "M6 9l6 6 6-6",
        mirror: "M3 7l5 5-5 5z M21 7l-5 5 5 5z M12 20v2 M12 14v2 M12 8v2 M12 2v2",
        folder: "M3 7a2 2 0 0 1 2-2h4l2 2h8a2 2 0 0 1 2 2v9a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2z",
        clock: "M12 4a8 8 0 1 0 0 16 8 8 0 0 0 0-16z M12 8v4l3 2",
        help: "M9.2 9a2.8 2.8 0 1 1 4 2.6c-.8.4-1.2 1-1.2 1.9v.5 M12 18v.1 M12 4a8 8 0 1 0 0 16 8 8 0 0 0 0-16z",
        sound: "M4 9.5h3l5-4v13l-5-4H4z M16.5 8.5a5 5 0 0 1 0 7",
        muted: "M4 9.5h3l5-4v13l-5-4H4z M16.5 9.5l4 5 M20.5 9.5l-4 5"
    })

    function clock(seconds) {
        var s = Math.floor(Math.max(0, seconds))
        return (s >= 3600 ? Math.floor(s / 3600) + ":" : "") + String(Math.floor(s / 60) % 60).padStart(2, "0") + ":" + String(s % 60).padStart(2, "0")
    }
    function fileName(path) {
        return path === "" ? "" : String(path).split("/").pop()
    }
    function toggleFullscreen() {
        win.visibility = win.visibility === Window.FullScreen ? Window.Windowed : Window.FullScreen
    }
    function closeSafely() {
        if (backend.recording || backend.countdown > 0) quitDialog.open()
        else Qt.quit()
    }

    onClosing: close => {
        if (backend.recording || backend.countdown > 0) {
            close.accepted = false
            quitDialog.open()
        }
    }

    Component.onCompleted: {
        backend.setPreview(live.videoSink)
        live.forceActiveFocus()
    }

    Connections {
        target: backend
        function onSaved() {
            toast.timer.restart()
            live.forceActiveFocus()
        }
        function onFlashed() {
            flashAnimation.restart()
        }
        function onDevicesChanged() {
            cameraChoice.currentIndex = backend.cameraIndex
        }
    }

    // Keys only reach the window while no dialog is up and the camera list is closed.
    readonly property bool keysLive: !win.overlayOpen && !cameraChoice.popup.visible && !win.busy && !backend.recording

    Shortcut { sequence: "Space"; autoRepeat: false; enabled: !win.overlayOpen && !cameraChoice.popup.visible; onActivated: backend.shutter() }
    Shortcut { sequence: "P"; enabled: !win.overlayOpen; onActivated: backend.setMode("photo") }
    Shortcut { sequence: "V"; enabled: !win.overlayOpen; onActivated: backend.setMode("video") }
    Shortcut { sequence: "T"; enabled: !win.overlayOpen && backend.mode === "photo"; onActivated: backend.cycleDelay() }
    Shortcut { sequence: "M"; enabled: !win.overlayOpen; onActivated: backend.setMirror(!backend.mirror) }
    Shortcut { sequence: "A"; enabled: !win.overlayOpen; onActivated: backend.setSound(!backend.sound) }
    Shortcut { sequence: "O"; enabled: !win.overlayOpen; onActivated: backend.openLast() }
    Shortcut { sequence: "F"; enabled: !win.overlayOpen; onActivated: win.toggleFullscreen() }
    Shortcut { sequence: "?"; enabled: !win.overlayOpen; onActivated: helpDialog.open() }
    Shortcut { sequences: ["F1", "Ctrl+?"]; enabled: !win.overlayOpen; onActivated: helpDialog.open() }
    Shortcut { sequence: "Escape"; enabled: !win.overlayOpen && (backend.countdown > 0); onActivated: backend.cancelCountdown() }
    Shortcut { sequences: ["Q", "Ctrl+Q", "Ctrl+W"]; enabled: !win.overlayOpen; onActivated: win.closeSafely() }

    // 24×24 SVG paths, stroked like line icons unless filled.
    component Icon: Item {
        id: icon
        property string path
        property color color: win.dim
        property bool filled: false
        implicitWidth: 16
        implicitHeight: 16
        Shape {
            preferredRendererType: Shape.CurveRenderer
            scale: icon.width / 24
            transformOrigin: Item.TopLeft
            ShapePath {
                strokeColor: icon.filled ? "transparent" : icon.color
                strokeWidth: icon.filled ? 0 : 1.8
                fillColor: icon.filled ? icon.color : "transparent"
                capStyle: ShapePath.RoundCap
                joinStyle: ShapePath.RoundJoin
                PathSvg { path: icon.path }
            }
        }
    }

    component RoundTool: RoundButton {
        id: tool
        implicitWidth: 36
        implicitHeight: 36
        padding: 0
        flat: true
        focusPolicy: Qt.TabFocus
        property string iconPath
        property bool on: false
        background: Rectangle {
            radius: tool.height / 2
            color: tool.hovered || tool.activeFocus ? win.controlHover : "transparent"
            border.width: tool.activeFocus ? 2 : 0
            border.color: win.accent
        }
        contentItem: Icon {
            anchors.centerIn: parent
            implicitWidth: 18
            implicitHeight: 18
            path: tool.iconPath
            color: tool.on ? win.accent : win.dim
        }
        HoverHandler { cursorShape: Qt.PointingHandCursor }
        Keys.onReturnPressed: clicked()
        Keys.onEnterPressed: clicked()
    }

    // A source reads as quiet text with an icon; the list appears on click.
    component SourceChoice: ComboBox {
        id: choice
        property string iconPath
        property string detail: ""
        textRole: "label"
        focusPolicy: Qt.TabFocus
        implicitHeight: 24
        leftPadding: 0
        rightPadding: 0
        topPadding: 0
        bottomPadding: 0
        font.pixelSize: 13
        indicator: Item { }
        background: Item { }
        contentItem: RowLayout {
            spacing: 8
            Icon { path: choice.iconPath; color: win.dim }
            Label {
                Layout.maximumWidth: 240
                elide: Text.ElideRight
                font: choice.font
                text: choice.displayText
                color: choice.activeFocus ? win.accent : choice.enabled ? (choice.hovered ? theme.foreground : win.dim) : win.dim
            }
            Icon { visible: choice.enabled; path: win.icons.chevron; implicitWidth: 12; implicitHeight: 12; color: win.dim }
        }
        popup.width: Math.max(280, choice.width)
        popup.background: Rectangle { color: win.surface; radius: win.radius; border.color: win.border }
        delegate: ItemDelegate {
            id: row
            required property int index
            required property string label
            width: ListView.view ? ListView.view.width : 0
            implicitHeight: 34
            contentItem: Label {
                text: row.label
                leftPadding: 12
                elide: Text.ElideRight
                color: row.highlighted ? win.accentForeground : theme.foreground
            }
            background: Rectangle {
                radius: Math.min(4, win.radius)
                color: row.highlighted ? win.accent : row.hovered ? win.controlHover : "transparent"
            }
        }
        ToolTip {
            visible: choice.hovered && choice.displayText !== ""
            text: choice.detail !== "" ? choice.displayText + "\n" + choice.detail : choice.displayText
            background: Rectangle { color: win.surface; radius: win.radius; border.color: win.border }
        }
        HoverHandler { cursorShape: choice.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor }
    }

    component ShortcutList: GridLayout {
        id: list
        property string heading
        property var lines: []
        columns: 2
        columnSpacing: 18
        rowSpacing: 6
        Label {
            Layout.columnSpan: 2
            Layout.bottomMargin: 4
            text: list.heading
            font.pixelSize: 13
            font.weight: Font.DemiBold
            color: win.dim
        }
        Repeater {
            model: list.lines.length * 2
            Label {
                required property int index
                text: list.lines[Math.floor(index / 2)][index % 2]
                font.pixelSize: 13
                font.family: index % 2 ? "" : "monospace"
                color: index % 2 ? theme.foreground : win.accent
            }
        }
    }

    Item {
        id: root
        anchors.fill: parent
        LayoutMirroring.enabled: win.rightToLeft
        LayoutMirroring.childrenInherit: true

        ColumnLayout {
            anchors.fill: parent
            spacing: 0

            // The picture.
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumHeight: 180
                color: win.canvas
                clip: true

                VideoOutput {
                    id: live
                    objectName: "preview"
                    anchors.fill: parent
                    fillMode: VideoOutput.PreserveAspectFit
                    mirrored: backend.mirror
                    focus: true
                }

                // Nothing to show yet, or no camera at all.
                Column {
                    anchors.centerIn: parent
                    width: Math.min(420, parent.width - 48)
                    spacing: 14
                    visible: !backend.ready
                    Icon {
                        anchors.horizontalCenter: parent.horizontalCenter
                        implicitWidth: 32
                        implicitHeight: 32
                        path: win.icons.camera
                        color: win.canvasDim
                    }
                    Label {
                        objectName: "status"
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WordWrap
                        font.pixelSize: 15
                        color: win.canvasText
                        text: backend.state === "starting" ? qsTr("Starting your camera…") : backend.message
                    }
                    Button {
                        id: retryButton
                        objectName: "retryButton"
                        anchors.horizontalCenter: parent.horizontalCenter
                        visible: backend.state === "unavailable"
                        text: qsTr("Retry")
                        highlighted: true
                        focusPolicy: Qt.NoFocus
                        Material.roundedScale: win.radius
                        onClicked: backend.retry()
                        contentItem: Label {
                            text: retryButton.text
                            font: retryButton.font
                            color: win.accentForeground
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                        }
                    }
                }

                // What the camera is, and what it's set to do.
                Rectangle {
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.margins: 16
                    height: 28
                    width: modeChip.width + 20
                    radius: Math.min(4, win.radius)
                    color: "#a6000000"
                    Row {
                        id: modeChip
                        anchors.centerIn: parent
                        spacing: 10
                        Label {
                            objectName: "modeChip"
                            anchors.verticalCenter: parent.verticalCenter
                            text: backend.mode === "video" ? qsTr("Video") : qsTr("Photo")
                            color: win.canvasText
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                        }
                        Label {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: backend.formatLabel !== ""
                            text: backend.formatLabel
                            color: win.canvasDim
                            font.pixelSize: 12
                        }
                    }
                }

                // Recording runs, and for how long.
                Rectangle {
                    objectName: "recordingPill"
                    anchors.top: parent.top
                    anchors.right: parent.right
                    anchors.margins: 16
                    visible: backend.recording
                    height: 28
                    width: recRow.width + 22
                    radius: Math.min(4, win.radius)
                    color: "#a6000000"
                    Row {
                        id: recRow
                        anchors.centerIn: parent
                        spacing: 8
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 8
                            height: 8
                            radius: 4
                            color: win.record
                            SequentialAnimation on opacity {
                                running: backend.recording
                                loops: Animation.Infinite
                                NumberAnimation { to: 0.25; duration: 700 }
                                NumberAnimation { to: 1; duration: 700 }
                            }
                        }
                        Label {
                            objectName: "recordingTime"
                            anchors.verticalCenter: parent.verticalCenter
                            text: qsTr("REC %1").arg(win.clock(backend.elapsed))
                            color: win.canvasText
                            font.pixelSize: 12
                            font.family: "monospace"
                        }
                    }
                }

                // The countdown before the picture.
                Label {
                    objectName: "countdown"
                    anchors.centerIn: parent
                    visible: backend.countdown > 0
                    text: backend.countdown
                    font.pixelSize: 132
                    font.weight: Font.DemiBold
                    color: win.accent
                    style: Text.Outline
                    styleColor: "#66000000"
                }

                // A photo landed: where it went, and a way to open it.
                Rectangle {
                    id: toast
                    objectName: "toast"
                    anchors.left: parent.left
                    anchors.bottom: parent.bottom
                    anchors.margins: 16
                    visible: toast.timer.running
                    height: 34
                    width: Math.min(parent.width - 32, savedRow.width + 28)
                    radius: Math.min(4, win.radius)
                    color: "#cc000000"
                    property alias timer: toastTimer
                    Timer { id: toastTimer; interval: 5000 }
                    // Laid out from the left so the toast's width can follow the
                    // row without the row's position following the width back.
                    Row {
                        id: savedRow
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left
                        anchors.leftMargin: 14
                        spacing: 8
                        Icon { anchors.verticalCenter: parent.verticalCenter; path: win.icons.folder; color: win.accent }
                        Label {
                            objectName: "savedLabel"
                            anchors.verticalCenter: parent.verticalCenter
                            text: qsTr("Saved %1").arg(win.fileName(backend.lastPath))
                            color: win.canvasText
                            font.pixelSize: 12
                            elide: Text.ElideMiddle
                            width: Math.min(implicitWidth, 360)
                        }
                    }
                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                    MouseArea { anchors.fill: parent; onClicked: backend.openLast() }
                }

                // Something went wrong, said plainly.
                Rectangle {
                    objectName: "messageBar"
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 18
                    visible: backend.message !== "" && backend.ready && !toast.visible
                    width: Math.min(parent.width - 32, messageLabel.implicitWidth + 28)
                    height: messageLabel.implicitHeight + 16
                    radius: Math.min(4, win.radius)
                    color: "#dd000000"
                    Label {
                        id: messageLabel
                        anchors.centerIn: parent
                        width: parent.width - 28
                        text: backend.message
                        color: win.accent
                        font.pixelSize: 12
                        wrapMode: Text.WordWrap
                        horizontalAlignment: Text.AlignHCenter
                    }
                }

                // The shutter's flash.
                Rectangle {
                    id: flash
                    anchors.fill: parent
                    color: "#ffffff"
                    opacity: 0
                    visible: opacity > 0
                }
                SequentialAnimation {
                    id: flashAnimation
                    NumberAnimation { target: flash; property: "opacity"; to: 0.8; duration: 40 }
                    NumberAnimation { target: flash; property: "opacity"; to: 0; duration: 220 }
                }
            }

            // The controls.
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 104
                color: win.surface

                Rectangle {
                    anchors.top: parent.top
                    width: parent.width
                    height: 1
                    color: win.border
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 22
                    anchors.rightMargin: 18
                    spacing: 16

                    // Where pictures come from.
                    Item {
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        implicitHeight: 52
                        ColumnLayout {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 4
                            SourceChoice {
                                id: cameraChoice
                                objectName: "cameraChoice"
                                Layout.fillWidth: true
                                iconPath: win.icons.camera
                                detail: backend.formatLabel
                                model: backend.cameras
                                currentIndex: backend.cameraIndex
                                enabled: backend.cameras.length > 0 && !backend.recording && !win.busy
                                onActivated: index => {
                                    backend.selectCamera(index)
                                    live.forceActiveFocus()
                                }
                                Accessible.name: qsTr("Camera")
                            }
                            Label {
                                objectName: "saveDir"
                                Layout.fillWidth: true
                                elide: Text.ElideMiddle
                                font.pixelSize: 11
                                color: win.dim
                                text: backend.mode === "video" ? backend.videoLabel : backend.photoLabel
                            }
                        }
                    }

                    // The shutter, with the mode on one side and the clock on the other.
                    RowLayout {
                        spacing: 20
                        Layout.alignment: Qt.AlignVCenter

                        Rectangle {
                            implicitWidth: 132
                            implicitHeight: 32
                            radius: Math.min(4, win.radius)
                            color: win.control
                            border.color: win.border
                            Row {
                                anchors.centerIn: parent
                                spacing: 2
                                Repeater {
                                    model: [
                                        { key: "photo", label: qsTr("Photo") },
                                        { key: "video", label: qsTr("Video") }
                                    ]
                                    delegate: Item {
                                        id: segment
                                        required property var modelData
                                        width: 64
                                        height: 32
                                        readonly property bool active: backend.mode === modelData.key
                                        Rectangle {
                                            anchors.fill: parent
                                            anchors.margins: 3
                                            radius: Math.min(3, win.radius)
                                            color: segment.active ? win.accent : "transparent"
                                        }
                                        Label {
                                            anchors.centerIn: parent
                                            text: segment.modelData.label
                                            font.pixelSize: 12
                                            font.weight: segment.active ? Font.DemiBold : Font.Normal
                                            color: segment.active ? win.accentForeground : win.dim
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            enabled: !backend.recording && !win.busy
                                            onClicked: backend.setMode(segment.modelData.key)
                                            HoverHandler { cursorShape: Qt.PointingHandCursor }
                                        }
                                    }
                                }
                            }
                        }

                        AbstractButton {
                            id: shutter
                            objectName: "shutter"
                            implicitWidth: 70
                            implicitHeight: 70
                            focusPolicy: Qt.TabFocus
                            enabled: !win.busy
                            readonly property bool video: backend.mode === "video"
                            readonly property bool recording: backend.recording
                            opacity: enabled ? 1 : 0.5
                            background: Rectangle {
                                anchors.fill: parent
                                radius: width / 2
                                color: "transparent"
                                border.width: shutter.activeFocus ? 2 : 0
                                border.color: win.accent
                            }
                            contentItem: Item {
                                Rectangle {
                                    anchors.centerIn: parent
                                    width: shutter.recording ? 24 : 54
                                    height: width
                                    radius: shutter.recording ? Math.min(5, win.radius + 2) : width / 2
                                    color: shutter.video ? win.record : win.accent
                                    border.width: shutter.video && !shutter.recording ? 0 : 0
                                    scale: shutter.pressed ? 0.92 : 1
                                    Behavior on width { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
                                }
                                Rectangle {
                                    anchors.fill: parent
                                    radius: width / 2
                                    color: "transparent"
                                    border.width: 2
                                    border.color: shutter.recording ? win.record : theme.foreground
                                    opacity: shutter.recording ? 0 : 0.35
                                }
                            }
                            HoverHandler { cursorShape: Qt.PointingHandCursor }
                            ToolTip {
                                visible: shutter.hovered
                                text: shutter.recording ? qsTr("Stop recording (Space)")
                                                       : shutter.video ? qsTr("Record a clip (Space)")
                                                                       : qsTr("Take a photo (Space)")
                            }
                            Keys.onReturnPressed: clicked()
                            Keys.onEnterPressed: clicked()
                            onClicked: {
                                backend.shutter()
                                live.forceActiveFocus()
                            }
                            Accessible.name: shutter.recording ? qsTr("Stop recording")
                                                                : shutter.video ? qsTr("Record a clip")
                                                                                : qsTr("Take a photo")
                        }

                        // As wide as the mode switch on the other side, so the
                        // shutter sits in the middle of the window.
                        Item {
                            implicitWidth: 132
                            implicitHeight: 36
                            Label {
                                objectName: "elapsed"
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                text: backend.recording ? win.clock(backend.elapsed) : ""
                                font.family: "monospace"
                                font.pixelSize: 15
                                color: backend.recording ? theme.foreground : win.dim
                            }
                        }
                    }

                    // How it behaves.
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        spacing: 6

                        Item { Layout.fillWidth: true }

                        RoundTool {
                            objectName: "timerButton"
                            iconPath: win.icons.clock
                            on: backend.delay > 0
                            enabled: backend.mode === "photo" && !backend.recording && !win.busy
                            onClicked: backend.cycleDelay()
                            ToolTip.visible: hovered
                            ToolTip.text: (backend.delay > 0 ? qsTr("Timer: %1 s").arg(backend.delay) : qsTr("No timer")) + " (T)"
                            Accessible.name: ToolTip.text
                        }
                        RoundTool {
                            objectName: "soundButton"
                            iconPath: backend.sound ? win.icons.sound : win.icons.muted
                            on: backend.sound
                            enabled: !backend.recording
                            onClicked: backend.setSound(!backend.sound)
                            ToolTip.visible: hovered
                            ToolTip.text: (backend.sound ? qsTr("Sound is on") : qsTr("Sound is off")) + " (A)"
                            Accessible.name: ToolTip.text
                        }
                        RoundTool {
                            objectName: "mirrorButton"
                            iconPath: win.icons.mirror
                            on: backend.mirror
                            onClicked: backend.setMirror(!backend.mirror)
                            ToolTip.visible: hovered
                            ToolTip.text: qsTr("Mirror the preview") + " (M)"
                            Accessible.name: ToolTip.text
                        }
                        RoundTool {
                            objectName: "openButton"
                            iconPath: win.icons.folder
                            onClicked: backend.openLast()
                            ToolTip.visible: hovered
                            ToolTip.text: qsTr("Open the last shot") + " (O)"
                            Accessible.name: ToolTip.text
                        }
                        RoundTool {
                            objectName: "helpButton"
                            iconPath: win.icons.help
                            onClicked: helpDialog.open()
                            ToolTip.visible: hovered
                            ToolTip.text: qsTr("Keyboard shortcuts") + " (?)"
                            Accessible.name: ToolTip.text
                        }
                    }
                }
            }
        }
    }

    Dialog {
        id: helpDialog
        objectName: "helpDialog"
        anchors.centerIn: Overlay.overlay
        modal: true
        focus: true
        padding: 24
        title: qsTr("Keyboard shortcuts")
        Material.roundedScale: win.radius
        Material.elevation: 0
        background: Rectangle { color: win.surface; radius: win.radius; border.color: win.border }
        Overlay.modal: Rectangle { color: "#99000000" }
        standardButtons: Dialog.Close
        ColumnLayout {
            LayoutMirroring.enabled: win.rightToLeft
            LayoutMirroring.childrenInherit: true
            spacing: 18
            RowLayout {
                spacing: 44
                ShortcutList {
                    Layout.alignment: Qt.AlignTop
                    heading: qsTr("Taking pictures")
                    lines: [
                        ["Space", qsTr("Take a photo or start and stop a clip")],
                        ["P / V", qsTr("Photo or video")],
                        ["T", qsTr("Timer: off, 3 s, 10 s")],
                        ["Esc", qsTr("Cancel the countdown")],
                        ["M", qsTr("Mirror the preview")]
                    ]
                }
                ShortcutList {
                    Layout.alignment: Qt.AlignTop
                    heading: qsTr("The window")
                    lines: [
                        ["A", qsTr("Sound with clips")],
                        ["O", qsTr("Open the last shot")],
                        ["F", qsTr("Full screen")],
                        ["Q", qsTr("Quit (Ctrl+Q, Ctrl+W)")],
                        ["?", qsTr("These shortcuts (F1)")]
                    ]
                }
            }
            // Where the files land, as the app itself has it: the two folders
            // are the user's own, so they are named rather than described.
            Label {
                Layout.fillWidth: true
                text: qsTr("Photos go to %1, clips to %2.").arg(backend.photoLabel).arg(backend.videoLabel)
                color: win.dim
                font.pixelSize: 12
            }
        }
        onClosed: live.forceActiveFocus()
    }

    Dialog {
        id: quitDialog
        objectName: "quitDialog"
        anchors.centerIn: Overlay.overlay
        modal: true
        focus: true
        padding: 24
        title: qsTr("Stop and quit?")
        Material.roundedScale: win.radius
        Material.elevation: 0
        background: Rectangle { color: win.surface; radius: win.radius; border.color: win.border }
        Overlay.modal: Rectangle { color: "#99000000" }
        closePolicy: Popup.CloseOnEscape
        ColumnLayout {
            LayoutMirroring.enabled: win.rightToLeft
            LayoutMirroring.childrenInherit: true
            spacing: 18
            implicitWidth: 420
            Label {
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                text: backend.recording ? qsTr("Quitting ends this clip. It is kept once it stops.")
                                         : qsTr("A picture is on its way. Quitting now loses it.")
            }
            RowLayout {
                Layout.alignment: Qt.AlignRight
                spacing: 8
                Button {
                    text: qsTr("Keep going")
                    focusPolicy: Qt.TabFocus
                    Material.roundedScale: win.radius
                    onClicked: quitDialog.close()
                }
                Button {
                    id: quitStopButton
                    objectName: "quitStop"
                    text: qsTr("Stop and quit")
                    highlighted: true
                    focusPolicy: Qt.TabFocus
                    Material.roundedScale: win.radius
                    onClicked: {
                        quitDialog.close()
                        backend.stopRecording()
                        backend.cancelCountdown()
                        Qt.quit()
                    }
                    contentItem: Label {
                        text: quitStopButton.text
                        font: quitStopButton.font
                        color: win.accentForeground
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                }
            }
        }
        onClosed: live.forceActiveFocus()
    }
}
