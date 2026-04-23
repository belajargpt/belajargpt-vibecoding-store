class HooksController < ApplicationController
  def index
    @categories = Category.order(:name)
    @hooks = Hook.published.includes(:category).order(:position)

    if params[:category_id].present?
      @selected_category = @categories.find_by(id: params[:category_id])
      @hooks = @hooks.where(category_id: params[:category_id])
    end

    if params[:q].present?
      @query = params[:q]
      like = "%#{Hook.sanitize_sql_like(@query)}%"
      @hooks = @hooks.where("hook_formula LIKE :q COLLATE NOCASE OR description LIKE :q COLLATE NOCASE", q: like)
    end
  end
end
