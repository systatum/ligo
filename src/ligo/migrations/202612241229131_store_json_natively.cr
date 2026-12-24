class Migration::Ligo::V202612241229131 < Marten::Migration
  depends_on :ligo, "202611292041513_add_indexes_to_changelog"

  def plan
    change_column :ligo_field_definition, :localized_name, :jsonn, null: true

    change_column :ligo_field_definition, :metadata, :jsonn, null: true

    change_column :ligo_changelog, :changes, :jsonn, null: true
  end
end
