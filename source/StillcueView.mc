import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.Timer;
import Toybox.Time;
import Toybox.WatchUi;

class StillcueView extends PhoneView {
    private var clock as Timer.Timer;
    private var big as Graphics.FontType;
    private var frame as Frame?;
    private var jpegCapable as Boolean = false;
    private var detailWidth as Number = 0;
    private var detail as Boolean = false;
    private var surface as FinderSurface?;
    private var photoFrame as WatchUi.BitmapResource?;
    private var patchFrame as Graphics.BufferedBitmap?;
    private var earlier as WatchUi.BitmapResource?;
    private var smooth as Boolean = false;
    private var reference as Number = -1;
    private var tiles as Boolean = false;
    private var meter as PreviewMeter?;
    private var probe as Boolean = false;
    private var binary as Boolean = false;
    private var plain as Boolean = false;
    private var quick as Boolean = false;
    private var legacy as Boolean = false;
    private var missed as Number = 0;
    private var streamLimit as Number = 0;
    private var incoming as ByteArray?;
    private var buffer as Frame?;
    private var scan as Number = 0;
    private var painter as Timer.Timer;
    private var liveID as Number = 0;
    private var liveIndex as Number = 0;
    private var lastPacket as Number = 0;
    private var resolution as Number = 32;
    private var askedAt as Number = 0;
    private var pictureAt as Number = 0;
    private var uncluttered as Boolean = false;
    private var attempted as Boolean = false;
    private var cancelled as Boolean = false;
    private var active as Boolean = false;
    private var busy as Boolean = false;
    private var front as Boolean = false;
    private var zoom as Number = 10;
    private var lower as Number = 10;
    private var upper as Number = 30;
    private var continuous as Boolean = false;
    private var wheel as Boolean = false;
    // Button navigation moves clockwise from the shutter around the side controls.
    private var focus as Number = 0;
    private var selected as Number = 10;
    (:dragAPI)
    private var touch as Number = 0;
    (:dragAPI)
    private var anchor as Number = 0;
    private var dragging as Boolean = false;
    private var ignoreTapUntil as Number = 0;
    private var zoomDue as Number = 0;
    private var supportsVideo as Boolean = false;
    private var wantsFrames as Boolean = false;
    private var video as Boolean = false;
    private var recording as Boolean = false;
    private var recordBegan as Number = 0;
    private var delay as Number = 0;
    private var ticking as Boolean = false;
    private var deadline as Number = 0;
    private var timerSession as Number = 0;
    private var timerAction as String = "";
    private var remaining as Number = 0;
    private var notice as String = "";
    private var noticeAt as Number = 0;
    private var nextPoll as Number = 0;
    private var queued as String = "";
    private var queuedAt as Number = 0;
    private var lastRequest as String = "";
    private var status as String = "";
    private var acknowledged as Boolean = false;
    private var lastSecond as Number = -1;

    function initialize() {
        PhoneView.initialize();
        var screen = System.getDeviceSettings();
        jpegCapable = nativeImages();
        detailWidth = finderWidth(screen.screenWidth,screen.screenHeight,jpegCapable);
        clock = new Timer.Timer();
        painter = new Timer.Timer();
        big = WatchUi.loadResource(Rez.Fonts.Readout) as Graphics.FontType;
    }

    function onShow() as Void {
        listen();
        clock.start(method(:tick),125,true);
        // A single automatic handshake on launch. A missing phone leaves a
        // stable action and never replays a shutter, zoom or recording tap.
        if (!attempted && System.getDeviceSettings().phoneConnected) {
            attempted = true;
            connect();
        }
    }

    function onHide() as Void {
        clock.stop();
        unplug();
        reset();
    }

    private function clearPreview() as Void {
        painter.stop();
        earlier = null;
        surface = null;
        scan = 0;
        incoming = null;
        resolution = 32;
        liveID = 0;
        buffer = null;
        frame = null;
        photoFrame = null;
        patchFrame = null;
        reference = -1;
    }

