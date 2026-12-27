import Toybox.Graphics;
import Toybox.Lang;
import Toybox.StringUtil;

const TONES = [0x161B1D,0x5A6266,0xAAB3B5,0xF6F7F4];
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

class Frame {
    var bitmap as Graphics.BufferedBitmap;
    function initialize() {
        bitmap = Graphics.createBufferedBitmap({:width=>60,:height=>80}).get() as Graphics.BufferedBitmap;
    }

    function draw(bytes as ByteArray) as Void {
        var dc = bitmap.getDc();
        var last = -1;
        for (var i = 0; i < 4800; i++) {
            var value = shade(bytes,i);
            if (value != last) {
                dc.setColor(TONES[value],Graphics.COLOR_TRANSPARENT);
                last = value;
            }
            dc.drawPoint(i%60, i/60);
        }
    }

    // Local practice illustration. Never used in a paired session.
    function landscape() as Void {
        var dc = bitmap.getDc();
        dc.setColor(TONES[2],TONES[2]);
        dc.clear();
        dc.setColor(TONES[3],TONES[3]);
        dc.fillCircle(43,19,9);
        dc.setColor(TONES[1],TONES[1]);
        dc.fillPolygon([[0,43],[10,30],[14,33],[26,17],[42,39],[52,29],[60,34],[60,52],[0,52]]);
        dc.setColor(TONES[3],TONES[3]);
        dc.fillPolygon([[16,30],[26,17],[34,28],[27,25],[25,29],[23,24]]);
        dc.setColor(TONES[0],TONES[0]);
        dc.fillPolygon([[0,36],[21,46],[42,46],[60,37],[60,80],[0,80]]);
        dc.setColor(TONES[2],TONES[2]);
        dc.fillPolygon([[0,47],[60,47],[60,53],[35,58],[15,61],[0,67]]);
        dc.setColor(TONES[3],TONES[3]);
        dc.drawLine(15,50,41,50);
        dc.drawLine(26,53,47,53);
        dc.drawLine(7,56,20,56);
        dc.setColor(TONES[0],TONES[0]);
        for (var i = 0; i < 3; i++) {
            var x = 42+i*8;
            var y = 32+i*5;
            dc.fillPolygon([[x-6,y+20],[x,y],[x+6,y+20]]);
            dc.fillRectangle(x-1,y+20,3,20);
        }
    }
}
