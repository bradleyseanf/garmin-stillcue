import Toybox.Graphics;
import Toybox.Lang;
import Toybox.StringUtil;

const TONES = [0x000000,0x555555,0xAAAAAA,0xFFFFFF];
const DELAYS = [0,3,10];

function decodeFrame(encoded as String) as ByteArray? {
    if (encoded.length() != 1600) { return null; }
    try {
        var data = StringUtil.convertEncodedString(encoded, {
            :fromRepresentation => StringUtil.REPRESENTATION_STRING_BASE64,
            :toRepresentation => StringUtil.REPRESENTATION_BYTE_ARRAY
        });
        if (data instanceof ByteArray && data.size() == 1200) { return data; }
    } catch (e) { /* Ignore a damaged preview. The shutter remains usable. */ }
    return null;
}

function decodeColor(encoded as String) as ByteArray? {
    var expected = encoded.length() == 684 ? 512 : (encoded.length() == 1536 ? 1152 : 0);
    if (encoded.length() == 384) { expected = 288; }
    if (expected == 0) { return null; }
    try {
        var data = StringUtil.convertEncodedString(encoded, {
            :fromRepresentation => StringUtil.REPRESENTATION_STRING_BASE64,
            :toRepresentation => StringUtil.REPRESENTATION_BYTE_ARRAY
        });
        if (data instanceof ByteArray && data.size() == expected) { return data; }
    } catch (e) {}
    return null;
}

function unpackRGB(word as Number) as Number {
    return (((word >> 11)*255/31) << 16) | ((((word >> 5)&63)*255/63) << 8) | ((word&31)*255/31);
}

function blendRGB(a as Number,b as Number) as Number {
    var r = (2*(a>>16)+(b>>16))/3;
    var g = (2*((a>>8)&255)+((b>>8)&255))/3;
    var v = (2*(a&255)+(b&255))/3;
    return (r<<16)|(g<<8)|v;
}

function shade(bytes as ByteArray, index as Number) as Number {
    return (bytes[index/4] >> (6 - 2*(index%4))) & 3;
}

function elapsedText(seconds as Number) as String {
    var minutes = seconds / 60;
    return minutes.format("%02d")+":"+(seconds%60).format("%02d");
}

function countdown(end as Number, now as Number) as Number {
    var ms = end-now;
    return ms > 0 ? (ms+999)/1000 : 0;
}

// API 3 watches cannot scale bitmaps. Decode into a compact color grid,
// then paint horizontal runs at screen resolution. A portrait frame uses
// only its middle square, like the native, center-cropped preview.
class PreviewGrid {
    private var colors as Array<Number>;
    private var edges as Array<Number>;
    private var width as Number;
    private var sourceY as Number;
    private var ink as Number = 0;
    private var size as Number = 0;

    function initialize(w as Number, h as Number) {
        width = w;
        sourceY = (h-w)/2;
        colors = new [w*w] as Array<Number>;
        edges = new [w+1] as Array<Number>;
    }

    function getDc() as PreviewGrid { return self; }

    function setColor(fg as Number, bg as Number) as Void { ink = fg; }

    function drawPoint(x as Number, y as Number) as Void {
        var row = y-sourceY;
        if (row >= 0 && row < width) { colors[row*width+x] = ink; }
    }

    function fittedEdges(pixels as Number) as Array<Number> {
        if (size != pixels) {
            size = pixels;
            for (var p = 0; p <= width; p++) { edges[p] = p*size/width; }
        }
        return edges;
    }

    function sample(x as Number, y as Number) as Number { return colors[y*width+x]; }

    function paint(dc as Graphics.Dc) as Void {
        var side = width;
        var boundaries = fittedEdges(dc.getWidth());
        var pixels = colors;
        if (dc has :setAntiAlias) { dc.setAntiAlias(false); }
        for (var y = 0; y < side; y++) {
            var top = boundaries[y];
            var h = boundaries[y+1]-top;
            var i = y*side;
            var x = 0;
            while (x < side) {
                var left = boundaries[x];
                var rgb = pixels[i+x];
                x++;
                while (x < side && pixels[i+x] == rgb) { x++; }
                dc.setColor(rgb,Graphics.COLOR_TRANSPARENT);
                dc.fillRectangle(left,top,boundaries[x]-left,h);
            }
        }
        if (dc has :setAntiAlias) { dc.setAntiAlias(true); }
    }
}

