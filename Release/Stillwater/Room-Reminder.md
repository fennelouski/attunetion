# Stillwater – the lake and the room

[Play the stereoscopic Vision Pro movie](Stillwater-Spatial.mov) · [Watch the moving-camera preview](garden-depth.mp4) · [View the garden still](garden-depth.jpg) · [See the floating reminder](Reminder-passthrough-26.4.jpg) · [See the placed widget in the system gallery](Widget-room-27.jpg)

## Experience the garden

In Intentions on Apple Vision Pro, choose an intention and select **Enter the garden**. Look down beside the table. Three koi swim roughly 12, 16 and 23 cm below the surface, with a small vertical variation as they turn. They cast moving soft shadows on a sloping bed of 279 stones. Lean toward one of the foreground rocks to see it shift against the fish, the pines and the distant shoreline. With Reduce Motion on, your head movement still reveals the shape of the scene.

The **12-second spatial movie** holds the viewpoint still. Two parallel cameras, 64 mm apart, render the same world time for each pair of frames. AVFoundation decoded 288 left and 288 right frames at 1440 × 900 per eye and 24 fps. The MV-HEVC track declares both eyes, a rectilinear projection, a 100° horizontal field of view and the camera baseline. At the midpoint, the left and right views differed by 1 horizontal pixel on the moon, 6 on the pine, 14 on the lantern and 16 on the garden tray. Median vertical disparity was zero in each region. The movie’s SHA-256 is `ff653ee675572030a44af95a184509763e9ba2ea496d310e49214742eb53a15a`.

