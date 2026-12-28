import Toybox.Application;
import Toybox.Application.DynamicResource;
import Toybox.Lang;
import Toybox.Graphics;
import Toybox.StringUtil;
import Toybox.WatchUi;

function nativeImages() as Boolean {
    return (Application has :DynamicResource);
}

// Fieldpin 1.2 accepts only these two reference grids. Its fine-detail
// updates cover a circle, so rectangular watches use the full JPEG instead.
// Small MIP displays keep the smaller JPEG canvas and its lower memory cost.
function finderWidth(width as Number, height as Number, jpeg as Boolean) as Number {
    if (!jpeg || width != height || width < 360) { return 0; }
    return width <= 390 ? 390 : 454;
}

function appendQuantizer(header as ByteArray, n as Number, table as ByteArray, scale as Number) as Void {
    header.addAll([255,219,0,67]b);
    header.add(n);
    for (var i = 0; i < 64; i++) {
        var q = (table[i]*scale+50)/100;
        header.add(q > 255 ? 255 : (q < 1 ? 1 : q));
    }
}

function appendCodes(header as ByteArray, id as Number, table as ByteArray) as Void {
    header.addAll([255,196,0]b);
    header.add(table.size()+3);
    header.add(id);
    header.addAll(table);
}

// The phone sends the entropy scan, never a file or EXIF. All JPEG headers,
// dimensions, color sampling and code tables are controlled by this app.
function restoreScan(data as ByteArray) as ByteArray? {
    var n = data.size();
    if (n < 16 || n > 2720) { return null; }
    var side = data[0];
    var quality = data[1];
    if (side < 64 || side > 224 || side%16 != 0 || quality < 13 || quality > 78) { return null; }
    // A baseline scan with 4:2:0 sampling needs at least 32 bits per MCU.
    if (n < 2+side*side/64) { return null; }
    for (var i = 2; i < n; i++) {
        if (data[i] != 255) { continue; }
        i++;
        if (i >= n || data[i] != 0) { return null; }
    }
    var scale = quality < 50 ? 5000/quality : 200-2*quality;
    var b = [255,216,255,224,0,16,74,70,73,70,0,1,1,0,0,1,0,1,0,0]b;
    appendQuantizer(b,0,JPEG_LUMA,scale);
    appendQuantizer(b,1,JPEG_CHROMA,scale);
    b.addAll([255,192,0,17,8,0]b);
    b.add(side);
    b.add(0);
    b.add(side);
    b.addAll([3,1,34,0,2,17,1,3,17,1]b);
    appendCodes(b,0,JPEG_LIGHT_DC);
    appendCodes(b,16,JPEG_LIGHT_AC);
    appendCodes(b,1,JPEG_COLOR_DC);
    appendCodes(b,17,JPEG_COLOR_AC);
    b.addAll([255,218,0,12,3,1,0,2,17,3,17,0,63,0]b);
    b.addAll(data.slice(2,null));
    b.addAll([255,217]b);
    return b;
}

function scanBytes(encoded as String) as ByteArray? {
    if (encoded.length() < 24 || encoded.length() > 1856 || encoded.length()%4 != 0) { return null; }
    try {
        var data = StringUtil.convertEncodedString(encoded,{
            :fromRepresentation=>StringUtil.REPRESENTATION_STRING_BASE64,
            :toRepresentation=>StringUtil.REPRESENTATION_BYTE_ARRAY
        });
        if (data instanceof ByteArray && data.size() >= 16 && data.size() <= 1392) { return data; }
    } catch (e) {}
    return null;
}

function decodeScan(data as ByteArray) as WatchUi.BitmapResource? {
    if (Application has :DynamicResource) {
        try {
            var bytes = restoreScan(data);
            if (bytes == null) { return null; }
            var value = DynamicResource.build({:type=>DynamicResource.TYPE_IMAGE,:data=>bytes});
            if (value instanceof WatchUi.BitmapResource &&
                value.getWidth() == data[0] && value.getHeight() == data[0]) { return value; }
        } catch (e) { /* A damaged frame must never take down the shutter. */ }
    }
    return null;
}

// Wait for a known, lossless sample before requesting binary images.
function carriesBytes(value as Object?) as Boolean {
    return value instanceof ByteArray && value.size() == 5 &&
        value[0] == 0 && value[1] == 19 && value[2] == 127 && value[3] == 128 && value[4] == 255;
}

function scanData(value as Object?, binary as Boolean) as ByteArray? {
    if (binary && value instanceof ByteArray && value.size() >= 16 && value.size() <= 1392) {
        return value;
    }
    if (value instanceof String) { return scanBytes(value); }
    return null;
}

// Only the confirmed binary protocol can exceed the text payload limit.
// A companion image must be a complete scan, never a second patch.
function extendedImage(data as Object?) as Boolean {
    if (!(data instanceof ByteArray)) { return false; }
    var n = data.size();
    return n > 1392 && n <= 2304 && data[0] != 1;
}

function pairedImage(early as Object?, latest as Object?) as Boolean {
    if (!(early instanceof ByteArray) || !(latest instanceof ByteArray)) { return false; }
    var n = early.size();
    var m = latest.size();
    if (n < 66 || n > 1392 || m < 66 || n+m > 2784) { return false; }
    var edge = early[0];
    if (edge < 64 || edge > 192 || edge%16 != 0) { return false; }
    return early[1] >= 13 && early[1] <= 78;
}

