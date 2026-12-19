# SnapLauncher — Stage 1 (Terminal build, no Xcode.app needed)

This builds the same stage 1 app (menu bar icon, mic permission flow, live
level test) straight from the command line using the Swift compiler that
comes with Xcode's Command Line Tools, which your screenshot confirmed are
already installed. No Xcode.app window involved.

I have not run this myself. I have no real shell on your Mac from here
(only a sandboxed Linux helper, which is why I asked you to run things in
your own Terminal). So treat this as "should work, written carefully" but
genuinely untested on real hardware. Tell me the exact output if anything
errors.

## 1. Get the files onto your Mac

Download the attached zip from this chat, then in Terminal:

```
cd ~/Downloads
unzip SnapLauncher-cli.zip
cd SnapLauncher-cli
```

(Adjust the path if your browser saved it somewhere else.)

## 2. Build it

```
bash build.sh
```

This compiles the four Swift files directly, assembles a real `.app`
bundle (`SnapLauncher.app`) with the right `Info.plist` (microphone usage
description + hides the Dock icon), and ad-hoc code-signs it so macOS
treats it as a consistent app for permission purposes.

Paste me the full output if it errors. Two likely failure points, if so:

- A framework or API name mismatch (Swift/SDK version differences). Tell
  me the exact compiler error line.
- `codesign` failing. Rare for ad-hoc signing, but if it happens, tell me
  the message.

## 3. Run it

```
open SnapLauncher.app
```

You should see:

- No Dock icon, no window.
- A small ear icon in the menu bar (top right area).

## 4. Test it

1. Click the menu bar icon → "Grant Microphone Access…". macOS's standard
   system permission dialog should appear. Approve it.
2. Reopen the menu; the top line should now say "Microphone: Authorized".
3. Click "Start Microphone Test". Talk, clap, or snap near your Mac's
   built-in mic (or whatever mic is selected in System Settings → Sound).
   A small block character next to the menu bar icon should jump up and
   down with sound level.
4. Try it with your road/traffic noise in the background too, since
   separating that from snaps is the whole point later. Just observe for
   now, nothing is being classified yet.
5. Click "Stop Microphone Test".
6. Quit via the menu ("Quit SnapLauncher"), re-run `open SnapLauncher.app`,
   and confirm it shows "Authorized" immediately (no new permission
   prompt).

## Note on rebuilding

Each time you run `build.sh` again (for a later stage), it ad-hoc signs a
fresh binary. macOS *usually* keeps remembering your mic permission across
rebuilds when the bundle identifier (`com.shohan.snaplauncher`) stays the
same, but ad-hoc signing isn't as stable as a real developer-signed app,
so if macOS ever asks again or silently denies, that's a known rough edge
of this approach (not a bug in the detection logic), and the fix is just
re-granting it in System Settings → Privacy & Security → Microphone.

Tell me:
- Did `build.sh` succeed, and if not, the exact error?
- Did the permission prompt appear and work?
- Does the level bar visibly respond to sound?

Once that's solid, I'll move on to stage 2 (the training/enrollment
window).
