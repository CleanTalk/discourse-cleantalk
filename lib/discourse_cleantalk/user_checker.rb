# frozen_string_literal: true

module DiscourseCleantalk
  class UserChecker
    def self.handle(user)
      new(user).handle
    end

    def initialize(user)
      @user = user
    end

    def handle
      return if !enabled? || skip_user?

      result = Client.check_newuser(request_params)
      return if !result.spam?

      queue_for_review(result)
      silence(result) if SiteSetting.cleantalk_spam_user_action == "silence"
      result
    end

    private

    def enabled?
      SiteSetting.cleantalk_enabled && SiteSetting.cleantalk_check_registrations &&
        SiteSetting.cleantalk_auth_key.present?
    end

    def skip_user?
      @user.nil? || @user.id < 1 || @user.staff? || @user.email.blank?
    end

    def request_params
      {
        sender_email: @user.email,
        sender_nickname: @user.username,
        sender_ip: (@user.registration_ip_address || @user.ip_address)&.to_s,
      }
    end

    def queue_for_review(result)
      reviewable =
        ReviewableUser.needs_review!(
          target: @user,
          created_by: Discourse.system_user,
          reviewable_by_moderator: true,
          payload: ReviewableUser.payload_for(@user).merge("cleantalk_comment" => result.comment),
        )

      reviewable.add_score(
        Discourse.system_user,
        ReviewableScore.types[:needs_approval],
        reason: "cleantalk_spam_user",
        force_review: true,
      )
    end

    def silence(result)
      UserSilencer.silence(
        @user,
        Discourse.system_user,
        reason: I18n.t("cleantalk.user_silenced", reason: result.comment.to_s),
      )
    end
  end
end
