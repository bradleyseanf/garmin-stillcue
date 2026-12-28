import Toybox.Lang;
import Toybox.Test;

(:test)
function finderBounds(logger as Logger) as Boolean {
    var blank = [2,0,5,128,128,0,0]b;
    Test.assert(finderHeader(blank,5,464));
    Test.assert(!finderHeader(blank,4,464));
    Test.assert(!finderHeader(blank,5,390));
    Test.assert(!finderHeader(new [0]b,5,464));
    Test.assert(!finderHeader(new [2721]b,5,464));
    var pan = [2,0,5,140,122,2,0,132,126,136,124]b;
    Test.assert(finderHeader(pan,5,464));
    pan[5] = 5;
    Test.assert(!finderHeader(pan,5,464));
    pan[5] = 2;
    pan[9] = 131;
    Test.assert(!finderHeader(pan,5,464));
    pan[9] = 141;
    Test.assert(!finderHeader(pan,5,464));
    pan[9] = 136;
    pan[10] = 132;
    Test.assert(!finderHeader(pan,5,464));
    var update = [2,0,5,128,128,0,2,0,224]b;
    update.addAll(TestCard.make(64));
    Test.assert(finderHeader(update,5,464));
    Test.assert(!finderHeader(update,5,400));
    update[8] = 0;
    Test.assert(!finderHeader(update,5,464));
    update[8] = 20;
    update[9] = 96;
    Test.assert(!finderHeader(update,5,464));
    update[9] = 64;
    update[6] = 50;
    Test.assert(!finderHeader(update,5,464));
    return true;
}

(:test)
function finderReferenceAndMotion(logger as Logger) as Boolean {
    if (!TestCard.detail()) { return previewNegotiation(logger); }
    var layer = new FinderSurface(454);
    var first = [3,255,255]b;
    first.addAll(TestCard.make(144));
    Test.assert(layer.receive(first));
    Test.assertEqual(65535,layer.serial);
    Test.assert(!layer.moving());
    var shifted = [2,255,255,140,122,2,0,132,126,136,124]b;
    Test.assert(layer.receive(shifted));
    Test.assert(layer.changed);
    Test.assert(layer.moving());
    layer.advance();
    Test.assert(layer.moving());
    layer.advance();
    Test.assert(!layer.moving());
    Test.assertEqual(1,layer.serial);
    Test.assert(!layer.receive(shifted));
    Test.assertEqual(1,layer.serial);
    Test.assert(layer.receive([2,0,1,128,128,0,0]b));
    Test.assert(!layer.changed);
    var update = [2,0,2,128,128,0,2,0,224]b;
    update.addAll(TestCard.make(64));
    Test.assert(layer.receive(update));
    Test.assert(layer.changed);
    Test.assertEqual(3,layer.serial);
    Test.assert(!layer.receive(update));
    return true;
}

(:test)
function finderFullAtlas(logger as Logger) as Boolean {
    if (!TestCard.detail()) { return colorBlock(logger); }
    var layer = new FinderSurface(390);
    var first = [3,0,1]b;
    first.addAll(TestCard.make(160));
    Test.assert(layer.receive(first));
    var update = [2,0,1,128,128,0,49]b;
    for (var j=0;j<49;j++) { update.add(j+65); }
    update.addAll(TestCard.make(224));
    Test.assert(layer.receive(update));
    Test.assertEqual(2,layer.serial);
    Test.assert(layer.receive([2,0,2,126,127,0,0]b));
    Test.assert(layer.changed);
    Test.assertEqual(3,layer.serial);
    return true;
}
