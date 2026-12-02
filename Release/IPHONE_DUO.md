# Attunetion on iPhone Duo

Attunetion opens to the intention that matters now. On a wider display, the current intention and its guide stay together, with recent and upcoming intentions alongside them. Writing and editing keep one readable column. Search, selection, navigation, and drafts belong to the screen above the layout so they survive a display change.

## Display and pose matrix

| Context | Layout to verify | Interaction to verify |
| --- | --- | --- |
| Closed outer display, portrait | One column beside native vertical controls and the camera | Open an intention, start a draft, find Cancel and Save |
| Closed outer display, landscape, both rotations | One scrolling column with a readable measure | Type with the keyboard open and reach all actions |
| Open inner display, landscape, both rotations | Current intention and history side by side where both fit | Open, close, and reopen with a detail or draft active |
| Open inner display, portrait, both rotations where available | Reflow based on available width and accessibility text | Preserve the search query, history, scroll position, and drafts |
| Partially open like a book | Keep the current intention and history clear of the vertical fold | Select a history item and open each form |
| Partially open in tabletop or tent poses | Use native scrolling and presentation around the horizontal fold | Scroll, type, save, and return to the same selected period |
| Inner display with Split View or pinned system video | Preserve the compact workflow as the safe width shrinks | Reach toolbar actions and complete entry with an adjacent surface |
| Large Dynamic Type, dark appearance, or higher contrast | Keep long translations readable and avoid label clipping | Complete the guide using the same controls at the largest text size |

Use Xcode 27.1 and Device Hub for open, partially open, closed, and rotated states. Test both displays and transitions in the same app process. Use native navigation and sheets to place controls relative to the camera and vertical bars. Limit fold geometry to the custom home layout. The app has no camera workflow that needs a second-screen preview.

Store captures for the outer display use 1398 × 2034 px and captures for the inner display use 2007 × 2853 px, or the reverse dimensions in landscape. Verify the canvas and depicted display in App Store Connect before upload.

## December 2 simulator verification

Device Hub showed the app on the closed outer display, fully open inner display, partial fold, and rotated partial fold. The editor remained presented through the observed fold changes. The iPhone Duo UI tests covered search, the guide, save and relaunch, and keeping typed draft text through both landscape rotations and back to portrait. An independent follow-up review checked the Duo layout after the fixes. The compact and wide layouts use the same navigation and editor state.

Hardware testing remains open for typing through a physical fold and using VoiceOver. The partial-fold checks covered the simulator poses above. Split View with a pinned system surface and the largest accessibility text size were not individually exercised in this run.

[Apple design guidance](https://developer.apple.com/design/human-interface-guidelines/designing-for-iphone-duo) · [Apple SwiftUI implementation guidance](https://developer.apple.com/documentation/technologyoverviews/preparing-your-app-for-iphone-duo) · [Device Hub pose controls](https://developer.apple.com/documentation/xcode/interacting-with-your-app-in-device-hub) · [App Store screenshot specifications](https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications)
