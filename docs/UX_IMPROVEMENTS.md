# Mawadda UX update notes

The current release work adds:
- An incoming-likes inbox and a live in-app badge.
- A stable message stream keyed by message ID, with ID-based de-duplication to avoid duplicate rendering.
- Two original locally bundled MP3 cues for outgoing and incoming messages, with a persistent mute switch.
- Automatic scroll-to-latest only while the reader is already near the bottom; older-message reading is preserved.
- Per-chat and navigation unread-message counters, plus pending-like counts that exclude existing matches.
- A foreground in-app snackbar when a new like arrives, with a shortcut to the likes inbox.
- A clear blocked-chat state and user-facing unblock controls.
- A blocked-accounts management page.
- A lightweight emoji picker in the composer.
- A generated Mawadda launcher icon for Android builds.

## Release acceptance still required on two or more real accounts

1. Account A likes B: B sees A in the incoming-likes inbox, a foreground in-app notice appears, and the badge updates while connected.
2. B likes A back: exactly one chat is created and appears for both accounts.
3. Send several messages in both directions: each message appears once for each participant, the correct local sound plays once, and history remains after reopening the chat.
4. Scroll upward in a long conversation; a new message must not force-scroll the reader. The 'رسائل جديدة' control returns to the latest message.
5. A blocks B: both sides see a clear unavailable-chat state; neither can send.
6. A unblocks B: the conversation becomes available again.
7. Verify the launcher icon and sound mute setting on the device after installing the new APK.

## Notification scope

The likes inbox and badge are in-app Realtime updates. System push notifications while the app is backgrounded or terminated require Firebase Cloud Messaging credentials and a trusted server-side sender. Do not describe push notifications as enabled until that integration has been configured and tested.