    function renderPreview() as Void {
        var image = buffer;
        var source = incoming;
        if (!active || !wantsFrames || image == null || source == null) {
            painter.stop();
            return;
        }
        scan = source.size() == 1200 ? image.drawRows(source,scan) : image.drawColor(source,scan);
        if (scan < 0) { clearPreview(); return; }
        if (scan == image.height) {
            painter.stop();
            incoming = null;
            buffer = frame;
            frame = image;
            photoFrame = null;
            patchFrame = null;
            reference = -1;
            pictureAt = System.getTimer();
            if (meter != null) { meter.decoded(); }
            WatchUi.requestUpdate();
        }
    }

    private function reset() as Void {
        clearPreview();
        active = false;
        detail = false;
        legacy = false;
        meter = null;
        probe = false;
        binary = false;
        smooth = false;
        quick = false;
        tiles = false;
        plain = false;
        missed = 0;
        uncluttered = false;
        ticking = false;
        frame = null;
        queued = "";
        busy = false;
        recording = false;
        video = false;
        notice = "";
        lastRequest = "";
        wantsFrames = false;
        session = 0;
        waiting = 0;
        status = "";
        acknowledged = false;
        delay = 0;
        front = false;
        zoom = 10;
        lower = 10;
        upper = 30;
        continuous = false;
        wheel = false;
        focus = 0;
        dragging = false;
        zoomDue = 0;
        selected = 10;
        supportsVideo = false;
    }

    function cameraReady() as Void {
        if (!active && !cancelled && waiting == 0) { connect(); }
    }

    private function connect() as Void {
        if (waiting != 0) { return; }
        reset();
        cancelled = false;
        lastRequest = "sync";
        if (detailWidth > 0) { ask("sync",{"i"=>7,"x"=>detailWidth}); }
        else { ask("sync",{"i"=>jpegCapable ? 2 : 1,"x"=>jpegCapable ? 192 : resolution}); }
        WatchUi.requestUpdate();
    }

    function failed() as Void {
        var check = recording || busy || lastRequest.equals("photo") || lastRequest.equals("start") ||
            lastRequest.equals("stop");
        reset();
        status = check ? "Check your iPhone" : "Open Camera in Fieldpin";
        WatchUi.requestUpdate();
    }

    private function message(text as String) as Void {
        notice = text;
        noticeAt = System.getTimer();
        WatchUi.requestUpdate();
    }

    private function readZoom(packet as Reply, factor as Number) as Void {
        zoom = factor*10;
        continuous = false;
        var lo = integer(packet["lo"]);
        if (lo == null || lo < 1) { return; }
        var hi = integer(packet["hi"]);
        if (hi == null || hi > 100 || hi < lo) { return; }
        var ratio = integer(packet["level"]);
        if (ratio == null || ratio < lo || ratio > hi) { return; }
        continuous = true;
        lower = lo;
        upper = hi;
        zoom = ratio;
        // A late frame can carry the old setting while the dial change
        // waits behind the radio. Only unsolicited values may move the dial.
        if (!dragging && zoomDue == 0 && !queued.equals("magnify")) { selected = zoom; }
    }

