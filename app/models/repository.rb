class Repository < ApplicationRecord
  belongs_to :user
  has_many :commits, dependent: :destroy

  validates :github_id, presence: true, uniqueness: true
  validates :full_name, presence: true
end
