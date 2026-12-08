# discourse-cleantalk

Discourse plugin for [CleanTalk Anti-Spam](https://cleantalk.org/antispam). It checks new registrations and new posts against the CleanTalk cloud (email, IP, domain and content reputation collected from 1,000,000+ sites) and keeps spam out of your forum without CAPTCHA or puzzles for real users.

- **Registrations**: a spam sign-up goes to the review queue (`check_newuser`); optionally the user is silenced until staff decides.
- **Posts**: a spam topic or reply is held in the review queue or rejected with an error message (`check_message`).
- **Fail-open**: if the CleanTalk API is unreachable, the content is allowed and a warning is logged. Your forum never goes down because of the filter.
- Staff and members of trusted groups (trust level 1 and above by default) are never checked.

Plugin topic on Discourse Meta: [CleanTalk Anti-Spam: stop spam registrations and posts without CAPTCHA](https://meta.discourse.org/t/cleantalk-anti-spam-stop-spam-registrations-and-posts-without-captcha/419386). Install guide: [cleantalk.org/help/install-discourse](https://cleantalk.org/help/install-discourse).

## Requirements

- Discourse 2.7 or newer (tested against the current `main` branch in CI).
- A CleanTalk access key. Register at <https://cleantalk.org/register?platform=discourse>, add your forum domain and copy the key from <https://cleantalk.org/my>. The service has a free trial; afterwards it is a paid subscription.

## Installation

Follow the standard [Install a plugin](https://meta.discourse.org/t/install-plugins-in-discourse/19157) guide. Add the repository to `containers/app.yml`:

```yaml
hooks:
  after_code:
    - exec:
        cd: $home/plugins
        cmd:
          - git clone https://github.com/discourse/docker_manager.git
          - git clone https://github.com/CleanTalk/discourse-cleantalk.git
```

Rebuild the container:

```bash
cd /var/discourse
./launcher rebuild app
```

## Configuration

Admin > Settings > Plugins > discourse-cleantalk:

| Setting | Default | Meaning |
| --- | --- | --- |
| `cleantalk_enabled` | off | Master switch. |
| `cleantalk_auth_key` | empty | Your CleanTalk access key. Required. |
| `cleantalk_check_posts` | on | Check new topics and replies. |
| `cleantalk_check_registrations` | on | Check new user registrations. |
| `cleantalk_spam_post_action` | `queue_for_review` | `queue_for_review` holds the post in Review; `reject` returns an error to the poster. |
| `cleantalk_spam_user_action` | `queue_for_review` | `queue_for_review` adds the user to Review; `silence` also silences the user. |
| `cleantalk_skip_groups` | trust_level_1 | Members of these groups are never checked. |

Reviewables created by the plugin carry the reason "CleanTalk Anti-Spam marked this ... as spam", so moderators see why an item landed in the queue.

## What is sent to CleanTalk

For each check the plugin sends the sender's email, username, IP address, user agent, referrer and, for posts, the title and text. Nothing is stored by the plugin itself; requests and verdicts are visible in your CleanTalk dashboard. See the [CleanTalk privacy policy](https://cleantalk.org/publicoffer#privacy).

## Testing the filter

1. Enable the plugin and paste the access key.
2. Register a test user with the email `stop_email@example.com` or post a message from such a user. CleanTalk always marks this address as spam.
3. The registration or the post appears in Admin > Review with the CleanTalk reason.

## Development

```bash
# from a Discourse checkout with the plugin symlinked into plugins/
LOAD_PLUGINS=1 bin/rspec plugins/discourse-cleantalk/spec
```

CI runs the standard Discourse plugin workflow: rubocop, syntax_tree and the RSpec suite against Discourse `main`.

## Links

- CleanTalk Anti-Spam: <https://cleantalk.org/antispam>
- API reference: [check_message](https://cleantalk.org/help/api-check-message), [check_newuser](https://cleantalk.org/help/api-check-newuser)
- Support: <https://cleantalk.org/my/support>

## License

MIT
