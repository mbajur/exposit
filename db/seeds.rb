site = Site.find_or_create_by!(domain: ENV.fetch("EXPOSIT_DOMAIN", "localhost"))
site.nodes.find_or_create_by!(title: "Projects", type: "Exhibit")
site.nodes.find_or_create_by!(title: "Info", type: "Exhibit")
