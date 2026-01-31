class Commit < ApplicationRecord
  belongs_to :repository
  has_one :user, through: :repository

  validates :sha, presence: true, uniqueness: { scope: :repository_id }
  validates :message, presence: true
  validates :committed_at, presence: true

  scope :recent, -> { order(committed_at: :desc) }
  scope :in_date_range, ->(start_date, end_date) { where(committed_at: start_date..end_date) }
end
