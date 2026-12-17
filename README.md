<p align="center"><img src="Assets/GlassDesk.png" width="120" alt="GlassDesk icon with two mirrored pointers"></p>

# GlassDesk

**Read a whole Mac desktop through teleprompter glass. Move the mouse right and the pointer goes right. Click the button you see.**

GlassDesk turns a Sidecar iPad or a second monitor into a teleprompter display. Drag a document, a browser or a video call onto it. The picture and pointer flip together, so you can look toward the camera and keep using your Mac.

[Download GlassDesk 1.0 for Apple silicon](https://github.com/justfinethanku/lej-glassdesk/releases/download/v1.0.0/GlassDesk-1.0-AppleSilicon.zip) · [Releases and checksums](https://github.com/justfinethanku/lej-glassdesk/releases) · [Build from source](#build-from-source)

A free, open-source Mac utility from [Limited Edition Jonathan](https://limitededitionjonathan.com/).

## Picture guides

Select either image to read it at full size.

<a href="docs/GlassDesk-how-it-works.png"><img src="docs/GlassDesk-how-it-works.png" width="48%" alt="How the glass and the Mac pointer line up"></a> <a href="docs/GlassDesk-install.png"><img src="docs/GlassDesk-install.png" width="48%" alt="Five-step illustrated installation guide"></a>

## What you need

- An Apple silicon Mac running macOS 15 or later. The tested setup used macOS 26.6.2 and a landscape Sidecar iPad. Other arrangements can behave differently.
- A teleprompter with reflective glass and a separate display. For an iPad, check [Apple’s Sidecar requirements](https://support.apple.com/en-us/102597). A compatible USB cable can charge the iPad and may reduce lag. USB requires the iPad to trust the Mac.
- Permission for GlassDesk to capture the screen. macOS grants broad access. GlassDesk captures the temporary workspace with its pointer, without audio. It saves no recordings and sends no frames over the network itself. Apple handles Sidecar transport.

## Install the app

**This release is ad hoc signed. It has no Apple Developer ID signature and Apple has not notarized it.** You do not need a paid developer account. macOS may block the first launch. If you prefer to inspect and build the code, use the [source instructions](#build-from-source).

1. Download the Apple silicon ZIP from [the release page](https://github.com/justfinethanku/lej-glassdesk/releases/tag/v1.0.0). To check the download, run this in Terminal if the ZIP is still in Downloads.

   ```sh
   shasum -a 256 ~/Downloads/GlassDesk-1.0-AppleSilicon.zip
   ```

   Compare the first field with [SHA256SUMS](https://github.com/justfinethanku/lej-glassdesk/releases/download/v1.0.0/SHA256SUMS). Stop if they differ. A match checks that the files agree. It cannot establish who signed the app.

2. Unzip the file, move **GlassDesk.app** to **Applications**, and open it from there.
3. If macOS says it cannot verify the developer, dismiss the alert. Only if you trust the source, go to **System Settings → Privacy & Security**, find the GlassDesk warning, click **Open Anyway** and confirm. See [Apple’s instructions](https://support.apple.com/en-us/102445). If the Mac reports malware or damage, stop. Keep Gatekeeper enabled.
4. To keep it handy, Control-click the running app in the Dock and select **Options → Keep in Dock**.

## Get the first picture

1. In **System Settings → Displays**, connect the iPad with Sidecar and select **Use as Extended Display**. Keep the Mac as the main display. Put the iPad next to the edge you want the pointer to cross. Move existing windows off the iPad.
2. Open GlassDesk. Choose the Sidecar display, select **Left ↔ Right** and click **Start Mirroring**. Leave any webpage or script flip turned off.
3. On the first run, click **Ask macOS**. Enable GlassDesk in **Privacy & Security → Screen & System Audio Recording**. If prompted, choose **Quit & Reopen**. Start mirroring again.
4. When the panel says **Live**, move across the usual iPad edge. Click **Check Clicks**. Look through the glass. You should see **ABC → 123** upright, with 1 at top left. Click each corner and check that the right button gets a tick. If the reflection is upside down, switch to **Top ↕ Bottom**.
5. Drag a Mac window onto the workspace. Close the control panel to keep streaming. The overlapping rectangles in the menu bar let you reopen the controls, test clicks or stop.

Move your work back before you click **Stop Mirroring** or quit with **Command-Q**. Stop before disconnecting Sidecar. The temporary display goes away and macOS may move its windows.

## How it works

GlassDesk creates a temporary Mac display where the iPad used to be. Your apps and real pointer live there. [ScreenCaptureKit](https://developer.apple.com/documentation/screencapturekit) captures that display. GlassDesk sends the flipped image to a full-screen window on the iPad. The glass reverses it again. Mouse events stay on the original Mac coordinates. GlassDesk does not intercept clicks or need Accessibility access.

The physical output is parked diagonally beyond the desktop while streaming. If you see an extra display in Settings, leave it there. Use the original Sidecar edge to reach your apps.

## Limits and troubleshooting

- **The bare iPad looks backwards.** That is expected. Check the reflection. Native iPad apps, Sidecar controls, touch and Pencil input are outside this path.
- **The iPad is missing.** Check that Sidecar extends the Mac desktop. Disable ordinary display duplication. If you rearrange screens, restart mirroring.
- **The picture lags or goes blank.** Try a wired connection or a lower resolution. Protected video and some system overlays may not appear.
- **Screen Recording is on but access fails.** Quit and reopen the installed copy. A local rebuild can change the app’s identity. If necessary remove only GlassDesk from the Screen Recording list, reopen it, and approve the new copy. See [Apple’s permission guide](https://support.apple.com/guide/mac-help/mchld6aa7d23/mac).
- **A macOS update broke the workspace.** GlassDesk uses the undocumented `CGVirtualDisplay` interface. Compatibility may change. Quit the app to release the temporary layout and [report the issue](https://github.com/justfinethanku/lej-glassdesk/issues).

## Build from source

Use a recent Xcode with the macOS 15 SDK or newer and the Xcode command-line tools. The build uses Apple frameworks and local tools only.

```sh
git clone https://github.com/justfinethanku/lej-glassdesk.git
cd lej-glassdesk
./build.sh
open .build/GlassDesk.app
```

The script compiles Swift and Objective-C, packages the icon, signs the app locally and runs the self-test. It does not install the app. Keep one copy in Applications for daily use. Building from source may prompt for Screen Recording again.

## Project

[Contribute and test](CONTRIBUTING.md) · [MIT license](LICENSE) · [Report a bug](https://github.com/justfinethanku/lej-glassdesk/issues)

Thanks to the [BetterDisplay teleprompter guide](https://betterdisplay.pro/guide/tutorials/diy-teleprompter-flipped-screen/), [ScreenFlip](https://github.com/vbario/screenflip) and [Chromium’s display tests](https://chromium.googlesource.com/chromium/src/+/HEAD/ui/display/mac/test/virtual_display_util_mac.mm) for useful background on virtual displays.

[![Limited Edition Jonathan](docs/lej-wordmark.png)](https://limitededitionjonathan.com/)
