import QtQuick
import Quickshell
import Quickshell.Io

Item {
  id: root

  property var shell: null

  readonly property string pluginDir: decodeURIComponent(String(Qt.resolvedUrl(".")).replace(/^file:\/\//, "")).replace(/\/+$/, "")
  readonly property string runnerPath: pluginDir + "/bin/omarchy-airplay-receiver-run"

  // off, starting, ready, streaming, error
  property string phase: "off"
  // "", mirror, hls, audio
  property string streamMode: ""
  property string clientInfo: ""
  property string streamDetail: ""
  property string decoderName: ""
  property string errorCode: ""
  property string errorDetail: ""

  property bool hasUxplay: true
  property bool hasAvahi: true
  property string uxplayBinary: ""
  property string detectedHostname: "Omarchy"

  // Settings (populated from manifest defaults & BarWidget settings; editable live from popup)
  property string uxplayPath: ""
  property string receiverName: ""
  property bool autoStart: false
  property bool fullscreen: true
  property bool hlsSupport: true
  property int hlsMaxKbps: 8000
  property int hlsBufferMs: 5000
  property bool fixedPorts: true
  property bool noFreeze: true
  property bool h265Mirror: false
  property string landscapeAspect: "1.97"
  property string videoSink: "auto"
  property bool softwareDecode: false
  property string preferredLang: ""

  property bool _stopping: false
  property bool _restarting: false
  property bool _settingsLoaded: false
  property bool _autoStarted: false
  property string _lastSignature: ""

  readonly property string effectiveName: {
    var n = sanitizeText(receiverName, 63)
    return n !== "" ? n : (detectedHostname !== "" ? detectedHostname : "Omarchy")
  }

  function sanitizeText(value, maxLen) {
    var limit = maxLen || 120
    var cleaned = String(value === undefined || value === null ? "" : value)
      .replace(/[\u0000-\u001f\u007f]/g, " ")
      .replace(/[<>]/g, "")
      .replace(/\s+/g, " ")
      .trim()
    return cleaned.length > limit ? cleaned.slice(0, limit) : cleaned
  }

  function boolVal(obj, key, fallback) {
    if (!obj || obj[key] === undefined || obj[key] === null) return fallback
    if (typeof obj[key] === "boolean") return obj[key]
    return String(obj[key]).toLowerCase() === "true"
  }

  function intVal(obj, key, fallback, minV, maxV) {
    if (!obj || obj[key] === undefined || obj[key] === null) return fallback
    var n = parseInt(obj[key], 10)
    if (isNaN(n)) return fallback
    if (minV !== undefined && n < minV) return minV
    if (maxV !== undefined && n > maxV) return maxV
    return n
  }

  function strVal(obj, key, fallback, maxLen) {
    if (!obj || obj[key] === undefined || obj[key] === null) return fallback
    return sanitizeText(obj[key], maxLen || 120)
  }

  function configSignature() {
    return JSON.stringify([
      uxplayPath, receiverName, fullscreen, hlsSupport, hlsMaxKbps,
      hlsBufferMs, fixedPorts, noFreeze, h265Mirror, landscapeAspect,
      videoSink, softwareDecode, preferredLang
    ])
  }

  function applySettings(cfg) {
    if (!cfg || typeof cfg !== "object") return
    var prevSig = _lastSignature
    uxplayPath = strVal(cfg, "uxplayPath", "", 256)
    receiverName = strVal(cfg, "receiverName", "", 63)
    autoStart = boolVal(cfg, "autoStart", false)
    fullscreen = boolVal(cfg, "fullscreen", true)
    hlsSupport = boolVal(cfg, "hlsSupport", true)
    hlsMaxKbps = intVal(cfg, "hlsMaxKbps", 8000, 0, 40000)
    hlsBufferMs = intVal(cfg, "hlsBufferMs", 5000, 1000, 30000)
    fixedPorts = boolVal(cfg, "fixedPorts", true)
    noFreeze = boolVal(cfg, "noFreeze", true)
    h265Mirror = boolVal(cfg, "h265Mirror", false)

    var aspect = strVal(cfg, "landscapeAspect", "1.97", 16)
    landscapeAspect = (aspect === "off" || aspect === "1.78" || aspect === "1.97") ? aspect : "1.97"

    var sink = strVal(cfg, "videoSink", "auto", 32)
    var allowedSinks = ["auto", "xvimagesink", "waylandsink", "glimagesink", "vaapisink", "vulkansink"]
    videoSink = allowedSinks.indexOf(sink) >= 0 ? sink : "auto"

    softwareDecode = boolVal(cfg, "softwareDecode", false)
    preferredLang = strVal(cfg, "preferredLang", "", 32)

    var nextSig = configSignature()
    _lastSignature = nextSig
    var firstLoad = !_settingsLoaded
    _settingsLoaded = true

    if (firstLoad) {
      probe()
      if (autoStart && !_autoStarted) {
        _autoStarted = true
        start()
      }
    } else if (prevSig !== "" && prevSig !== nextSig && uxplayProc.running) {
      restart()
    }
  }

  function probe() {
    if (probeProc.running) return
    probeProc.command = [runnerPath, "probe", uxplayPath]
    probeProc.running = true
  }

  function clearSession() {
    streamMode = ""
    clientInfo = ""
    streamDetail = ""
    decoderName = ""
  }

  function start() {
    if (uxplayProc.running) return
    _stopping = false
    _restarting = false
    errorCode = ""
    errorDetail = ""
    clearSession()
    phase = "starting"
    uxplayProc.environment = {
      AIRPLAY_UXPLAY_PATH: uxplayPath,
      AIRPLAY_NAME: receiverName,
      AIRPLAY_FULLSCREEN: fullscreen ? "1" : "0",
      AIRPLAY_HLS: hlsSupport ? "1" : "0",
      AIRPLAY_HLS_KBPS: String(hlsMaxKbps),
      AIRPLAY_HLS_BUFFER_MS: String(hlsBufferMs),
      AIRPLAY_FIXED_PORTS: fixedPorts ? "1" : "0",
      AIRPLAY_NOFREEZE: noFreeze ? "1" : "0",
      AIRPLAY_H265: h265Mirror ? "1" : "0",
      AIRPLAY_LANDSCAPE_ASPECT: landscapeAspect,
      AIRPLAY_VIDEO_SINK: videoSink,
      AIRPLAY_SW_DECODE: softwareDecode ? "1" : "0",
      AIRPLAY_LANG: preferredLang
    }
    uxplayProc.command = [runnerPath, "run"]
    uxplayProc.running = true
    probe()
  }

  function stop() {
    _restarting = false
    restartTimer.stop()
    if (!uxplayProc.running) {
      phase = "off"
      clearSession()
      return
    }
    _stopping = true
    uxplayProc.running = false
  }

  function restart() {
    if (!uxplayProc.running) {
      start()
      return
    }
    _restarting = true
    _stopping = true
    uxplayProc.running = false
  }

  function toggle() {
    if (phase === "off" || phase === "error") start()
    else stop()
  }

  function setFullscreen(enabled) {
    fullscreen = !!enabled
    _lastSignature = configSignature()
    if (uxplayProc.running) restart()
  }

  function setHlsSupport(enabled) {
    hlsSupport = !!enabled
    _lastSignature = configSignature()
    if (uxplayProc.running) restart()
  }

  function cycleLandscapeAspect() {
    var order = ["off", "1.97", "1.78"]
    var idx = order.indexOf(landscapeAspect)
    landscapeAspect = order[(idx + 1) % order.length]
    _lastSignature = configSignature()
    if (uxplayProc.running) restart()
  }

  function cycleHlsMaxKbps() {
    var order = [0, 4000, 8000, 15000]
    var idx = order.indexOf(hlsMaxKbps)
    hlsMaxKbps = order[(idx + 1) % order.length]
    _lastSignature = configSignature()
    if (uxplayProc.running) restart()
  }

  function handleLine(rawLine, isStderr) {
    var line = sanitizeText(rawLine, 240)
    if (line === "") return

    if (line.indexOf("ERROR:NO_UXPLAY") >= 0) {
      hasUxplay = false
      errorCode = "noUxplay"
      errorDetail = ""
      return
    }

    if (line.indexOf("Address already in use") >= 0
        || line.indexOf("bind failed") >= 0
        || line.indexOf("Failed to bind") >= 0
        || line.indexOf("cannot bind") >= 0) {
      errorCode = "portBusy"
      errorDetail = line
      return
    }

    if (line.indexOf("Initialized server socket(s)") >= 0) {
      errorCode = ""
      errorDetail = ""
      if (phase === "starting" || phase === "error") phase = "ready"
      return
    }

    if (line.indexOf("Remote:") === 0) {
      var ip = sanitizeText(line.slice(7), 64)
      if (ip !== "" && ip !== "127.0.0.1" && ip !== "::1" && ip.indexOf("0000:0000:0000:0000:0000:0000:0000:0001") < 0) {
        clientInfo = ip
      }
      return
    }

    if (line.indexOf("YouTube HLS variant:") >= 0) {
      var vIdx = line.indexOf("YouTube HLS variant:")
      streamDetail = sanitizeText(line.slice(vIdx + 20), 120)
      streamMode = "hls"
      phase = "streaming"
      return
    }

    if (line.indexOf("on_video_play:") >= 0) {
      streamMode = "hls"
      phase = "streaming"
      return
    }

    if (line.indexOf("HLS video decoder:") >= 0) {
      var dIdx = line.indexOf("HLS video decoder:")
      decoderName = sanitizeText(line.slice(dIdx + 18), 48)
      return
    }

    if (line.indexOf("Begin streaming to GStreamer video pipeline") >= 0) {
      streamMode = "mirror"
      streamDetail = ""
      phase = "streaming"
      return
    }

    if (line.indexOf("video format is h265") >= 0) {
      var hIdx = line.indexOf("video format is")
      streamDetail = sanitizeText(line.slice(hIdx + 15), 96)
      return
    }

    if (line.indexOf("Begin streaming to GStreamer audio pipeline") >= 0) {
      if (streamMode === "") streamMode = "audio"
      phase = "streaming"
      return
    }

    if (line.indexOf("on_video_stop") >= 0
        || line.indexOf("raop_rtp_mirror stopping") >= 0
        || line.indexOf("End-Of-Stream (video)") >= 0) {
      if (uxplayProc.running) {
        phase = "ready"
        clearSession()
      }
      return
    }

    if (isStderr && phase === "starting" && errorDetail === "") {
      errorDetail = line
    }
  }

  function handleProbeLine(rawLine) {
    var line = String(rawLine || "").trim()
    if (line.indexOf("UXPLAY_BIN=") === 0) {
      uxplayBinary = sanitizeText(line.slice(11), 256)
    } else if (line.indexOf("HAS_UXPLAY=") === 0) {
      hasUxplay = line.slice(11) === "1"
    } else if (line.indexOf("HAS_AVAHI=") === 0) {
      hasAvahi = line.slice(10) === "1"
    } else if (line.indexOf("HOSTNAME=") === 0) {
      var host = sanitizeText(line.slice(9), 63)
      if (host !== "") detectedHostname = host
    }
  }

  Process {
    id: probeProc
    stdout: SplitParser { onRead: function(line) { root.handleProbeLine(line) } }
  }

  Process {
    id: uxplayProc
    stdout: SplitParser { onRead: function(line) { root.handleLine(line, false) } }
    stderr: SplitParser { onRead: function(line) { root.handleLine(line, true) } }
    onExited: function(exitCode, exitStatus) {
      var wasStopping = root._stopping
      var wasRestarting = root._restarting
      root._stopping = false
      root._restarting = false
      root.clearSession()

      if (wasRestarting) {
        root.phase = "starting"
        restartTimer.start()
        return
      }
      if (wasStopping) {
        root.phase = "off"
        root.errorCode = ""
        root.errorDetail = ""
        return
      }

      root.phase = "error"
      if (root.errorCode === "") {
        root.errorCode = exitCode === 127 ? "noUxplay" : "exited"
      }
      if (root.errorDetail === "") {
        root.errorDetail = "exit " + exitCode
      }
    }
  }

  Timer {
    id: restartTimer
    interval: 350
    repeat: false
    onTriggered: root.start()
  }

  IpcHandler {
    target: "io.github.mrfaul-tests.airplay-receiver"

    function toggle(): void { root.toggle() }
    function start(): void { root.start() }
    function stop(): void { root.stop() }
    function status(): string {
      return JSON.stringify({
        phase: root.phase,
        name: root.effectiveName,
        mode: root.streamMode,
        client: root.clientInfo,
        stream: root.streamDetail,
        decoder: root.decoderName,
        hasUxplay: root.hasUxplay,
        hasAvahi: root.hasAvahi
      })
    }
  }

  Component.onCompleted: probe()
  Component.onDestruction: {
    _stopping = true
    _restarting = false
    if (uxplayProc.running) uxplayProc.running = false
  }
}