    function received(packet as Reply) as Void {
        var mode = packet["mode"];
        var factor = integer(packet["z"]);
        if (!"camera".equals(packet["op"]) || session <= 0 ||
            (!"ready".equals(mode) && !"video".equals(mode) && !"busy".equals(mode)) ||
            factor == null || factor < 1 || factor > 3) { failed(); return; }
        var now = System.getTimer();
        active = true;
        if (lastRequest.equals("sync")) {
            meter = integer(packet["bench"]) == 1 ? new PreviewMeter(now) : null;
            probe = integer(packet["wire"]) == 1;
            smooth = integer(packet["motion"]) == 1;
            detail = detailWidth > 0 && integer(packet["detail"]) == 1 && carriesBytes(packet["probe"]);
            if (detail) { binary = true; probe = false; }
        }
        front = integer(packet["front"]) == 1;
        readZoom(packet,factor);
        supportsVideo = integer(packet["movie"]) == 1;
        wantsFrames = integer(packet["preview"]) == 1;
        quick = !legacy && jpegCapable && integer(packet["codec"]) == 2;
        tiles = quick && !plain && integer(packet["tiles"]) == 1;
        busy = "busy".equals(mode);
        recording = "video".equals(mode);
        if (recording) {
            var seconds = integer(packet["seconds"]);
            if (seconds == null || seconds < 0 || seconds > 86400) { seconds = 0; }
            recordBegan = now-seconds*1000;
            video = true;
        }
        if (!supportsVideo) { video = false; }
        if (recording || (focus == 4 && !supportsVideo)) { focus = 0; }
        // A phone capture can start and finish between arming and expiry.
        // Cancel on the first conflicting reply, even if ready returns later.
        if (ticking && !timerValid()) { ticking = false; message("Cancelled"); }
        var result = packet["result"];
        if ("saved".equals(result)) {
            if (!acknowledged) { pulse(); message("Saved"); }
            acknowledged = true;
        } else {
            acknowledged = false;
            if ("error".equals(result) || "check".equals(result)) { message("Check phone"); }
        }
        nextPoll = now + (busy || lastRequest.equals("sync") ? 100 : (wantsFrames ? 150 : 2200));
        if (!wantsFrames) { clearPreview(); }
        else if (lastRequest.equals("frame")) { acceptFrame(packet,now); }
        if (!queued.equals("")) {
            var op = queued;
            queued = "";
            if (now-queuedAt <= 2000 && !busy && (recording == op.equals("stop"))) {
                sendAction(op);
            } else { message("Tap again"); }
        }
        WatchUi.requestUpdate();
    }

    private function restoreColor() as Void {
        detail = false;
        surface = null;
        liveID = 0;
        quick = false;
        legacy = true;
        resolution = 48;
        nextPoll = System.getTimer();
    }

    private function retireMotion() as Void {
        var layer = surface;
        if (layer != null && layer.moving()) {
            painter.stop();
            layer.finish();
        }
    }

    function advanceMotion() as Void {
        var layer = surface;
        if (layer == null || !layer.moving() || !active || !wantsFrames) { painter.stop(); return; }
        layer.advance();
        if (!layer.moving()) { painter.stop(); }
        // One refresh may carry several measured positions. Only the
        // incoming camera update counts toward the delivery rate.
        WatchUi.requestUpdate();
    }

    private function retryDetail() as Void {
        retireMotion();
        // Retire the lost reference. A new grant cannot accidentally reuse it.
        var layer = surface;
        if (layer != null) { layer.serial = 0; }
        missed++;
        if (missed >= 3) {
            detail = false;
            surface = null;
            missed = 0;
        }
        liveID = 0;
        nextPoll = System.getTimer();
    }

    private function displayDetail(value as Object?) as Boolean {
        var layer = surface;
        if (layer == null) { layer = new FinderSurface(detailWidth); }
        retireMotion();
        if (!(value instanceof ByteArray) || !layer.receive(value)) {
            retryDetail();
            return false;
        }
        surface = layer;
        pictureAt = System.getTimer();
        missed = 0;
        if (!layer.changed) { return true; }
        if (layer.moving()) {
            if (busy || dragging || wheel || !queued.equals("")) { layer.finish(); }
            else {
                try { painter.start(method(:advanceMotion),50,true); }
                catch (e) { layer.finish(); }
            }
        }
        if (meter != null) { meter.decoded(); }
        WatchUi.requestUpdate();
        return true;
    }

    private function displayScan(value as Object?, index as Number) as Boolean {
        if (detail) { return displayDetail(value); }
        var data = smooth && binary && extendedImage(value) ? (value as ByteArray) : scanData(value,binary);
        if (data == null) { return false; }
        if (data[0] == 1) {
            var base = photoFrame;
            if (!tiles || index <= 0 || base == null || reference < 0 || index <= reference) { return false; }
            if (data[1] != reference) {
                // A full frame was dropped. Request a fresh one, without
                // applying a patch to the wrong photo or replaying a control.
                liveID = 0;
                nextPoll = System.getTimer();
                return false;
            }
            var composed = composeTiles(data,reference,base,patchFrame);
            if (composed == null) {
                patchFrame = null;
                plain = true;
                tiles = false;
                liveID = 0;
                nextPoll = System.getTimer();
                return false;
            }
            patchFrame = composed;
        } else {
            var bitmap = decodeScan(data);
            if (bitmap == null) { restoreColor(); return false; }
            reference = index;
            patchFrame = null;
            photoFrame = bitmap;
        }
        painter.stop();
        earlier = null;
        incoming = null;
        buffer = null;
        frame = null;
        pictureAt = System.getTimer();
        if (meter != null) { meter.decoded(); }
        missed = 0;
        WatchUi.requestUpdate();
        return true;
    }

