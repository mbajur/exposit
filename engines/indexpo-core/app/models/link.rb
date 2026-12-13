class Link < Node
  include HasMedia

  custom_data :url

  before_validation { self.url = url.to_s.strip.presence }
  validate :url_is_absolute, if: :url

  normalizes :format_key, with: ->(key) { key.strip.presence }

  def to_liquid
    super.merge(
      "url" => url,
      "password_protected" => password.present?,
      "format" => format_key,
      "media" => media.map(&:to_liquid),
      "media_count" => media_count
    )
  end

  private
    def url_is_absolute
      uri = URI.parse(url)
      valid = case uri
      when URI::HTTP then uri.host.present?
      when URI::MailTo then uri.to.present?
      end
      errors.add(:url, "must be a full http(s):// or mailto: URL") unless valid
    rescue URI::Error
      errors.add(:url, "is not a valid URL")
    end
end
