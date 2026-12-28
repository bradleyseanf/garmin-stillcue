import Toybox.Lang;
import Toybox.System;
import Toybox.Test;

// Deliver frame replies out of order with respect to the radio completion.
// The test records requests in memory and never opens a Bluetooth link.
(:test)
class ControlCamera extends StillcueView {
    var operation as String = "";
    var setting as Number?;
    var photos as Number = 0;
    var starts as Number = 0;
    var polls as Number = 0;

    function initialize() {
        StillcueView.initialize();
        session = 37;
        reply();
    }

    function ask(op as String, args as Fields) as Void {
        waiting = 88;
        operation = op;
        setting = integer(args["x"]);
        if (op.equals("photo")) { photos++; }
        if (op.equals("start")) { starts++; }
        if (op.equals("frame")) { polls++; }
    }

    function cameraReply(mode as String, movie as Number) as Void {
        waiting = 0;
        received({"op"=>"camera","mode"=>mode,"z"=>1,"front"=>0,"preview"=>1,
                  "codec"=>2,"lo"=>5,"hi"=>60,"level"=>10,"movie"=>movie});
    }

    function reply() as Void { cameraReply("ready",1); }

    function tenSeconds() as Void {
        tap(45,205);
        tap(45,205);
        shutter();
    }
}

(:test)
function zoomWhileOpening(logger as Logger) as Boolean {
    var view = new ControlCamera();
    var start = System.getTimer();
    view.tickAt(start+400);
    Test.assertEqual("frame",view.operation);
    view.tap(310,120);
    view.tap(255,223);
    view.tickAt(start+700);
    Test.assertEqual("frame",view.operation);
    view.reply();
    Test.assertEqual("magnify",view.operation);
    Test.assertEqual(15,view.setting);
    return true;
}

(:test)
function countdownKeepsPreview(logger as Logger) as Boolean {
    var view = new ControlCamera();
    view.tenSeconds();
    var start = System.getTimer();
    view.tickAt(start+4200);
    Test.assertEqual(1,view.polls);
    view.reply();
    view.tickAt(start+7200);
    Test.assertEqual(2,view.polls);
    view.reply();
    view.tickAt(start+9200);
    Test.assertEqual(2,view.polls);
    Test.assertEqual(0,view.photos);
    view.tickAt(start+10050);
    view.tickAt(start+10250);
    Test.assertEqual(1,view.photos);
    Test.assertEqual(0,view.starts);
    return true;
}

(:test)
function countdownStartsVideoOnce(logger as Logger) as Boolean {
    var view = new ControlCamera();
    view.tap(320,223);
    view.tenSeconds();
    var start = System.getTimer();
    view.tickAt(start+4200);
    view.reply();
    view.tickAt(start+10050);
    view.tickAt(start+10250);
    Test.assertEqual(1,view.starts);
    Test.assertEqual(0,view.photos);
    return true;
}

(:test)
function countdownCancelsOnPhoneRecording(logger as Logger) as Boolean {
    var view = new ControlCamera();
    view.tenSeconds();
    var start = System.getTimer();
    view.tickAt(start+4200);
    view.cameraReply("video",1);
    view.tickAt(start+7200);
    view.reply();
    view.tickAt(start+10050);
    Test.assertEqual(0,view.photos);
    Test.assertEqual(0,view.starts);
    return true;
}

(:test)
function countdownCancelsOnBusyCamera(logger as Logger) as Boolean {
    var view = new ControlCamera();
    view.tenSeconds();
    var start = System.getTimer();
    view.tickAt(start+4200);
    view.cameraReply("busy",1);
    view.tickAt(start+7200);
    view.reply();
    view.tickAt(start+10050);
    Test.assertEqual(0,view.photos);
    Test.assertEqual(0,view.starts);
    return true;
}

(:test)
function countdownCancelsOnLostVideoSupport(logger as Logger) as Boolean {
    var view = new ControlCamera();
    view.tap(320,223);
    view.tenSeconds();
    var start = System.getTimer();
    view.tickAt(start+4200);
    view.cameraReply("ready",0);
    view.tickAt(start+7200);
    view.reply();
    view.tickAt(start+10050);
    Test.assertEqual(0,view.photos);
    Test.assertEqual(0,view.starts);
    return true;
}

(:test)
function countdownCancelsOnSessionChange(logger as Logger) as Boolean {
    var view = new ControlCamera();
    view.tenSeconds();
    var start = System.getTimer();
    view.tickAt(start+5800);
    view.session = 38;
    view.reply();
    view.tickAt(start+10050);
    Test.assertEqual(0,view.photos);
    Test.assertEqual(0,view.starts);
    return true;
}

(:test)
function buttonShutterAndTimer(logger as Logger) as Boolean {
    var view = new ControlCamera();
    view.tap(195,395);
    Test.assertEqual(0,view.photos);
    view.stepControl(1);
    view.pressControl(); // timer
    view.pressControl(); // shutter
    Test.assertEqual(0,view.photos);
    Test.assert(view.back()); // cancel the countdown
    view.stepControl(1);
    Test.assert(view.back()); // return focus to the shutter
    Test.assert(!view.back());
    view.pressControl();
    view.tickAt(System.getTimer()+3050);
    Test.assertEqual(1,view.photos);
    Test.assertEqual(0,view.starts);
    return true;
}

(:test)
function buttonLensAndZoom(logger as Logger) as Boolean {
    var view = new ControlCamera();
    view.stepControl(1);
    view.stepControl(1);
    view.pressControl();
    Test.assertEqual("flip",view.operation);
    view.reply();
    view.stepControl(-1);
    view.stepControl(-1);
    view.pressControl(); // zoom
    view.stepControl(-1);
    view.stepControl(-1);
    view.stepControl(1);
    view.pressControl(); // done
    view.tickAt(System.getTimer()+350);
    Test.assertEqual("magnify",view.operation);
    Test.assertEqual(11,view.setting);
    Test.assertEqual(0,view.photos);
    Test.assertEqual(0,view.starts);
    return true;
}

(:test)
function buttonVideoAndStop(logger as Logger) as Boolean {
    var view = new ControlCamera();
    view.stepControl(-1);
    view.pressControl();
    view.pressControl();
    Test.assertEqual(1,view.starts);
    view.cameraReply("video",1);
    view.stepControl(-1);
    view.pressControl();
    Test.assertEqual("stop",view.operation);
    Test.assertEqual(0,view.photos);
    return true;
}