    private function acceptFrame(packet as Reply, now as Number) as Void {
        var elapsed = now-askedAt;
        var jpeg = packet["jpg"];
        var rgb = packet["rgb"];
        var pic = packet["pic"];
        if (quick && (jpeg instanceof String || jpeg instanceof ByteArray)) {
            if (detail) {
                if (!displayDetail(jpeg)) { return; }
            } else if (!displayScan(jpeg,0)) { binary = false; probe = false; return; }
            if (probe) {
                binary = carriesBytes(packet["probe"]);
                probe = false;
            } else if (binary && !(jpeg instanceof ByteArray)) { binary = false; }
            streamLimit = 6;
        } else {
            var bytes = rgb instanceof String ? decodeColor(rgb) :
                        (pic instanceof String ? decodeFrame(pic) : null);
            if (bytes == null) { return; }
            if (quick) { restoreColor(); }
            frameArrived(bytes,elapsed);
            streamLimit = 3;
        }
        if (integer(packet["live"]) != streamLimit) { return; }
        var owner = integer(packet["id"]);
        if (owner == null || owner <= 0) { return; }
        liveID = owner;
        liveIndex = 0;
        lastPacket = now;
        nextPoll = now + (elapsed > 850 ? 1500 : 900);
    }

    private function frameArrived(bytes as ByteArray, elapsed as Number) as Void {
        var side = bytes.size() == 288 ? 24 : bytes.size() == 512 ? 32 : bytes.size() == 1152 ? 48 : 60;
        if (side != 60) { resolution = nextSide(side,elapsed); }
        if (incoming != null) { return; }
        var target = buffer;
        if (target == null) { target = new Frame(); buffer = target; }
        target.prepare(side);
        incoming = bytes;
        scan = 0;
        painter.start(method(:renderPreview),50,true);
    }

    // A second, newer camera exposure may share the same transfer. Only
    // the latest frame participates in the reference chain. Show the
    // earlier one briefly and always let a new packet supersede both.
    private function showPair(packet as Reply) as Void {
        if (!smooth || !binary || busy || dragging || wheel || !queued.equals("")) { return; }
        var prior = packet["prev"];
        if (!pairedImage(prior,packet["jpg"])) { return; }
        var lead = decodeScan(prior as ByteArray);
        if (lead != null) {
            earlier = lead;
            try { painter.start(method(:reveal),125,false); }
            catch (e) { earlier = null; }
        }
    }

    function reveal() as Void {
        if (earlier == null) { return; }
        earlier = null;
        if (active && wantsFrames && hasPicture()) {
            if (meter != null) { meter.decoded(); }
            WatchUi.requestUpdate();
        }
    }

    function feedUpdate(packet as Reply) as Void {
        if (!active || !wantsFrames || waiting != 0 || liveID == 0) { return; }
        var now = System.getTimer();
        if (now-askedAt > 5250) { return; }
        if (quick) {
            if (!scanPacket(packet,liveID,session,liveIndex,Time.now().value())) { return; }
            if (!displayScan(packet["jpg"],integer(packet["i"]) as Number)) { return; }
            if (!detail) { showPair(packet); }
        } else {
            if (!livePacket(packet,liveID,session,liveIndex,Time.now().value())) { return; }
            var data = decodeColor(packet["rgb"] as String);
            if (data == null) { return; }
            frameArrived(data,now-lastPacket);
        }
        liveIndex = integer(packet["i"]) as Number;
        lastPacket = now;
        if (liveIndex >= streamLimit || integer(packet["end"]) == 1) {
            liveID = 0;
            nextPoll = now;
            if (!dragging && canPoll(now) && zoomDue == 0 && queued.equals("")) { poll(now); }
        } else { nextPoll = now+1050; }
    }

