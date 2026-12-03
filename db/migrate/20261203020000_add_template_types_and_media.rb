class AddTemplateTypesAndMedia < ActiveRecord::Migration[8.0]
  def change
    add_column :templates, :template_type, :string, null: false, default: "TEXT"
    add_column :templates, :header_format, :string
    add_column :templates, :sample_media_url, :string
    add_column :campaigns, :media_url, :string
    add_index :templates, :template_type
  end
end
