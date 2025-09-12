class AddInteractionCountToEvents < ActiveRecord::Migration[7.2]
  def change
    add_column :events, :interaction_count, :integer, default: 0
  end
end
