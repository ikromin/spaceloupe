<p align="center"><img src="Resources/AppIcon.iconset/icon_128x128@2x.png" width="128" alt=""></p>

# Spaceloupe

A free Mac app that shows what is filling your disk, then opens the right folder in Finder so you can deal with it.

### [Download the latest version](../../releases/latest)

macOS 13 or later · Apple silicon and Intel

<a href="https://paypal.me/ikromin"><img src="Docs/coffee.svg" height="30" align="center" alt="Found some space? Shout me a coffee"></a> <sub>via PayPal</sub>
<br><br>

![Folders drawn as blocks sized by the space they use, next to a list sorted by size](Docs/home.png)

- **See the big folders at once.** Blocks are sized by the space they use. Double-click a folder to look inside.
- **Open anything in Finder.** One button opens the folder that holds an item, with the item selected.
- **Find the largest files** anywhere on the disk, or search by name.
- **Know what is missing.** A bar shows how much of your used space the scan accounts for.
- **Nothing leaves your Mac.** The app makes no network connections. It only reads names and sizes, and it never deletes anything.

![The first screen, where you choose a disk to scan](Docs/welcome.png)

| Largest files | Dark mode |
|---|---|
| ![The largest files on the disk](Docs/largest.png) | ![The same window in dark mode](Docs/home-dark.png) |

## Install

1. Open the downloaded `.dmg` and drag **Spaceloupe** to **Applications**.
2. Open Spaceloupe. macOS says it could not check the app. Choose **Done**, not Move to Trash.
3. Open **System Settings > Privacy & Security**, scroll down to **Security**, and click **Open Anyway** next to Spaceloupe.
   The button appears only after you have tried to open the app, and goes away after a while. If it is gone, repeat step 2.
4. Confirm when macOS asks again. It may want your password.

You may have to repeat steps 2 to 4 for each new version you download.

**Why the warning?** Apple checks apps only for developers who pay for its yearly membership, and this is a free project without one.
Open an app like this only if you trust where it came from. You can read all the code here, or [build it yourself](#build-it-yourself).
Apple explains the steps in [Safely open apps on your Mac](https://support.apple.com/102445).

### Allow Full Disk Access

macOS hides some folders, such as Mail and Messages, from every app. To measure those too:

1. In Spaceloupe, click **Open System Settings**, or go to **System Settings > Privacy & Security > Full Disk Access**.
2. Turn on **Spaceloupe**. If it is not in the list, click **+** and choose it from Applications.
3. Let macOS reopen the app, then scan.

Without it the app still works, but those sizes are missing and macOS may ask about folders one at a time.

## How sizes are measured

- Sizes are the space files really take on disk, so sparse files and cloud files that are not downloaded count for what they use.
- A file with several hard links counts once. Copies that share space on APFS (clones) count in full each time.
- Files under 1 MB are grouped as "smaller files" in their folder. Apps, photo libraries and similar packages count as one item.
- "Not accounted for" is folders macOS blocked, snapshots and system data. Clones can push the scanned total past the used space, so the figure stops at 100%.
- Other volumes on the same disk have their own section in the bar. Scan them from the sidebar.

## Build it yourself

You need Xcode or its Command Line Tools.

    Scripts/build-app.sh            # makes "dist/Spaceloupe.app"
    Scripts/build-app.sh --dmg      # also makes a disk image
    swift test                      # runs the tests

With only the Command Line Tools, `swift test` may not find its test plugin. Then use:

    swift test -Xswiftc -plugin-path -Xswiftc /Library/Developer/CommandLineTools/usr/lib/swift/host/plugins/testing

macOS ties Full Disk Access to who signed an app. `Scripts/make-signing-certificate.sh` makes a free certificate of your own, so the
permission should carry over between your builds. Without one, remove the app from the Full Disk Access list and add it again after each build.

The code is in two parts: `Sources/SpaceloupeCore` scans and measures, and `Sources/Spaceloupe` is the interface. `Art/render.mjs` draws the
logo and header, and `Scripts/make-screenshots.sh` makes the pictures above from made-up data.

## Support Spaceloupe

Spaceloupe is free, whether or not you donate. If it helped you and you'd like to say thanks, you can leave a donation. It doesn't unlock anything.

<a href="https://paypal.me/ikromin"><img src="Docs/coffee.svg" align="center" alt="Found some space? Shout me a coffee"></a> <sub>via PayPal</sub>

## License

Anyone can run Spaceloupe for free, including at work.

You can read, change and share the code for noncommercial purposes, under the [PolyForm Noncommercial License 1.0.0](LICENSE). You can't sell
Spaceloupe, or sell an app based on its code. The [notice](NOTICE) has the exact wording for running the app at work.
