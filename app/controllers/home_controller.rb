class HomeController < ApplicationController
  allow_unauthenticated_access only: %i[ show ]

  def show
    redirect_to dashboard_path and return if authenticated?
  end
end
