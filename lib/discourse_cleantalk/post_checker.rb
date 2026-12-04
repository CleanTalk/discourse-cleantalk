# frozen_string_literal: true

module DiscourseCleantalk
  class PostChecker
    def self.handle(manager)
      new(manager).handle
    end

    def initialize(manager)
      @manager = manager
      @user = manager.user
      @args = manager.args
    end

    def handle
      return nil if !enabled? || skip_user?

      result = Client.check_message(request_params)
      return nil if !result.spam?

      if SiteSetting.cleantalk_spam_post_action == "reject"
        reject(result)
      else
        @manager.enqueue(:cleantalk_spam)
      end
    end

    private

    def enabled?
      SiteSetting.cleantalk_enabled && SiteSetting.cleantalk_check_posts &&
        SiteSetting.cleantalk_auth_key.present?
    end

    def skip_user?
      @user.nil? || @user.id < 1 || @user.staff? || @user.in_any_groups?(skip_group_ids)
    end

    def skip_group_ids
      SiteSetting.cleantalk_skip_groups.to_s.split("|").map(&:to_i)
    end

    def request_params
      {
        sender_email: @user.email,
        sender_nickname: @user.username,
        sender_ip: @args[:ip_address].presence,
        message: [@args[:title], @args[:raw]].select(&:present?).join("\n\n"),
        submit_time: submit_time,
        sender_info: {
          REFFERRER: @args[:referrer].to_s,
          USER_AGENT: @args[:user_agent].to_s,
        },
      }
    end

    def submit_time
      msecs = @args[:composer_open_duration_msecs].to_i
      msecs > 0 ? msecs / 1000 : nil
    end

    def reject(result)
      post_result = NewPostResult.new(:created_post, false)
      post_result.errors.add(:base, I18n.t("cleantalk.post_rejected", reason: result.comment.to_s))
      post_result
    end
  end
end
