import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.Timer;
import Toybox.WatchUi;

class StillcueView extends PhoneView {
    private var clock as Timer.Timer;
    private var big as Graphics.FontType;
    private var frame as Frame?;
    private var pictureAt as Number = 0;
    private var uncluttered as Boolean = false;
    private var attempted as Boolean = false;
    private var active as Boolean = false;
    private var practice as Boolean = false;
    private var busy as Boolean = false;
    private var front as Boolean = false;
    private var zoom as Number = 1;
    private var supportsVideo as Boolean = false;
    private var wantsFrames as Boolean = false;
    private var video as Boolean = false;
    private var recording as Boolean = false;
    private var recordBegan as Number = 0;
    private var delay as Number = 0;
    private var ticking as Boolean = false;
    private var deadline as Number = 0;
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
        clock = new Timer.Timer();
        big = WatchUi.loadResource(Rez.Fonts.Readout) as Graphics.FontType;
    }

    function onShow() as Void {
        listen();
        clock.start(method(:tick),250,true);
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

    private function reset() as Void {
        active = false;
        uncluttered = false;
        practice = false;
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
        zoom = 1;
        supportsVideo = false;
    }

    private function connect() as Void {
        if (waiting != 0) { return; }
        reset();
        lastRequest = "sync";
        ask("sync",{});
        WatchUi.requestUpdate();
    }

    private function practiceMode() as Void {
        reset();
        practice = true;
        active = true;
        supportsVideo = true;
        var image = new Frame();
        image.landscape();
        frame = image;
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

    function received(packet as Reply) as Void {
        if (practice) { return; }
        var mode = packet["mode"];
        var factor = integer(packet["z"]);
        if (!"camera".equals(packet["op"]) || session <= 0 ||
            (!"ready".equals(mode) && !"video".equals(mode) && !"busy".equals(mode)) ||
            factor == null || factor < 1 || factor > 3) { failed(); return; }
        var now = System.getTimer();
        active = true;
        front = integer(packet["front"]) == 1;
        zoom = factor;
        supportsVideo = integer(packet["movie"]) == 1;
        wantsFrames = integer(packet["preview"]) == 1;
        busy = "busy".equals(mode);
        recording = "video".equals(mode);
        if (recording) {
            var seconds = integer(packet["seconds"]);
            if (seconds == null || seconds < 0 || seconds > 86400) { seconds = 0; }
            recordBegan = now-seconds*1000;
            video = true;
        }
        if (!supportsVideo) { video = false; }
        var result = packet["result"];
        if ("saved".equals(result)) {
            if (!acknowledged) { pulse(); message("Saved"); }
            acknowledged = true;
        } else {
            acknowledged = false;
            if ("error".equals(result) || "check".equals(result)) { message("Check phone"); }
        }
        var pic = packet["pic"];
        if (!wantsFrames) { frame = null; }
        else if (pic instanceof String) {
            var bytes = decodeFrame(pic);
            if (bytes != null) {
                var image = frame;
                if (image == null) { image = new Frame(); }
                image.draw(bytes);
                frame = image;
                pictureAt = now;
            }
        }
        nextPoll = now + (busy || lastRequest.equals("sync") ? 250 : (wantsFrames ? 1350 : 3200));
        if (!queued.equals("")) {
            var op = queued;
            queued = "";
            if (now-queuedAt <= 2000 && !busy && (recording == op.equals("stop"))) {
                sendAction(op);
            } else { message("Tap again"); }
        }
        WatchUi.requestUpdate();
    }

    function tick() as Void {
        expire(12);
        if (!active) { return; }
        var now = System.getTimer();
        var dirty = false;
        if (ticking) {
            var left = countdown(deadline,now);
            if (remaining != left) { remaining = left; dirty = true; }
            if (left == 0) {
                ticking = false;
                if (now-deadline < 1200 && !busy && !recording) {
                    sendAction(video ? "start" : "photo");
                } else { message("Cancelled"); }
            }
        }
        if (recording && (now-recordBegan)/1000 != lastSecond) {
            lastSecond = (now-recordBegan)/1000;
            dirty = true;
        }
        if (notice.length() > 0 && now-noticeAt >= 2350) { notice = ""; dirty = true; }
        if (!queued.equals("") && now-queuedAt > 2000) { queued = ""; message("Tap again"); }
        if (!practice && frame != null && now-pictureAt >= 6000) { frame = null; uncluttered = false; dirty = true; }
        if (!practice && !ticking && waiting == 0 && now-nextPoll >= 0) {
            lastRequest = "frame";
            ask("frame",{});
        }
        if (dirty) { WatchUi.requestUpdate(); }
    }

    private function sendAction(op as String) as Void {
        if (practice) {
            if (op.equals("photo")) { message("Practice"); }
            if (op.equals("start")) { recording = true; recordBegan = System.getTimer(); }
            if (op.equals("stop")) { recording = false; }
            if (op.equals("zoom")) { zoom = zoom%3+1; }
            if (op.equals("flip")) { front = !front; message(front ? "Front" : "Rear"); }
            pulse();
        } else if (waiting == 0) {
            lastRequest = op;
            notice = "";
            if (op.equals("flip") || op.equals("zoom")) { frame = null; }
            if (op.equals("zoom")) { ask(op,{"x"=>zoom%3+1}); }
            else { ask(op,{}); }
        } else if (lastRequest.equals("frame") && queued.equals("")) {
            queued = op;
            queuedAt = System.getTimer();
        }
        WatchUi.requestUpdate();
    }

    function shutter() as Void {
        if (!active) { connect(); return; }
        if (ticking) { ticking = false; message("Cancelled"); return; }
        if (locked()) { return; }
        if (recording) { sendAction("stop"); }
        else if (DELAYS[delay] == 0) { sendAction(video ? "start" : "photo"); }
        else {
            remaining = DELAYS[delay];
            deadline = System.getTimer() + remaining*1000;
            ticking = true;
            WatchUi.requestUpdate();
        }
    }

    private function locked() as Boolean {
        return busy || !queued.equals("") || (waiting != 0 && !lastRequest.equals("frame"));
    }

    function tap(x as Number, y as Number) as Void {
        if (!active) {
            if (waiting != 0) {
                if (y > 212 && y < 307) { transportError(waiting); }
            } else if (y > 301) { practiceMode(); }
            else if (y > 217 && x > 66 && x < 324) { connect(); }
            return;
        }
        if (y >= 252 && x >= 125 && x <= 265) { shutter(); return; }
        if (frame != null && !ticking && ((x >= 110 && x <= 280 && y > 69 && y < 252) || uncluttered)) {
            uncluttered = !uncluttered;
            WatchUi.requestUpdate();
            return;
        }
        if (locked() || ticking || recording) { return; }
        if (y < 65 && practice) { back(); return; }
        if (y < 67 || y > 253) { return; }
        if (x < 110) {
            if (y < 172) { sendAction("flip"); }
            else {
                delay = (delay+1)%DELAYS.size();
                message(DELAYS[delay] == 0 ? "Timer off" : DELAYS[delay].toString()+" sec");
            }
        } else if (x > 280) {
            if (y < 172) { sendAction("zoom"); }
            else if (supportsVideo) {
                video = !video;
                message(video ? "Video" : "Photo");
            }
        }
    }

    function back() as Boolean {
        if (ticking) { ticking = false; message("Cancelled"); return true; }
        if (practice) { reset(); WatchUi.requestUpdate(); return true; }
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
            label(dc,195,327,small,"Practice",INK);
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
        label(dc,r,y,small,zoom.toString()+"×",color);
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
    }

    function onUpdate(dc as Dc) as Void {
        begin(dc);
        if (!active) { prompt(dc); return; }
        var image = frame;
        if (image != null) {
            // Fill the round screen, preserving the portrait image's aspect.
            // The shutter and shortcuts are overlaid, never separate columns.
            var z = practice ? zoom : 1;
            var size = dc.getWidth();
            var w = size*z;
            var h = (w*4+2)/3;
            dc.drawScaledBitmap((size-w)/2,(size-h)/2,w,h,image.bitmap);
        } else {
            lens(dc,195,146,ACCENT,BLACK);
            label(dc,195,194,small,wantsFrames ? "Waiting" : "Ready",SUBTLE);
        }
        var text = practice ? "Practice" : (front ? "Front" : "Rear");
        if (notice.length() > 0) { text = notice; }
        if (locked()) { text = "Working"; }
        if (recording) { text = elapsedText((System.getTimer()-recordBegan)/1000); }
        if (!uncluttered || practice || recording || locked() || notice.length() > 0) {
            var width = dc.getTextWidthInPixels(text,small)/scale + 30;
            if (width > 216) { width = 216; }
            capsule(dc,195,45,width,40,BLACK);
            fit(dc,195,45,190,small,text,practice || recording || notice.length() > 0 ? ACCENT : INK);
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
