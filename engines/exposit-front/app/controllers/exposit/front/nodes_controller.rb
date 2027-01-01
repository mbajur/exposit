module Exposit::Front
  class NodesController < ApplicationController
    before_action :redirect_to_canonical_host
    before_action :require_access_to_private_site

    def home
      render_node site.node_at("/") || raise(ActiveRecord::RecordNotFound, "No home page set")
    end

    def show
      path = "/#{params.expect(:materialized_path)}"
      render_node site.node_at(path) || raise(ActiveRecord::RecordNotFound, "No node at #{path}")
    end

    private
      def site
        Current.site
      end

      # Signed-in users can render the site with any template (the admin template preview).
      def preview_template
        site.templates.find_by(id: params[:preview_template]) if params[:preview_template] && user_signed_in?
      end

      # 301 for search engines; no-store as browsers would otherwise remember it, and loop once the
      # setting is changed.
      def redirect_to_canonical_host
        return if Site.normalize_host(request.host) == site.canonical_host || needs_session_of_this_host?

        no_store
        redirect_to "#{request.protocol}#{site.canonical_host}#{request.port_string}#{request.fullpath}",
          status: :moved_permanently, allow_other_host: true
      end

      # Signing in counts for one host only, so on the other one these would be lost.
      def needs_session_of_this_host?
        preview_template.present? || (site.private_site? && user_signed_in?)
      end

      # 503 rather than a redirect to sign in, so the admin isn't revealed.
      def require_access_to_private_site
        return unless site.private_site? && !user_signed_in?

        response.headers["Retry-After"] = "3600"
        render file: Rails.public_path.join("503.html"), layout: false, status: :service_unavailable
      end

      def render_node(node)
        unless (template = preview_template || site.templates.active)
          return render plain: "No active template.", status: :service_unavailable
        end

        assigns = liquid_assigns(node)
        html = if node.has_format?
          template.render(assigns, format: node.format_key, options: node.format_options, **pagination)
        else
          template.render_layout(assigns, **pagination)
        end
        render html: insert_at_end(html, liquid_assigns_log(assigns), visits_script).html_safe
      end

      # For the paginate tag. The other parameters stay in its links, as the template preview has one.
      def pagination
        param = ::Template::Pagination::PARAM
        { page: params[param], url: url_for(only_path: true, params: request.query_parameters.except(param)) }
      end

      # Before </body> if only </html> follows. Otherwise, as templates can be anything, after all there is, where
      # browsers run scripts as well.
      def insert_at_end(html, *scripts)
        index = html.index(%r{</body\s*>\s*(</html\s*>\s*)?\z}i) || html.length
        html.dup.insert(index, scripts.join)
      end

      # Counts the visit (exposit/front/visits.js). Turbo isn't to run it again with each page. Not announced in a
      # preload header, after which some browsers ignore a template's import map.
      def visits_script
        helpers.javascript_include_tag "exposit/front/visits", type: "module", data: { turbo_eval: false }, preload_links_header: false
      end

      # uniform_notifier is only loaded in development (by Bullet).
      def liquid_assigns_log(assigns)
        return unless defined?(UniformNotifier::JavascriptConsole)

        json = JSON.pretty_generate(assigns.as_json).gsub("</", "<\\/")
        UniformNotifier::JavascriptConsole.inline_notify(title: "Liquid assigns for #{request.path}", body: json)
      end

      def liquid_assigns(node)
        tree = Node::DropTree.new(node)

        {
          site: site.to_liquid,
          settings: site.to_liquid,
          current: tree.page,
          page: tree.page,
          nodes: tree.roots
        }
      end
  end
end
