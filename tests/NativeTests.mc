import Toybox.Lang;
import Toybox.StringUtil;
import Toybox.System;
import Toybox.Test;

(:test)
class TestCard {
    static function detail() as Boolean {
        var screen = System.getDeviceSettings();
        return finderWidth(screen.screenWidth,screen.screenHeight,nativeImages()) != 0;
    }

    static function make(side as Number) as ByteArray {
        // Four zero luma blocks and two zero chroma blocks per MCU.
        var data = [64,50]b;
        data[0] = side;
        for (var j = 0; j < side*side/256; j++) { data.addAll([40,162,138,0]b); }
        return data;
    }
}

(:test)
function nativeCards(logger as Logger) as Boolean {
    if (!nativeImages()) { return decodeScan(TestCard.make(64)) == null; }
    for (var side = 64; side <= 192; side += 32) {
        var data = TestCard.make(side);
        var encoded = StringUtil.convertEncodedString(data,{
            :fromRepresentation=>StringUtil.REPRESENTATION_BYTE_ARRAY,
            :toRepresentation=>StringUtil.REPRESENTATION_STRING_BASE64
        }) as String;
        var result = viewfinderImage(encoded);
        if (result == null) { return false; }
        Test.assertEqual(side,result.getWidth());
        Test.assertEqual(side,result.getHeight());
    }
    return true;
}

(:test)
function invalidScans(logger as Logger) as Boolean {
    Test.assert(viewfinderImage("not an image") == null);
    Test.assert(restoreScan([64,32]b) == null);
    Test.assert(restoreScan(new [1393]b) == null);
    var data = TestCard.make(96);
    data[0] = 192;
    Test.assert(restoreScan(data) == null);
    data[0] = 67;
    Test.assert(restoreScan(data) == null);
    data[0] = 96;
    data[1] = 0;
    Test.assert(restoreScan(data) == null);
    data[1] = 255;
    Test.assert(restoreScan(data) == null);
    data[1] = 25;
    data[102] = 255;
    data[103] = 225;
    Test.assert(restoreScan(data) == null);
    data[103] = 0;
    Test.assert(restoreScan(data) != null);
    data[data.size()-1] = 255;
    Test.assert(restoreScan(data) == null);
    return true;
}

(:test)
function nativePackets(logger as Logger) as Boolean {
    var part = {"op"=>"jpg","sid"=>91,"id"=>42,"i"=>6,"jpg"=>"sample","v"=>1,"t"=>200};
    Test.assert(scanPacket(part,42,91,3,202));
    Test.assert(!scanPacket(part,42,91,6,203));
    Test.assert(!scanPacket(part,42,92,5,203));
    Test.assert(!scanPacket(part,43,91,3,203));
    Test.assert(!scanPacket(part,42,91,3,207));
    Test.assert(!livePacket(part,42,91,0,200));
    return true;
}
