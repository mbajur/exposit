domain = ENV.fetch("EXPOSIT_DOMAIN", "localhost")
site = Site.for_host(domain) || Site.create!(domain: domain)
site.nodes.find_or_create_by!(title: "Projects", type: "Exhibit")
site.nodes.find_or_create_by!(title: "Info", type: "Exhibit")
