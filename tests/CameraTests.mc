import Toybox.Test;
import Toybox.Lang;
import Toybox.StringUtil;

(:test)
function previewWireFormat(logger as Logger) as Boolean {
    var raw = new [1200]b;
    raw[0] = 27;
    raw[1199] = 3;
    var encoded = StringUtil.convertEncodedString(raw,{
        :fromRepresentation=>StringUtil.REPRESENTATION_BYTE_ARRAY,
        :toRepresentation=>StringUtil.REPRESENTATION_STRING_BASE64
    }) as String;
    Test.assertEqual(1600,encoded.length());
    var bytes = decodeFrame(encoded);
    if (bytes == null) { return false; }
    for (var i = 0; i < 4; i++) { Test.assertEqual(i,shade(bytes,i)); }
    Test.assertEqual(3,shade(bytes,4799));
    Test.assert(decodeFrame("QQ==") == null);
    var frame = new Frame();
    Test.assertEqual(10,frame.drawRows(bytes,0));
    Test.assertEqual(80,frame.drawRows(bytes,70));
    Test.assertEqual(-1,frame.drawRows(bytes,80));
    Test.assertEqual(-1,frame.drawRows([1,2]b,0));
    return true;
}

(:test)
function cameraTime(logger as Logger) as Boolean {
    Test.assertEqual("00:01",elapsedText(1));
    Test.assertEqual("05:05",elapsedText(305));
    Test.assertEqual(3,countdown(4000,1001));
    Test.assertEqual(1,countdown(4000,3999));
    Test.assertEqual(0,countdown(4000,4000));
    Test.assertEqual(0,countdown(4000,4020));
    return true;
}

(:test)
function continuousZoom(logger as Logger) as Boolean {
    Test.assertEqual("1×",zoomLabel(10));
    Test.assertEqual("1.7×",zoomLabel(17));
    Test.assertEqual("0.5×",zoomLabel(5));
    Test.assertEqual(5,scrubZoom(10,98,5,30));
    Test.assertEqual(27,scrubZoom(10,-102,5,30));
    Test.assertEqual(30,scrubZoom(10,-260,5,30));
    return true;
}

(:test)
function worstCasePreview(logger as Logger) as Boolean {
    var data = new [1200]b;
    for (var i=0; i<150; i++) { data[i] = 27; }
    var frame = new Frame();
    Test.assertEqual(10,frame.drawRows(data,0));
    return true;
}

(:test)
function colorBlock(logger as Logger) as Boolean {
    // Same opaque blue to red block as FieldpinKit PreviewTests.
    Test.assertEqual(0x0000ff,unpackRGB(31));
    Test.assertEqual(0xff0000,unpackRGB(0xf800));
    Test.assertEqual(0x00ff00,unpackRGB(0x07e0));
    Test.assertEqual(0x5500aa,blendRGB(0x0000ff,0xff0000));
    Test.assertEqual(0xaa0055,blendRGB(0xff0000,0x0000ff));
    var data = new [1152]b;
    var sample = [0,31,248,0,228,228,228,228]b;
    for (var i=0; i<192; i++) { data[i] = sample[i%8]; }
    var encoded = StringUtil.convertEncodedString(data,{
        :fromRepresentation=>StringUtil.REPRESENTATION_BYTE_ARRAY,
        :toRepresentation=>StringUtil.REPRESENTATION_STRING_BASE64
    }) as String;
    Test.assertEqual(1536,encoded.length());
    Test.assert(decodeColor("QQ==") == null);
    var bytes = decodeColor(encoded);
    if (bytes == null) { return false; }
    var frame = new Frame();
    frame.prepare(48);
    Test.assertEqual(8,frame.drawColor(bytes,0));
    Test.assertEqual(-1,frame.drawColor(bytes,41));
    frame.prepare(32);
    Test.assertEqual(-1,frame.drawColor(bytes,0));
    Test.assertEqual(32,frame.drawColor(new [512]b,24));
    return true;
}

(:test)
function cameraLiveFeed(logger as Logger) as Boolean {
    var part = {"op"=>"rgb","sid"=>81,"id"=>94,"i"=>2,"rgb"=>"data","v"=>1,"t"=>100};
    Test.assert(livePacket(part,94,81,1,102));
    Test.assert(!livePacket(part,94,81,2,102));
    Test.assert(!livePacket(part,94,82,1,102));
    Test.assert(!livePacket(part,93,81,1,102));
    Test.assert(!livePacket(part,94,81,1,149));
    Test.assertEqual(24,nextSide(32,1600));
    Test.assertEqual(48,nextSide(32,500));
    Test.assertEqual(32,nextSide(32,890));
    Test.assertEqual(32,nextSide(48,1450));
    Test.assertEqual(32,nextSide(24,440));
    var frame = new Frame();
    frame.prepare(24);
    Test.assertEqual(24,frame.drawColor(new [288]b,16));
    return true;
}

(:test)
function freshHandshake(logger as Logger) as Boolean {
    var message = {"op"=>"cameraReady","v"=>1,"t"=>20};
    Test.assert(freshCameraHint(message,20));
    Test.assert(!freshCameraHint(message,31));
    Test.assert(!freshCameraHint(message,14));
    Test.assert(!freshCameraHint({"op"=>"photo","v"=>1,"t"=>20},20));
    Test.assert(!freshCameraHint({"op"=>"cameraReady","v"=>2,"t"=>20},20));
    Test.assert(!freshCameraHint({"op"=>"cameraReady","v"=>1},20));
    return true;
}
