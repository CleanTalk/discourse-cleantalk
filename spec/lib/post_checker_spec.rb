# frozen_string_literal: true

RSpec.describe DiscourseCleantalk::PostChecker do
  fab!(:user) { Fabricate(:user, refresh_auto_groups: true) }
  fab!(:admin) { Fabricate(:admin, refresh_auto_groups: true) }
  fab!(:topic) { Fabricate(:topic, user: user) }

  before do
    SiteSetting.cleantalk_enabled = true
    SiteSetting.cleantalk_auth_key = "test_key"
    SiteSetting.cleantalk_check_registrations = false
    SiteSetting.cleantalk_skip_groups = ""
  end

  def stub_verdict(allow:, comment: "")
    stub_request(:post, DiscourseCleantalk::Client::ENDPOINT).to_return(
      status: 200,
      body: {
        allow: allow,
        comment: comment,
        codes: allow == 1 ? "ALLOWED" : "DENIED BL",
        errno: 0,
      }.to_json,
    )
  end

  def manager_args
    {
      raw: "this is a new reply with enough text",
      topic_id: topic.id,
      ip_address: "203.0.113.5",
      user_agent: "Mozilla/5.0",
      referrer: "https://example.com/t/1",
      composer_open_duration_msecs: 12_000,
    }
  end

  it "creates the post when CleanTalk allows it" do
    stub = stub_verdict(allow: 1)

    result = NewPostManager.new(user, manager_args).perform

    expect(result.action).to eq(:create_post)
    expect(result.success?).to eq(true)
    expect(result.post).to be_present

    expect(
      stub.with do |req|
        body = JSON.parse(req.body)
        body["sender_email"] == user.email && body["sender_nickname"] == user.username &&
          body["sender_ip"] == "203.0.113.5" && body["submit_time"] == 12 &&
          body["message"] == "this is a new reply with enough text" &&
          body["sender_info"] ==
            { "REFFERRER" => "https://example.com/t/1", "USER_AGENT" => "Mozilla/5.0" }
      end,
    ).to have_been_requested.once
  end

  it "includes the title in the checked message for new topics" do
    stub = stub_verdict(allow: 1)

    args = manager_args.except(:topic_id).merge(title: "this is a brand new topic title")
    result = NewPostManager.new(user, args).perform

    expect(result.success?).to eq(true)
    expect(
      stub.with do |req|
        JSON.parse(req.body)["message"] ==
          "this is a brand new topic title\n\nthis is a new reply with enough text"
      end,
    ).to have_been_requested.once
  end

  it "queues a spam post for review by default" do
    stub_verdict(allow: 0, comment: "*** Forbidden. Sender blacklisted. ***")

    result = NewPostManager.new(user, manager_args).perform

    expect(result.action).to eq(:enqueued)
    expect(result.reviewable).to be_a(ReviewableQueuedPost)
    expect(result.reviewable.reviewable_scores.pluck(:reason)).to eq(["cleantalk_spam"])
    expect(Post.where(user_id: user.id).count).to eq(0)
  end

  it "rejects a spam post with an error when configured" do
    SiteSetting.cleantalk_spam_post_action = "reject"
    stub_verdict(allow: 0, comment: "*** Forbidden. Sender blacklisted. ***")

    result = NewPostManager.new(user, manager_args).perform

    expect(result.success?).to eq(false)
    expect(result.errors.full_messages.join).to include("blocked by the anti-spam filter")
    expect(result.errors.full_messages.join).to include("Sender blacklisted")
    expect(ReviewableQueuedPost.count).to eq(0)
  end

  it "does not check staff" do
    stub = stub_verdict(allow: 0)

    result = NewPostManager.new(admin, manager_args).perform

    expect(result.success?).to eq(true)
    expect(stub).not_to have_been_requested
  end

  it "does not check members of skipped groups" do
    SiteSetting.cleantalk_skip_groups = Group::AUTO_GROUPS[:trust_level_0].to_s
    stub = stub_verdict(allow: 0)

    result = NewPostManager.new(user, manager_args).perform

    expect(result.success?).to eq(true)
    expect(stub).not_to have_been_requested
  end

  it "does nothing when the plugin is disabled" do
    SiteSetting.cleantalk_enabled = false
    stub = stub_verdict(allow: 0)

    result = NewPostManager.new(user, manager_args).perform

    expect(result.success?).to eq(true)
    expect(stub).not_to have_been_requested
  end

  it "does nothing when the access key is empty" do
    SiteSetting.cleantalk_auth_key = ""
    stub = stub_verdict(allow: 0)

    result = NewPostManager.new(user, manager_args).perform

    expect(result.success?).to eq(true)
    expect(stub).not_to have_been_requested
  end

  it "lets the post through when the API fails" do
    stub_request(:post, DiscourseCleantalk::Client::ENDPOINT).to_return(status: 500, body: "boom")

    result = NewPostManager.new(user, manager_args).perform

    expect(result.success?).to eq(true)
    expect(result.post).to be_present
  end
end
