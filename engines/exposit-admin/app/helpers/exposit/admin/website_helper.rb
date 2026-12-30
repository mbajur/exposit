module Exposit::Admin::WebsiteHelper
  def website_url
    exposit_front.root_url(host: website_host)
  end

  def node_website_url(node)
    node.path == "/" ? website_url : exposit_front.node_url(node.path.delete_prefix("/"), host: website_host)
  end

  # A private website is only shown where the user is signed in, which is on this host.
  def website_host
    Current.site.private_site? ? request.host : Current.site.canonical_host
  end
end
