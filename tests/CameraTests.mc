import Toybox.Test;
import Toybox.Lang;
import Toybox.StringUtil;

(:test)
function previewWireFormat(logger as Logger) as Boolean {
    var raw = new [1200]b;
    raw[0] = 27;
    raw[1199] = 3;
    var encoded = StringUtil.convertEncodedString(raw,{
        :fromRepresentation=>StringUtil.REPRESENTATION_BYTE_ARRAY,
        :toRepresentation=>StringUtil.REPRESENTATION_STRING_BASE64
    }) as String;
    Test.assertEqual(1600,encoded.length());
    var bytes = decodeFrame(encoded);
    if (bytes == null) { return false; }
    for (var i = 0; i < 4; i++) { Test.assertEqual(i,shade(bytes,i)); }
    Test.assertEqual(3,shade(bytes,4799));
    Test.assert(decodeFrame("QQ==") == null);
    var frame = new Frame();
    frame.draw(bytes);
    return true;
}

(:test)
function cameraTime(logger as Logger) as Boolean {
    Test.assertEqual("00:01",elapsedText(1));
    Test.assertEqual("05:05",elapsedText(305));
    Test.assertEqual(3,countdown(4000,1001));
    Test.assertEqual(1,countdown(4000,3999));
    Test.assertEqual(0,countdown(4000,4000));
    Test.assertEqual(0,countdown(4000,4020));
    return true;
}
