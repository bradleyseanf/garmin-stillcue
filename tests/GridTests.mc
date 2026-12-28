import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Test;

(:test)
function previewGridSizes(logger as Logger) as Boolean {
    var frame = new Frame();
    var sides = [24,32,48];
    var widths = [218,240,260,280,390];
    for (var i = 0; i < sides.size(); i++) {
        var side = sides[i];
        frame.prepare(side);
        Test.assertEqual(side,frame.height);
        Test.assertEqual((Graphics has :createBufferedBitmap),frame.bitmap instanceof Graphics.BufferedBitmap);
        // Exercise the software path even on a device with native scaling.
        var grid = new PreviewGrid(side,side);
        frame.bitmap = grid;
        var data = new [side*side/2]b;
        var tile = [0,31,248,0,228,228,228,228]b;
        for (var n = 0; n < data.size(); n++) { data[n] = tile[n%8]; }
        for (var y = 0; y < side; y+=8) { Test.assertEqual(y+8,frame.drawColor(data,y)); }
        Test.assertEqual(0xff0000,grid.sample(0,0));
        Test.assertEqual(0xaa0055,grid.sample(1,side-1));
        Test.assertEqual(0x5500aa,grid.sample(side-2,0));
        Test.assertEqual(0x0000ff,grid.sample(side-1,side-1));
        for (var j = 0; j < widths.size(); j++) {
            var width = widths[j];
            var edges = grid.fittedEdges(width);
            Test.assertEqual(0,edges[0]);
            Test.assertEqual(width,edges[side]);
            for (var x = 0; x < side; x++) {
                var step = edges[x+1]-edges[x];
                Test.assert(step == width/side || step == width/side+1);
            }
        }
    }
    return true;
}

(:test)
function previewGridPortraitCrop(logger as Logger) as Boolean {
    var grid = new PreviewGrid(60,80);
    var frame = new Frame();
    frame.bitmap = grid;
    var data = new [1200]b;
    data[10*15] = 64;
    data[70*15-1] = 2;
    for (var y = 0; y < 80; y+=10) { Test.assertEqual(y+10,frame.drawRows(data,y)); }
    Test.assertEqual(TONES[1],grid.sample(0,0));
    Test.assertEqual(TONES[2],grid.sample(59,59));
    frame.prepare(32);
    Test.assertEqual(-1,frame.drawRows(data,0));
    return true;
}
