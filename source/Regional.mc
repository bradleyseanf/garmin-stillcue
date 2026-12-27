import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

// A change of angle or a moving subject can invalidate a single global
// translation. Reuse rectangles from the last accepted frame and fill the
// newly exposed regions from a separate JPEG atlas. All coordinates are
// checked before allocating a bitmap or touching the previous picture.
function regionalScan(b as ByteArray, serial as Number, side as Number) as Number {
    var n = b.size();
    if (n < 9 || n > 2720 || b[0] != 4 || (side != 400 && side != 464) ||
        serial == 0 || b[1]*256+b[2] != serial || (b[3]-128).abs() > 12 ||
        (b[4]-128).abs() > 12 || b[5] == 0 || b[5] > 30 || b[5]+b[6] > 144) { return -1; }
    var span = (side+31)/32;
    var budget = span*span;
    var at = 7;
    var previous = -1;
    for (var i = 0; i < b[5]; i++) {
        if (at+2 > n) { return -1; }
        var pos = b[at];
        var code = b[at+1];
        at += 2;
        if (pos <= previous || pos >= span*span) { return -1; }
        previous = pos;
        if (code < 225) { budget--; continue; }
        if (code != 255 || at+3 > n) { return -1; }
        var w = b[at]/16+1;
        var h = b[at]%16+1;
        if (pos%span+w > span || pos/span+h > span ||
            (b[at+1]-128).abs() > 24 || (b[at+2]-128).abs() > 24) { return -1; }
        budget -= w*h;
        at += 3;
    }
    if (budget < 0) { return -1; }
    if (b[6] == 0) { return at == n ? at : -1; }
    var scan = at+b[6]*3;
    if (scan+2 > n || b[scan] < 64 || b[scan] > 208 || b[scan]%16 != 0 ||
        n-scan < 2+b[scan]*b[scan]/64) { return -1; }
    var cols = b[scan]/16;
    var grid = side/16;
    budget = cols*cols;
    while (at < scan) {
        var dims = b[at+1];
        var dest = b[at]+(dims>>6)*256;
        var width = (dims>>3)%8+1;
        var height = dims%8+1;
        var origin = b[at+2];
        if (dest%grid+width > grid || dest/grid+height > grid ||
            origin%cols+width > cols || origin/cols+height > cols) { return -1; }
        budget -= width*height;
        at += 3;
    }
    return budget >= 0 ? scan : -1;
}

// Copy only from the immutable prior canvas. Never sample a region that
// was already shifted earlier in this update.
function drawRegions(dc as Dc, last as BufferedBitmap, fresh as WatchUi.BitmapResource?,
                     b as ByteArray, side as Number) as Void {
    dc.setColor(0,0);
    dc.clear();
    dc.drawBitmap(b[3]-128,b[4]-128,last);
    var at = 7;
    var span = (side+31)/32;
    for (var i = 0; i < b[5]; i++) {
        var pos = b[at];
        var code = b[at+1];
        var x = pos%span*32;
        var y = pos/span*32;
        at += 2;
        var dx = code/15-7;
        var dy = code%15-7;
        var w = 32;
        var h = 32;
        if (code == 255) {
            w = (b[at]/16+1)*32;
            h = (b[at]%16+1)*32;
            dx = b[at+1]-128;
            dy = b[at+2]-128;
            at += 3;
        }
        dc.setClip(x,y,x+w > side ? side-x : w,y+h > side ? side-y : h);
        dc.drawBitmap(dx,dy,last);
        dc.clearClip();
    }
    if (fresh == null) { return; }
    var grid = side/16;
    var cols = fresh.getWidth()/16;
    for (var j = 0; j < b[6]; j++) {
        var dims = b[at+1];
        var dest = b[at]+(dims>>6)*256;
        var origin = b[at+2];
        var u = dest%grid*16;
        var v = dest/grid*16;
        dc.setClip(u,v,((dims>>3)%8+1)*16,(dims%8+1)*16);
        dc.drawBitmap(u-origin%cols*16,v-origin/cols*16,fresh);
        dc.clearClip();
        at += 3;
    }
}
