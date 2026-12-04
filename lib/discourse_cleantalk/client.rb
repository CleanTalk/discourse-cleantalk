# frozen_string_literal: true

require "net/http"
require "json"

module DiscourseCleantalk
  class Client
    ENDPOINT = "https://moderate.cleantalk.org/api2.0"

    Result =
      Struct.new(:allow, :comment, :codes, :errno, :errstr, :request_id, keyword_init: true) do
        def error?
          errno.to_i != 0
        end

        def spam?
          !error? && allow.to_i == 0
        end
      end

    def self.check_message(params)
      new.call("check_message", params)
    end

    def self.check_newuser(params)
      new.call("check_newuser", params)
    end

    def call(method_name, params)
      body = {
        method_name: method_name,
        auth_key: SiteSetting.cleantalk_auth_key,
        agent: "discourse-#{DiscourseCleantalk::VERSION}",
        js_on: 1,
      }.merge(params.compact)

      uri = URI(ENDPOINT)
      http = Net::HTTP.new(uri.host, uri.port)
      http.use_ssl = true
      http.open_timeout = SiteSetting.cleantalk_request_timeout
      http.read_timeout = SiteSetting.cleantalk_request_timeout

      request = Net::HTTP::Post.new(uri.path, "Content-Type" => "application/json")
      request.body = body.to_json

      response = http.request(request)
      json = JSON.parse(response.body)

      if json["codes"].to_s.include?("KEY_NOT_FOUND")
        Rails.logger.warn(
          "[#{DiscourseCleantalk::PLUGIN_NAME}] access key rejected: #{json["comment"]}",
        )
      end

      Result.new(
        allow: json["allow"],
        comment: json["comment"],
        codes: json["codes"],
        errno: json["errno"],
        errstr: json["errstr"],
        request_id: json["id"],
      )
    rescue StandardError => e
      Rails.logger.warn(
        "[#{DiscourseCleantalk::PLUGIN_NAME}] #{method_name} failed: #{e.class}: #{e.message}",
      )
      Result.new(allow: 1, errno: -1, errstr: e.message)
    end
  end
end
