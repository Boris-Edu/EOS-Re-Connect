![EOS Re-Connect — USB camera recovery from the menu bar, with an angry-eyed camera](docs/media/banner.jpg)

# EOS Re-Connect

A macOS menu bar app for the moment your EOS camera is plugged in over USB and EOS Utility 3 still can’t see it.

I developed EOS Re-Connect independently. I have no affiliation with Canon and claim no rights to Canon’s EOS brand.

[Download for Mac](https://github.com/Boris-Edu/EOS-Re-Connect/releases/latest/download/EOS-Re-Connect-macOS.zip) · [Project website](https://eos-re-connect.dessimond.com/) · [Release notes](https://github.com/Boris-Edu/EOS-Re-Connect/releases)

## Years of USB connection errors on OS X and macOS

I first ran into this on OS X, and it still happens to me on macOS. My camera is plugged in, but EOS Utility says it can’t establish a USB connection. In this screenshot, it lists Preview as an app to close.

[![EOS Utility 3 alert: Communication with the camera via USB cannot be established. Preview is listed below the message.](docs/media/eos-utility-usb-error.png)](docs/media/eos-utility-usb-error.png)

I reported the problem to Canon support. In my experience, they wouldn’t address it. I built EOS Re-Connect to close the apps using the camera, release the USB connection, and guide me through turning the camera off and on before reopening EOS Utility.

## Screenshots

| Ready to reconnect | Camera power-cycle prompt |
| --- | --- |
| [![The menu bar panel with four queued steps and the Reconnect button](docs/media/menu-bar-panel.png)](docs/media/menu-bar-panel.png) | [![The recovery panel showing two completed steps and a prompt to turn the camera off](docs/media/camera-power-cycle.png)](docs/media/camera-power-cycle.png) |

The second screenshot shows the app interface with a simulated camera connection.

## Use it

1. Download and unzip the app, move **EOS Re-Connect.app** to Applications, and open it. It adds a camera icon to the menu bar.
2. Save work in photo apps. Click the camera and choose **Reconnect**. Recovery closes the EOS Utility launcher, EOS Utility 3, and other apps that can claim the camera, including Photos, Preview, Lightroom, and Capture One. It can force-quit apps that stay open.
3. Follow the off/on prompts with the USB data cable connected. Open the menu bar panel at any point to check progress. EOS Re-Connect launches EOS Utility 3 after it detects the camera again.

If macOS reclaims the connection, enable **Hold connection** before starting another run. This keeps resetting the camera services until EOS Utility quits. Quitting EOS Re-Connect also stops the hold.

## Compatibility and build

Requires macOS 13 or later. The download contains Apple silicon and Intel binaries, is ad-hoc signed, and has no Apple notarization. Install Canon’s EOS Utility 3 separately.

To build locally, run `./build.sh` on a Mac with Xcode or Apple’s Command Line Tools. The script builds and verifies **EOS Re-Connect.app** in the project directory.

Built with Codex.
