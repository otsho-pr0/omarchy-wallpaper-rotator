pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.Commons as Commons
import qs.Ui

BarWidget {
	id: root
	moduleName: "otsho-pr0.wallpaper-rotator"

	readonly property int barSize: bar ? bar.barSize : Style.bar.sizeHorizontal
	readonly property color fgColor: bar ? bar.barForeground : Commons.Color.text
	readonly property color bgColor: Commons.Color && Commons.Color.surface ? Commons.Color.surface : "#1e1e2e"
	readonly property color accentColor: Commons.Color && Commons.Color.accent ? Commons.Color.accent : "#89b4fa"
	readonly property string uiFont: root.bar && root.bar.fontFamily ? root.bar.fontFamily : "sans-serif"
	readonly property int normalFontSize: 12

	// Nerd Font icons (nf-md-wallpaper & nf-md-pause)
	readonly property string iconActive: "\udb83\ude09"
	readonly property string iconPaused: "\udb80\udfe4"

	// Persistence state path
	readonly property string stateDir: Quickshell.env("HOME") + "/.local/state/quickshell"
	readonly property string statePath: stateDir + "/wallpaper-rotator.json"
	property bool stateLoaded: false

	property int intervalMinutes: {
		var val = settings && settings.intervalMinutes !== undefined
		? Number(settings.intervalMinutes)
		: 30
		return Math.max(1, isNaN(val) ? 30 : Math.round(val))
	}

	property bool paused: settings && settings.paused === true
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

	HoverHandler {
		id: hoverHandler
	}

	// Ensure config directory exists on startup
	Process {
		id: ensureDirProcess
		command: ["mkdir", "-p", root.stateDir]
		running: true
		onExited: stateFile.reload()
	}

	// Load & save JSON state via Quickshell.Io FileView
	FileView {
		id: stateFile
		path: root.statePath
		watchChanges: true

		onLoaded: function(data) {
			if (!data || data.trim() === "") {
				root.stateLoaded = true
				return
			}
			try {
				var parsed = JSON.parse(data)
				if (parsed.intervalMinutes !== undefined) {
					var loadedInterval = Math.max(1, Math.round(Number(parsed.intervalMinutes)))
					if (!isNaN(loadedInterval)) {
						root.intervalMinutes = loadedInterval
						if (settings) settings.intervalMinutes = loadedInterval
					}
				}
				if (parsed.paused !== undefined) {
					var loadedPaused = Boolean(parsed.paused)
					root.paused = loadedPaused
					if (settings) settings.paused = loadedPaused
				}
			} catch (e) {
				console.warn("WallpaperRotator: Failed to parse saved state:", e)
			}
			root.stateLoaded = true
		}

		onLoadFailed: function(error) {
			// File does not exist yet; mark ready so future changes can create it
			root.stateLoaded = true
		}
	}

	Timer {
		id: saveDebounceTimer
		interval: 250
		onTriggered: {
			var payload = {
				intervalMinutes: root.intervalMinutes,
				paused: root.paused
			}
			stateFile.setText(JSON.stringify(payload, null, 2))
		}
	}

	function saveState() {
		if (!root.stateLoaded) return
		saveDebounceTimer.restart()
	}

	// 1. Expose open(), close(), and toggle() for Omarchy's bar & CLI
	function open() {
		if (panelOpen) return
		if (bar && bar.requestPopout) bar.requestPopout(root)
		panelOpen = true
	}

	function close() {
		if (!panelOpen) return
		panelOpen = false
		if (bar && bar.releasePopout) bar.releasePopout(root)
	}

	function toggle() {
		panelOpen ? close() : open()
	}

	function triggerNextWallpaper() {
		if (!nextBgProcess.running) {
			nextBgProcess.running = true
		}
		if (!root.paused) {
			rotationTimer.restart()
		}
	}

	function togglePause() {
		root.paused = !root.paused
		if (settings) {
			settings.paused = root.paused
		}
		if (root.paused) {
			rotationTimer.stop()
		} else {
			rotationTimer.restart()
		}
		root.saveState()
	}

	function setInterval(minutes) {
		var clamped = Math.max(1, Math.round(minutes))
		root.intervalMinutes = clamped
		if (settings) {
			settings.intervalMinutes = clamped
		}
		root.saveState()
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

	// 2. Bar Widget UI + Click/Scroll Triggers
	Rectangle {
		anchors.fill: parent
		radius: Style.radius ? Style.radius.small : 6
		color: "transparent"

		Text {
			id: glyphText
			anchors.centerIn: parent
			anchors.verticalCenterOffset: root.panelOpen ? -1 : 0
			textFormat: Text.PlainText
			text: root.paused ? root.iconPaused : root.iconActive
			color: root.panelOpen
			? root.accentColor
			: (root.paused ? Qt.rgba(fgColor.r, fgColor.g, fgColor.b, 0.45) : root.fgColor)
			font.family: root.bar && root.bar.fontFamily ? root.bar.fontFamily : "Symbols Nerd Font Mono"
			font.pixelSize: Math.round(root.barSize * 0.55)
		}

		// Superwhisper-style active indicator line underneath the icon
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
					root.toggle()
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

	// 3. The Popup Panel anchored to your bar widget
	PopupWindow {
		id: controlPanel
		visible: root.panelOpen
		grabFocus: true // Dismisses automatically when clicking outside or pressing Esc
		color: "transparent"

		// Anchor directly to the BarWidget item inside its parent PanelWindow
		anchor.item: root
		anchor.rect.x: (root.width - width) / 2
		anchor.rect.y: root.height + 6

		implicitWidth: panelCard.implicitWidth
		implicitHeight: panelCard.implicitHeight

		// Sync state if closed via Escape or clicking outside
		onVisibleChanged: {
			if (!visible && root.panelOpen) root.close()
		}

		Rectangle {
			id: panelCard
			implicitWidth: 210
			implicitHeight: panelContent.implicitHeight + 20
			radius: Style.radius ? Style.radius.medium : 8
			color: root.bgColor
			border.width: 1
			border.color: Qt.rgba(root.fgColor.r, root.fgColor.g, root.fgColor.b, 0.2)

			ColumnLayout {
				id: panelContent
				anchors.fill: parent
				anchors.margins: 10
				spacing: 8

				// Header row
				RowLayout {
					Layout.fillWidth: true

					Text {
						textFormat: Text.PlainText
						text: "Wallpaper Rotator"
						color: root.fgColor
						font.family: root.uiFont
						font.pixelSize: root.normalFontSize
						font.bold: true
						Layout.fillWidth: true
					}

					Rectangle {
						width: 20
						height: 20
						radius: 5
						color: closeMouse.containsMouse ? Qt.rgba(root.fgColor.r, root.fgColor.g, root.fgColor.b, 0.15) : "transparent"

						Text {
							anchors.centerIn: parent
							textFormat: Text.PlainText
							text: "✕"
							color: root.fgColor
							font.family: root.uiFont
							font.pixelSize: root.normalFontSize
						}

						MouseArea {
							id: closeMouse
							anchors.fill: parent
							hoverEnabled: true
							onClicked: root.close()
						}
					}
				}

				// Interval stepper (-  30 min  +)
				RowLayout {
					Layout.fillWidth: true
					spacing: 6

					Text {
						textFormat: Text.PlainText
						text: "Interval"
						color: Qt.rgba(root.fgColor.r, root.fgColor.g, root.fgColor.b, 0.75)
						font.family: root.uiFont
						font.pixelSize: root.normalFontSize
						Layout.fillWidth: true
					}

					Rectangle {
						width: 24
						height: 24
						radius: 5
						color: minusMouse.containsMouse
						? Qt.rgba(root.fgColor.r, root.fgColor.g, root.fgColor.b, 0.2)
						: Qt.rgba(root.fgColor.r, root.fgColor.g, root.fgColor.b, 0.1)

						Text {
							anchors.centerIn: parent
							textFormat: Text.PlainText
							text: "-"
							color: root.fgColor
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
						color: root.fgColor
						font.family: root.uiFont
						font.pixelSize: root.normalFontSize
						font.bold: true
						horizontalAlignment: Text.AlignHCenter
						Layout.minimumWidth: 46
					}

					Rectangle {
						width: 24
						height: 24
						radius: 5
						color: plusMouse.containsMouse
						? Qt.rgba(root.fgColor.r, root.fgColor.g, root.fgColor.b, 0.2)
						: Qt.rgba(root.fgColor.r, root.fgColor.g, root.fgColor.b, 0.1)
						Text {
							anchors.centerIn: parent
							textFormat: Text.PlainText
							text: "+"
							color: root.fgColor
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
					spacing: 5
					Repeater {
						model: root.presetList
						delegate: Rectangle {
							required property int modelData
							readonly property bool isSelected: root.intervalMinutes === modelData
							Layout.fillWidth: true
							height: 24
							radius: 5
							color: isSelected
							? Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.25)
							: (presetMouse.containsMouse
							? Qt.rgba(root.fgColor.r, root.fgColor.g, root.fgColor.b, 0.16)
							: Qt.rgba(root.fgColor.r, root.fgColor.g, root.fgColor.b, 0.08))
							border.width: isSelected ? 1 : 0
							border.color: root.accentColor
							Text {
								anchors.centerIn: parent
								textFormat: Text.PlainText
								text: modelData + "m"
								color: isSelected ? root.accentColor : root.fgColor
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
					spacing: 6
					Rectangle {
						Layout.fillWidth: true
						height: 26
						radius: 5
						color: nextMouse.containsMouse
						? Qt.rgba(root.fgColor.r, root.fgColor.g, root.fgColor.b, 0.2)
						: Qt.rgba(root.fgColor.r, root.fgColor.g, root.fgColor.b, 0.1)
						Text {
							anchors.centerIn: parent
							textFormat: Text.PlainText
							text: "Next Now"
							color: root.fgColor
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
						height: 26
						radius: 5
						color: root.paused
						? Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, pauseMouse.containsMouse ? 0.35 : 0.22)
						: (pauseMouse.containsMouse
						? Qt.rgba(root.fgColor.r, root.fgColor.g, root.fgColor.b, 0.2)
						: Qt.rgba(root.fgColor.r, root.fgColor.g, root.fgColor.b, 0.1))
						Text {
							anchors.centerIn: parent
							textFormat: Text.PlainText
							text: root.paused ? "Resume" : "Pause"
							color: root.paused ? root.accentColor : root.fgColor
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
