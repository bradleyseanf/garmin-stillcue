import Toybox.Lang;
import Toybox.System;
import Toybox.Test;

(:test)
function phoneReferenceSizes(logger as Logger) as Boolean {
    Test.assertEqual(390,finderWidth(390,390,true));
    Test.assertEqual(454,finderWidth(454,454,true));
    Test.assertEqual(454,finderWidth(416,416,true));
    Test.assertEqual(454,finderWidth(466,466,true));
    Test.assertEqual(390,finderWidth(360,360,true));
    Test.assertEqual(0,finderWidth(448,486,true));
    Test.assertEqual(0,finderWidth(320,360,false));
    Test.assertEqual(0,finderWidth(280,280,true));
    Test.assertEqual(0,finderWidth(260,260,true));
    Test.assertEqual(0,finderWidth(240,240,false));
    Test.assertEqual(0,finderWidth(218,218,false));
    Test.assertEqual(0,finderWidth(454,454,false));
    return true;
}

(:test)
class PreviewCamera extends StillcueView {
    var op as String = "";
    var format as Number?;
    var width as Number?;

    function initialize() { StillcueView.initialize(); }

    function ask(name as String, args as Fields) as Void {
        waiting = 7;
        op = name;
        format = integer(args["i"]);
        width = integer(args["x"]);
    }

    function handshake(probe as ByteArray) as Void {
        session = 37;
        waiting = 0;
        received({"op"=>"camera","mode"=>"ready","z"=>1,"preview"=>1,"codec"=>2,
                  "wire"=>1,"motion"=>1,"detail"=>1,"tiles"=>1,"probe"=>probe});
        tickAt(System.getTimer()+500);
    }
}

(:test)
function previewNegotiation(logger as Logger) as Boolean {
    var screen = System.getDeviceSettings();
    var expected = finderWidth(screen.screenWidth,screen.screenHeight,nativeImages());
    var view = new PreviewCamera();
    view.cameraReady();
    Test.assertEqual("sync",view.op);
    Test.assertEqual(expected > 0 ? 7 : nativeImages() ? 2 : 1,view.format);
    Test.assertEqual(expected > 0 ? expected : nativeImages() ? 192 : 32,view.width);
    // Even if the phone advertises detail, a smaller or rectangular display
    // must stay with its chosen fallback. RGB requires no JPEG decoder.
    view.handshake([0,19,127,128,255]b);
    Test.assertEqual("frame",view.op);
    Test.assertEqual(expected > 0 ? 7 : nativeImages() ? 4 : 1,view.format);
    Test.assertEqual(expected > 0 ? expected : nativeImages() ? 192 : 32,view.width);
    return true;
}

(:test)
function failedPreviewProbe(logger as Logger) as Boolean {
    var view = new PreviewCamera();
    view.cameraReady();
    view.handshake([0,19,127,128,254]b);
    Test.assertEqual("frame",view.op);
    Test.assertEqual(nativeImages() ? 4 : 1,view.format);
    Test.assertEqual(nativeImages() ? 192 : 32,view.width);
    return true;
}
