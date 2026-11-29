class Migration::Ligo::V202611292033417 < Marten::Migration
  depends_on :ligo, "202610120900001_add_expires_at_to_uploaded_file"

  def plan
    add_column :ligo_changelog, :tag, :string, max_size: 64, null: true
  end
end
