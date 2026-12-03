# Stillwater on a physical Vision Pro

**Wearer sign-off is pending.** Use this sheet with the [garden and room reminder verification](Room-Reminder.md). The [stereoscopic movie](Stillwater-Spatial.mov) shows the lake from a fixed seat. The [14-second standard preview](garden-depth.mp4) shows the scene from a moving camera.

## Run the local build

1. On the Mac, open `Attunetion.xcodeproj` from the working tree identified in the receipt. In Xcode select the **Attunetion** scheme and the paired, unlocked **Apple Vision Pro** as the run destination. Use development signing for that headset and choose **Product → Run**. The unsigned Release product in the receipt is a compile check. Record the configuration used for the headset run.
2. On the headset, confirm the home shows **Stillwater** and **Enter the garden**. Record the app version and build, headset model, visionOS version, and audio route. Start seated with the built-in speakers at a comfortable level. Use an existing intention if available. The empty library also lets you enter.

## Wearer checks

For a quick binocular check before installing the app, add the spatial movie to Photos and use the headset’s immersive-view button. Compare the koi with the gravel underneath and the lantern with the far shore. Record whether the objects fuse comfortably at the wearer’s viewing distance.

| Check | What to do | What to observe |
| --- | --- | --- |
| Depth and comfort | Enter the garden. Look down beside the table and follow one koi. Lean gently to one side, then look from the near lantern to the distant shore. Turn the Crown to vary immersion. | The koi passes above gravel and its shadow, below the reflection. The table legs reach the lakebed. Nearby objects shift against the far shore and the horizon stays anchored. Record legibility, comfort, clipping or stutter at the chosen eye height and immersion level. Stop the visit if uncomfortable. |
| Gaze and pinch | Look at two separate patches of open water beside the garden and pinch once at each. Then use **Hide controls**, **Show controls**, and **Begin**. | Each pinch on the lake sends one ripple from the chosen spot. Each control activates once. The compact controls still allow a return home. |
| Breathing and return | Pause during a breath, wait a few seconds, then resume. Follow the guide to its natural end. Choose **Again**, then **Return** during the repeat. Re-enter once. | The timer pauses, resumes from the same point, and completes six four-second inhalations and six six-second exhalations. A paper lantern appears on the water. The chosen intention is still on the home window. The next visit opens at **Begin**. |
| Built-in speakers | On a fresh visit, listen before enabling sound. Toggle the speaker on and listen for at least 55 seconds. Turn it off, back on, then off again. Try one final on/off pair quickly. | The visit starts quiet. Wind, water and a distant bell fade in and are comfortable in both ears. Listen across the 48-second loop for a click, gap or jump in level. Sound fades out on request and the final audible state matches the control. Record the listening level and any imbalance. |
| Mixing and exit | With quiet music already playing, enable the lake; check whether both are audible. Leave using **Return** while the lake is audible. Re-enter. On a separate visit, end immersion through the system, then reopen the app. | The music continues under the lake. Lake audio stops when the garden closes. The next visit starts muted. Returning through the system leaves the intention home accessible. |
| Reduced motion and accessibility | Enable the system’s **Reduce Motion** option and re-enter. Start a minute, pinch the lake, and finish. Try **Hide controls** and **Return** at the wearer’s preferred text size. With VoiceOver enabled, activate **Ripple the water** and listen through a breathing transition. | Koi, waves and fireflies stay still. The hanging lamp holds steady, the text continues to cue the breath, a stationary ring fades at the pinch, and the completion lantern appears at rest. Controls remain reachable. VoiceOver identifies the water action and speaks the cue when its speech queue permits. |

## Daily intention in the room

Use this branch’s development build. For the wall checks, use visionOS 26 or later. Record the exact OS build, the chosen intention and which surface you used.

1. In **Choose an intention**, pick a saved intention that differs from today’s. Choose **Open reminder**. Look around the edges of the card for your room. Read its text, move it using the system window bar, and check its size at a comfortable viewing distance. With larger text or a long intention, scroll to the last word and verify both navigation controls remain reachable.
2. From that card, choose **Enter the garden**. While looking at a room landmark, turn the Digital Crown toward the room, pause midway, then turn it toward full garden coverage. Check that the view changes continuously, that the horizon stays comfortable and that no duplicate window appears as you turn. If the Crown adjusts volume, select immersion from the system Crown controls. On visionOS 2 or later the app requests the full zero-to-one coverage range. At its room end, turn back up enough to see the garden controls.
3. Choose **Show reminder**. The garden should close, leaving the same intention in Shared Space. Re-enter from the reminder and choose **Return**. It should lead back to the card. Enter from the full home window and use **Return** once more. It should lead to the home window.
4. In Shared Space, drag the reminder window bar toward a vertical wall and hold briefly. Look for the system lock indicator. Check whether the window stays at the chosen place when you recenter. Record the result on the actual wall.
5. Separately, open the system **Widgets** app, select **Intentions**, choose **Intention Reminder**, then **Add Widget**. Pinch and drag the widget bar to a wall or table and release when its contents become visible. Choose **Done**. Try the elevated and recessed treatments where offered and check near and distant legibility. Leave and re-enter that room. Record whether visionOS restores the widget to its surface.
6. Tap the placed widget. The floating reminder should open with the same intention. In the app choose **Follow current intention** and confirm that the card and, after WidgetKit updates, the wall show the current day’s intention. When the library is empty, verify an invitation to choose or create an intention. Repeat navigation with VoiceOver and Reduce Motion enabled.

The wearer controls placement using the system window and widget bars. [Apple’s window placement guide](https://developer.apple.com/documentation/visionos/adopting-best-practices-for-scene-restoration) · [Apple’s widget placement guide](https://support.apple.com/en-us/124816)

## Record the result

| Field | Wearer entry |
| --- | --- |
| Tester and date | Pending |
| Headset model, visionOS version and build | Pending |
| App version, build, source fingerprint and Xcode run configuration | Pending |
| Audio route, listening level, text size and immersion level | Pending |
| Depth and comfort / gaze and pinch / breathing and return | Pending / pending / pending |
| Speakers / mixing and exit / reduced motion and accessibility | Pending / pending / pending |
| Crown sweep / floating reminder / wall lock and room persistence / widget tap | Pending / pending / pending / pending |
| Observations and exact steps for any issue | Pending |

Record **pass**, **issue**, or **untested** for each check. A wearer’s dated observation is the evidence for physical comfort and speaker balance.
