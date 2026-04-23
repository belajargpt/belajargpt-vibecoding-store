class CheckoutsController < ApplicationController
  def create
    # TODO(U7): integrate Mayar hosted checkout. For now this stub
    # keeps the paywall CTA wired up end-to-end.
    if Current.user.paid?
      redirect_to hooks_path
    else
      redirect_to dashboard_path, alert: "Checkout belum aktif. Mayar integration dikerjakan di U7."
    end
  end
end
