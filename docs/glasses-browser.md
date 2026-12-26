# Browser and terminal on glasses

This fork adds a split workspace to Pockterm's iPhone external display. It is an early prototype. Open a terminal session with an authorized SSH host and connect a display. The active terminal occupies the left half of the primary display. The browser on the right is shared across terminal tabs. When no session is active, the external display shows the idle view.

## Controls

- Choose **Web** on the phone or press **⌘L** from the terminal. Enter a website address and press Return or **Go**. A bare hostname uses HTTPS. The Web pane also has Back, Forward and Reload.
- In **Trackpad** mode, move the pointer over a pane to scroll it. On the browser side, tap a link to follow it. The hardware keyboard controls the terminal while the Web controls are closed.
- Choose **Web → Use on phone** for a form, embedded frame, or complex site. This transfers the same page to the phone for native WebKit input. Tap **Trackpad** to return the page and keyboard focus to the glasses workspace.
- Under **Web**, adjust the slider to give the terminal 30–70% of the screen or turn **Split screen** off for a full-width terminal. In Bluetooth Mouse Mode, use **Use Trackpad** to reach the phone controls.

## Limits and checks

The external browser supports simple clicks and page scrolling. It uses an isolated WebKit script for hit testing. Complex gestures, some links that open new windows, and nested scroll regions may require the phone. Browser data lives in a nonpersistent WebKit data store for the running app. Hiding the browser or switching SSH sessions does not sign you out. Websites load over the phone's network, independently of SSH.

For a hardware check, open example.com, follow a link, and navigate back. Check scrolling on a long page with the pointer on each side. Type a harmless test string into the address bar and verify it never reaches the shell. Check the divider and the full-width keyboard at several split sizes, then disconnect and reconnect the display.
