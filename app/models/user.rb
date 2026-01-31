class User < ApplicationRecord
  has_many :repositories, dependent: :destroy
  has_many :commits, through: :repositories

  validates :github_id, presence: true, uniqueness: true
  validates :github_username, presence: true
end