To view it on Vision Pro, add the movie to Photos, open **Spatial** and tap the immersive-view button. [Apple’s guide to spatial playback](https://support.apple.com/guide/apple-vision-pro/capture-dev7068c3c93/visionos)

The **14-second standard preview** uses the same production RealityKit meshes and materials. A seated inspection camera moves 40 cm sideways and 14 cm lower. In the final two seconds the camera holds still, the sky holds its position and the koi and surface continue moving. The silent H.264 film contains 420 decoded frames at 1440 × 900 and 30 fps. Its SHA-256 is `25ac20dabc5cf1638670884aa5d8656be0e89bc92cc3dfac866d6c7ab50d6066`.

## Move between the garden and the room

- Turn the **Digital Crown** in the garden to vary immersion. On visionOS 2 and later the app requests the full 0…1 range and starts at 0.86. On visionOS 1 it uses the system progressive style. At the room end of the range you can turn back up to see the garden controls. [Apple’s progressive immersion API](https://developer.apple.com/documentation/swiftui/progressiveimmersionstyle/init%28immersion%3Ainitialamount%3A%29)
- Select **Show reminder** to leave the garden and open a compact native window in Shared Space. From the main window, choose **Open reminder**. The ordinary **Return** control takes you back to whichever window you entered from. The transition is a deliberate button action. Use the system window bar to move the reminder. On visionOS 26 or later, a supported vertical surface can accept the system window lock. [Apple’s guide to window restoration and placement](https://developer.apple.com/documentation/visionos/adopting-best-practices-for-scene-restoration)
- On visionOS 26 or later, open the system **Widgets** app, then **Library → Intentions → Intention Reminder → Add Widget**. Place it with the system bar and choose **Done**. visionOS manages the surface and room restoration. Tap the widget to reopen the floating reminder. Confirm **Open** if visionOS asks. [Apple’s spatial widget documentation](https://developer.apple.com/documentation/widgetkit/updating-your-widgets-for-visionos) · [Apple’s placement instructions](https://support.apple.com/en-us/124816)
- **Choose an intention** selects the same record for the garden, reminder and widget. An explicit choice lasts across relaunches. **Follow current intention** resumes automatic calendar selection. An empty library shows an invitation to choose or create an intention. The gallery preview has an example, while the installed widget reads the actual library snapshot.

## Verification of the visionOS merge

Application commit `71829de` brings Stillwater onto the public `main` baseline `4193c02`. The app retains version 1.0.1 (13). Xcode built the unsigned Release app for a generic visionOS device, the visionOS Simulator app and tests, and the iOS Simulator app. The device build contains the native widget with a visionOS 26.0 minimum. The host minimum is visionOS 1.0. Both bundles contain all 14 locales, and the compiled Stillwater and widget strings match their sources.

All 11 integration checks passed on the visionOS 26.4 simulator. They cover intention selection, onboarding and relaunch, library search, garden controls and reentry, the French one-minute experience, and opening the reminder link while the app is running or closed. On visionOS 27.0, ten passed on the first run. The search test read the field before the last keystroke appeared. Commit `15220a6` made the test wait for the expected field value. The revised search test passed on both runtimes. The four result bundles are under `~/Library/Logs/Attunetion/Stillwater-Merge/`.

The stereo movie and standard motion preview match the SHA-256 hashes above. All 22 widget calendar, selection and compatibility checks passed.

## Original feature-branch verification

Development branch `feature/stillwater-room-reminder` includes garden and reminder commit `44ccd56`, native scene routing commit `b1a8409` and restored-window handling in `9ca85b9`. The host app is version 1.0.1 (15). Xcode 27.2 (27B52) and the installed visionOS 27.2 SDK (24N120) built the unsigned generic arm64 device app. The host declares visionOS 1.0 and the embedded native WidgetKit extension declares visionOS 26.0. The iOS Simulator host also compiled. Both app and widget built resources match their source translations in all 14 languages.

| Test group | Cases |
| --- | --- |
| Native immersion and room UI | `testReflectionUsesChosenIntentionAndCanReturnAtAnyTime`, `testFrenchEmptyHomeAndGarden`, `testChosenIntentionReturnsToItsOriginAndPersistsUntilReset`, `testFrenchEmptyGardenOpensTheRoomReminderDirectly`, `testWidgetLinkOpensTheChosenReminderWhileRunningAndAfterTermination` |
| Focus shared across surfaces | `explicitChoicesAndReset`, `calendarRolloverAndMissingChoice`, `latestCreationBreaksSameDateTie`, `emptyLibraryAndNoActivePeriod` |
| Widget calendar and persistence | 14 dated calendar-boundary cases and eight reported focus/compatibility checks, including a deleted selection, historical and future selections, the next scheduled boundary and decoding records without a creation timestamp |

**All nine tests passed on each installed runtime** at application revision `9ca85b9`, with zero failures, skips or runtime warnings in either final result bundle.

| Final test duration | visionOS 26.4 (23O243) | visionOS 27.0 (24M362) |
| --- | ---: | ---: |
| Four focus-selection tests together | 0.013 s | 0.013 s |
| Populated intention, origin, persistence and reset | 53.103 s | 50.050 s |
| French empty garden to reminder | 18.033 s | 19.247 s |
| Full French breathing minute | 73.188 s | 77.444 s |
| English garden controls and re-entry | 34.286 s | 34.788 s |
| Widget URL while running and after termination | 27.439 s | 34.733 s |
| Entire run including simulator preparation | 249.875 s | 256.034 s |

The final Xcode result bundles are under `~/Library/Logs/Attunetion/Stillwater-Reminder/` at `26.4/restoration-all.xcresult` and `27.0/restoration-suite.xcresult`. The generic device and iOS simulator build logs are beside those directories. A separate 27.0 probe verified that three consecutive relaunches preserved one home instance and at most one reminder after seeding a previously duplicated home. See `27.0/restored-windows.xcresult`. The warm system URL on 26.4 retained the running app process, dismissed home and showed the selected weekly intention. The cold URL reopened that same intention in a new process.

The native gallery showed the installed widget’s empty state. After a day and a week intention were created in the app and the week was selected, the already placed widget updated to “Make room for a quiet walk.” The captured system gallery and the placed widget’s accessibility tree both identified the selection. The source-controlled image includes the active gallery beside the placed widget.

The final placed-widget probe started with only the app home visible. XCTest synthesized a tap on the actual widget. The simulator’s system log recorded zero app-open or URL events in the following 25 seconds. The app’s handling of a delivered system URL passed on both runtimes. A real wall-widget tap remains on the headset sheet. Probe records are under `27.0/placement/final-evidence/`. The native gallery result is `27.0/widget-gallery.xcresult`.

To repeat the app tests, substitute the identifier of an installed Apple Vision Pro simulator for `$SIM_UDID`. Run once per runtime. The UI suite uses its own test store. Allow the French garden visit to complete a full minute.

```sh
xcodebuild -project Attunetion.xcodeproj -scheme Attunetion \
  -destination "platform=visionOS Simulator,id=$SIM_UDID" \
  -parallel-testing-enabled NO \
  -only-testing:AttunetionUITests/StillwaterUITests \
  -only-testing:AttunetionTests/StillwaterFocusTests test
bash Tools/WidgetCalendarChecks/run.sh
```

## Physical sign-off

Only simulated Vision Pro devices were available. Crown travel, stereo comfort at real eye separation, precision of gaze and pinch, wall lock, room-to-room widget persistence and speaker balance require an on-head run. The installed simulators cover visionOS 26.4 and 27.0. Older paths were compiled against their deployment targets. This work was verified locally. [Wearer test steps and result sheet](HEADSET-CHECK.md)
