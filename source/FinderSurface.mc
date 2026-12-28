import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

// A complete starting image or a set of 32-pixel squares. Regional
// motion uses a separate validator and the same reference chain.
function finderHeader(data as ByteArray, serial as Number, side as Number) as Boolean {
    var n = data.size();
    if (n < 7 || n > 2720 || (side != 400 && side != 464)) { return false; }
    var id = data[1]*256+data[2];
    if (id == 0) { return false; }
    if (data[0] == 3) {
        var w = data[3];
        return (w == 144 || w == 160 || w == 192 || w == 224) && n >= 5+w*w/64;
    }
    if (data[0] != 2 || serial != id) { return false; }
    var ox = data[3]-128;
    var oy = data[4]-128;
    var steps = data[5];
    var count = data[6];
    if (ox.abs() > side/4 || oy.abs() > side/4 || steps > 4 || count > 49) { return false; }
    var start = 7+steps*2;
    if (n < start) { return false; }
    var progress = 0;
    var length = ox*ox+oy*oy;
    for (var i = 7; i < start; i += 2) {
        var x = data[i]-128;
        var y = data[i+1]-128;
        var dot = x*ox+y*oy;
        if (dot <= progress || dot >= length || x*ox < 0 || y*oy < 0 ||
            x.abs() > ox.abs() || y.abs() > oy.abs() ||
            (x*oy-y*ox).abs() > 2*(ox.abs()+oy.abs())) { return false; }
        progress = dot;
    }
    if (count == 0) { return n == start; }
    if (n < start+count+2) { return false; }
    var span = (side+31)/32;
    var previous = -1;
    for (var j = 0; j < count; j++) {
        var tile = data[start+j];
        if (tile <= previous || tile >= span*span) { return false; }
        previous = tile;
    }
    var columns = 2;
    while (columns*columns < count) { columns++; }
    return data[start+count] == columns*32 && n >= start+count+2+16*columns*columns;
}

class FinderSurface {
    var serial as Number = 0;
    var picture as Graphics.BufferedBitmap?;
    private var reserve as Graphics.BufferedBitmap?;
    private var side as Number;
    private var path as ByteArray?;
    private var phase as Number = 0;
    private var finalX as Number = 0;
    private var finalY as Number = 0;
    var changed as Boolean = false;

    function initialize(width as Number) { side = width+10; }

    function receive(data as ByteArray) as Boolean {
        var regional = data.size() > 0 && data[0] == 4;
        var scan = regional ? regionalScan(data,serial,side) : -1;
        if (regional ? scan < 0 : !finderHeader(data,serial,side)) { return false; }
        finish();
        changed = true;
        try {
            if (data[0] == 3) {
                var image = decodeScan(data.slice(3,null));
                if (image == null) { return false; }
                var layer = picture;
                if (layer == null) { layer = previewBitmap(side,side); }
                if (layer == null) { return false; }
                drawFinder(layer.getDc(),image,image.getWidth());
                picture = layer;
                serial = data[1]*256+data[2];
                return true;
            }
            var last = picture;
            if (last == null) { return false; }
            if (regional) {
                var atlas = data[6] == 0 ? null : decodeScan(data.slice(scan,null));
                if (atlas == null && data[6] > 0) { return false; }
                var next = reserve;
                if (next == null) { next = previewBitmap(side,side); }
                if (next == null) { return false; }
                drawRegions(next.getDc(),last,atlas,data,side);
                reserve = last;
                picture = next;
                serial = serial%65535+1;
                return true;
            }
            var count = data[6];
            var start = 7+2*data[5];
            var tiles = count == 0 ? null : decodeScan(data.slice(start+count,null));
            if (tiles == null && count > 0) { return false; }
            var x = data[3]-128;
            var y = data[4]-128;
            var target = last;
            if (x != 0 || y != 0) {
                var spare = reserve;
                if (spare == null) { spare = previewBitmap(side,side); }
                if (spare == null) { return false; }
                target = spare;
                var draw = target.getDc();
                draw.setColor(0,0);
                draw.clear();
                draw.drawBitmap(x,y,last);
                reserve = last;
                if (start > 7) {
                    finalX = x;
                    finalY = y;
                    path = data.slice(7,start);
                }
            }
            if (tiles != null) {
                var dest = target.getDc();
                var span = (side+31)/32;
                var cols = tiles.getWidth()/32;
                for (var i = 0; i < count; i++) {
                    var pos = data[start+i];
                    var u = pos%span*32;
                    var v = pos/span*32;
                    dest.setClip(u,v,32,32);
                    dest.drawBitmap(u-i%cols*32,v-i/cols*32,tiles);
                    dest.clearClip();
                }
            } else { changed = x != 0 || y != 0; }
            picture = target;
            serial = serial%65535+1;
            return true;
        } catch (ex) {
            picture = null;
            reserve = null;
            serial = 0;
            return false;
        }
    }

    function finish() as Void {
        path = null;
        phase = 0;
    }

    function moving() as Boolean { return path != null; }

    function advance() as Void {
        var points = path;
        if (points == null) { return; }
        phase += 2;
        if (phase >= points.size()) { finish(); }
    }

    private function paintLayer(dc as Graphics.Dc, image as Graphics.BufferedBitmap,
                                x as Number, y as Number) as Void {
        var width = side-10;
        if (dc.getWidth() == width) { dc.drawBitmap(x,y,image); }
        else {
            // Scale the final composition only. The stored canvas, motion and
            // tile coordinates must always stay in the phone's reference grid.
            var size = (dc.getWidth()*side+width/2)/width;
            drawPreview(dc,image,x,y,side,side,size);
        }
    }

    function paint(dc as Graphics.Dc) as Void {
        var layer = picture;
        if (layer == null) { return; }
        var points = path;
        var previous = reserve;
        if (points != null && previous != null) {
            // The previous canvas covers the trailing edge. The new crop
            // draws last so fresh edge tiles cover unfilled old corners.
            var x = points[phase]-128-5;
            var y = points[phase+1]-128-5;
            paintLayer(dc,previous,x,y);
            paintLayer(dc,layer,x-finalX,y-finalY);
        } else { paintLayer(dc,layer,-5,-5); }
    }
}
