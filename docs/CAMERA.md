# Stillcue

Pair your Venu 4 in [Garmin Connect](https://apps.apple.com/app/id583446403), then select and confirm it in [Fieldpin](https://github.com/bradleyseanf/fieldpin-ios). Open **Camera** in Fieldpin and allow camera and add-to-Photos access. Keep Fieldpin in the foreground and open Stillcue on the watch.

## Take the shot

| Watch control | Action |
| --- | --- |
| White shutter or upper button | Take a photo, cancel a countdown or start and stop video |
| Upper left | Switch between front and rear cameras |
| Zoom value | Open the dial, then drag, swipe or tap its scale |
| Timer | Choose a 3 or 10 second delay or switch the timer off |
| Video camera | Switch between video and photo |
| Center of the image | Hide or show the side controls |

Tap outside the zoom scale or press Back to close it. Available zoom depends on the lens and iPhone. Set video sound and **Live view** in Fieldpin’s camera options. Microphone access is optional.

Stillcue controls Fieldpin’s camera. It can’t operate Apple’s Camera app. The iPhone screen shows the wider composition. A center crop fits into the round watch face. The illustration in the readme is a simulator test pattern.

## What travels

Fieldpin sends a small color image through Garmin’s mobile SDK, then updates the parts that move. Panning the camera favors speed. Hold the phone steady for more detail. The watch can skip an update and still draw the next one from the last complete image. Older versions fall back to full images.

Live view is for framing. Expect a delay over Bluetooth, especially during fast movement. The watch preview has no effect on the resolution of your saved photo.

Full photos and videos save on the iPhone. System photo sync follows your Photos settings. Stillcue keeps the viewfinder in memory and does not save pictures on the watch. There is no publisher relay or analytics.

## Connection checks

If the watch says **Check phone**, inspect the iPhone before repeating the shot. The shutter does not automatically retry. Use the iPhone to stop a video if the watch disconnects. If the view stalls, check that Live view is on, leave Camera, reopen it and open Stillcue again. Keep the phone unlocked and the camera screen visible.
