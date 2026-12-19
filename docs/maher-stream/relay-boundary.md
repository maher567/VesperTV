# Shared relay boundary

The compile-time MAHER_PAIR_RELAY string now passes validation and origin normalization before being shared by pairing, log submission, transfer, sync and assistance defaults. An absent/invalid/upstream root resolves to empty. Transfer, assistance and sync requests reject disabled/relative roots before HTTP. Explicit user-provided sync servers and test endpoints retain compatibility. The assistance UI no longer directs the user to the original relay's help page.

This is a defense at the initial URL boundary, not a complete security review: redirect restrictions, saved custom sync endpoints, protocol headers, relay web pages, Android App Links, deployment and end-to-end testing remain release gates. No server deployed, no credentials added. The existing protocol headers/crypto are intentionally preserved until the independent backend is verified.
