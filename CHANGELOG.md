# Changelog

## 0.1.0 - 2026-12-04

- First release.
- Checks new topics and replies with the CleanTalk `check_message` method; spam is held in the review queue or rejected.
- Checks new registrations with `check_newuser`; spam registrations go to the review queue and can be silenced.
- Skips staff and members of configurable groups (trust level 1 and above by default).
- Fails open: on API errors or timeouts the content is allowed and a warning is logged.
