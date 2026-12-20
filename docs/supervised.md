# Supervised MCP sessions

Set `MIRROIR_SUPERVISED_APP` to one exact app name in the trusted local stdio client environment. Restart to change it. Keep the mirrored phone visible. Approve only when you can verify the screen and arguments. The dialog shows typed data. Denial, timeout and prompt errors refuse access.

Supervised calls always use this Mac's Apple iPhone Mirroring window and local OCR. Target configuration, alternate Mirroring bundles and vision providers do not apply to this session. Approved screen results still go to the MCP client.

Only screenshots, screen descriptions without scrolling, taps, swipes, typing and the named launch can be requested, subject to normal permissions. Open the app manually for the strongest restriction. A tap can switch apps or send information. Mirroring supplies no trusted foreground iOS bundle identifier. The owner verifies the app before every call and the screen can change afterwards. This is supervised use, not an OS isolation boundary. Do not enable remote services or give the client shell access to restart the server without this setting.
