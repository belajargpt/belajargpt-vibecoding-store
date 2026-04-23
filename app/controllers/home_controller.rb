class HomeController < ApplicationController
  allow_unauthenticated_access only: %i[ show ]

  def show
    redirect_to dashboard_path and return if authenticated?

    @category_counts = Category.left_joins(:hooks)
                               .where(hooks: { published: true })
                               .group("categories.name")
                               .order("COUNT(hooks.id) DESC")
                               .count("hooks.id")
    @total_hooks = Hook.published.count
  end
end
