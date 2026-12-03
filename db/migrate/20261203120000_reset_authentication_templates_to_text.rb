class ResetAuthenticationTemplatesToText < ActiveRecord::Migration[8.0]
  def up
    stale = select_values(<<~SQL.squish)
      SELECT id FROM templates WHERE category = 'AUTHENTICATION' AND (template_type <> 'TEXT' OR header_text IS NOT NULL)
    SQL
    return if stale.empty?

    execute <<~SQL.squish
      DELETE FROM active_storage_attachments
      WHERE record_type = 'Template' AND name = 'sample_media' AND record_id IN (#{stale.join(",")})
    SQL
    execute <<~SQL.squish
      UPDATE templates
      SET template_type = 'TEXT', header_format = NULL, sample_media_url = NULL, header_text = NULL
      WHERE id IN (#{stale.join(",")})
    SQL
  end

  def down
  end
end