    private function timerValid() as Boolean {
        return session > 0 && session == timerSession && !busy && !recording &&
            (timerAction.equals("photo") || (timerAction.equals("start") && supportsVideo));
    }

    private function canPoll(now as Number) as Boolean {
        // Keep the viewfinder alive while people get in position, then
        // leave the radio free just before the shutter fires.
        return !ticking || (timerSession == session && deadline-now > 2000 && wantsFrames);
    }

    private function poll(now as Number) as Void {
        lastRequest = "frame";
        askedAt = now;
        liveID = 0;
        var format = 1;
        if (quick) {
            format = !tiles ? 2 : binary ? (smooth ? 6 : 5) : probe ? 4 : 3;
        }
        var args = {"x"=>quick ? 192 : resolution,"i"=>format} as Fields;
        if (quick && detail) {
            args["i"] = 7;
            args["x"] = detailWidth;
            var layer = surface;
            if (layer != null && layer.serial != 0) { args["r"] = layer.serial; }
        }
        if (meter != null) {
            var report = meter.report(now);
            if (report != null) { args["q"] = report; }
        }
        ask("frame",args);
    }

    private function hasPicture() as Boolean {
        var layer = surface;
        return (layer != null && layer.picture != null) || frame != null || photoFrame != null;
    }

    function tick() as Void {
        expire(12);
        tickAt(System.getTimer());
    }

    function tickAt(now as Number) as Void {
        if (!active) { return; }
        var dirty = false;
        if (ticking) {
            var left = countdown(deadline,now);
            if (remaining != left) { remaining = left; dirty = true; }
            if (left == 0) {
                ticking = false;
                if (timerValid() && now-deadline < 1200) {
                    sendAction(timerAction);
                } else { message("Cancelled"); }
            }
        }
        if (recording && (now-recordBegan)/1000 != lastSecond) {
            lastSecond = (now-recordBegan)/1000;
            dirty = true;
        }
        if (notice.length() > 0 && now-noticeAt >= 2350) { notice = ""; dirty = true; }
        if (!queued.equals("") && now-queuedAt > 2000) { queued = ""; message("Tap again"); }
        if (!queued.equals("") && lastRequest.equals("frame") && retirePreview()) {
            var action = queued;
            queued = "";
            sendAction(action);
        }
        if (hasPicture() && now-pictureAt >= 5000) {
            retireMotion();
            surface = null;
            earlier = null;
            photoFrame = null;
            patchFrame = null;
            reference = -1;
            frame = null;
            uncluttered = false;
            dirty = true;
        }
        // A missed image can be retried with a smaller format. A camera
        // action must never be retried, even when its reply does not arrive.
        if (quick && waiting != 0 && lastRequest.equals("frame") &&
            now-askedAt >= (probe || binary ? 1450 : 2250) && retirePreview()) {
            if (detail) {
                retryDetail();
            } else if (binary && smooth) {
                smooth = false;
            } else if (probe || binary) {
                // Some older bridges cannot carry a byte array inside a
                // dictionary. Retry only the preview in the text format.
                probe = false;
                binary = false;
            } else {
                missed++;
                if (missed >= 2) { restoreColor(); }
            }
            nextPoll = now;
        }
        if (zoomDue != 0 && now-zoomDue >= 0 && !busy && !dragging &&
            (waiting == 0 || (lastRequest.equals("frame") && queued.equals("")))) {
            zoomDue = 0;
            if (selected != zoom) { sendAction("magnify"); }
        }
        if (canPoll(now) && !dragging && waiting == 0 && zoomDue == 0 && now-nextPoll >= 0) {
            poll(now);
        }
        if (dirty) { WatchUi.requestUpdate(); }
    }