function viewfinderImage(encoded as String) as WatchUi.BitmapResource? {
    var data = scanBytes(encoded);
    return data == null ? null : decodeScan(data);
}

// A compact update points at the latest complete frame in this burst.
// Updates never build upon other updates, so a lost patch cannot leave
// stale pixels in the viewfinder.
function validTiles(data as ByteArray, key as Number, width as Number) as Boolean {
    if (data.size() < 71 || data.size() > 1392 || data[0] != 1 || data[1] != key || key < 0 ||
        key >= 6 || data[2] != width || width < 96 || width > 192 || width%16 != 0) { return false; }
    var n = data[3];
    var span = width/16;
    var side = n <= 16 ? 64 : n <= 25 ? 80 : 96;
    if (n < 1 || n > 36 || n > span*span/2 || data.size() < 6+n+side*side/64 ||
        data[n+4] != side || data[n+5] < 13 || data[n+5] > 78) { return false; }
    var last = -1;
    for (var i = 0; i < n; i++) {
        var tile = data[4+i];
        if (tile <= last || tile >= span*span) { return false; }
        last = tile;
    }
    return true;
}

function composeTiles(data as ByteArray, key as Number, base as WatchUi.BitmapResource,
                      saved as Graphics.BufferedBitmap?) as Graphics.BufferedBitmap? {
    var size = base.getWidth();
    if (size != base.getHeight() || !validTiles(data,key,size)) { return null; }
    try {
        var count = data[3];
        var patches = decodeScan(data.slice(count+4,null));
        if (patches == null) { return null; }
        var layer = saved;
        if (layer == null || layer.getDc().getWidth() != size || layer.getDc().getHeight() != size) {
            layer = previewBitmap(size,size);
            if (layer == null) { return null; }
        }
        var dc = layer.getDc();
        dc.drawBitmap(0,0,base);
        var span = size/16;
        var columns = patches.getWidth()/16;
        for (var i = 0; i < count; i++) {
            var tile = data[4+i];
            var x = (tile%span)*16;
            var y = (tile/span)*16;
            // Place the atlas origin relative to the destination clip.
            // drawBitmap2 with a source rectangle also shifts its output
            // by the source offset on the Venu 4 simulator.
            dc.setClip(x,y,16,16);
            dc.drawBitmap(x-(i%columns)*16,y-(i/columns)*16,patches);
            dc.clearClip();
        }
        return layer;
    } catch (ex) { return null; }
}

// Interpolate on the watch's graphics surface instead of enlarging each
// sensor sample to a square of solid pixels.
function drawFinder(dc as Dc, image as Graphics.BitmapType, width as Number) as Void {
    drawPreview(dc,image,0,0,width,width,dc.getWidth());
}

// Keep the same crop as the width-based control grid. Offsets and the
// five-pixel overscan are supplied in source pixels by FinderSurface.
function drawPreview(dc as Dc, image as Graphics.BitmapType, x as Number, y as Number,
                     width as Number, height as Number, size as Number) as Void {
    if (Graphics has :AffineTransform && dc has :drawBitmap2 && Graphics has :FILTER_MODE_BILINEAR) {
        try {
            var transform = new Graphics.AffineTransform();
            var factor = size.toFloat()/width;
            transform.scale(factor,factor);
            dc.drawBitmap2(x*factor,y*factor,image,{:filterMode=>Graphics.FILTER_MODE_BILINEAR,:transform=>transform});
            return;
        } catch (e) {}
    }
    if (dc has :drawScaledBitmap) {
        dc.drawScaledBitmap(x*size/width,y*size/width,size,size*height/width,image);
    } else { dc.drawBitmap((size-width)/2,(size-height)/2,image); }
}

function scanPacket(packet as Reply, id as Number, sid as Number, last as Number, now as Number) as Boolean {
    if (!currentReply(packet,id,now) || !"jpg".equals(packet["op"])) { return false; }
    var stamp = integer(packet["t"]);
    if (stamp == null || stamp < now-6 || stamp > now+4) { return false; }
    var ix = integer(packet["i"]);
    if (ix == null || ix <= last || ix > 6 || sid <= 0) { return false; }
    return integer(packet["sid"]) == sid &&
        (packet["jpg"] instanceof String || packet["jpg"] instanceof ByteArray);
}

// Only a development phone handshake asks for these counters. Report them
// on an existing poll, without sending more requests or storing any images.
class PreviewMeter {
    private var pending as Boolean = false;
    private var start as Number;
    private var shown as Number = 0;

    function initialize(now as Number) { start = now; }
    function decoded() as Void { pending = true; }
    function painted() as Void {
        if (pending) { shown++; pending = false; }
    }
    function report(now as Number) as Number? {
        var elapsed = now-start;
        if (elapsed >= 0 && elapsed < 3000) { return null; }
        var value = elapsed >= 3000 && elapsed <= 20000 && shown > 0 && shown <= 1200 ?
            shown*100000+elapsed : null;
        start = now;
        shown = 0;
        return value;
    }
}
