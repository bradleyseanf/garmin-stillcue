# Stillcue

Pair your Garmin watch in [Garmin Connect](https://apps.apple.com/app/id583446403), then select and confirm it in [Fieldpin](https://github.com/bradleyseanf/fieldpin-ios). Open **Camera** in Fieldpin and allow camera and add-to-Photos access. Keep Fieldpin in the foreground and open Stillcue on the watch.

## Watch controls

On a watch with buttons, press **Start** to shoot. **Down** moves clockwise through the controls and **Up** goes back. Press **Start** to select. In zoom mode, **Up** and **Down** change zoom by 0.1×. Press **Back** to return to the shutter.

The watch chooses a preview format for its graphics hardware. Older models display fewer colors and less detail. If your touchscreen doesn’t support dragging, tap or swipe the zoom scale. Preview detail and Bluetooth speed do not change the saved photo.

## Take the shot

| Watch control | Action |
| --- | --- |
| White shutter or upper button | Take a photo, cancel a countdown or start and stop video |
| Upper left | Switch between front and rear cameras |
| Zoom value | Open the dial, then drag, swipe or tap its scale |
| Timer | Choose a 3 or 10 second delay or switch the timer off |
| Video camera | Switch between video and photo |
| Center of the image | Hide or show the side controls |

Starting a capture on the phone during the countdown can cancel the watch timer. Tap outside the zoom scale or press Back to close it. Available zoom depends on the lens and iPhone. Set video sound and **Live view** in Fieldpin’s camera options. Microphone access is optional.

Stillcue controls Fieldpin’s camera. It can’t operate Apple’s Camera app. The iPhone screen shows the wider composition. A center crop fits into the round watch face. The illustration in the readme is a simulator test pattern.

## What travels

With Fieldpin 1.2, the watch receives an initial color image over Garmin’s Bluetooth link. As you hold still it fills in fine detail, starting near the center. When the phone moves, it can keep detail from the previous image and replace only the parts that change. A missed update can trigger a fresh image. Stillcue 1.2 through 1.4 can show a lower detail preview. Update earlier releases to see live view.

Live view is for framing. Expect a delay over Bluetooth, especially during fast movement. The watch preview has no effect on the resolution of your saved photo.

Full photos and videos save on the iPhone. System photo sync follows your Photos settings. Stillcue keeps the viewfinder in memory and does not save pictures on the watch. There is no publisher relay or analytics.

## Connection checks

If the watch says **Check phone**, inspect the iPhone before repeating the shot. The shutter does not automatically retry. If the watch disconnects during a video started on your wrist, Fieldpin tries to stop the recording. Check the iPhone. A recording started on the iPhone continues. If the view stalls, check that Live view is on, leave Camera, reopen it and open Stillcue again. Keep the phone unlocked and the camera screen visible.