    private function sendAction(op as String) as Void {
        if (waiting == 0 || (lastRequest.equals("frame") && retirePreview())) {
            liveID = 0;
            lastRequest = op;
            retireMotion();
            if (surface != null) { surface.serial = 0; }
            if (earlier != null) { painter.stop(); reveal(); }
            notice = "";
            if (op.equals("flip") || op.equals("zoom") || op.equals("magnify")) { clearPreview(); }
            if (op.equals("zoom")) { ask(op,{"x"=>zoom/10%3+1}); }
            else if (op.equals("magnify")) { ask(op,{"x"=>selected}); }
            else { ask(op,{}); }
        } else if (lastRequest.equals("frame") && queued.equals("")) {
            queued = op;
            queuedAt = System.getTimer();
        }
        WatchUi.requestUpdate();
    }

    (:dragAPI)
    function drag(kind as WatchUi.DragType, x as Number) as Boolean {
        if (!wheel) { return false; }
        if (kind == WatchUi.DRAG_TYPE_START) {
            anchor = selected;
            touch = x;
            dragging = true;
        }
        if (dragging) {
            selected = scrubZoom(anchor,x-touch,lower,upper);
            if (kind == WatchUi.DRAG_TYPE_STOP) {
                dragging = false;
                ignoreTapUntil = System.getTimer()+260;
                zoomDue = System.getTimer()+50;
            }
        }
        WatchUi.requestUpdate();
        return true;
    }

    // Short flicks can be reported as a swipe without an intervening drag.
    function swipe(direction as WatchUi.SwipeDirection) as Boolean {
        if (!wheel) { return false; }
        if (System.getTimer()-ignoreTapUntil >= 0 && !dragging) {
            var forward = direction == WatchUi.SWIPE_LEFT || direction == WatchUi.SWIPE_UP;
            selected = scrubZoom(selected,forward ? -30 : 30,lower,upper);
            zoomDue = System.getTimer()+80;
            WatchUi.requestUpdate();
        }
        return true;
    }

    private function dismissZoom() as Void {
        wheel = false;
        dragging = false;
        if (zoom != selected) { zoomDue = System.getTimer()+50; }
        WatchUi.requestUpdate();
    }

    function shutter() as Void {
        if (wheel) { dismissZoom(); return; }
        if (!active) { connect(); return; }
        if (ticking) { ticking = false; message("Cancelled"); return; }
        if (locked()) { return; }
        if (recording) { sendAction("stop"); }
        else if (DELAYS[delay] == 0) { sendAction(video ? "start" : "photo"); }
        else {
            remaining = DELAYS[delay];
            deadline = System.getTimer() + remaining*1000;
            timerSession = session;
            timerAction = video ? "start" : "photo";
            ticking = true;
            WatchUi.requestUpdate();
        }
    }

    private function locked() as Boolean {
        return busy || !queued.equals("") || (waiting != 0 && !lastRequest.equals("frame"));
    }

    function stepControl(direction as Number) as Boolean {
        if (!active) { return false; }
        if (wheel) {
            selected = scrubZoom(selected,direction*6,lower,upper);
            zoomDue = System.getTimer()+250;
        } else {
            if (locked() || ticking || recording) { return true; }
            var count = supportsVideo ? 5 : 4;
            focus = (focus+count+direction)%count;
            uncluttered = false;
        }
        WatchUi.requestUpdate();
        return true;
    }

    function pressControl() as Void {
        if (focus == 0 || wheel || ticking || recording || !active) { shutter(); return; }
        if (locked()) { return; }
        var choice = focus;
        focus = 0;
        activateControl(choice);
    }

    private function activateControl(choice as Number) as Void {
        if (choice == 1) {
            delay = (delay+1)%DELAYS.size();
            message(DELAYS[delay] == 0 ? "Timer off" : DELAYS[delay].toString()+" sec");
        } else if (choice == 2) { sendAction("flip"); }
        else if (choice == 3) {
            if (continuous) { selected = zoom; wheel = true; WatchUi.requestUpdate(); }
            else { sendAction("zoom"); }
        } else if (choice == 4 && supportsVideo) {
            video = !video;
            message(video ? "Video" : "Photo");
        }
    }

