pragma ComponentBehavior: Bound

import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

BarWidget {
  id: root
  moduleName: "io.github.mrfaul-tests.airplay-receiver"

  property var service: bar && bar.shell ? bar.shell.serviceFor(moduleName) : null

  // Optional demo overrides for `omarchy agent look plugin --set ...`
  property string demoPhase: ""
  property string demoMode: ""
  property string demoStream: ""
  property string demoClient: ""
  property string demoDecoder: ""
  property string demoName: ""
  property bool popupOpen: false

  function sanitizePlainText(value, maxLen) {
    var limit = maxLen || 120
    var cleaned = String(value === undefined || value === null ? "" : value)
      .replace(/[\u0000-\u001f\u007f]/g, " ")
      .replace(/[<>]/g, "")
      .replace(/\s+/g, " ")
      .trim()
    return cleaned.length > limit ? cleaned.slice(0, limit) : cleaned
  }

  readonly property string effectivePhase: demoPhase !== "" ? demoPhase : (service ? service.phase : "off")
  readonly property string effectiveMode: demoMode !== "" ? demoMode : (service ? service.streamMode : "")
  readonly property string effectiveStream: sanitizePlainText(demoStream !== "" ? demoStream : (service ? service.streamDetail : ""), 120)
  readonly property string effectiveClient: sanitizePlainText(demoClient !== "" ? demoClient : (service ? service.clientInfo : ""), 64)
  readonly property string effectiveDecoder: sanitizePlainText(demoDecoder !== "" ? demoDecoder : (service ? service.decoderName : ""), 48)
  readonly property string effectiveName: sanitizePlainText(demoName !== "" ? demoName : (service ? service.effectiveName : "Omarchy"), 63)

  readonly property bool isRunning: effectivePhase === "starting" || effectivePhase === "ready" || effectivePhase === "streaming"
  readonly property bool isStreaming: effectivePhase === "streaming"
  readonly property bool isError: effectivePhase === "error"
  readonly property bool hasUxplay: demoPhase !== "" ? true : (service ? service.hasUxplay : true)
  readonly property bool hasAvahi: demoPhase !== "" ? true : (service ? service.hasAvahi : true)
  readonly property bool fullscreenEnabled: service ? service.fullscreen : true
  readonly property bool hlsEnabled: service ? service.hlsSupport : true
  readonly property bool fixedPortsEnabled: service ? service.fixedPorts : true
  readonly property string currentAspect: service ? service.landscapeAspect : "1.97"
  readonly property int currentMaxKbps: service ? service.hlsMaxKbps : 8000

  readonly property string modeLabel: effectiveMode === "hls" ? strings.t("mode.hls")
    : effectiveMode === "mirror" ? strings.t("mode.mirror")
    : effectiveMode === "audio" ? strings.t("mode.audio")
    : strings.t("status.streaming")

  readonly property string statusLabel: isStreaming ? modeLabel
    : strings.t("status." + effectivePhase)

  readonly property string warningMessage: {
    if (!hasUxplay || (isError && service && service.errorCode === "noUxplay")) {
      return strings.t("warning.noUxplay")
    }
    if (isError && service && service.errorCode === "portBusy") {
      return strings.t("warning.portBusy")
    }
    if (!hasAvahi) {
      return strings.t("warning.noAvahi")
    }
    if (isError) {
      var detail = service ? sanitizePlainText(service.errorDetail, 96) : "error"
      return strings.t("warning.genericError").arg(detail)
    }
    return ""
  }

  readonly property string safeTooltip: {
    if (isError) {
      var errText = service ? sanitizePlainText(service.errorDetail || service.errorCode, 64) : "error"
      return sanitizePlainText(strings.t("tooltip.error").arg(errText), 140)
    }
    if (isStreaming) {
      var label = effectiveStream !== "" ? (modeLabel + " · " + effectiveStream) : modeLabel
      return sanitizePlainText(strings.t("tooltip.streaming").arg(label), 140)
    }
    if (effectivePhase === "ready") {
      return sanitizePlainText(strings.t("tooltip.ready").arg(effectiveName), 140)
    }
    if (effectivePhase === "starting") {
      return sanitizePlainText(strings.t("tooltip.starting"), 140)
    }
    return sanitizePlainText(strings.t("tooltip.off"), 140)
  }

  readonly property string cropLabel: strings.t("controls.crop." + currentAspect)
  readonly property string bitrateLabel: currentMaxKbps <= 0
    ? strings.t("controls.bitrate.auto")
    : strings.t("controls.bitrate.mbps").arg(Commons.I18n.formatNumber(currentMaxKbps / 1000, 0))

  function close() { popupOpen = false }

  function syncSettings() {
    if (service && typeof service.applySettings === "function") {
      service.applySettings(root.settings)
    }
  }

  onServiceChanged: syncSettings()
  onSettingsChanged: syncSettings()
  onPopupOpenChanged: {
    if (popupOpen && service && typeof service.probe === "function") service.probe()
  }
  Component.onCompleted: syncSettings()

  // Explicit horizontal & vertical bar sizing
  implicitWidth: root.vertical ? root.barSize : button.implicitWidth
  implicitHeight: root.vertical ? button.implicitHeight : root.barSize

  Commons.Translations {
    id: strings
    directory: Qt.resolvedUrl("i18n")
  }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: root.isError ? "󰀦"
      : root.isStreaming ? "󰄙"
      : root.isRunning ? "󰄘"
      : "󰞊"
    active: root.isError
    foreground: root.isStreaming ? Commons.Color.accent
      : root.bar ? root.bar.barForeground : Commons.Color.foreground
    dimmed: !root.isRunning && !root.isError
    tooltipText: root.safeTooltip
    onPressed: function(mouseButton) {
      if (mouseButton === Qt.RightButton) {
        if (root.service) root.service.toggle()
      } else {
        root.popupOpen = !root.popupOpen
      }
    }
  }

  PopupCard {
    id: popup
    anchorItem: root
    bar: root.bar
    owner: root
    open: root.popupOpen
    contentWidth: popup.fittedContentWidth(Style.space(340))
    contentHeight: popup.fittedContentHeight(content.implicitHeight)

    PopupContent {
      id: content
      width: parent.width
      strings: strings
      effectivePhase: root.effectivePhase
      effectiveMode: root.effectiveMode
      effectiveStream: root.effectiveStream
      effectiveClient: root.effectiveClient
      effectiveDecoder: root.effectiveDecoder
      effectiveName: root.effectiveName
      isRunning: root.isRunning
      isStreaming: root.isStreaming
      isError: root.isError
      fullscreenEnabled: root.fullscreenEnabled
      hlsEnabled: root.hlsEnabled
      fixedPortsEnabled: root.fixedPortsEnabled
      currentAspect: root.currentAspect
      currentMaxKbps: root.currentMaxKbps
      modeLabel: root.modeLabel
      statusLabel: root.statusLabel
      warningMessage: root.warningMessage
      cropLabel: root.cropLabel
      bitrateLabel: root.bitrateLabel
      onToggleReceiver: if (root.service) root.service.toggle()
      onToggleFullscreen: if (root.service) root.service.setFullscreen(!root.fullscreenEnabled)
      onToggleHls: if (root.service) root.service.setHlsSupport(!root.hlsEnabled)
      onCycleCrop: if (root.service) root.service.cycleLandscapeAspect()
      onCycleBitrate: if (root.service) root.service.cycleHlsMaxKbps()
    }
  }
}
