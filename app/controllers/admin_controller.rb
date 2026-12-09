# Four numbers, deliberately. The gates in REBIRTH_PLAN.md are scored off this
# page, and anything beyond what a gate needs is a distraction from running the
# plan. Stripe state and badge panels wait until a launch card is spent.
class AdminController < ApplicationController
  before_action :require_owner

  DAYS = 30
  # A gate's cohort can sign up more than 30 days before its read.
  WINDOWS = [ DAYS, 60, 90 ].freeze

  def show
    @days  = WINDOWS.include?(params[:days].to_i) ? params[:days].to_i : DAYS
    @since = @days.days.ago
    load_signups
    load_cohort
    load_strangers
    load_weekly_email

    @posted_recaps  = posted_recaps.count
    @posted_by_user = posted_recaps.distinct.count(:user_id)
    @total_users    = User.counted.count
    @total_entries  = Entry.publicly_counted.where(user_id: counted_ids).count
    @pro_users      = User.counted.where(pro: true).count
    @subscribes     = Subscription.confirmed.where(confirmed_at: @since.., user_id: counted_ids).count
    @ref_visits     = by_ref("ref_visit")
    @sign_in_starts = by_ref("sign_in_start")
    @previews       = by_ref("preview")
    @analytics      = Analytics::Opens.new(User.counted.where.not(id: current_user.id), since: @since)
    @drafts         = PostDrafts::Counts.new(User.counted.where.not(id: current_user.id), since: @since)
    @own_drafts     = PostDrafts::Counts.new(User.where(id: current_user.id), since: @since)
    @recap          = YearCards::Funnel.new(User.counted.where.not(id: current_user.id), signups: cohort, since: @since)
    @shared_repos   = shared_repos
  end

  def test_email
    if current_user.email.blank?
      return redirect_to(admin_path, alert: "Your account has no email yet. Sign out and back in to capture it from GitHub.")
    end
    unless ENV["RESEND_API_KEY"].present?
      return redirect_to(admin_path, alert: "RESEND_API_KEY is not set, so delivery is still switched off.")
    end

    SystemMailer.test_email(current_user).deliver_now
    redirect_to admin_path, notice: "Sent to #{current_user.email}. Check inbox and spam."
  rescue StandardError => e
    redirect_to admin_path, alert: "Delivery failed: #{e.class} - #{e.message.truncate(120)}"
  end

  # Both weekly emails for my own week, to read in a real inbox before Friday.
  def test_weekly_email
    service = WeeklyEmails::TestService.new(user: current_user)
    if service.call
      redirect_to admin_path, notice: "Both weekly emails sent to #{current_user.email}, marked [Test]."
    else
      redirect_to admin_path, alert: service.errors.full_messages.to_sentence
    end
  rescue Net::SMTPError, Net::OpenTimeout, MailDeliveryGuard::Error => e
    Rails.error.report(e)
    redirect_to admin_path, alert: "Delivery failed: #{e.class} - #{e.message.truncate(120)}"
  end

  private

  # Test accounts (internal) are left out of every number on this page.
  def counted_ids
    User.counted.select(:id)
  end

  def load_signups
    @signups_by_ref = User.counted
                          .where(created_at: @since..)
                          .group(:signup_ref)
                          .count
                          .transform_keys { |ref| ref.presence || "unattributed" }
                          .sort_by { |_ref, count| -count }

    @signups_total  = @signups_by_ref.sum { |_ref, count| count }
    @signups_by_day = signups_by_day
  end

  def cohort
    User.counted.where(created_at: @since..)
  end

  def load_cohort
    @cohort     = cohort.count
    @activated  = cohort.joins(:entries).distinct.count
    @with_email = cohort.where.not(email: [ nil, "" ]).count
  end

  # Gate 1's north star, scored on people who are not me; then each of them
  # by the retention rule's three clauses, as Gate 4 reads them.
  def load_strangers
    strangers    = cohort.where.not(id: current_user.id)
    @strangers   = strangers.count
    @returned    = Event.returned_user_ids(strangers).size
    week_old     = strangers.where(created_at: ..7.days.ago)
    @week_old    = week_old.count
    @second_week = Event.second_week_user_ids(week_old).size
    @gates       = Gates::Cohort.new(strangers)
    @tour        = Tours::Funnel.new(strangers)
  end

  # F2: who got the weekly emails. An open cannot be seen without a tracking
  # pixel, and there is none.
  def load_weekly_email
    @weekly_mailed  = User.counted.where(weekly_email_sent_at: @since..).where.not(id: current_user.id).count
    @digests_mailed = Subscription.where(digest_sent_at: @since.., user_id: counted_ids).where.not(user_id: current_user.id).count
  end

  def posted_recaps
    Entry.where(entry_type: :posted, occurred_at: @since.., user_id: counted_ids)
  end

  # An event's count in the window by the tag it carries, the most first.
  def by_ref(name)
    Event.named(name).since(@since).group(:detail).count.sort_by { |_ref, count| -count }
  end

  # The earliest honest audience signal: a repo with more than one builder on
  # it means someone was recruited by a teammate, not by the founder.
  def shared_repos
    Entry.where(source: :github, user_id: counted_ids)
         .where.not(repo_name: nil)
         .group(:repo_name)
         .having("COUNT(DISTINCT user_id) > 1")
         .count("DISTINCT user_id")
         .sort_by { |_repo, builders| -builders }
  end

  # One count per day of the window, today and the empty days included.
  def signups_by_day
    start   = @since.to_date
    grouped = User.counted
                  .where(created_at: start.beginning_of_day..)
                  .group("DATE(created_at AT TIME ZONE 'UTC')")
                  .count

    (start..Date.current).to_h { |date| [ date.to_s, grouped[date] || 0 ] }
  end

  def require_owner
    head :not_found unless current_user&.owner?
  end
end
