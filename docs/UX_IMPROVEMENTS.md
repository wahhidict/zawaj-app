# Mawadda UX update notes

The current release work adds:
- An incoming-likes inbox and a live in-app badge.
- A stable message stream keyed by message ID to avoid duplicate rendering during widget rebuilds.
- A clear blocked-chat state and user-facing unblock controls.
- A blocked-accounts management page.
- A lightweight emoji picker in the composer.
- A generated Mawadda launcher icon for Android builds.

## Release acceptance still required on two or more real accounts

1. Account A likes B: B sees A in the incoming-likes inbox and the badge updates while the app is connected.
2. B likes A back: exactly one chat is created and appears for both accounts.
3. Send several messages in both directions: each message appears once for each participant and remains after reopening the chat.
4. A blocks B: both sides see a clear unavailable-chat state; neither can send.
5. A unblocks B: the conversation becomes available again.
6. Verify the launcher icon on the device home screen after installing the new APK.

## Notification scope

The likes inbox and badge are in-app Realtime updates. System push notifications while the app is backgrounded or terminated require Firebase Cloud Messaging credentials and a trusted server-side sender. Do not describe push notifications as enabled until that integration has been configured and tested.
