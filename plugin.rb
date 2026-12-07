# frozen_string_literal: true

# name: discourse-cleantalk
# about: Stops spam registrations and posts with CleanTalk Anti-Spam. No CAPTCHA for real users.
# meta_topic_id: 419386
# version: 0.1.0
# authors: CleanTalk
# url: https://github.com/CleanTalk/discourse-cleantalk
# required_version: 2.7.0

enabled_site_setting :cleantalk_enabled

module ::DiscourseCleantalk
  PLUGIN_NAME = "discourse-cleantalk"
  VERSION = "0.1.0"
end

require_relative "lib/discourse_cleantalk/client"
require_relative "lib/discourse_cleantalk/post_checker"
require_relative "lib/discourse_cleantalk/user_checker"

after_initialize do
  NewPostManager.add_handler(10) { |manager| DiscourseCleantalk::PostChecker.handle(manager) }

  on(:user_created) { |user| DiscourseCleantalk::UserChecker.handle(user) }
end
