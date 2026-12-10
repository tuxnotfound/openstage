# A builder's latest public posts on X, read through FxTwitter
# (api.fxtwitter.com), a free mirror of X that needs no key. It is not X's
# own API: it can go quiet or answer with no posts for a while, and it never
# sees a protected account. Callers read an empty list as "not yet".
class FxTwitterGateway < ApplicationGateway
  # posted_at: a Time. repost: true when someone else's post was reposted.
  Post = Data.define(:id, :url, :text, :posted_at, :author, :repost)

  # The handle's latest posts, about 20, in no set order.
  def self.posts(handle)
    body = get("/2/profile/#{ERB::Util.url_encode(handle)}/statuses", headers: { "User-Agent" => "openstage/1" })
    Array(body.is_a?(Hash) ? body[:results] : nil).map do |post|
      Post.new(id: post[:id].to_s, url: post[:url].to_s, text: post[:text].to_s, posted_at: Time.zone.at(post[:created_timestamp].to_i),
               author: post.dig(:author, :screen_name).to_s, repost: post[:reposted_by].present?)
    end
  end

  def self.base_url
    "https://api.fxtwitter.com"
  end
  private_class_method :base_url
end