function previewBitmap(width as Number,height as Number) as Graphics.BufferedBitmap? {
    if (Graphics has :createBufferedBitmap) {
        var ref = Graphics.createBufferedBitmap({:width=>width,:height=>height});
        if (ref has :get) { return ref.get() as Graphics.BufferedBitmap; }
    }
    return null;
}

class Frame {
    var bitmap as Graphics.BufferedBitmap or PreviewGrid;
    private var width as Number = 60;
    var height as Number = 80;
    private var palette as Array<Number> = [0,0,0,0];

    function initialize() {
        var layer = previewBitmap(width,height);
        bitmap = layer == null ? new PreviewGrid(width,height) : layer;
    }

    function prepare(side as Number) as Void {
        if (width == side) { return; }
        width = side;
        height = side == 60 ? 80 : side;
        var layer = previewBitmap(width,height);
        bitmap = layer == null ? new PreviewGrid(width,height) : layer;
    }

    function paint(dc as Graphics.Dc) as Void {
        var image = bitmap;
        if (image instanceof PreviewGrid) { image.paint(dc); }
        else { drawPreview(dc,image,0,(width-height)/2,width,height,dc.getWidth()); }
    }

    // A full-color image is a grid of 4 by 4 tiles. Decode two tile rows
    // per callback. A touch or a shutter request can interrupt between slices.
    function drawColor(bytes as ByteArray, row as Number) as Number {
        var side = width;
        if (side != 24 && side != 32 && side != 48) { return -1; }
        if (bytes.size() != side*side/2 || row < 0 || row >= side || row%8 != 0) { return -1; }
        var dc = bitmap.getDc();
        var i = row*side/2;
        var last = -1;
        for (var y = row; y < row+8; y+=4) {
            for (var x = 0; x < side; x+=4) {
                var a = unpackRGB((bytes[i]<<8)|bytes[i+1]);
                var b = unpackRGB((bytes[i+2]<<8)|bytes[i+3]);
                palette[0] = a;
                palette[1] = blendRGB(a,b);
                palette[2] = blendRGB(b,a);
                palette[3] = b;
                i += 4;
                for (var v = 0; v < 4; v++) {
                    var pixels = bytes[i]; i++;
                    for (var u = 0; u < 4; u++) {
                        var rgb = palette[(pixels >> (6-2*u)) & 3];
                        if (rgb != last) {
                            dc.setColor(rgb,Graphics.COLOR_TRANSPARENT);
                            last = rgb;
                        }
                        dc.drawPoint(x+u,y+v);
                    }
                }
            }
        }
        return row+8;
    }

    // A worst-case frame can change shade on every pixel. Spend at most
    // ten scan lines per event so touch and Bluetooth keep getting time.
    function drawRows(bytes as ByteArray, row as Number) as Number {
        if (width != 60 || bytes.size() != 1200 || row < 0 || row >= 80) { return -1; }
        var dc = bitmap.getDc();
        var last = -1;
        var stop = row+10;
        if (stop > 80) { stop = 80; }
        var index = row*15;
        for (var y = row; y < stop; y++) {
            for (var x = 0; x < 60; x += 4) {
                var packed = bytes[index]; index++;
                for (var j = 0; j < 4; j++) {
                    var value = (packed >> (6-2*j)) & 3;
                    if (value != last) {
                        dc.setColor(TONES[value],Graphics.COLOR_TRANSPARENT);
                        last = value;
                    }
                    dc.drawPoint(x+j,y);
                }
            }
        }
        return stop;
    }

}

function zoomLabel(q as Number) as String {
    var integerPart = (q/10).toString();
    return (q%10 == 0 ? integerPart : integerPart+"."+(q%10).toString())+"×";
}

function scrubZoom(anchor as Number, delta as Number, lo as Number, hi as Number) as Number {
    var v = anchor-delta/6;
    return v < lo ? lo : (v > hi ? hi : v);
}

// Hysteresis avoids switching resolutions on every small change in latency.
function nextSide(current as Number, elapsed as Number) as Number {
    if (current == 24) { return elapsed < 675 ? 32 : 24; }
    if (current == 32) {
        if (elapsed > 1500) { return 24; }
        return elapsed < 690 ? 48 : 32;
    }
    return elapsed > 1300 ? 32 : 48;
}

function livePacket(packet as Reply, id as Number, sid as Number, last as Number, now as Number) as Boolean {
    if (!currentReply(packet,id,now) || !"rgb".equals(packet["op"])) { return false; }
    var index = integer(packet["i"]);
    if (index == null || index <= last || index > 3 || sid <= 0) { return false; }
    return integer(packet["sid"]) == sid && packet["rgb"] instanceof String;
}
