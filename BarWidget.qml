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
	readonly property color iconColor: bar.barForeground
	readonly property color fgColor: Commons.Color.foreground
	readonly property color bgColor: Commons.Color.background
	readonly property color accentColor: Commons.Color.accent
	readonly property string uiFont: root.bar.fontFamily
	readonly property int normalFontSize: 12

	// Nerd Font icons (nf-md-wallpaper & nf-md-pause)
	readonly property string iconActive: "\uDB80\uDEE9"
	readonly property string iconPaused: "\udb80\udfe4"

	// Persistence state path
	readonly property string stateDir: Quickshell.env("HOME") + "/.local/state/quickshell"
	readonly property string statePath: stateDir + "/wallpaper-rotator.json"
	property bool stateLoaded: false
	property bool isSaving: false

	property int intervalMinutes: 30
	property bool paused: false
	property bool panelOpen: false

	// Tray drawer expansion & BarWidget state flags
	property bool active: panelOpen
	property bool expanded: panelOpen
	property bool hasPopup: panelOpen
	property bool menuOpen: panelOpen
	property bool popupOpen: panelOpen
	property bool hovered: hoverHandler.hovered || panelOpen
	property bool containsMouse: hoverHandler.hovered || panelOpen

	readonly property int minIntervalMinutes: 1
	readonly property int maxIntervalMinutes: 35791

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

	// Ensure config directory exists on startup, then load state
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
		blockLoading: true

		onLoaded: {
			if (root.isSaving) return
			const raw = stateFile.text()
			if (!raw || raw.trim() === "") {
				root.stateLoaded = true
				return
			}
			try {
				const parsed = JSON.parse(raw)
				if (parsed.intervalMinutes !== undefined) {
					const rawInterval = Number(parsed.intervalMinutes)
					if (Number.isFinite(rawInterval)) {
						const loadedInterval = Math.min(root.maxIntervalMinutes, Math.max(root.minIntervalMinutes, Math.round(rawInterval)))
						root.intervalMinutes = loadedInterval
						if (settings) settings.intervalMinutes = loadedInterval
					}
				}
				if (parsed.paused !== undefined) {
					const loadedPaused = Boolean(parsed.paused)
					root.paused = loadedPaused
					if (settings) settings.paused = loadedPaused
				}
			} catch (e) {
				console.warn("WallpaperRotator: Failed to parse saved state:", e)
			}
			root.stateLoaded = true
		}

		onLoadFailed: function(error) {
			// File does not exist yet; mark ready and write initial defaults
			root.stateLoaded = true
			root.saveState()
		}

		onSaved: {
			root.isSaving = false
		}

		onSaveFailed: function(error) {
			root.isSaving = false
			console.warn("WallpaperRotator: Failed to save state:", error)
		}
	}

	Timer {
		id: saveDebounceTimer
		interval: 250
		onTriggered: {
			root.isSaving = true
			const payload = {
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
		const numeric = Number(minutes)
		if (!Number.isFinite(numeric)) return
		const clamped = Math.min(root.maxIntervalMinutes, Math.max(root.minIntervalMinutes, Math.round(numeric)))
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
		interval: Math.min(root.maxIntervalMinutes, Math.max(root.minIntervalMinutes, root.intervalMinutes)) * 60 * 1000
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
			color: root.iconColor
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
				NumberAnimation { duration: 140; easing.type: Easing.OutCubic }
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
				const step = 5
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
		grabFocus: true
		color: "transparent"

		anchor.item: root
		anchor.rect.x: (root.width - width) / 2
		anchor.rect.y: root.height + 6

		implicitWidth: panelCard.implicitWidth
		implicitHeight: panelCard.implicitHeight

		onVisibleChanged: {
			if (!visible && root.panelOpen) root.close()
		}

		Rectangle {
			id: panelCard
			implicitWidth: 210
			implicitHeight: panelContent.implicitHeight + 20
			radius: Commons.Style.cornerRadius
			color: root.bgColor
			border.width: 2
			border.color: Commons.Color.accent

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
				// Interval stepper (- 30 min +)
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
						color: minusMouse.containsMouse ? Qt.rgba(root.fgColor.r, root.fgColor.g, root.fgColor.b, 0.2) : Qt.rgba(root.fgColor.r, root.fgColor.g, root.fgColor.b, 0.1)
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
						color: plusMouse.containsMouse ? Qt.rgba(root.fgColor.r, root.fgColor.g, root.fgColor.b, 0.2) : Qt.rgba(root.fgColor.r, root.fgColor.g, root.fgColor.b, 0.1)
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
							: (presetMouse.containsMouse ? Qt.rgba(root.fgColor.r, root.fgColor.g, root.fgColor.b, 0.16) : Qt.rgba(root.fgColor.r, root.fgColor.g, root.fgColor.b, 0.08))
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
						color: nextMouse.containsMouse ? Qt.rgba(root.fgColor.r, root.fgColor.g, root.fgColor.b, 0.2) : Qt.rgba(root.fgColor.r, root.fgColor.g, root.fgColor.b, 0.1)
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
						: (pauseMouse.containsMouse ? Qt.rgba(root.fgColor.r, root.fgColor.g, root.fgColor.b, 0.2) : Qt.rgba(root.fgColor.r, root.fgColor.g, root.fgColor.b, 0.1))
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
