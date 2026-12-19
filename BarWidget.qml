pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import qs.Ui

BarWidget {
	id: root
	moduleName: "otsho-pr0.wallpaper-rotator"

	// Omarchy theme & style tokens (live-updates on theme switch)
	readonly property int barSize: root.bar ? root.bar.barSize : (root.vertical ? Style.bar.sizeVertical : Style.bar.sizeHorizontal)
	readonly property color fgColor: Commons.Color.bar?.icon
	?? Commons.Color.bar?.foreground
	?? Commons.Color.foreground

	readonly property color popupBgColor: Commons.Color.popups.background
	readonly property color popupFgColor: Commons.Color.popups.foreground ?? Commons.Color.foreground
	readonly property color accentColor: Commons.Color.accent
	readonly property string uiFont: root.bar && root.bar.fontFamily ? root.bar.fontFamily : Style.font.family
	readonly property int normalFontSize: Style.font.body ?? Style.font.caption ?? 12

	// Nerd Font icons (nf-md-wallpaper & nf-md-pause)
	readonly property string iconActive: "\udb83\ude09"
	readonly property string iconPaused: "\udb80\udfe4"

	// Persistent state file path (~/.local/state/quickshell/wallpaper-rotator.json)
	readonly property string stateDir: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/quickshell"
	readonly property string stateFilePath: stateDir + "/wallpaper-rotator.json"

	property int intervalMinutes: Math.max(1, Math.round(stateAdapter.intervalMinutes))
	property bool paused: stateAdapter.paused
	property bool panelOpen: false

	// Tray drawer expansion & BarWidget state flags
	property bool active: panelOpen
	property bool expanded: panelOpen
	property bool hasPopup: panelOpen
	property bool menuOpen: panelOpen
	property bool popupOpen: panelOpen
	property bool hovered: hoverHandler.hovered || panelOpen
	property bool containsMouse: hoverHandler.hovered || panelOpen

	readonly property var presetList: [5, 15, 30, 60]
	readonly property real itemSize: barSize

	implicitWidth: itemSize
	implicitHeight: itemSize
	width: itemSize
	height: itemSize
	Layout.preferredWidth: itemSize
	Layout.preferredHeight: itemSize
	Layout.minimumWidth: itemSize
	Layout.minimumHeight: itemSize
	Layout.maximumWidth: itemSize
	Layout.maximumHeight: itemSize

	// Required by Omarchy shell summon/hide IPC commands
	function open(): void {
		root.panelOpen = true
	}

	function close(): void {
		root.panelOpen = false
	}

	Process {
		id: mkdirProcess
		command: ["mkdir", "-p", root.stateDir]
		running: true
	}

	FileView {
		id: stateFile
		path: root.stateFilePath
		watchChanges: true
		onFileChanged: reload()
		onLoadFailed: function(error) {
			writeAdapter()
		}

		JsonAdapter {
			id: stateAdapter
			property int intervalMinutes: {
				var val = (typeof settings !== "undefined" && settings && settings.intervalMinutes !== undefined)
				? Number(settings.intervalMinutes)
				: 30
				return Math.max(1, isNaN(val) ? 30 : Math.round(val))
			}
			property bool paused: (typeof settings !== "undefined" && settings) ? (settings.paused === true) : false
		}
	}

	HoverHandler {
		id: hoverHandler
	}

	function triggerNextWallpaper(): void {
		if (!nextBgProcess.running) {
			nextBgProcess.running = true
		}
		if (!root.paused) {
			rotationTimer.restart()
		}
	}

	function togglePause(): void {
		stateAdapter.paused = !stateAdapter.paused
		if (typeof settings !== "undefined" && settings) {
			settings.paused = stateAdapter.paused
		}
		stateFile.writeAdapter()

		if (root.paused) {
			rotationTimer.stop()
		} else {
			rotationTimer.restart()
		}
	}

	function setInterval(minutes: int): void {
		var clamped = Math.max(1, Math.round(minutes))
		stateAdapter.intervalMinutes = clamped
		if (typeof settings !== "undefined" && settings) {
			settings.intervalMinutes = clamped
		}
		stateFile.writeAdapter()
	}

	Process {
		id: nextBgProcess
		command: ["omarchy-theme-bg-next"]
	}

	Timer {
		id: rotationTimer
		interval: root.intervalMinutes * 60 * 1000
		repeat: true
		running: !root.paused
		triggeredOnStart: false
		onTriggered: {
			if (!nextBgProcess.running) {
				nextBgProcess.running = true
			}
		}
	}

	onIntervalMinutesChanged: {
		if (!root.paused) {
			rotationTimer.restart()
		}
	}

	Rectangle {
		anchors.fill: parent
		radius: Style.cornerRadius
		color: (hoverHandler.hovered || root.panelOpen)
		? Qt.rgba(root.fgColor.r, root.fgColor.g, root.fgColor.b, 0.1)
		: "transparent"

		Text {
			id: glyphText
			anchors.centerIn: parent
			textFormat: Text.PlainText
			text: root.paused ? root.iconPaused : root.iconActive
			color: root.panelOpen
				? root.accentColor
				: (root.paused ? Qt.rgba(root.fgColor.r, root.fgColor.g, root.fgColor.b, 0.45) : root.fgColor)
			font.family: Style.font.iconFamily ?? "Symbols Nerd Font Mono"
			font.pixelSize: Style.bar.iconSize ?? Math.round(root.barSize * 0.48)
		}

		// Active indicator line underneath the icon
		Rectangle {
			id: activeLine
			anchors.horizontalCenter: parent.horizontalCenter
			anchors.bottom: parent.bottom
			anchors.bottomMargin: 2
			height: 2
			width: root.panelOpen ? Math.round(parent.width * 0.5) : 0
			radius: 1
			color: root.accentColor
			visible: width > 0

			Behavior on width {
				NumberAnimation {
					duration: 140
					easing.type: Easing.OutCubic
				}
			}
		}

		MouseArea {
			id: mouseArea
			anchors.fill: parent
			hoverEnabled: true
			acceptedButtons: Qt.LeftButton | Qt.RightButton

			onClicked: function(mouse) {
				if (mouse.button === Qt.LeftButton) {
					root.panelOpen = !root.panelOpen
				} else if (mouse.button === Qt.RightButton) {
					root.togglePause()
				}
			}

			onWheel: function(wheel) {
				var step = 5
				if (wheel.angleDelta.y > 0) {
					root.setInterval(root.intervalMinutes + step)
				} else if (wheel.angleDelta.y < 0) {
					root.setInterval(root.intervalMinutes - step)
				}
			}
		}
	}

	// Click-away layer below the bar so the tray stays visible & interactive
	PanelWindow {
		id: dismissBackdrop
		visible: root.panelOpen
		color: "transparent"
		WlrLayershell.layer: WlrLayer.Top
		WlrLayershell.exclusionMode: ExclusionMode.Ignore
		anchors {
			top: true
			bottom: true
			left: true
			right: true
		}
		margins.top: root.barSize

		MouseArea {
			anchors.fill: parent
			acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
			onClicked: root.panelOpen = false
		}
	}

	PopupWindow {
		id: controlPanel
		visible: root.panelOpen
		color: "transparent"

		anchor.item: root
		anchor.edges: Edges.Bottom
		anchor.gravity: Edges.Bottom
		anchor.margins.top: Style.space(6)

		implicitWidth: panelCard.implicitWidth
		implicitHeight: panelCard.implicitHeight

		BorderSurface {
			id: panelCard
			implicitWidth: Style.space(220)
			implicitHeight: panelContent.implicitHeight + contentTopInset + contentBottomInset
			color: root.popupBgColor
			borderSpec: Border.surfaceSpec("popups", "border", Commons.Color.popups.border, 1)
			padding: Style.spacing.popupPadding ?? Style.space(10)

			MouseArea {
				anchors.fill: parent
				hoverEnabled: true
			}

			ColumnLayout {
				id: panelContent
				anchors.fill: parent
				anchors.topMargin: panelCard.contentTopInset
				anchors.rightMargin: panelCard.contentRightInset
				anchors.bottomMargin: panelCard.contentBottomInset
				anchors.leftMargin: panelCard.contentLeftInset
				spacing: Style.space(8)

				// Header row
				RowLayout {
					Layout.fillWidth: true

					Text {
						textFormat: Text.PlainText
						text: "Wallpaper Rotator"
						color: root.popupFgColor
						font.family: root.uiFont
						font.pixelSize: root.normalFontSize
						font.bold: true
						Layout.fillWidth: true
					}

					Rectangle {
						width: Style.space(20)
						height: Style.space(20)
						radius: Style.cornerRadius
						color: closeMouse.containsMouse
						? Qt.rgba(root.popupFgColor.r, root.popupFgColor.g, root.popupFgColor.b, 0.15)
						: "transparent"

						Text {
							anchors.centerIn: parent
							textFormat: Text.PlainText
							text: "✕"
							color: root.popupFgColor
							font.family: root.uiFont
							font.pixelSize: root.normalFontSize
						}

						MouseArea {
							id: closeMouse
							anchors.fill: parent
							hoverEnabled: true
							onClicked: root.panelOpen = false
						}
					}
				}

				// Interval stepper (-  30 min  +)
				RowLayout {
					Layout.fillWidth: true
					spacing: Style.space(6)

					Text {
						textFormat: Text.PlainText
						text: "Interval"
						color: Qt.rgba(root.popupFgColor.r, root.popupFgColor.g, root.popupFgColor.b, 0.75)
						font.family: root.uiFont
						font.pixelSize: root.normalFontSize
						Layout.fillWidth: true
					}

					Rectangle {
						width: Style.space(24)
						height: Style.space(24)
						radius: Style.cornerRadius
						color: minusMouse.containsMouse
						? Qt.rgba(root.popupFgColor.r, root.popupFgColor.g, root.popupFgColor.b, 0.2)
						: Qt.rgba(root.popupFgColor.r, root.popupFgColor.g, root.popupFgColor.b, 0.1)

						Text {
							anchors.centerIn: parent
							textFormat: Text.PlainText
							text: "-"
							color: root.popupFgColor
							font.family: root.uiFont
							font.pixelSize: root.normalFontSize
							font.bold: true
						}

						MouseArea {
							id: minusMouse
							anchors.fill: parent
							hoverEnabled: true
							onClicked: root.setInterval(root.intervalMinutes - 1)
						}
					}

					Text {
						textFormat: Text.PlainText
						text: root.intervalMinutes + " min"
						color: root.popupFgColor
						font.family: root.uiFont
						font.pixelSize: root.normalFontSize
						font.bold: true
						horizontalAlignment: Text.AlignHCenter
						Layout.minimumWidth: Style.space(48)
					}

					Rectangle {
						width: Style.space(24)
						height: Style.space(24)
						radius: Style.cornerRadius
						color: plusMouse.containsMouse
						? Qt.rgba(root.popupFgColor.r, root.popupFgColor.g, root.popupFgColor.b, 0.2)
						: Qt.rgba(root.popupFgColor.r, root.popupFgColor.g, root.popupFgColor.b, 0.1)
						Text {
							anchors.centerIn: parent
							textFormat: Text.PlainText
							text: "+"
							color: root.popupFgColor
							font.family: root.uiFont
							font.pixelSize: root.normalFontSize
							font.bold: true
						}
						MouseArea {
							id: plusMouse
							anchors.fill: parent
							hoverEnabled: true
							onClicked: root.setInterval(root.intervalMinutes + 1)
						}
					}
				}
				// Quick presets row
				RowLayout {
					Layout.fillWidth: true
					spacing: Style.space(5)
					Repeater {
						model: root.presetList
						delegate: Rectangle {
							required property int modelData
							readonly property bool isSelected: root.intervalMinutes === modelData
							Layout.fillWidth: true
							height: Style.space(24)
							radius: Style.cornerRadius
							color: isSelected
							? Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.25)
							: (presetMouse.containsMouse
							? Qt.rgba(root.popupFgColor.r, root.popupFgColor.g, root.popupFgColor.b, 0.16)
							: Qt.rgba(root.popupFgColor.r, root.popupFgColor.g, root.popupFgColor.b, 0.08))
							border.width: isSelected ? 1 : 0
							border.color: root.accentColor
							Text {
								anchors.centerIn: parent
								textFormat: Text.PlainText
								text: modelData + "m"
								color: isSelected ? root.accentColor : root.popupFgColor
								font.family: root.uiFont
								font.pixelSize: root.normalFontSize
								font.bold: isSelected
							}
							MouseArea {
								id: presetMouse
								anchors.fill: parent
								hoverEnabled: true
								onClicked: root.setInterval(modelData)
							}
						}
					}
				}
				// Action buttons: Next & Pause/Resume
				RowLayout {
					Layout.fillWidth: true
					spacing: Style.space(6)
					Rectangle {
						Layout.fillWidth: true
						height: Style.space(26)
						radius: Style.cornerRadius
						color: nextMouse.containsMouse
						? Qt.rgba(root.popupFgColor.r, root.popupFgColor.g, root.popupFgColor.b, 0.2)
						: Qt.rgba(root.popupFgColor.r, root.popupFgColor.g, root.popupFgColor.b, 0.1)
						Text {
							anchors.centerIn: parent
							textFormat: Text.PlainText
							text: "Next Now"
							color: root.popupFgColor
							font.family: root.uiFont
							font.pixelSize: root.normalFontSize
						}
						MouseArea {
							id: nextMouse
							anchors.fill: parent
							hoverEnabled: true
							onClicked: root.triggerNextWallpaper()
						}
					}
					Rectangle {
						Layout.fillWidth: true
						height: Style.space(26)
						radius: Style.cornerRadius
						color: root.paused
						? Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, pauseMouse.containsMouse ? 0.35 : 0.22)
						: (pauseMouse.containsMouse
						? Qt.rgba(root.popupFgColor.r, root.popupFgColor.g, root.popupFgColor.b, 0.2)
						: Qt.rgba(root.popupFgColor.r, root.popupFgColor.g, root.popupFgColor.b, 0.1))
						Text {
							anchors.centerIn: parent
							textFormat: Text.PlainText
							text: root.paused ? "Resume" : "Pause"
							color: root.paused ? root.accentColor : root.popupFgColor
							font.family: root.uiFont
							font.pixelSize: root.normalFontSize
							font.bold: root.paused
						}
						MouseArea {
							id: pauseMouse
							anchors.fill: parent
							hoverEnabled: true
							onClicked: root.togglePause()
						}
					}
				}
			}
		}
	}
}
