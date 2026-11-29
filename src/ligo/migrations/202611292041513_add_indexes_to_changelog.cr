class Migration::Ligo::V202611292041513 < Marten::Migration
  depends_on :ligo, "202611292033417_add_tag_to_changelog"

  def plan
    add_index :ligo_changelog, :idx_ligo_changelog_tag_record, [:tag, :record_class, :record_id]
    add_index :ligo_changelog, :idx_ligo_changelog_record, [:record_class, :record_id]
    add_index :ligo_changelog, :idx_ligo_changelog_record_uuid, [:record_class, :record_uuid]
    add_index :ligo_changelog, :idx_ligo_changelog_performer, [:performer_id]
  end
end
