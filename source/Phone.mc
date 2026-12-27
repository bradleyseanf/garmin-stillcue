import Toybox.Communications;
import Toybox.Lang;
import Toybox.System;
import Toybox.Time;
import Toybox.WatchUi;

typedef Reply as Dictionary<String, Object?>;
typedef Fields as Dictionary<Communications.TransmitKeyType, Communications.TransmitType>;

function integer(value as Object?) as Number? {
    if (value instanceof Number) { return value; }
    if (value instanceof Long && value >= -2147483647l && value <= 2147483647l) {
        return value.toNumber();
    }
    return null;
}

function currentReply(packet as Reply, expected as Number, now as Number) as Boolean {
    var t = integer(packet["t"]);
    return expected > 0 && integer(packet["v"]) == 1 && integer(packet["id"]) == expected &&
        t != null && t >= now-30 && t <= now+30 && (packet["op"] instanceof String);
}

function freshCameraHint(packet as Reply, now as Number) as Boolean {
    var stamp = integer(packet["t"]);
    return "cameraReady".equals(packet["op"]) && integer(packet["v"]) == 1 &&
        stamp != null && stamp >= now-10 && stamp <= now+5;
}

// One outstanding request. Start, action and reply all belong to this screen.
// There is no automatic replay of a button press after the watch reconnects.
class PhoneView extends Dial {
    var session as Number = 0;
    var waiting as Number = 0;
    private var sequence as Number;
    private var delivered as Number = 0;
    private var sentAt as Number = 0;
    private var listening as Boolean = false;

    function initialize() {
        Dial.initialize();
        sequence = (System.getTimer() & 0x1fffffff) + (Time.now().value() % 3600)*1000;
    }

    function listen() as Void {
        Communications.registerForPhoneAppMessages(method(:fromPhone));
        listening = true;
    }

    function unplug() as Void {
        listening = false;
        waiting = 0;
        session = 0;
        Communications.registerForPhoneAppMessages(null);
    }

    function ask(op as String, args as Fields) as Void {
        if (!listening || waiting != 0) { return; }
        if (!System.getDeviceSettings().phoneConnected) {
            session = 0;
            failed();
            return;
        }
        sequence = (sequence % 1073741822) + 1;
        waiting = sequence;
        delivered = 0;
        sentAt = Time.now().value();
        args["op"] = op;
        args["sid"] = session;
        args["id"] = waiting;
        args["v"] = 1;
        args["t"] = sentAt;
        try {
            Communications.transmit(args, null, new Delivery(self, waiting));
        } catch (e) {
            transportError(sequence);
        }
    }

    function transmitted(id as Number) as Void {
        if (id == waiting) { delivered = id; }
    }

    // An action may retire an already delivered preview request. Any late
    // image has its old id and cannot be mistaken for an action response.
    function retirePreview() as Boolean {
        if (waiting == 0 || delivered != waiting) { return false; }
        waiting = 0;
        return true;
    }

    function expire(seconds as Number) as Void {
        var now = Time.now().value();
        if (waiting != 0 && (now < sentAt || now - sentAt >= seconds)) {
            transportError(waiting);
        }
    }

    function transportError(id as Number) as Void {
        if (listening && waiting == id && id > 0) {
            waiting = 0;
            session = 0;
            failed();
        }
    }

    function feedUpdate(packet as Reply) as Void {}
    function cameraReady() as Void {}

    function fromPhone(msg as Communications.PhoneAppMessage) as Void {
        var value = msg.data;
        if (!(value instanceof Dictionary)) { return; }
        var packet = value as Reply;
        if (!listening) { return; }
        if (freshCameraHint(packet,Time.now().value())) { cameraReady(); return; }
        if ("rgb".equals(packet["op"]) || "jpg".equals(packet["op"])) { feedUpdate(packet); return; }
        if (!currentReply(packet,waiting,Time.now().value())) { return; }
        var sid = integer(packet["sid"]);
        if (sid == null || sid < 0) { return; }
        // A frame from a reopened camera cannot transfer a queued shutter
        // or zoom change to a different session.
        if (session > 0 && sid != session) { transportError(waiting); return; }
        waiting = 0;
        session = sid;
        received(packet);
    }

    function received(packet as Reply) as Void {}
    function failed() as Void {}
}

class Delivery extends Communications.ConnectionListener {
    private var owner as PhoneView;
    private var id as Number;

    function initialize(view as PhoneView, request as Number) {
        ConnectionListener.initialize();
        owner = view;
        id = request;
    }

    function onComplete() as Void { owner.transmitted(id); }
    function onError() as Void { owner.transportError(id); }
}
