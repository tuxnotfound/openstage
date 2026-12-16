module Projects
  # The projects a builder pins, written down in the order their stage shows
  # them (GithubRepo#pinned, #pin_position): the ones named are pinned in
  # that order, and every other one is not. Writes a row only where it
  # changes. Its callers hold it in their transaction.
  class PinOrder
    def initialize(user)
      @user = user
    end

    # full_names: the pinned ones, first first.
    def save(full_names)
      now = Time.current
      repos.where(pinned: true).where.not(full_name: full_names).update_all(pinned: false, pin_position: nil, updated_at: now)
      full_names.each_with_index do |full_name, position|
        repos.where(full_name: full_name).where("NOT pinned OR pin_position IS DISTINCT FROM ?", position)
             .update_all(pinned: true, pin_position: position, updated_at: now)
      end
    end

    private

    def repos
      @user.github_repos
    end
  end
end
