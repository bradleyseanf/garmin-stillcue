import Toybox.Application;
import Toybox.Application.DynamicResource;
import Toybox.Lang;
import Toybox.StringUtil;
import Toybox.WatchUi;

function nativeImages() as Boolean {
    return (Application has :DynamicResource);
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
    if (n < 16 || n > 1392) { return null; }
    var side = data[0];
    var quality = data[1];
    if (side < 64 || side > 192 || side%16 != 0 || quality < 13 || quality > 78) { return null; }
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

function viewfinderImage(encoded as String) as WatchUi.BitmapResource? {
    if (!(Application has :DynamicResource)) { return null; }
    if (encoded.length() < 24 || encoded.length() > 1856 || encoded.length()%4 != 0) { return null; }
    try {
        var data = StringUtil.convertEncodedString(encoded,{
            :fromRepresentation=>StringUtil.REPRESENTATION_STRING_BASE64,
            :toRepresentation=>StringUtil.REPRESENTATION_BYTE_ARRAY
        });
        if (!(data instanceof ByteArray)) { return null; }
        var bytes = restoreScan(data);
        if (bytes == null) { return null; }
        // Let Garmin detect the format from our canonical SOI marker.
        var value = DynamicResource.build({:type=>DynamicResource.TYPE_IMAGE,:data=>bytes});
        if (value instanceof WatchUi.BitmapResource &&
            value.getWidth() == data[0] && value.getHeight() == data[0]) { return value; }
    } catch (e) { /* A damaged frame must never take down the shutter. */ }
    return null;
}

function scanPacket(packet as Reply, id as Number, sid as Number, last as Number, now as Number) as Boolean {
    if (!currentReply(packet,id,now) || !"jpg".equals(packet["op"])) { return false; }
    var stamp = integer(packet["t"]);
    if (stamp == null || stamp < now-6 || stamp > now+4) { return false; }
    var ix = integer(packet["i"]);
    if (ix == null || ix <= last || ix > 6 || sid <= 0) { return false; }
    return integer(packet["sid"]) == sid && packet["jpg"] instanceof String;
}
