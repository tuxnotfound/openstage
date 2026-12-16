module Projects
  # The projects with a colour on a builder's stage, put in the order the
  # builder drags them into on the dashboard. They are pinned in that order
  # (Projects::PinOrder), so a project that joins later takes no colour until
  # it is pinned. The order must name each of them once, and no other, so a
  # list that changed under the builder's hand is refused, never half saved.
  class ReorderService < ApplicationService
    # ids: the projects' ids, first first.
    attr_accessor :user, :ids

    validates :user, presence: true
    validate :names_each_colored_project, if: :user

    private

    def execute
      transaction { PinOrder.new(user).save(ordered.map(&:full_name)) }
    end

    def ordered
      @ordered ||= begin
        repos = user.github_repos.where(id: Array(ids)).index_by { |repo| repo.id.to_s }
        Array(ids).filter_map { |id| repos[id.to_s] }
      end
    end

    def names_each_colored_project
      names = ordered.map(&:full_name)
      return if names.size == Array(ids).size && names.size > 1 && names.sort == colored.sort

      errors.add(:base, "Your projects changed since the page loaded. Reload it and try again.")
    end

    # The projects that wear a colour now, on the stage.
    def colored
      DashboardList.new(user).pinned_names
    end
  end
end
