# Active Storage only serves SVG as a download, which browsers don't accept as an icon. This serves
# favicons, and no other uploads, inline, with scripts blocked for an SVG that is opened directly.
class Exposit::FaviconsController < ActiveStorage::BaseController
  include ActiveStorage::SetBlob
  include ActiveStorage::DisableSession

  def show
    response.headers["Content-Security-Policy"] = "default-src 'none'; img-src data:; style-src 'unsafe-inline'; sandbox"

    http_cache_forever public: true do
      send_data @blob.download, filename: @blob.filename.sanitized, type: @blob.content_type, disposition: :inline
    end
  end

  private
    def blob_scope
      ActiveStorage::Blob.where(id: ActiveStorage::Attachment.where(record_type: "Site", name: "favicon").select(:blob_id))
    end
end
