# Changelog

## 0.1.1 - 2026-12-14

- Default API timeout raised from 5 to 15 seconds and the `cleantalk_request_timeout` setting is now visible. Checking a post that contains links takes the CleanTalk API 2-11 seconds, so with 5 seconds spam posts were allowed (fail-open).
- Added the admin settings category name (fixes "Translation missing: admin_js.admin.site_settings.categories.discourse_cleantalk").

## 0.1.0 - 2026-12-04

- First release.
- Checks new topics and replies with the CleanTalk `check_message` method; spam is held in the review queue or rejected.
- Checks new registrations with `check_newuser`; spam registrations go to the review queue and can be silenced.
- Skips staff and members of configurable groups (trust level 1 and above by default).
- Fails open: on API errors or timeouts the content is allowed and a warning is logged.
