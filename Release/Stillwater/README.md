# Stillwater on Apple Vision Pro

[Watch in stereo on Vision Pro](Stillwater-Spatial.mov) · [Watch the moving-camera preview](garden-depth.mp4) · [Explore the daily intention reminder and verification](Room-Reminder.md)

The current garden has three koi swimming at different depths over a contoured gravel bed. The stones, fish, garden table and distant shoreline separate as you lean. Select **Open reminder** on the home window to carry the same intention into your room.

Choose an intention, enter the garden, and look along the lake. You can stay as long as you like. **Begin** starts a one-minute breathing guide. The lantern brightens for four seconds and settles for six, six times. Finishing sends a paper lantern onto the water. Pinch the lake to make ripples, use the Digital Crown to adjust immersion, or hide the controls to look around. **Return** brings back the selected intention.

[Watch the 14-second scene preview](garden-preview.mp4) · [View the still](garden-preview.jpg)

For the merged app, see the [visionOS merge verification](Room-Reminder.md#verification-of-the-visionos-merge). The build 15 records below describe the original development branch.

## December 3 baseline release receipt

**Attunetion 1.0.1 (15). Physical Vision Pro sign-off is pending.** No physical Vision Pro appeared in Xcode’s device inventory. The [wearer test sheet](HEADSET-CHECK.md) covers local installation, depth and gaze, the speaker loop and the observations needed for sign-off.

| Check | Observed result |
| --- | --- |
| Source | The 32-file fingerprint below identifies the original garden inspected on December 3. The isolated reminder branch preserves that baseline in commit `66a6e5c`. |
| Device compilation | Xcode 27.2 (`27B52`) built the unsigned `arm64` Release app for generic visionOS with SDK 27.2 (`24N120`). Its declared minimum OS is 1.0. |
| visionOS 26.4 simulator | Both immersive UI tests passed on build `23O243` using the retained December 2 simulator app and test runner. The English controls, sound toggle and re-entry test took 43.965 seconds. The French test ran an uninterrupted breathing minute, checked the resting cue and returned home in 73.223 seconds. Both result bundles recorded zero failures, skips or runtime warnings. |
| Bundle contents | The new device app and the retained visionOS 27 simulator app contain both landscape images, the lake soundscape, all 22 strings in each of the 14 locales, and the multiple-scene declaration. The compiled localization values match the source files. |
| Sound and film | Both files decoded end-to-end. The source soundscape is 48 seconds of 32 kHz stereo ALAC. It measured −28.4 LUFS integrated, with a −15.2 dB true peak before the app’s playback gain. The 14-second film contains H.264 video and stereo AAC. |
| Distribution | Local verification only. No upload or submission was made. |

The [machine-readable receipt](verification-2026-12-03.json) contains the executable hashes, test identifiers, result counts and local Xcode result locations. The two December 3 result bundles and build log were retained in Xcode’s DerivedData. The original December 2 temporary result bundles have expired. Their recorded observations and captures follow below.

## Spatial design

Attunetion previously opened its shared intention feed on visionOS. Stillwater brings the selected words forward over a moonlit lake, with a short path to the garden and direct access to the existing editor, guide and library. An empty library allows immediate entry. Selecting a past intention changes the focus for the visit and keeps its original date and scope.

The water surface sits 10 cm above the scene origin. The koi swim beneath it. Cedar piers support the raked stone garden roughly two metres ahead. Beyond it, seven pine and reed islands sit at different distances around the viewer. The skyline stays fixed as the nearer shapes reveal and obscure one another. Reflected light, slowly moving fins and fireflies carry the motion. Reduce Motion holds the scene still and keeps the written breathing cues.

The window pairs warm paper text (#FAF6E9) and a gold accent (#F0D4A8) with a deep teal surface (#0A1B1D). System serif display type sits over the shaded side of the illustration. Native controls handle selection, text entry and window navigation. The immersive controls remain anchored in the scene.

## Preview provenance

The poster and film use the production RealityKit meshes, water surface and animation. The host renderer moves the inspection camera slightly to show parallax. The headset app leaves viewpoint changes to the wearer. The film includes the optional lake soundscape, which starts muted in the app. The two landscape textures were generated for Stillwater. The app builds the rest of the world from local geometry, materials and textures. The stereo ambience was synthesized for the scene.

## Verification on December 2, 2026

[Home on visionOS 27](Home-visionOS-27.jpg) · [Inside the garden on visionOS 27](Garden-visionOS-27.jpg)

Both captures are 3840 × 2160 Apple Vision Pro simulator frames. The home shows three sample intentions at the default text size. The garden shows a breathing session in French. The film and poster are 1280 × 800 renders of the scene with its interface hidden.

Two immersive UI tests passed on visionOS 27. The French test entered from an empty library, ran the full minute, checked the resting cue, and returned to the home window. The English test selected a saved intention, hid and restored the controls, toggled sound, paused and resumed the guide, finished and replayed it, and returned with the chosen intention intact. It entered and exited a second time from the same home window. Separate tests verified the empty home after relaunch and keyboard search in the existing library with one match and then zero matches.

The final English run passed with zero runtime warnings after the audio player and its session moved to a background actor. Xcode 27.1 built the Release visionOS device target without signing and the Debug visionOS and iOS simulator targets. The asset catalogs include the two landscapes and stereo loop in the visionOS build. The visionOS 26.4 simulator stalled during launch, so the interactive checks above cover visionOS 27.

A RealityKit render-system check measured 9.39 cm of koi travel in two seconds, with tail motion and changing water vertices. With scene motion disabled, the koi position and water update time stayed fixed. A tap produced a ripple that cleared. Additional views covered a seated eye height, a sideways lean, the rear shore and the water below the tray. The app does not move the camera.

The 22 Stillwater strings have matching keys and nonempty values in all 14 app locales. The window's paper text and gold accent measure 16.36:1 and 12.37:1 against the solid teal surface. A large-text layout check used the visionOS 26.4 accessibility font metrics and a 500-character intention. Physical headset comfort, gaze targeting and speaker balance still need a wearer.

The changes are based on `ae15588`. The SHA-256 of the 32 sorted feature paths and contents (each followed by a zero byte) is `3b02451616be5c46d229032e85af18df8b6d4a23570481f8da59871632245b9c`. The paths comprise the app entry point, project file, Stillwater Swift sources, Stillwater image and audio assets, and all Stillwater localization tables.
