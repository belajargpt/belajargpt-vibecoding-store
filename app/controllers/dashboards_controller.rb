class DashboardsController < ApplicationController
  def show
    redirect_to hooks_path and return if Current.user.paid?
  end
end
