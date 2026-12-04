# frozen_string_literal: true

RSpec.describe DiscourseCleantalk::UserChecker do
  before do
    SiteSetting.cleantalk_enabled = true
    SiteSetting.cleantalk_auth_key = "test_key"
    SiteSetting.cleantalk_check_posts = false
  end

  def stub_verdict(allow:, comment: "")
    stub_request(:post, DiscourseCleantalk::Client::ENDPOINT).to_return(
      status: 200,
      body: {
        allow: allow,
        comment: comment,
        codes: allow == 1 ? "ALLOWED" : "FORBIDDEN BL",
        errno: 0,
      }.to_json,
    )
  end

  it "checks a new registration and leaves good users alone" do
    stub = stub_verdict(allow: 1)

    user = Fabricate(:user, email: "good@example.com", registration_ip_address: "203.0.113.9")

    expect(
      stub.with do |req|
        body = JSON.parse(req.body)
        body["method_name"] == "check_newuser" && body["sender_email"] == "good@example.com" &&
          body["sender_nickname"] == user.username && body["sender_ip"] == "203.0.113.9"
      end,
    ).to have_been_requested.once
    expect(ReviewableUser.where(target: user).count).to eq(0)
    expect(user.reload.silenced?).to eq(false)
  end

  it "adds a spam registration to the review queue" do
    stub_verdict(allow: 0, comment: "*** Forbidden. Sender blacklisted. ***")

    user = Fabricate(:user, email: "stop_email@example.com")

    reviewable = ReviewableUser.find_by(target: user)
    expect(reviewable).to be_present
    expect(reviewable.reviewable_scores.pluck(:reason)).to eq(["cleantalk_spam_user"])
    expect(reviewable.payload["cleantalk_comment"]).to eq("*** Forbidden. Sender blacklisted. ***")
    expect(user.reload.silenced?).to eq(false)
  end

  it "also silences the user when configured" do
    SiteSetting.cleantalk_spam_user_action = "silence"
    stub_verdict(allow: 0, comment: "*** Forbidden. Sender blacklisted. ***")

    user = Fabricate(:user, email: "stop_email@example.com")

    expect(ReviewableUser.where(target: user).count).to eq(1)
    expect(user.reload.silenced?).to eq(true)
  end

  it "does not check staff" do
    stub = stub_verdict(allow: 0)

    Fabricate(:admin)

    expect(stub).not_to have_been_requested
  end

  it "does nothing when registration checks are off" do
    SiteSetting.cleantalk_check_registrations = false
    stub = stub_verdict(allow: 0)

    user = Fabricate(:user)

    expect(stub).not_to have_been_requested
    expect(ReviewableUser.where(target: user).count).to eq(0)
  end

  it "lets the user in when the API fails" do
    stub_request(:post, DiscourseCleantalk::Client::ENDPOINT).to_timeout

    user = Fabricate(:user)

    expect(ReviewableUser.where(target: user).count).to eq(0)
    expect(user.reload.silenced?).to eq(false)
  end
end
