module Exposit::Admin
  class StatsController < ApplicationController
    TOP = 10
    MAX_ROWS = 1000

    before_action { @stats = Current.site.stats }

    def show
      @pages = @stats.popular_pages(TOP)
      @referrers = @stats.top_referrers(TOP)
      @countries = @stats.top_countries(TOP)
    end

    def pages
      @pages = @stats.popular_pages(MAX_ROWS)
    end

    def referrers
      @referrers = @stats.top_referrers(MAX_ROWS)
    end

    def countries
      @countries = @stats.top_countries(MAX_ROWS)
    end
  end
end
