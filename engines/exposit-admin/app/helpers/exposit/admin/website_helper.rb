module Exposit::Admin::WebsiteHelper
  def website_url
    exposit_front.root_url(host: website_host)
  end

  def node_website_url(node)
    path_website_url(node.path)
  end

  def path_website_url(path)
    path == "/" ? website_url : exposit_front.node_url(path.delete_prefix("/"), host: website_host)
  end

  # A private website is only shown where the user is signed in, which is on this host.
  def website_host
    Current.site.private_site? ? request.host : Current.site.canonical_host
  end
end
