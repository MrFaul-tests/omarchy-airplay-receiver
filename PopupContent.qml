pragma ComponentBehavior: Bound

import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

Column {
  id: root

  required property var strings
  property string effectivePhase: "off"
  property string effectiveMode: ""
  property string effectiveStream: ""
  property string effectiveClient: ""
  property string effectiveDecoder: ""
  property string effectiveName: "Omarchy"
  property bool isRunning: false
  property bool isStreaming: false
  property bool isError: false
  property bool fullscreenEnabled: true
  property bool hlsEnabled: true
  property bool fixedPortsEnabled: true
  property string currentAspect: "1.97"
  property int currentMaxKbps: 8000
  property string modeLabel: ""
  property string statusLabel: ""
  property string warningMessage: ""
  property string cropLabel: ""
  property string bitrateLabel: ""

  signal toggleReceiver()
  signal toggleFullscreen()
  signal toggleHls()
  signal cycleCrop()
  signal cycleBitrate()

  spacing: Style.space(10)

  component PlainText: Text {
    textFormat: Text.PlainText
    font.family: Style.font.family
    color: Commons.Color.popups.text
  }

  // Header: icon + title + live status pill
  Row {
    width: parent.width
    spacing: Style.space(8)

    PlainText {
      id: headerIcon
      text: root.isStreaming ? "󰄙" : "󰄘"
      font.pixelSize: Style.font.title
      color: root.isStreaming ? Commons.Color.accent
        : root.isError ? Commons.Color.urgent
        : Commons.Color.popups.text
      anchors.verticalCenter: parent.verticalCenter
    }

    PlainText {
      text: root.strings.t("title")
      font.pixelSize: Style.font.subtitle
      font.bold: true
      anchors.verticalCenter: parent.verticalCenter
      width: Math.max(0, parent.width - headerIcon.implicitWidth - badge.width - Style.space(16))
      elide: Text.ElideRight
    }

    Rectangle {
      id: badge
      height: Style.space(22)
      width: badgeLabel.implicitWidth + Style.space(14)
      radius: Style.cornerRadius > 0 ? height / 2 : 0
      anchors.verticalCenter: parent.verticalCenter
      color: root.isStreaming
        ? Qt.rgba(Commons.Color.accent.r, Commons.Color.accent.g, Commons.Color.accent.b, 0.2)
        : root.isError
          ? Qt.rgba(Commons.Color.urgent.r, Commons.Color.urgent.g, Commons.Color.urgent.b, 0.2)
          : Qt.rgba(Commons.Color.popups.text.r, Commons.Color.popups.text.g, Commons.Color.popups.text.b, 0.1)

      PlainText {
        id: badgeLabel
        anchors.centerIn: parent
        text: root.statusLabel
        font.pixelSize: Style.font.caption
        font.bold: root.isStreaming || root.isError
        color: root.isStreaming ? Commons.Color.accent
          : root.isError ? Commons.Color.urgent
          : Commons.Color.popups.text
      }
    }
  }

  // Primary power toggle
  Toggle {
    width: parent.width
    label: root.strings.t("toggle.label")
    description: root.isRunning
      ? root.strings.t("toggle.desc.on").arg(root.effectiveName)
      : root.strings.t("toggle.desc.off")
    checked: root.isRunning
    foreground: Commons.Color.popups.text
    accent: Commons.Color.accent
    onClicked: root.toggleReceiver()
  }

  // Live streaming details card
  Rectangle {
    visible: root.isStreaming
    width: parent.width
    height: sessionCol.implicitHeight + Style.space(18)
    radius: Style.cornerRadius > 0 ? Style.space(6) : 0
    color: Qt.rgba(Commons.Color.accent.r, Commons.Color.accent.g, Commons.Color.accent.b, 0.1)
    border.width: 1
    border.color: Qt.rgba(Commons.Color.accent.r, Commons.Color.accent.g, Commons.Color.accent.b, 0.35)

    Column {
      id: sessionCol
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      anchors.margins: Style.space(10)
      spacing: Style.space(4)

      PlainText {
        text: root.strings.t("session.title") + " · " + root.modeLabel
        font.pixelSize: Style.font.caption
        font.bold: true
        color: Commons.Color.accent
        width: parent.width
        elide: Text.ElideRight
      }

      PlainText {
        visible: root.effectiveClient !== ""
        text: root.strings.t("session.client").arg(root.effectiveClient)
        font.pixelSize: Style.font.caption
        width: parent.width
        elide: Text.ElideRight
      }

      PlainText {
        visible: root.effectiveStream !== ""
        text: root.strings.t("session.stream").arg(root.effectiveStream)
        font.pixelSize: Style.font.caption
        width: parent.width
        elide: Text.ElideRight
      }

      PlainText {
        visible: root.effectiveDecoder !== ""
        text: root.strings.t("session.decoder").arg(root.effectiveDecoder)
        font.pixelSize: Style.font.caption
        opacity: 0.78
        width: parent.width
        elide: Text.ElideRight
      }
    }
  }

  // Warning / error banner
  Rectangle {
    visible: root.warningMessage !== ""
    width: parent.width
    height: warnLabel.implicitHeight + Style.space(16)
    radius: Style.cornerRadius > 0 ? Style.space(6) : 0
    color: Qt.rgba(Commons.Color.urgent.r, Commons.Color.urgent.g, Commons.Color.urgent.b, 0.14)
    border.width: 1
    border.color: Qt.rgba(Commons.Color.urgent.r, Commons.Color.urgent.g, Commons.Color.urgent.b, 0.4)

    PlainText {
      id: warnLabel
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      anchors.margins: Style.space(9)
      text: root.warningMessage
      font.pixelSize: Style.font.caption
      color: Commons.Color.urgent
      wrapMode: Text.WordWrap
    }
  }

  PanelSeparator {
    width: parent.width
  }

  // Quick runtime options (2x2 grid)
  PlainText {
    text: root.strings.t("controls.title")
    font.pixelSize: Style.font.caption
    opacity: 0.7
  }

  Grid {
    width: parent.width
    columns: 2
    columnSpacing: Style.space(6)
    rowSpacing: Style.space(6)

    readonly property real cellWidth: Math.floor((width - columnSpacing) / 2)

    Button {
      width: parent.cellWidth
      height: Style.space(32)
      bordered: true
      selected: root.fullscreenEnabled
      text: root.strings.t("controls.fullscreen")
      onClicked: root.toggleFullscreen()
    }

    Button {
      width: parent.cellWidth
      height: Style.space(32)
      bordered: true
      selected: root.hlsEnabled
      text: root.strings.t("controls.hls")
      onClicked: root.toggleHls()
    }

    Button {
      width: parent.cellWidth
      height: Style.space(32)
      bordered: true
      selected: root.currentAspect !== "off"
      text: root.strings.t("controls.crop").arg(root.cropLabel)
      onClicked: root.cycleCrop()
    }

    Button {
      width: parent.cellWidth
      height: Style.space(32)
      bordered: true
      selected: root.currentMaxKbps > 0
      text: root.strings.t("controls.bitrate").arg(root.bitrateLabel)
      onClicked: root.cycleBitrate()
    }
  }

  PanelSeparator {
    width: parent.width
  }

  // Footer
  Column {
    width: parent.width
    spacing: Style.space(2)

    PlainText {
      text: root.fixedPortsEnabled ? root.strings.t("footer.ports.fixed") : root.strings.t("footer.ports.dynamic")
      font.pixelSize: Style.font.caption
      opacity: 0.65
      width: parent.width
      elide: Text.ElideRight
    }

    PlainText {
      text: root.strings.t("footer.hint")
      font.pixelSize: Style.font.caption
      opacity: 0.55
      width: parent.width
      elide: Text.ElideRight
    }
  }
}
