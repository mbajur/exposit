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
          template.render(assigns, format: node.format_key, options: node.format_options)
        else
          template.render_layout(assigns)
        end
        render html: with_liquid_assigns_logged(html, assigns).html_safe
      end

      # uniform_notifier is only loaded in development (by Bullet).
      def with_liquid_assigns_logged(html, assigns)
        return html unless defined?(UniformNotifier::JavascriptConsole)

        json = JSON.pretty_generate(assigns.as_json).gsub("</", "<\\/")
        script = UniformNotifier::JavascriptConsole.inline_notify(title: "Liquid assigns for #{request.path}", body: json)
        return html unless script

        index = html.rindex(%r{</body>}i) || html.length
        html.dup.insert(index, script)
      end

      def liquid_assigns(node)
        nodes = navigation_tree
        # An unpublished page (shown to a signed-in user) isn't in the tree.
        current = find_in_tree(nodes, node.id) || node_liquid(node)

        {
          site: site.to_liquid,
          settings: site.to_liquid,
          current: current,
          page: current,
          nodes: nodes
        }
      end

      def navigation_tree
        nodes = site.nodes.published.order(:position).with_rich_text_description.to_a
        with_blocks = nodes.select(&:has_blocks?)
        ActiveRecord::Associations::Preloader.new(records: with_blocks, associations: :blocks).call
        Block.preload_contents(with_blocks.flat_map(&:blocks))
        ActiveRecord::Associations::Preloader.new(records: nodes.grep(FileNode), associations: { file_attachment: :blob }).call
        @published_by_parent = nodes.group_by(&:parent_id)
        children_liquid(nil)
      end

      # children and children_count cover published children only, so the count always matches
      # what a template can loop over; both come from the tree already in memory.
      def node_liquid(node)
        children = children_liquid(node.id)
        node.to_liquid.merge("children" => children, "children_count" => children.size)
      end

      def children_liquid(parent_id)
        @published_by_parent.fetch(parent_id, []).map { node_liquid(it) }
      end

      def find_in_tree(nodes, id)
        nodes.each do |node|
          return node if node["id"] == id
          found = find_in_tree(node["children"], id) and return found
        end
        nil
      end
  end
end
