class CreateRepositories < ActiveRecord::Migration[8.1]
  def change
    create_table :repositories do |t|
      t.references :user, null: false, foreign_key: true
      t.integer :github_id
      t.string :name
      t.string :full_name

      t.timestamps
    end
    add_index :repositories, :github_id
  end
end
