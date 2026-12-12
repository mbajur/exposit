json.extract! section, :id, :title, :published, :position, :created_at, :updated_at
json.description section.description.to_s
json.url studio_section_url(section, format: :json)
