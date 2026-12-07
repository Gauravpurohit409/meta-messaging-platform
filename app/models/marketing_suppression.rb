class MarketingSuppression < ApplicationRecord
  belongs_to :user

  validates :phone_digest, presence: true, uniqueness: { scope: :user_id }

  def self.digest_for(phone_number)
    Digest::SHA256.hexdigest(PhoneNumbers.normalize(phone_number))
  end

  def self.record!(user:, phone_number:)
    find_or_create_by!(user: user, phone_digest: digest_for(phone_number))
  end

  def self.suppressed?(user:, phone_number:)
    exists?(user: user, phone_digest: digest_for(phone_number))
  end
end
