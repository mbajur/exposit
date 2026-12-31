# Records a visit (Ahoy::Store) for each page shown to the public. Runs after the action, which isn't
# reached by redirects, a private website's 503 and errors, 404s included.
module Exposit::Front::VisitTracking
  extend ActiveSupport::Concern

  # Browsers and Turbo loading a page the visitor may never open.
  PREFETCH_HEADERS = %w[ Sec-Purpose X-Sec-Purpose Purpose X-Purpose X-Moz ].freeze

  included do
    after_action :record_visit
  end

  private
    # Whatever goes wrong here, the page is already rendered and must still be sent.
    def record_visit
      ahoy.track_visit if request.get? && response.status == 200 && !prefetch? && !user_signed_in?
    rescue => error
      Rails.error.report(error, handled: true)
    end

    def prefetch?
      PREFETCH_HEADERS.any? { request.headers[it].to_s.match?(/prefetch|prerender|preview/i) }
    end
end
