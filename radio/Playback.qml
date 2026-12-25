import QtQuick
import QtCore
import QtMultimedia
import "Watchdog.js" as Watchdog

Item {
    id: radio
    visible: false
    property int volume: 15
    property bool muted: false
    property string address: ""
    property string status: qsTr("Stopped")
    property string detail: ""
    property int retries: 0
    property int retryUnit: 1000
    property int failureLimit: 0
    property double connectingSince: 0
    property double lastProgress: 0
    property double healthySince: 0
    property double bufferingSince: 0
    property double lastContact: 0
    property double retryAt: 0
    property double positionSeen: 0
    property string serial: ""
    property var update: ({})
    property bool requested: false
    readonly property bool active: address !== ""
    readonly property bool live: active && status === qsTr("Playing")
    property var routing: null
    readonly property string target: routing ? routing.node : ""
    readonly property string outputName: routing && routing.selected ? routing.selected.label : qsTr("Choose an output")
    readonly property int losses: routing ? routing.losses : 0
    readonly property string bufferText: active && update.received ? Math.round(update.size / 1024) + " KiB" : ""
    readonly property url folder: StandardPaths.writableLocation(StandardPaths.RuntimeLocation) + "/pocket-dashboard-audio/"
    Settings { id: requests; location: radio.folder + "play.ini" }
    Settings { id: feedback; location: radio.folder + "player.ini" }
    onLossesChanged: pauseForOutput()
    onTargetChanged: pauseForOutput()

    function pauseForOutput() {
        if (!active) return
        stop("route")
        status = qsTr("Disconnected")
        detail = qsTr("Check output, then press Play")
    }
    function findOutput() {
        for (const device of devices.audioOutputs)
            if (String(device.id) === target) return device
        return null
    }
    readonly property string metadata: {
        if (!live) return ""
        if (update.title) return update.title
        const data = player.metaData
        const title = data.stringValue(MediaMetaData.Title)
        const artist = data.stringValue(MediaMetaData.ContributingArtist)
        return [artist, title].filter(Boolean).join(" - ") || data.stringValue(MediaMetaData.Genre)
    }
    function send(url, event) {
        serial = String(Math.max(Date.now(), Number(serial) + 1))
        const action = {id: serial, event: event, url: url, node: target}
        requests.setValue("request", encodeURIComponent(JSON.stringify(action)))
        requests.sync()
    }
    function clear(event) {
        watchdog.stop()
        poll.stop()
        retry.stop()
        update = {}
        lastProgress = healthySince = bufferingSince = positionSeen = 0
        if (requested) send("", event)
        requested = false
        player.stop()
        player.source = ""
    }
    function stop(event) {
        address = ""
        clear(event || "stop")
        detail = ""
        status = qsTr("Stopped")
    }
    function start(url) {
        stop()
        retries = 0
        address = url
        connectStream()
    }
    function connectStream() {
        if (!active) return
        const chosen = findOutput()
        if (!chosen) { pauseForOutput(); return }
        output.device = chosen
        if (!active || String(output.device.id) !== target) { pauseForOutput(); return }
        status = qsTr("Connecting")
        detail = ""
        connectingSince = lastContact = Date.now()
        send(address, "start")
        requested = true
        watchdog.start()
        poll.start()
    }
    function failed(reason) {
        if (!active || !watchdog.running) return
        clear(reason)
        if (failureLimit && retries >= failureLimit) {
            address = ""
            status = qsTr("Error")
            return
        }
        const wait = Watchdog.delay(retries++) * retryUnit
        status = qsTr("Recovering")
        retryAt = Date.now() + wait
        detail = wait ? qsTr("Retry in %1 s").arg(Math.ceil(wait/1000)) : qsTr("Retrying")
        retry.interval = Math.max(1, wait)
        retry.start()
    }
    function buffering() {
        if (!bufferingSince) bufferingSince = Date.now()
        healthySince = 0
        status = qsTr("Buffering")
    }
    function readStatus() {
        feedback.sync()
        let msg
        try { msg = JSON.parse(feedback.value("snapshot", "{}")) } catch (e) { return }
        if (msg.id !== serial || msg.beat === update.beat) return
        lastContact = Date.now()
        if (msg.error === "route") { pauseForOutput(); return }
        if (msg.error === "player" || msg.error === "unavailable") {
            stop("player")
            status = qsTr("Error")
            detail = msg.error === "unavailable" ? qsTr("Station unavailable or restricted") :
                     qsTr("Check the stream URL and curl")
            return
        }
        if (msg.error) { failed("network"); return }
        update = msg
        if (!player.source.toString() && msg.source) {
            player.source = msg.source
            if (watchdog.running) player.play()
        }
        if ((msg.received && !lastProgress) || (lastProgress && !msg.verified) ||
            (lastProgress && lastContact - lastProgress > 2500 &&
                (msg.filling || player.mediaStatus === MediaPlayer.StalledMedia)))
            buffering()
        else if (lastProgress && lastContact - lastProgress > 2500) {
            healthySince = bufferingSince = 0
            status = qsTr("Recovering")
            detail = qsTr("Waiting for audio progress")
        }
    }
    MediaDevices {
        id: devices
        onAudioOutputsChanged: if (radio.active && !radio.findOutput()) radio.pauseForOutput()
    }
    MediaPlayer {
        id: player
        audioOutput: AudioOutput {
            id: output
            onDeviceChanged: if (radio.active && String(device.id) !== radio.target) radio.pauseForOutput()
            muted: radio.muted || !radio.active || !radio.update.verified || String(device.id) !== radio.target
            volume: Math.pow(radio.volume / 100, 3)
        }
        onErrorOccurred: (error, message) => {
            if (!watchdog.running) return
            if (error === MediaPlayer.FormatError || error === MediaPlayer.AccessDeniedError) {
                radio.stop("player")
                radio.status = qsTr("Error")
                radio.detail = qsTr("Unsupported or restricted stream")
            } else radio.failed("network")
        }
        onMediaStatusChanged: {
            if (mediaStatus === MediaPlayer.EndOfMedia) radio.failed("eof")
            if (mediaStatus === MediaPlayer.InvalidMedia) radio.failed("network")
        }
        onPlaybackStateChanged: if (playbackState === MediaPlayer.StoppedState &&
                                    watchdog.running && radio.lastProgress) radio.failed("player")
        onPositionChanged: (position) => {
            if (!watchdog.running || position <= radio.positionSeen || !hasAudio ||
                playbackState !== MediaPlayer.PlayingState || !radio.update.verified) return
            const now = Date.now()
            radio.positionSeen = position
            if (!radio.healthySince || now - radio.lastProgress > 2500) radio.healthySince = now
            radio.bufferingSince = 0
            radio.lastProgress = now
            if (now - radio.healthySince >= 60000) radio.retries = 0
            radio.detail = ""
            radio.status = qsTr("Playing")
        }
    }
    Timer { id: retry; onTriggered: radio.connectStream() }
    Timer {
        interval: 1000; repeat: true; running: retry.running
        onTriggered: radio.detail = qsTr("Retry in %1 s").arg(Math.max(0, Math.ceil((radio.retryAt - Date.now())/1000)))
    }
    Timer { id: poll; interval: radio.live ? 900 : 200; repeat: true; onTriggered: radio.readStatus() }
    Timer {
        id: watchdog
        interval: 5000
        repeat: true
        onTriggered: {
            const now = Date.now()
            const elapsed = t => t ? (now - t)/1000 : 0
            if (elapsed(radio.lastContact) > 5) {
                radio.update = {}
                radio.healthySince = 0
                radio.status = qsTr("Recovering")
                radio.detail = qsTr("Waiting for player")
            }
            const reason = Watchdog.reason(elapsed(radio.connectingSince), elapsed(radio.lastProgress),
                elapsed(radio.bufferingSince), elapsed(radio.lastContact), !!radio.lastProgress)
            if (reason) radio.failed(reason)
        }
    }
    Component.onDestruction: stop()
}
