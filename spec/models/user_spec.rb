require "rails_helper"

RSpec.describe User, type: :model do
  it "reads the site visits of its own repos alone" do
    user = create(:user)
    mine = create(:github_repo, user: user).site_visit_days.create!(day: Date.current, visits: 3, visitors: 1)
    create(:github_repo).site_visit_days.create!(day: Date.current, visits: 9, visitors: 2)

    expect(user.site_visit_days).to eq([ mine ])
  end

  describe "validations" do
    subject { build(:user) }

    it { is_expected.to validate_presence_of(:github_uid) }
    it { is_expected.to validate_uniqueness_of(:github_uid) }
    it { is_expected.to validate_presence_of(:username) }
    it { is_expected.to validate_uniqueness_of(:username).case_insensitive }
    it { is_expected.to validate_length_of(:username).is_at_least(2).is_at_most(39) }

    it "allows valid usernames" do
      expect(build(:user, username: "pedro")).to be_valid
      expect(build(:user, username: "pedro-cioga")).to be_valid
      expect(build(:user, username: "pedro_123")).to be_valid
    end

    it "rejects usernames with invalid characters" do
      expect(build(:user, username: "pedro cioga")).not_to be_valid
      expect(build(:user, username: "pedro@cioga")).not_to be_valid
    end

    it "rejects website URLs whose scheme could execute script" do
      %w[javascript:alert(1) data:text/html;base64,PHNjcmlwdD4= vbscript:msgbox file:///etc/passwd].each do |bad|
        expect(build(:user, website_url: bad)).not_to be_valid, "expected #{bad} to be rejected"
      end
    end

    it "accepts ordinary web addresses and blanks" do
      expect(build(:user, website_url: "https://example.com")).to be_valid
      expect(build(:user, website_url: "http://example.com/path?a=b")).to be_valid
      expect(build(:user, website_url: "")).to be_valid
      expect(build(:user, website_url: nil)).to be_valid
    end

    it "prefers the immutable GitHub uid for ownership when one is configured" do
      allow(ENV).to receive(:[]).and_call_original
      allow(ENV).to receive(:[]).with("OWNER_GITHUB_UID").and_return("270386083")

      expect(build(:user, github_uid: "270386083", github_username: "anything")).to be_owner
      expect(build(:user, github_uid: "999", github_username: "tuxnotfound")).not_to be_owner
    end

    it "recognises only the configured owner, case-insensitively" do
      expect(build(:user, github_username: "tuxnotfound")).to be_owner
      expect(build(:user, github_username: "TuxNotFound")).to be_owner
      expect(build(:user, github_username: "someone_else")).not_to be_owner
      expect(build(:user, github_username: nil)).not_to be_owner
      expect(build(:user, github_username: "")).not_to be_owner
    end

    it "rejects reserved usernames that collide with app routes" do
      expect(build(:user, username: "pricing")).not_to be_valid
      expect(build(:user, username: "About")).not_to be_valid
      expect(build(:user, username: "blog")).not_to be_valid
      expect(build(:user, username: "settings")).not_to be_valid
      expect(build(:user, username: "recap")).not_to be_valid
      expect(build(:user, username: "_deploy_check")).not_to be_valid
    end
  end

  describe ".with_username" do
    it "finds the builder a link names in any case" do
      user = create(:user, username: "ZacxDev")

      expect(described_class.with_username("zacxdev")).to eq([ user ])
      expect(described_class.with_username("ZACXDEV")).to eq([ user ])
      expect(described_class.with_username("zacx")).to be_empty
    end
  end

  describe "#awaiting_first_sync?" do
    let(:user) { create(:user) }

    it "waits from sign-up until the first sync has finished, even while it runs" do
      expect(user.awaiting_first_sync?).to be(true)

      log = create(:sync_log, user: user, status: "running")
      expect(user.awaiting_first_sync?).to be(true)

      log.update!(status: "failed")
      expect(user.awaiting_first_sync?).to be(false)
    end

    it "stops waiting on a run that died holding the job's lock" do
      create(:sync_log, user: user, status: "running", ran_at: (SyncLog::LONGEST_RUN + 1.minute).ago)

      expect(user.awaiting_first_sync?).to be(false)
    end

    it "never waits without a token to sync with" do
      user.update!(github_access_token: nil)

      expect(user.awaiting_first_sync?).to be(false)
    end
  end

  describe "#can_change_username?" do
    it "returns true when username has never been changed" do
      user = build(:user, username_changed_at: nil)
      expect(user.can_change_username?).to be true
    end

    it "returns true when 30+ days have passed" do
      user = build(:user, username_changed_at: 31.days.ago)
      expect(user.can_change_username?).to be true
    end

    it "returns false when changed less than 30 days ago" do
      user = build(:user, username_changed_at: 10.days.ago)
      expect(user.can_change_username?).to be false
    end
  end

  describe ".from_github_omniauth" do
    let(:auth) do
      OmniAuth::AuthHash.new(
        uid: "12345",
        info: { nickname: "tuxnotfound", name: "Pedro Cioga", image: "https://avatars.example.com/u/12345" },
        credentials: { token: "gho_test_token" }
      )
    end

    it "creates a new user from GitHub auth" do
      user = described_class.from_github_omniauth(auth)
      expect(user.github_uid).to eq("12345")
      expect(user.github_username).to eq("tuxnotfound")
      expect(user.username).to eq("tuxnotfound")
      expect(user.display_name).to eq("Pedro Cioga")
      expect(user.github_access_token).to eq("gho_test_token")
    end

    it "finds an existing user and updates their token" do
      existing = create(:user, github_uid: "12345", github_access_token: "old_token")
      user = described_class.from_github_omniauth(auth)
      expect(user.id).to eq(existing.id)
      expect(user.github_access_token).to eq("gho_test_token")
    end

    it "takes the X username a new builder's GitHub profile names, hidden, and none X would not take" do
      auth.extra = { raw_info: { twitter_username: "nora_ships" } }
      expect(described_class.from_github_omniauth(auth)).to have_attributes(x_username: "nora_ships", show_x_username: false)

      auth.extra = { raw_info: { twitter_username: "nora ships!" } }
      expect(described_class.from_github_omniauth(auth).x_username).to be_nil
    end

    it "takes GitHub's X username as the builder's word, not a connected X account" do
      auth.extra = { raw_info: { twitter_username: "nora_ships" } }
      user = described_class.from_github_omniauth(auth)
      user.save!

      expect(user.x_connected?).to be(false)
    end

    it "leaves a returning builder's X username as they left it" do
      create(:user, github_uid: "12345", x_username: nil)
      auth.extra = { raw_info: { twitter_username: "nora_ships" } }

      expect(described_class.from_github_omniauth(auth).x_username).to be_nil
    end

    it "does not overwrite existing username for returning users" do
      create(:user, github_uid: "12345", username: "custom_name")
      user = described_class.from_github_omniauth(auth)
      expect(user.username).to eq("custom_name")
    end

    # GitHub issues each token with the scopes of that request, not of the
    # grant. A plain sign-in (user:email) after "Connect private repos" must
    # not replace the repo-scoped token, or private repos silently vanish.
    describe "token scopes" do
      it "records the scopes GitHub granted with the token" do
        auth.extra = { scope: "repo,user:email" }
        user = described_class.from_github_omniauth(auth)
        expect(user.github_token_scopes).to eq("repo,user:email")
        expect(user).to be_private_repo_access
      end

      it "keeps a repo-scoped token when a plain sign-in returns a narrower one" do
        create(:user, github_uid: "12345", github_access_token: "gho_repo_token", github_token_scopes: "repo,user:email")
        auth.extra = { scope: "user:email" }
        user = described_class.from_github_omniauth(auth)
        expect(user.github_access_token).to eq("gho_repo_token")
        expect(user.github_token_scopes).to eq("repo,user:email")
      end

      it "replaces the token when the new grant also carries repo" do
        create(:user, github_uid: "12345", github_access_token: "gho_old_repo_token", github_token_scopes: "repo,user:email")
        auth.extra = { scope: "repo,user:email" }
        user = described_class.from_github_omniauth(auth)
        expect(user.github_access_token).to eq("gho_test_token")
      end

      # C12: once the GitHub App reads private repos, the repo-scoped token is
      # no longer needed, and a plain sign-in retires it.
      it "lets a plain sign-in replace the repo-scoped token once the GitHub App is installed" do
        create(:user, github_uid: "12345", github_access_token: "gho_repo_token",
                      github_token_scopes: "repo,user:email", github_installation_id: 7)
        auth.extra = { scope: "user:email" }
        user = described_class.from_github_omniauth(auth)
        expect(user.github_access_token).to eq("gho_test_token")
        expect(user).to be_private_repo_access
        user.save!
        expect(user).not_to be_gained_private_repo_access
      end

      it "replaces a token whose scopes were never recorded" do
        create(:user, github_uid: "12345", github_access_token: "gho_unknown", github_token_scopes: nil)
        auth.extra = { scope: "user:email" }
        user = described_class.from_github_omniauth(auth)
        expect(user.github_access_token).to eq("gho_test_token")
        expect(user.github_token_scopes).to eq("user:email")
      end
    end
  end

  describe "the GitHub token" do
    let(:user) { create(:user, github_access_token: "gho_secret") }

    def stored(user)
      User.connection.select_value("SELECT github_access_token FROM users WHERE id = #{user.id}")
    end

    it "is stored encrypted, so the database holds no usable token, and reads back as it was" do
      expect(stored(user)).not_to include("gho_secret")
      expect(user.reload.github_access_token).to eq("gho_secret")
    end

    it "still reads a token stored before encryption, until the migration encrypts it in place" do
      User.connection.execute("UPDATE users SET github_access_token = 'gho_plain' WHERE id = #{user.id}")
      expect(user.reload.github_access_token).to eq("gho_plain")

      require Rails.root.join("db/migrate/20261024200657_encrypt_github_tokens").to_s
      ActiveRecord::Migration.suppress_messages { EncryptGithubTokens.new.up }

      expect(stored(user)).not_to include("gho_plain")
      expect(user.reload.github_access_token).to eq("gho_plain")
    end
  end

  describe "the X account read on X's page" do
    let(:user) { create(:user, x_username: "Nora_Ships", x_user_id: "2244994945", x_connected_at: 1.day.ago) }

    it "stays connected while the X username stays, or X gives it again" do
      user.update!(display_name: "Nora")
      expect(user.reload.x_connected?).to be(true)

      user.update!(x_username: "Nora_Builds", x_user_id: "2244994945", x_connected_at: Time.current)
      expect(user.reload.x_connected?).to be(true)
    end

    it "is no longer connected once the builder types an X username by hand" do
      user.update!(x_username: "someone_else")

      expect(user.reload).to have_attributes(x_connected?: false, x_user_id: nil, x_connected_at: nil)
    end
  end
end
