import Toybox.Lang;
import Toybox.Test;

(:test)
class TestRegion {
    static function make(width as Number, n as Number) as ByteArray {
        var packet = [1,0,96,0]b;
        packet[2] = width;
        packet[3] = n;
        for (var j = 0; j < n; j++) { packet.add(j); }
        packet.addAll(TestCard.make(n <= 16 ? 64 : n <= 25 ? 80 : 96));
        return packet;
    }
}

(:test)
function boundsAndReference(logger as Logger) as Boolean {
    Test.assert(!validTiles(new [0]b,0,96));
    Test.assert(!validTiles(TestRegion.make(96,0),0,96));
    Test.assert(!validTiles(TestRegion.make(96,19),0,96));
    Test.assert(!validTiles(TestRegion.make(192,37),0,192));
    var data = TestRegion.make(96,2);
    Test.assert(validTiles(data,0,96));
    Test.assert(!validTiles(data,1,96));
    Test.assert(!validTiles(data,0,112));
    data[1] = 6;
    Test.assert(!validTiles(data,6,96));
    data[1] = 0;
    data[5] = 0;
    Test.assert(!validTiles(data,0,96));
    data[5] = 36;
    Test.assert(!validTiles(data,0,96));
    data[5] = 35;
    Test.assert(validTiles(data,0,96));
    data[6] = 80;
    Test.assert(!validTiles(data,0,96));
    data[6] = 64;
    data[7] = 79;
    Test.assert(!validTiles(data,0,96));
    return true;
}

(:test)
function updateAtlas(logger as Logger) as Boolean {
    if (!nativeImages()) { return decodeScan(TestCard.make(192)) == null; }
    var base = decodeScan(TestCard.make(192));
    if (base == null) { return false; }
    var first = TestRegion.make(192,1);
    first[4] = 143;
    var layer = composeTiles(first,0,base,null);
    if (layer == null) { return false; }
    Test.assertEqual(192,layer.getDc().getWidth());
    Test.assertEqual(192,layer.getDc().getHeight());
    for (var n = 16; n <= 36; n+=4) {
        var patch = TestRegion.make(192,n);
        Test.assert(composeTiles(patch,0,base,layer) == layer);
    }
    Test.assert(composeTiles(first,1,base,layer) == null);
    first[17] = 255;
    first[18] = 226;
    Test.assert(composeTiles(first,0,base,layer) == null);
    var smaller = decodeScan(TestCard.make(112));
    if (smaller == null) { return false; }
    var next = composeTiles(TestRegion.make(112,4),0,smaller,layer);
    if (next == null) { return false; }
    Test.assertEqual(112,next.getDc().getWidth());
    return true;
}

(:test)
function countDistinctPaints(logger as Logger) as Boolean {
    var meter = new PreviewMeter(0);
    meter.painted();
    meter.decoded();
    meter.decoded();
    meter.painted();
    meter.painted();
    Test.assert(meter.report(2900) == null);
    Test.assertEqual(103000,meter.report(3000));
    Test.assert(meter.report(6000) == null);
    meter.decoded();
    meter.painted();
    Test.assert(meter.report(30000) == null);
    meter.decoded();
    meter.painted();
    meter.decoded();
    meter.painted();
    Test.assertEqual(204050,meter.report(34050));
    return true;
}

(:test)
function confirmBinaryWire(logger as Logger) as Boolean {
    Test.assert(carriesBytes([0,19,127,128,255]b));
    Test.assert(!carriesBytes([0,19,127,128,255]));
    Test.assert(!carriesBytes([0,19,127,128,254]b));
    Test.assert(!carriesBytes(null));
    var data = TestCard.make(96);
    Test.assert(scanData(data,true) == data);
    Test.assert(scanData(data,false) == null);
    Test.assert(scanData([0,1]b,true) == null);
    Test.assert(scanData(new [1393]b,true) == null);
    var part = {"op"=>"jpg","sid"=>91,"id"=>42,"i"=>6,"jpg"=>data,"v"=>1,"t"=>200};
    Test.assert(scanPacket(part,42,91,3,202));
    return true;
}

(:test)
function pairedBounds(logger as Logger) as Boolean {
    var lead = TestCard.make(160);
    var latest = TestCard.make(192);
    Test.assert(pairedImage(lead,latest));
    Test.assert(!pairedImage(null,latest));
    Test.assert(!pairedImage(lead,"frame"));
    Test.assert(!pairedImage(lead,new [2385]b));
    Test.assert(!pairedImage(TestRegion.make(192,2),latest));
    Test.assert(!extendedImage(lead));
    var large = new [2304]b;
    large[0] = 192;
    Test.assert(extendedImage(large));
    large[0] = 1;
    Test.assert(!extendedImage(large));
    large.add(7);
    large[0] = 192;
    Test.assert(!extendedImage(large));
    return true;
}