    function tap(x as Number, y as Number) as Void {
        if (y >= 390) { return; }
        if (focus != 0) { focus = 0; WatchUi.requestUpdate(); }
        if (!active) {
            if (waiting != 0) {
                if (y > 212 && y < 307) { cancelled = true; transportError(waiting); }
            } else if (y > 217 && y < 311 && x > 66 && x < 324) { connect(); }
            return;
        }
        if (wheel) {
            if (System.getTimer()-ignoreTapUntil < 0) { return; }
            if (y >= 192 && y <= 277) {
                selected = scrubZoom(selected,(195-x)/2,lower,upper);
                zoomDue = System.getTimer()+80;
                WatchUi.requestUpdate();
            } else { dismissZoom(); }
            return;
        }
        if (y >= 252 && x >= 125 && x <= 265) { shutter(); return; }
        if (hasPicture() && !ticking && ((x >= 110 && x <= 280 && y > 69 && y < 252) || uncluttered)) {
            uncluttered = !uncluttered;
            WatchUi.requestUpdate();
            return;
        }
        if (locked() || ticking || recording) { return; }
        if (y < 67 || y > 253) { return; }
        if (x < 110) { activateControl(y < 172 ? 2 : 1); }
        else if (x > 280) { activateControl(y < 172 ? 3 : 4); }
    }

    function back() as Boolean {
        if (wheel) { dismissZoom(); return true; }
        if (focus != 0) { focus = 0; WatchUi.requestUpdate(); return true; }
        if (ticking) { ticking = false; message("Cancelled"); return true; }
        if (recording) { shutter(); return true; }
        return false;
    }

    private function ring(dc as Dc,x as Number,y as Number,r as Number,width as Number,color as Number) as Void {
        paint(dc,color);
        dc.setPenWidth(px(width));
        dc.drawCircle(px(x),px(y),px(r));
    }

    private function lens(dc as Dc,x as Number,y as Number,fill as Number,fg as Number) as Void {
        paint(dc,fill);
        dc.fillRoundedRectangle(px(x-19),px(y-12),px(38),px(27),px(6));
        capsule(dc,x,y-12,19,10,fill);
        disc(dc,x,y+1,10,fg);
        disc(dc,x,y+1,6,fill);
    }

    private function prompt(dc as Dc) as Void {
        disc(dc,195,66,43,ACCENT);
        lens(dc,195,66,BLACK,ACCENT);
        label(dc,195,147,title,"Stillcue",INK);
        if (waiting != 0) {
            label(dc,195,196,small,"Connecting",SUBTLE);
            button(dc,257,"Cancel",ACCENT);
        } else {
            fit(dc,195,196,346,small,status.length() == 0 ? "Open Camera in Fieldpin" : status,SUBTLE);
            button(dc,257,"Connect",ACCENT);
        }
    }

    private function controls(dc as Dc) as Void {
        var color = locked() || ticking || recording ? 0x697679 : INK;
        var l = 64;
        var r = 326;
        var y = 123;
        disc(dc,l,y,33,BLACK);
        disc(dc,r,y,33,BLACK);
        paint(dc,color);
        dc.setPenWidth(px(4));
        dc.drawArc(px(l),px(y),px(16),Graphics.ARC_COUNTER_CLOCKWISE,32,164);
        dc.drawArc(px(l),px(y),px(16),Graphics.ARC_COUNTER_CLOCKWISE,212,344);
        for (var a = -1; a <= 1; a+=2) {
            line(dc,l+a*15,y+a*4,l+a*4,y+a*7,4,color);
            line(dc,l+a*15,y+a*4,l+a*17,y+a*15,4,color);
        }
        fit(dc,r,y,62,small,zoomLabel(zoom),color);
        y = 223;
        disc(dc,l,y,33,BLACK);
        if (delay == 0) {
            ring(dc,l,y+3,15,4,color);
            line(dc,l,y+2,l+6,y-5,4,color);
            capsule(dc,l,y-19,14,4,color);
        } else { label(dc,l,y,small,DELAYS[delay].toString()+"s",ACCENT); }
        if (supportsVideo) {
            disc(dc,r,y,33,BLACK);
            if (video) { lens(dc,r,y,color,WELL); }
            else {
                paint(dc,color);
                dc.fillRoundedRectangle(px(r-18),px(y-12),px(25),px(24),px(5));
                dc.fillPolygon([[px(r+10),px(y-6)],[px(r+19),px(y-11)],
                                [px(r+19),px(y+11)],[px(r+10),px(y+6)]]);
            }
        }
        if (focus != 0) {
            ring(dc,focus <= 2 ? l : r,focus == 2 || focus == 3 ? 123 : 223,34,4,ACCENT);
        }
    }

