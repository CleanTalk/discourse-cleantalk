# frozen_string_literal: true

RSpec.describe DiscourseCleantalk::Client do
  before do
    SiteSetting.cleantalk_enabled = true
    SiteSetting.cleantalk_auth_key = "test_key"
  end

  it "sends a JSON request and parses the verdict" do
    stub =
      stub_request(:post, DiscourseCleantalk::Client::ENDPOINT).to_return(
        status: 200,
        body: {
          allow: 0,
          comment: "*** Forbidden. ***",
          codes: "DENIED BL",
          errno: 0,
          id: "abc",
        }.to_json,
      )

    result =
      described_class.check_message(
        sender_email: "stop_email@example.com",
        sender_nickname: "spammer",
        sender_ip: "127.0.0.1",
        message: "buy now",
      )

    expect(result.spam?).to eq(true)
    expect(result.error?).to eq(false)
    expect(result.comment).to eq("*** Forbidden. ***")
    expect(result.request_id).to eq("abc")

    expect(stub).to have_been_requested.once
    expect(
      stub.with do |req|
        body = JSON.parse(req.body)
        body["method_name"] == "check_message" && body["auth_key"] == "test_key" &&
          body["sender_email"] == "stop_email@example.com" && body["js_on"] == 1 &&
          body["agent"] == "discourse-#{DiscourseCleantalk::VERSION}"
      end,
    ).to have_been_requested
  end

  it "treats allow=1 as not spam" do
    stub_request(:post, DiscourseCleantalk::Client::ENDPOINT).to_return(
      status: 200,
      body: { allow: 1, comment: "", codes: "ALLOWED", errno: 0 }.to_json,
    )

    result =
      described_class.check_newuser(sender_email: "good@example.com", sender_nickname: "good")

    expect(result.spam?).to eq(false)
  end

  it "fails open on API errors" do
    stub_request(:post, DiscourseCleantalk::Client::ENDPOINT).to_return(
      status: 200,
      body: { allow: 0, errno: 6, errstr: "Access key is invalid" }.to_json,
    )

    result = described_class.check_message(message: "hello")

    expect(result.error?).to eq(true)
    expect(result.spam?).to eq(false)
  end

  it "fails open on timeouts" do
    stub_request(:post, DiscourseCleantalk::Client::ENDPOINT).to_timeout

    result = described_class.check_message(message: "hello")

    expect(result.error?).to eq(true)
    expect(result.spam?).to eq(false)
  end
end
