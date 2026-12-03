# Which header types WhatsApp Cloud API allows for each template category.
# Everything that decides "is this type valid here" reads this map: the model
# validation, the Meta payload builders, and the template form.
#
# Source: developers.facebook.com/docs/whatsapp/business-management-api/
#   authentication-templates   fixed OTP body, optional security and expiry text,
#                              OTP button. No header or media component exists.
#   message-templates/components   location headers: UTILITY or MARKETING only.
#   message-templates/media-card-carousel-templates   carousels: marketing only.
#   message-templates/limited-time-offer-templates    MARKETING only.
#   message-templates/utility-templates   header optional; text, image, video,
#                              document, and location. No carousel or offer.
module TemplateTypeRules
  TEXT_ONLY = %w[TEXT].freeze
  MEDIA_AND_LOCATION = %w[TEXT IMAGE VIDEO DOCUMENT LOCATION].freeze

  ALLOWED = {
    "AUTHENTICATION" => TEXT_ONLY,
    "MARKETING" => (MEDIA_AND_LOCATION + %w[CAROUSEL LIMITED_TIME_OFFER]).freeze,
    "UTILITY" => MEDIA_AND_LOCATION
  }.freeze

  HEADERLESS_CATEGORIES = %w[AUTHENTICATION].freeze

  module_function

  def allowed_types(category)
    ALLOWED.fetch(category.to_s, [])
  end

  def allowed?(category, type)
    allowed_types(category).include?(type.to_s)
  end

  def header_allowed?(category)
    !HEADERLESS_CATEGORIES.include?(category.to_s)
  end

  def allowed_sentence(category)
    types = allowed_types(category).map { |type| type.humanize.downcase }
    types.to_sentence(two_words_connector: " or ", last_word_connector: ", or ")
  end

  def client_rules(labels)
    ALLOWED.to_h do |category, types|
      [ category, { label: labels.fetch(category), types: types, header: header_allowed?(category) } ]
    end
  end
end