    private function drawWheel(dc as Dc) as Void {
        disc(dc,195,490,306,BLACK);
        for (var k = -14; k <= 14; k++) {
            var n = k+selected;
            if (n < lower || n > upper) { continue; }
            var x = 195+k*12;
            var y = 199+k*k/4;
            var h = k == 0 ? 31 : (n%10 == 0 ? 23 : (n%5 == 0 ? 16 : 10));
            line(dc,x,y,x-k/3,y+h,k == 0 ? 5 : 3,k == 0 ? ACCENT : INK);
        }
        label(dc,195,259,title,zoomLabel(selected),INK);
        capsule(dc,195,321,142,56,ACCENT);
        label(dc,195,321,small,"Done",BLACK);
    }

    function onUpdate(dc as Dc) as Void {
        begin(dc);
        if (!active) { prompt(dc); return; }
        var image = frame;
        var viewfinder = photoFrame;
        var updated = patchFrame;
        var lead = earlier;
        var layer = surface;
        var size = dc.getWidth();
        if (dc.getHeight() > size) { dc.setClip(0,0,size,size); }
        if (layer != null && layer.picture != null) {
            layer.paint(dc);
        } else if (lead != null) {
            drawFinder(dc,lead,lead.getWidth());
        } else if (updated != null) {
            drawFinder(dc,updated,updated.getDc().getWidth());
        } else if (viewfinder != null) {
            drawFinder(dc,viewfinder,viewfinder.getWidth());
        } else if (image != null) {
            // Fill the round screen, preserving the portrait image's aspect.
            // The shutter and shortcuts are overlaid, never separate columns.
            image.paint(dc);
        } else {
            lens(dc,195,146,ACCENT,BLACK);
            label(dc,195,194,small,wantsFrames ? "Waiting" : "Ready",SUBTLE);
        }
        if (dc.getHeight() > size) { dc.clearClip(); }
        if (hasPicture() && meter != null) { meter.painted(); }
        if (wheel) { drawWheel(dc); return; }
        var text = front ? "Front" : "Rear";
        if (notice.length() > 0) { text = notice; }
        if (focus != 0) {
            text = focus == 1 ? "Timer" : focus == 2 ? "Flip" : focus == 3 ? "Zoom" : (video ? "Photo" : "Video");
        }
        if (locked()) { text = "Working"; }
        if (recording) { text = elapsedText((System.getTimer()-recordBegan)/1000); }
        if (!uncluttered || recording || locked() || notice.length() > 0) {
            var width = dc.getTextWidthInPixels(text,small)/scale + 30;
            if (width > 216) { width = 216; }
            capsule(dc,195,45,width,40,BLACK);
            fit(dc,195,45,190,small,text,recording || notice.length() > 0 ? ACCENT : INK);
        }
        if (ticking) {
            disc(dc,195,175,65,BLACK);
            fit(dc,195,175,122,big,remaining.toString(),INK);
        } else if (!uncluttered && !recording) { controls(dc); }
        disc(dc,195,311,54,BLACK);
        ring(dc,195,311,48,5,locked() ? SUBTLE : INK);
        if (recording || ticking) {
            paint(dc,ACCENT);
            dc.fillRoundedRectangle(px(174),px(290),px(42),px(42),px(10));
        } else {
            disc(dc,195,311,39,locked() ? WELL : (video ? ACCENT : INK));
        }
    }
}
