import Toybox.Lang;
import Toybox.Test;

(:test)
function regionalBounds(logger as Logger) as Boolean {
    var crowded = [4,0,8,128,128,31,0]b;
    for (var i = 0; i < 31; i++) { crowded.add(i); crowded.add(108); }
    Test.assertEqual(-1,regionalScan(crowded,8,400));
    var compact = [4,0,8,128,127,1,0,224,112]b;
    Test.assertEqual(9,regionalScan(compact,8,464));
    Test.assertEqual(-1,regionalScan(compact,8,400));
    Test.assertEqual(-1,regionalScan(compact,7,464));
    Test.assertEqual(-1,regionalScan(compact,8,390));
    Test.assertEqual(-1,regionalScan([4,0,8,128,128,1,0,0,255,0]b,8,400));
    Test.assertEqual(-1,regionalScan([4,0,8,128,128,1,0,0,225]b,8,400));
    Test.assertEqual(-1,regionalScan([4,0,8,128,140,1,0,12,255,16,128,128]b,8,400));
    Test.assertEqual(-1,regionalScan([4,0,8,128,128,1,0,0,255,0,103,128]b,8,464));
    Test.assertEqual(-1,regionalScan([4,0,8,128,141,1,0,5,116]b,8,464));
    Test.assertEqual(-1,regionalScan([4,0,8,128,127,2,0,2,5,2,6]b,8,400));
    Test.assertEqual(-1,regionalScan([4,0,8,128,128,1,0,0,7,15]b,8,400));
    Test.assertEqual(-1,regionalScan([4,0,8,128,128,1,0,0,255,255,128,128]b,8,464));
    Test.assertEqual(-1,regionalScan([4,0,8,128,128,1,1,0,30,0,0,0]b,8,464));
    return true;
}

(:test)
function regionalTransfer(logger as Logger) as Boolean {
    if (!TestCard.detail()) { return cameraLiveFeed(logger); }
    var layer = new FinderSurface(454);
    var first = [3,255,255]b;
    first.addAll(TestCard.make(192));
    Test.assert(layer.receive(first));
    var motion = [4,255,255,128,128,2,0,0,112,16,255,34,132,125]b;
    Test.assert(layer.receive(motion));
    Test.assertEqual(1,layer.serial);
    Test.assert(!layer.moving() && layer.changed);
    Test.assert(!layer.receive(motion));
    var update = [4,0,1,128,128,1,2,10,115,0,9,0,72,192,168]b;
    update.addAll(TestCard.make(208));
    Test.assertEqual(15,regionalScan(update,1,464));
    // Last legal cell in both the display and atlas.
    Test.assert(layer.receive(update));
    Test.assertEqual(2,layer.serial);
    update[2] = 2;
    update[12] = 73;
    Test.assert(!layer.receive(update));
    update[12] = 72;
    update[14] = 169;
    Test.assert(!layer.receive(update));
    update[14] = 168;
    update[16] = 0;
    Test.assert(!layer.receive(update));
    Test.assertEqual(2,layer.serial);
    Test.assert(layer.receive([2,0,2,128,128,0,0]b));
    Test.assertEqual(3,layer.serial);
    return true;
}
